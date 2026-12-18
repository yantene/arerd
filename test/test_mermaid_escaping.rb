# frozen_string_literal: true

require "test_helper"
require_relative "support/mermaid_parser"

ActiveRecord::Schema.define do
  create_table(:es_discounts) do |t|
    t.integer :rate
    t.string :code
    t.integer :band, null: false
  end
end

# Inherits ActiveRecord::Base to stay out of ApplicationRecord.descendants.
class EsDiscount < ActiveRecord::Base
end

I18n.backend.store_translations(:en, activerecord: {
  models: {es_discount: "Discount (%) a\\b"},
  attributes: {es_discount: {rate: "Rate (%) c\\d", code: "Code ```x``` `y`", band: "0~17 or 18~64"}}
})

describe "Mermaid escaping" do
  include MermaidAssertions

  let(:mermaid) { Arerd::ErdGenerator.generate_mermaid(models: [Gadget], associations: []) }

  def attribute_line(column)
    mermaid.lines.find { |line| line.split[1] == column }&.strip or flunk "column #{column} not found"
  end

  it "falls back to a Mermaid-safe form of the SQL type when Active Record has no type" do
    assert_equal %(geometry_4326 shape "Shape (nullable)"), attribute_line("shape")
    assert_equal %(weird_type spec "Spec (nullable)"), attribute_line("spec")
    assert_equal %(_3dvector vector "Vector (nullable)"), attribute_line("vector")
  end

  it "escapes double quotes, # and line breaks in labels" do
    assert_includes mermaid, %("Gadget"["Gadget (Gadget #quot;G#35;1#quot;)"] {)
    assert_equal %(string label "Label #quot;L#quot; a#35;lt;b second line (nullable)"), attribute_line("label")
  end

  it "escapes % and \\, which break an entity label" do
    output = Arerd::ErdGenerator.generate_mermaid(models: [EsDiscount], associations: [])

    assert_includes output, %("EsDiscount"["EsDiscount (Discount (#37;) a#92;b)"] {)
    assert_includes output, %(integer rate "Rate (#37;) c#92;d (nullable)")
    assert_valid_mermaid output
  end

  it "escapes backquotes, which Mermaid reads as Markdown and which can close a Markdown fence" do
    output = Arerd::ErdGenerator.generate_markdown(models: [EsDiscount], associations: [])

    assert_includes output, %(string code "Code #96;#96;#96;x#96;#96;#96; #96;y#96; (nullable)")
    assert_equal 2, output.lines.count { |line| line.start_with?("```") }
  end

  it "escapes ~, of which two make Mermaid read a generic type" do
    output = Arerd::ErdGenerator.generate_mermaid(models: [EsDiscount], associations: [])

    assert_includes output, %(integer band "0#126;17 or 18#126;64")
    assert_valid_mermaid output
  end

  it "turns a vertical tab into a space, like a line break" do
    assert_equal "a b", Arerd::ErdGenerator.escape("a\vb")
  end

  it "escapes labels of relationships" do
    association = Arerd::Association.new(
      left_model: Gadget, left_key: "id", left_association_name: :"say \"hi\"",
      right_model: Gadget, right_key: "id", right_association_name: :x,
      left_side_multiplicity: :one, right_side_multiplicity: :optional_many
    )
    output = Arerd::ErdGenerator.generate_mermaid(models: [Gadget], associations: [association])

    assert_includes output, %("Gadget" ||--o{ "Gadget" : "say #quot;hi#quot; / x")
  end
end
