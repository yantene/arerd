# frozen_string_literal: true

module Arerd
  class Association
    include Comparable

    attr_reader :left_model, :left_key, :left_association_name,
      :right_model, :right_key, :right_association_name,
      :left_side_multiplicity, :right_side_multiplicity

    # The multiplicities the template has a Mermaid symbol for: exactly one,
    # zero or one, and zero or more.
    VALID_MULTIPLICITIES = %i[one optional_one optional_many].freeze

    def initialize(
      left_model:,
      left_key:,
      left_association_name:,
      right_model:,
      right_key:,
      right_association_name:,
      left_side_multiplicity:,
      right_side_multiplicity:
    )
      [left_side_multiplicity, right_side_multiplicity].each do |multiplicity|
        next if VALID_MULTIPLICITIES.include?(multiplicity)

        raise ArgumentError, "unknown multiplicity #{multiplicity.inspect} (expected one of #{VALID_MULTIPLICITIES.map(&:inspect).join(", ")})"
      end

      @left_model = left_model
      @left_key = left_key
      @left_association_name = left_association_name
      @right_model = right_model
      @right_key = right_key
      @right_association_name = right_association_name
      @left_side_multiplicity = left_side_multiplicity
      @right_side_multiplicity = right_side_multiplicity
    end

    def <=>(other)
      return nil unless other.is_a?(Association)

      sort_key <=> other.sort_key
    end

    def sort_key
      [left_model.name, right_model.name, left_association_name.to_s, right_association_name.to_s]
    end

    MULTIPLICITIES = {
      has_many: :optional_many,
      has_one: :optional_one,
      has_and_belongs_to_many: :optional_many
    }.freeze

    # Turns one ActiveRecord reflection into an Association, or returns nil
    # when it is not drawn. Every relationship is drawn once:
    #
    # - has_many / has_one draw it, with the belongs_to on the other model
    #   that is their inverse.
    # - belongs_to draws it only when no has_many / has_one on its parent
    #   does.
    # - Of the two sides of a has_and_belongs_to_many, one draws it.
    #
    # model is the concrete class the association is built for. It differs
    # from association.active_record when the association is declared on an
    # abstract class (or an STI ancestor) and inherited.
    def self.build(association, model = association.active_record)
      case association.macro
      when :has_many, :has_one
        build_from_parent(association, model)
      when :has_and_belongs_to_many
        build_from_habtm(association, model)
      when :belongs_to
        build_from_belongs_to(association, model)
      else
        warn "[arerd] #{label(association)}: skipped, #{association.macro} associations are not supported."
        nil
      end
    end

    def self.build_from_parent(association, model)
      return if association.options[:through] # virtual: drawn through its own associations

      target = target_class(association) or return
      inverse = resolve_inverse(association, model) or return

      new(
        left_model: entity_class(model),
        left_key: primary_key { association.active_record_primary_key },
        left_association_name: association.name,
        right_model: entity_class(target),
        right_key: association.foreign_key,
        right_association_name: inverse.name,
        left_side_multiplicity: parent_multiplicity(inverse, target),
        right_side_multiplicity: MULTIPLICITIES.fetch(association.macro)
      )
    end
    private_class_method :build_from_parent

    # A belongs_to that no has_many / has_one on its parent draws. Without
    # one, how many children a parent has is unknown, so the child side is
    # zero or more and only the belongs_to names the relationship.
    # Polymorphic belongs_to have no single parent; they are drawn from each
    # has_many / has_one ..., as: side only.
    def self.build_from_belongs_to(association, model)
      return if association.polymorphic?

      parent = target_class(association) or return
      return if drawn_from_parent?(association, parent, model)

      new(
        left_model: entity_class(parent),
        left_key: primary_key { association.association_primary_key },
        left_association_name: nil,
        right_model: entity_class(model),
        right_key: association.foreign_key,
        right_association_name: association.name,
        left_side_multiplicity: parent_multiplicity(association, model),
        right_side_multiplicity: :optional_many
      )
    end
    private_class_method :build_from_belongs_to

    # The two sides of a has_and_belongs_to_many are a pair when they share
    # the join table with their foreign keys swapped; the other side may be
    # declared on an STI subclass of the target. Rails does not find the
    # inverse of a has_and_belongs_to_many by itself, so inverse_of: is not
    # needed. Of a pair, the side that sorts first draws it. A side draws it
    # alone when it has no pair, or when its pair is paired with another
    # side (or with none, being ambiguous) and so never draws this one.
    def self.build_from_habtm(association, model)
      target = target_class(association) or return
      other = habtm_pair(association, target, model)
      return if other == false

      if other
        back = habtm_pair(other, resolved_class(other) || model, other.active_record, quiet: true)
        if back && back.name == association.name
          return if ([entity_class(target).name, other.name.to_s] <=> [entity_class(model).name, association.name.to_s]) < 0
        else
          other = nil
        end
      end

      new(
        left_model: entity_class(model),
        left_key: primary_key { association.active_record_primary_key },
        left_association_name: association.name,
        right_model: entity_class(target),
        right_key: association.foreign_key,
        right_association_name: other&.name,
        left_side_multiplicity: :optional_many,
        right_side_multiplicity: :optional_many
      )
    end
    private_class_method :build_from_habtm

    # The other side of a has_and_belongs_to_many, nil when there is none, or
    # false (with a warning unless quiet) when several match and inverse_of:
    # picks none.
    def self.habtm_pair(association, target, model, quiet: false)
      own = entity_class(model)
      reflections = sti_family(target)
        .flat_map { |klass| klass.reflect_on_all_associations(:has_and_belongs_to_many) }
        .uniq(&:name)
      candidates = reflections.select do |other|
        other.join_table == association.join_table &&
          other.foreign_key.to_s == association.association_foreign_key.to_s &&
          other.association_foreign_key.to_s == association.foreign_key.to_s &&
          entity_class(resolved_class(other)) == own
      end
      return candidates.first if candidates.size <= 1

      named = candidates.find { |other| other.name == association.options[:inverse_of]&.to_sym }
      return named if named
      return false if quiet

      warn "[arerd] #{label(association)}: skipped, several has_and_belongs_to_many of #{target.name} use join table " \
        "#{association.join_table} (#{candidates.map(&:name).join(", ")}); name one in inverse_of:."
      false
    end
    private_class_method :habtm_pair

    # The primary key a relationship points at, or nil when the model has
    # none (e.g. a database view): Rails raises then, but the diagram does
    # not need it.
    def self.primary_key
      yield
    rescue ActiveRecord::UnknownPrimaryKey
      nil
    end
    private_class_method :primary_key

    def self.target_class(association)
      association.klass
    rescue NameError => e
      raise if e.is_a?(NoMethodError)

      warn "[arerd] #{label(association)}: skipped, #{e.message}"
      nil
    end
    private_class_method :target_class

    # Like target_class, but silent: for associations looked at only to find
    # the other side of one being built.
    def self.resolved_class(association)
      association.klass
    rescue NameError => e
      raise if e.is_a?(NoMethodError)

      nil
    end
    private_class_method :resolved_class

    def self.resolve_inverse(association, model)
      inverse, reason = find_inverse(association, model)
      warn "[arerd] #{label(association)}: skipped, #{reason}." if reason
      inverse
    end
    private_class_method :resolve_inverse

    # The belongs_to that is the inverse of a has_many / has_one, and nil
    # with the reason when there is none.
    #
    # Rails' own inverse comes first (inverse_of:, or found automatically).
    # When Rails finds none, the belongs_to on the other model (or one of its
    # STI subclasses) that uses the same foreign key and points back to this
    # model is taken, if exactly one does; for has_many ..., as: the polymorphic belongs_to named by as:.
    # inverse_of: naming an association that does not exist is reported as
    # it is, since it is a mistake in the model.
    def self.find_inverse(association, model)
      inverse = association.inverse_of
      return [inverse, nil] if inverse

      name = association.options[:inverse_of]
      if name
        return [nil, "inverse_of: #{name.inspect} does not name an association of #{association.klass.name}"]
      end

      candidates = belongs_to_candidates(association, model)
      return [candidates.first, nil] if candidates.size == 1

      foreign_key = Array(association.foreign_key).join(", ")
      reason =
        if candidates.empty?
          "no belongs_to of #{association.klass.name} with foreign key #{foreign_key} points back to it; " \
            "add one, or name it in inverse_of:"
        else
          "several belongs_to of #{association.klass.name} use foreign key #{foreign_key} " \
            "(#{candidates.map(&:name).join(", ")}); name one in inverse_of:"
        end
      [nil, reason]
    end
    private_class_method :find_inverse

    def self.belongs_to_candidates(association, model)
      foreign_key = Array(association.foreign_key).map(&:to_s)
      own = entity_class(model)
      polymorphic_name = association.options[:as]&.to_sym

      matches = lambda do |belongs_tos|
        belongs_tos.select do |belongs_to|
          next false unless Array(belongs_to.foreign_key).map(&:to_s) == foreign_key

          if polymorphic_name
            belongs_to.polymorphic? && belongs_to.name == polymorphic_name
          else
            !belongs_to.polymorphic? && entity_class(resolved_class(belongs_to)) == own
          end
        end
      end

      # The target's own belongs_to come first; those of its STI subclasses
      # count only when it has none. A belongs_to redeclared on a subclass is
      # the same association, so each name counts once.
      own_candidates = matches.call(association.klass.reflect_on_all_associations(:belongs_to))
      return own_candidates unless own_candidates.empty?

      matches.call(
        sti_family(association.klass)
          .flat_map { |klass| klass.reflect_on_all_associations(:belongs_to) }
          .uniq(&:name)
      )
    end
    private_class_method :belongs_to_candidates

    # Whether a has_many / has_one on the parent draws the relationship of
    # this belongs_to on model: it targets model and has this belongs_to as
    # its inverse. A belongs_to declared on an abstract class is inherited by
    # several models, and each relationship is checked on its own. The
    # has_many may also be declared on an STI subclass of the parent.
    def self.drawn_from_parent?(belongs_to, parent, model)
      sti_family(parent).any? do |owner|
        owner.reflect_on_all_associations.any? do |reflection|
          drawn_by?(reflection, owner, belongs_to, model)
        end
      end
    end
    private_class_method :drawn_from_parent?

    def self.drawn_by?(reflection, owner, belongs_to, model)
      return false unless %i[has_many has_one].include?(reflection.macro) && !reflection.options[:through]

      target = resolved_class(reflection)
      return false unless target && entity_class(target) == entity_class(model)

      inverse, = find_inverse(reflection, owner)
      inverse && inverse.name == belongs_to.name &&
        entity_class(inverse.active_record) == entity_class(belongs_to.active_record)
    end
    private_class_method :drawn_by?

    # The class whose entity stands for klass: its STI base class, or the
    # topmost superclass sharing its table. A subclass with a table of its
    # own (self.table_name = ...) is not STI and is an entity of its own,
    # although Rails gives it the base_class of its superclass; its own
    # subclasses use the table of that base class again. Abstract classes
    # and nil are returned as they are.
    def self.entity_class(klass)
      return klass if klass.nil? || klass.abstract_class?

      base = klass.base_class
      entity = klass
      ancestor = klass
      until ancestor == base
        ancestor = ancestor.superclass
        entity = ancestor if !ancestor.abstract_class? && ancestor.table_name == klass.table_name
      end
      entity
    end

    # A class and its STI subclasses (those sharing its table), any of which
    # may declare the other side of a relationship. Anonymous subclasses
    # (Class.new) are left out, as they are of the diagram: Rails cannot
    # resolve their associations.
    def self.sti_family(klass)
      [klass, *klass.descendants.select { |descendant| descendant.name && descendant.table_name == klass.table_name }]
    end
    private_class_method :sti_family

    def self.label(association)
      "#{association.active_record.name}##{association.name}"
    end
    private_class_method :label

    # Multiplicity on the parent side of a relationship, decided by whether
    # the child's belongs_to is required, by Rails or by the database.
    #
    # Rails registers a presence validation for every required belongs_to,
    # after resolving optional:, the legacy required: and the model's
    # belongs_to_required_by_default. Reading that validation back keeps
    # arerd in line with what Rails actually enforces. A presence validation
    # with a condition (if:, unless:, on:) or allow_nil: / allow_blank: does
    # not make the parent required: some children may still have none.
    #
    # A belongs_to whose foreign key columns are all NOT NULL is required
    # too, whatever Rails validates: the database rejects a child without a
    # parent. optional: true on such a key is common, to skip the query that
    # loads the parent on save. Polymorphic belongs_to are left to the
    # validation.
    #
    # child is the concrete class holding the belongs_to, whose table has the
    # foreign key; the belongs_to may be declared on its abstract ancestor.
    def self.parent_multiplicity(belongs_to, child)
      child = belongs_to.active_record unless child <= belongs_to.active_record
      required = child.validators_on(belongs_to.name).any? do |validator|
        validator.is_a?(ActiveModel::Validations::PresenceValidator) &&
          !validator.options.key?(:if) && !validator.options.key?(:unless) && !validator.options.key?(:on) &&
          !validator.options[:allow_nil] && !validator.options[:allow_blank]
      end

      (required || not_null_foreign_key?(belongs_to, child)) ? :one : :optional_one
    end
    private_class_method :parent_multiplicity

    def self.not_null_foreign_key?(belongs_to, model)
      return false if belongs_to.polymorphic?
      return false unless model.table_exists?

      columns = Array(belongs_to.foreign_key).map { |name| model.columns_hash[name.to_s] }
      columns.all? { |column| column && !column.null }
    end
    private_class_method :not_null_foreign_key?

    def self.build_associations_from_models(models)
      # STI subclasses inherit the reflections of their base class; building
      # one reflection once per entity keeps its warnings from repeating.
      models
        .flat_map { |model| model.reflect_on_all_associations.map { |association| [association, model] } }
        .uniq { |association, model| [association.object_id, entity_class(model)] }
        .filter_map { |association, model| build(association, model) }
    end
  end
end
