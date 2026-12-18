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
  create_table(:nn_requests) do |t|
    t.references :approver
    t.references :reviewer
    t.references :closer
    t.references :watcher
    t.string :state
  end
end

class NotNullForeignKeyRecord < ActiveRecord::Base
  self.abstract_class = true
end

class NnAuthor < NotNullForeignKeyRecord
  has_many :nn_posts, inverse_of: :nn_author
  has_many :edited_posts, class_name: "NnPost", foreign_key: :editor_id, inverse_of: :editor
  has_many :nn_tags, as: :owner, inverse_of: :owner
  has_many :approved_requests, class_name: "NnRequest", foreign_key: :approver_id, inverse_of: :approver
  has_many :reviewed_requests, class_name: "NnRequest", foreign_key: :reviewer_id, inverse_of: :reviewer
  has_many :closed_requests, class_name: "NnRequest", foreign_key: :closer_id, inverse_of: :closer
  has_many :watched_requests, class_name: "NnRequest", foreign_key: :watcher_id, inverse_of: :watcher
end

class NnPost < NotNullForeignKeyRecord
  belongs_to :nn_author, optional: true, inverse_of: :nn_posts # skips loading the parent on save
  belongs_to :editor, class_name: "NnAuthor", optional: true, inverse_of: :edited_posts
end

class NnTag < NotNullForeignKeyRecord
  belongs_to :owner, polymorphic: true, optional: true, inverse_of: :nn_tags
end

# Presence validations written by hand, with and without conditions.
class NnRequest < NotNullForeignKeyRecord
  belongs_to :approver, class_name: "NnAuthor", optional: true, inverse_of: :approved_requests
  belongs_to :reviewer, class_name: "NnAuthor", optional: true, inverse_of: :reviewed_requests
  belongs_to :closer, class_name: "NnAuthor", optional: true, inverse_of: :closed_requests
  belongs_to :watcher, class_name: "NnAuthor", optional: true, inverse_of: :watched_requests

  validates :approver, presence: true, if: -> { state == "approved" }
  validates :reviewer, presence: true
  validates :closer, presence: true, on: :update
  validates :watcher, presence: {allow_nil: true}
end

describe "parent side of a belongs_to with presence validations written by hand" do
  def parent_side(model, name)
    Arerd::Association.build(model.reflect_on_association(name)).left_side_multiplicity
  end

  it "ignores a conditional presence validation" do
    assert_equal :optional_one, parent_side(NnAuthor, :approved_requests)
    assert_equal :optional_one, parent_side(NnAuthor, :closed_requests)
  end

  it "ignores a presence validation that allows nil" do
    assert_equal :optional_one, parent_side(NnAuthor, :watched_requests)
  end

  it "counts an unconditional presence validation" do
    assert_equal :one, parent_side(NnAuthor, :reviewed_requests)
  end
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
