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

    def self.build(association)
      case association.macro
      when :has_many
        return if association.options[:through]

        if association.inverse_of.nil?
          warn "Association #{association.name} has no inverse association. Skipping association."

          return
        end

        new(
          left_model: association.active_record.base_class,
          left_key: association.active_record_primary_key,
          left_association_name: association.name,
          right_model: association.klass.base_class,
          right_key: association.foreign_key,
          right_association_name: association.inverse_of.name,
          left_side_multiplicity: parent_multiplicity(association.inverse_of),
          right_side_multiplicity: :optional_many
        )
      when :has_one
        return if association.options[:through]

        if association.inverse_of.nil?
          warn "Association #{association.name} has no inverse association. Skipping association."

          return
        end

        new(
          left_model: association.active_record.base_class,
          left_key: association.active_record_primary_key,
          left_association_name: association.name,
          right_model: association.klass.base_class,
          right_key: association.foreign_key,
          right_association_name: association.inverse_of.name,
          left_side_multiplicity: parent_multiplicity(association.inverse_of),
          right_side_multiplicity: :optional_one
        )
      when :has_and_belongs_to_many
        if association.inverse_of.nil?
          warn "Association #{association.name} has no inverse association. Skipping association."

          return
        end

        # Both sides declare the association; keep only one of them.
        return if duplicate_habtm_side?(association)

        new(
          left_model: association.active_record.base_class,
          left_key: association.active_record_primary_key,
          left_association_name: association.name,
          right_model: association.klass.base_class,
          right_key: association.foreign_key,
          right_association_name: association.inverse_of.name,
          left_side_multiplicity: :optional_many,
          right_side_multiplicity: :optional_many
        )
      when :belongs_to
        if association.options[:polymorphic]
          warn "Polymorphic associations are not supported yet. Skipping association #{association.name}."

          return
        end

        if association.inverse_of.nil?
          warn "Association #{association.name} has no inverse association."
        end
      else
        warn "Unknown association type: #{association.macro} for #{association.name} in #{left_model.name}"
      end
    end

    def self.duplicate_habtm_side?(association)
      own = association.active_record.name
      other = association.klass.name
      return own > other unless own == other

      # Self-referential: both reflections live on the same class.
      association.name.to_s > association.inverse_of.name.to_s
    end
    private_class_method :duplicate_habtm_side?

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
