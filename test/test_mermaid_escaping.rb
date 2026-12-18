# frozen_string_literal: true

require "test_helper"

describe "Mermaid escaping" do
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
