# frozen_string_literal: true

require "test_helper"

# A belongs_to declared only on an STI subclass. The models inherit their own
# abstract class so that they stay out of ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:sf_authors) { |t| t.string :name }
  create_table(:sf_shapes) do |t|
    t.string :type
    t.references :sf_author
    t.integer :radius
  end
  create_table(:sf_members) { |t| t.string :type }
  create_table(:sf_docs) { |t| t.references :author, null: false }
end

class StiForeignKeyRecord < ActiveRecord::Base
  self.abstract_class = true
end

class SfAuthor < StiForeignKeyRecord
  has_many :sf_circles, inverse_of: :sf_author
end

class SfShape < StiForeignKeyRecord
end

class SfCircle < SfShape
  belongs_to :sf_author, optional: true, inverse_of: :sf_circles
end

# A has_many declared only on an STI subclass, whose belongs_to points to the
# base class.
class SfMember < StiForeignKeyRecord
end

class SfAdmin < SfMember
  has_many :sf_docs, foreign_key: :author_id
end

class SfDoc < StiForeignKeyRecord
  belongs_to :author, class_name: "SfMember"
end

describe "has_many declared on an STI subclass" do
  it "draws the relationship once, from the has_many" do
    collected = Arerd::ErdGenerator.collect([SfMember, SfAdmin, SfDoc])
    lines = collected[:associations].map { |a| [a.left_model.name, a.left_association_name, a.right_model.name, a.right_association_name] }

    assert_equal [["SfMember", :sf_docs, "SfDoc", :author]], lines
  end
end

describe "foreign keys of STI subclasses" do
  let(:mermaid) { Arerd::ErdGenerator.generate_mermaid(**Arerd::ErdGenerator.collect([SfAuthor, SfShape, SfCircle])) }

  def attribute_line(entity, column)
    block = mermaid[/^  "#{Regexp.escape(entity)}"\[.*?\n  \}/m] or flunk "entity #{entity} not found"
    block.lines.find { |line| line.split[1] == column }&.strip or flunk "column #{entity}.#{column} not found"
  end

  it "marks the foreign key of a belongs_to declared on a subclass as FK on the base class entity" do
    assert_includes mermaid, %("SfAuthor" |o--o{ "SfShape" : "sf_circles / sf_author")
    assert_equal %(integer sf_author_id FK "Sf author (nullable, indexed)"), attribute_line("SfShape", "sf_author_id")
  end

  it "does not mark other columns" do
    assert_equal %(integer radius "Radius (nullable)"), attribute_line("SfShape", "radius")
  end
end
