# frozen_string_literal: true

require "test_helper"

describe "Arerd::ErdGenerator.collect" do
  let(:collected) { Arerd::ErdGenerator.collect(ApplicationRecord.descendants) }
  let(:models) { collected[:models] }
  let(:associations) { collected[:associations] }

  def pairs
    associations.map { |a| [a.left_model.name, a.left_association_name, a.right_model.name] }
  end

  it "skips abstract classes" do
    refute_includes models, SecondaryRecord
  end

  it "renders each STI table once, as its base class" do
    assert_includes models, Animal
    refute_includes models, Dog
    refute_includes models, Cat
  end

  it "draws associations declared on an STI subclass from the base class entity" do
    assert_includes pairs, ["Zoo", :dogs, "Animal"]
    assert_includes pairs, ["Animal", :toys, "Toy"]
  end

  it "does not duplicate associations inherited by STI subclasses" do
    expect(pairs.count(["Zoo", :animals, "Animal"])).must_equal 1
  end

  it "omits relationships to models outside the diagram" do
    refute_includes models, ExternalAttachment
    refute(associations.any? { |a| a.right_model == ExternalAttachment || a.left_model == ExternalAttachment })
  end

  it "sorts models and associations" do
    expect(models).must_equal models.sort_by(&:name)
    expect(associations).must_equal associations.sort
  end

  it "renders without errors" do
    mermaid = Arerd::ErdGenerator.generate_mermaid(**collected)

    refute_includes mermaid, %("Dog"[)
    refute_includes mermaid, "ExternalAttachment"
  end
end
