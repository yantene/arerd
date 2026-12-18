# frozen_string_literal: true

require "test_helper"

describe "namespaced models" do
  let(:associations) { Arerd::Association.build_associations_from_models(NAMESPACED_MODELS) }
  let(:mermaid) { Arerd::ErdGenerator.generate_mermaid(models: NAMESPACED_MODELS, associations: associations) }

  it "resolves the associated class within the namespace" do
    roles = associations.find { |a| a.left_association_name == :roles }

    expect(roles.left_model).must_equal Admin::User
    expect(roles.right_model).must_equal Admin::Role
  end

  it "builds exactly one association for a namespaced has_and_belongs_to_many pair" do
    habtm = associations.select { |a| a.left_side_multiplicity == :optional_many }

    expect(habtm.size).must_equal 1
    expect([habtm.first.left_model, habtm.first.right_model]).must_equal [Admin::Group, Admin::User]
  end

  it "uses Mermaid-safe entity IDs and keeps the class name in the label" do
    assert_includes mermaid, %("Admin-User"["Admin::User (User)"] {)
    assert_includes mermaid, %("Admin-User" ||--o{ "Admin-Role" : "roles / user")
    refute_match(/^\s*Admin::/, mermaid)
  end

  it "never maps two different class names to the same entity ID" do
    namespaced = Struct.new(:name).new("Admin::User")
    lookalike = Struct.new(:name).new("Admin__User")

    refute_equal Arerd::ErdGenerator.entity_id(namespaced), Arerd::ErdGenerator.entity_id(lookalike)
  end
end
