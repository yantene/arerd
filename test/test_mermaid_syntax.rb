# frozen_string_literal: true

require "test_helper"
require_relative "support/mermaid_parser"

describe "generated Mermaid syntax" do
  def diagrams
    sources = {
      "MODELS" => MODELS,
      "NAMESPACED_MODELS" => NAMESPACED_MODELS
    }.to_h do |name, models|
      associations = Arerd::Association.build_associations_from_models(models)
      [name, Arerd::ErdGenerator.generate_mermaid(models:, associations:)]
    end

    collected = Arerd::ErdGenerator.collect(ApplicationRecord.descendants)
    sources.merge("ApplicationRecord.descendants" => Arerd::ErdGenerator.generate_mermaid(**collected))
  end

  it "is accepted by the Mermaid parser" do
    unless MermaidParser.available?
      flunk "Mermaid parser is not installed (run `npm ci` in test/mermaid)" if MermaidParser.required?
      skip "Mermaid parser is not installed (run `npm ci` in test/mermaid)"
    end

    sources = diagrams
    errors = MermaidParser.parse(sources).compact

    assert errors.empty?, errors.map { |name, error| "#{name}:\n#{error}\n\n#{sources[name]}" }.join("\n\n")
  end
end
