# frozen_string_literal: true

require "test_helper"

# belongs_to optional: true on a NOT NULL foreign key. The models inherit
# their own abstract class so that they stay out of
# ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:nn_authors) { |t| t.string :name }
  create_table(:nn_posts) do |t|
    t.references :nn_author, null: false
    t.references :editor
  end
  create_table(:nn_tags) { |t| t.references :owner, polymorphic: true, null: false }
end

class NotNullForeignKeyRecord < ActiveRecord::Base
  self.abstract_class = true
end

class NnAuthor < NotNullForeignKeyRecord
  has_many :nn_posts, inverse_of: :nn_author
  has_many :edited_posts, class_name: "NnPost", foreign_key: :editor_id, inverse_of: :editor
  has_many :nn_tags, as: :owner, inverse_of: :owner
end

class NnPost < NotNullForeignKeyRecord
  belongs_to :nn_author, optional: true, inverse_of: :nn_posts # skips loading the parent on save
  belongs_to :editor, class_name: "NnAuthor", optional: true, inverse_of: :edited_posts
end

class NnTag < NotNullForeignKeyRecord
  belongs_to :owner, polymorphic: true, optional: true, inverse_of: :nn_tags
end

describe "parent side of a belongs_to on a NOT NULL foreign key" do
  def parent_side(model, name)
    Arerd::Association.build(model.reflect_on_association(name)).left_side_multiplicity
  end

  it "is required when the foreign key is NOT NULL, even with optional: true" do
    assert_equal :one, parent_side(NnAuthor, :nn_posts)
  end

  it "stays optional when the foreign key allows NULL" do
    assert_equal :optional_one, parent_side(NnAuthor, :edited_posts)
  end

  it "leaves polymorphic belongs_to to the presence validation" do
    assert_equal :optional_one, parent_side(NnAuthor, :nn_tags)
  end
end
