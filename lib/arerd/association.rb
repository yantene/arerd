# frozen_string_literal: true

module Arerd
  class Association
    include Comparable

    attr_reader :left_model, :left_key, :left_association_name,
      :right_model, :right_key, :right_association_name,
      :left_side_multiplicity, :right_side_multiplicity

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
    # when it is not drawn. Every relationship is drawn once, from its
    # has_many / has_one / has_and_belongs_to_many side; belongs_to is only
    # checked for whether that side exists.
    def self.build(association)
      case association.macro
      when :has_many, :has_one, :has_and_belongs_to_many
        build_from_parent(association)
      when :belongs_to
        warn_unless_drawn_from_parent(association)
        nil
      else
        warn "[arerd] #{label(association)}: skipped, #{association.macro} associations are not supported."
        nil
      end
    end

    def self.build_from_parent(association)
      return if association.options[:through] # virtual: drawn through its own associations

      target = target_class(association) or return
      habtm = association.macro == :has_and_belongs_to_many
      # The other side of a has_and_belongs_to_many may name this one in
      # inverse_of: even though this side does not; that side draws it.
      return if habtm && association.inverse_of.nil? && drawn_from_other_habtm_side?(association)

      inverse = resolve_inverse(association) or return

      # Both sides of a has_and_belongs_to_many declare it; keep only one.
      return if habtm && duplicate_habtm_side?(association)

      new(
        left_model: association.active_record.base_class,
        left_key: association.active_record_primary_key,
        left_association_name: association.name,
        right_model: target.base_class,
        right_key: association.foreign_key,
        right_association_name: inverse.name,
        left_side_multiplicity: habtm ? :optional_many : parent_multiplicity(inverse),
        right_side_multiplicity: MULTIPLICITIES.fetch(association.macro)
      )
    end
    private_class_method :build_from_parent

    def self.target_class(association)
      association.klass
    rescue NameError => e
      raise if e.is_a?(NoMethodError)

      warn "[arerd] #{label(association)}: skipped, #{e.message}"
      nil
    end
    private_class_method :target_class

    def self.resolve_inverse(association)
      inverse = association.inverse_of
      return inverse if inverse

      reason =
        case (name = association.options[:inverse_of])
        when false
          "inverse_of: false disables its inverse"
        when nil
          "Rails cannot find its inverse automatically; add inverse_of: to it"
        else
          "inverse_of: #{name.inspect} does not name an association of #{association.klass.name}"
        end
      warn "[arerd] #{label(association)}: skipped, #{reason}."
      nil
    end
    private_class_method :resolve_inverse

    # A belongs_to is drawn by the has_many / has_one on the other model whose
    # inverse it is. Warn when there is none, because the relationship would
    # silently be missing from the diagram. Polymorphic belongs_to are drawn
    # from each has_many / has_one ..., as: side.
    def self.warn_unless_drawn_from_parent(association)
      return if association.polymorphic?

      parent = target_class(association) or return
      drawn = parent.reflect_on_all_associations.any? do |reflection|
        next false unless %i[has_many has_one].include?(reflection.macro) && !reflection.options[:through]

        inverse = begin
          reflection.inverse_of
        rescue NameError
          nil
        end
        inverse && inverse.name == association.name &&
          inverse.active_record.base_class == association.active_record.base_class
      end
      return if drawn

      warn "[arerd] #{label(association)}: not drawn, because #{parent.name} declares no has_many or has_one " \
        "whose inverse is #{label(association)}."
    end
    private_class_method :warn_unless_drawn_from_parent

    def self.label(association)
      "#{association.active_record.name}##{association.name}"
    end
    private_class_method :label

    # Whether this side is the one to skip. Only when both sides resolve
    # their inverse do both draw the pair; when one side alone does, it is
    # the only one that draws it.
    def self.duplicate_habtm_side?(association)
      # For has_and_belongs_to_many, inverse_of returns the has_many :through
      # Rails builds internally, so the other side is looked up by name.
      other = association.klass.reflect_on_association(association.inverse_of.name)
      return false unless other&.inverse_of&.name == association.name

      own = association.active_record.name
      other = association.klass.name
      return own > other unless own == other

      # Self-referential: both reflections live on the same class.
      association.name.to_s > association.inverse_of.name.to_s
    end
    private_class_method :duplicate_habtm_side?

    def self.drawn_from_other_habtm_side?(association)
      association.klass.reflect_on_all_associations(:has_and_belongs_to_many).any? do |other|
        other.inverse_of&.name == association.name && other.klass.base_class == association.active_record.base_class
      rescue NameError
        false
      end
    end
    private_class_method :drawn_from_other_habtm_side?

    # Multiplicity on the parent side of a has_many / has_one, decided by
    # whether the child's belongs_to is required.
    #
    # Rails registers a presence validation for every required belongs_to,
    # after resolving optional:, the legacy required: and the model's
    # belongs_to_required_by_default. Reading that validation back keeps
    # arerd in line with what Rails actually enforces.
    def self.parent_multiplicity(belongs_to)
      required = belongs_to.active_record.validators_on(belongs_to.name).any? do |validator|
        validator.is_a?(ActiveModel::Validations::PresenceValidator)
      end

      required ? :one : :optional_one
    end
    private_class_method :parent_multiplicity

    def self.build_associations_from_models(models)
      models.flat_map(&:reflect_on_all_associations).map { |association|
        build(association)
      }.compact
    end
  end
end
