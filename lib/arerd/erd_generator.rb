# frozen_string_literal: true

require "erb"

module Arerd
  class ErdGenerator
    MERMAID_TEMPLATE_PATH = File.expand_path("./templates/erd.mmd.erb", __dir__)
    MARKDOWN_TEMPLATE_PATH = File.expand_path("./templates/erd.md.erb", __dir__)

    # Mermaid entity IDs may not contain "::", so namespaced class names are
    # joined with "-" instead. "-" cannot appear in a Ruby constant name, so
    # two different classes never map to the same ID (unlike "__", which
    # would turn both Admin::User and Admin__User into Admin__User).
    # The label keeps the original class name.
    def self.entity_id(model)
      model.name.gsub("::", "-")
    end

    # The entity ID as written in the diagram: always quoted, because an
    # unquoted ID that Mermaid reads as a keyword (Style, Class, End, Many,
    # One, To, ..., also as the first part of Style-Color) breaks the whole
    # diagram. Quoted and unquoted IDs name the same entity.
    def self.entity_ref(model)
      %("#{entity_id(model)}")
    end

    # Makes text safe inside a double-quoted Mermaid string. Mermaid decodes
    # entity codes like #quot; there, so "#" is encoded first (#35;) to keep
    # a literal "#lt;" from turning into "<". "%" and "\\" break an entity
    # label, and "`" is read as Markdown (and "```" would close the fence of
    # db:erd:markdown), and two "~" in an attribute label are read as a
    # generic type, so they are encoded too. Line breaks and vertical tabs
    # become spaces.
    def self.escape(text)
      text.to_s
        .gsub("#", "#35;")
        .gsub('"', "#quot;")
        .gsub("%", "#37;")
        .gsub("\\", "#92;")
        .gsub("`", "#96;")
        .gsub("~", "#126;")
        .gsub(/\r\n|[\r\n\v]/, " ")
    end

    def self.generate_markdown(models:, associations:)
      mermaid = generate_mermaid(models:, associations:)

      template = File.read(MARKDOWN_TEMPLATE_PATH)
      ERB.new(template, trim_mode: "-").result_with_hash(mermaid:)
    end

    def self.generate_mermaid(models:, associations:)
      template = File.read(MERMAID_TEMPLATE_PATH)
      ERB.new(template, trim_mode: "-").result_with_hash(models:, associations:)
    end

    def self.collect_models_and_associations
      Rails.application.eager_load!

      collect(ApplicationRecord.descendants)
    end

    # Turns model classes into the entities and relationships of the diagram.
    #
    # - Abstract classes have no table and are skipped.
    # - Anonymous classes (Class.new) have no name to draw them by and are
    #   skipped.
    # - STI subclasses share their base class's table, so only the base class
    #   becomes an entity (Association.entity_class). A subclass with a table
    #   of its own is an entity of its own. Associations declared on a subclass are drawn from
    #   the base class entity (see Association.build).
    # - Relationships whose other end is not an entity of the diagram (e.g.
    #   ActiveStorage::Attachment, which does not inherit ApplicationRecord)
    #   are omitted.
    # - Models whose table does not exist (e.g. before a migration runs) are
    #   left out with a warning, together with their relationships, so that
    #   their columns and indexes are never read.
    def self.collect(classes)
      concrete = classes.reject { |klass| klass.abstract_class? || klass.name.nil? }
      missing = concrete.map { |klass| Arerd::Association.entity_class(klass) }.uniq.reject(&:table_exists?)
      missing.sort_by(&:name).each do |model|
        warn "[arerd] #{model.name}: skipped, its table #{model.table_name} does not exist."
      end
      concrete = concrete.reject { |klass| missing.include?(Arerd::Association.entity_class(klass)) }
      models = concrete.map { |klass| Arerd::Association.entity_class(klass) }.uniq.sort_by(&:name)

      associations = Arerd::Association
        .build_associations_from_models(concrete)
        .select { |association| models.include?(association.left_model) && models.include?(association.right_model) }
        .uniq(&:sort_key)
        .sort

      {models:, associations:}
    end
  end
end
