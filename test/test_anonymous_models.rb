# frozen_string_literal: true

require "test_helper"

# A class made with Class.new has no name, so it has no entity ID and cannot
# be drawn. Libraries and tests make such classes (e.g. Class.new(ApplicationRecord)
# with a table name), and they show up in ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:an_users) { |t| t.string :type }
  create_table(:an_posts) { |t| t.integer :an_user_id }
end

class AnonymousModelRecord < ActiveRecord::Base
  self.abstract_class = true
end

class AnUser < AnonymousModelRecord
end

class AnPost < AnonymousModelRecord
  belongs_to :an_user, optional: true
end

describe "anonymous model classes" do
  let(:anonymous) { Class.new(ActiveRecord::Base) { self.table_name = "users" } }
  let(:collected) { Arerd::ErdGenerator.collect([User, Post, anonymous]) }

  it "are left out of the diagram" do
    expect(collected[:models]).must_equal [Post, User]
  end

  it "render without errors" do
    mermaid = Arerd::ErdGenerator.generate_mermaid(**collected)

    assert_includes mermaid, %("User"[)
  end

  it "are left out when they subclass a model of the diagram" do
    Class.new(AnUser) { has_many :an_posts, inverse_of: :an_user }
    Class.new(AnPost) { belongs_to :editor, class_name: "AnUser", foreign_key: :an_user_id, optional: true }

    collected = nil
    _, err = capture_io { collected = Arerd::ErdGenerator.collect([AnUser, AnPost]) }

    expect(collected[:models]).must_equal [AnPost, AnUser]
    expect(collected[:associations].map { |a| [a.left_model, a.right_model, a.right_association_name] })
      .must_equal [[AnUser, AnPost, :an_user]]
    assert_empty err
  end
end
