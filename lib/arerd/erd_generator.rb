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

      models = ApplicationRecord.descendants.sort_by(&:name)

      associations = Arerd::Association
        .build_associations_from_models(models)
        .sort

      {models:, associations:}
    end
  end
end
