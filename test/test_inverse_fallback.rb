# frozen_string_literal: true

require "test_helper"
require_relative "support/mermaid_parser"

# Associations whose inverse Rails cannot find automatically. The models
# inherit their own abstract class so that they stay out of
# ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:if_writers) { |t| t.string :name }
  create_table(:if_essays) { |t| t.references :if_writer, null: false }

  create_table(:if_lists) { |t| t.string :name }
  create_table(:if_entries) do |t|
    t.references :if_list, null: false
    t.integer :rank
  end

  create_table(:if_authors) { |t| t.string :name }
  create_table(:if_articles) do |t|
    t.references :editor, null: false
    t.references :reviewer
  end

  create_table(:if_employees) { |t| t.references :manager }

  create_table(:if_students) { |t| t.string :name }
  create_table(:if_courses) { |t| t.string :name }
  create_join_table :if_courses, :if_students

  create_table(:if_countries) { |t| t.string :name }
  create_table(:if_cities) { |t| t.references :if_country, null: false }

  create_table(:if_boxes) { |t| t.string :name }
  create_table(:if_items) { |t| t.references :if_box }

  create_table(:if_zoos) { |t| t.string :name }
  create_table(:if_animals) do |t|
    t.string :type
    t.references :if_zoo
  end

  create_table(:if_parks) { |t| t.string :name }
  create_table(:if_trees) do |t|
    t.string :type
    t.references :if_park
  end

  create_table(:if_editors) { |t| t.string :name }
  create_table(:if_drafts) do |t|
    t.string :type
    t.references :author
  end

  create_table(:if_posts) { |t| t.string :title }
  create_table(:if_comments) { |t| t.references :target, polymorphic: true }
end

class InverseFallbackRecord < ActiveRecord::Base
  self.abstract_class = true
end

# Conventional names: Rails finds the inverse automatically.
class IfWriter < InverseFallbackRecord
  has_many :if_essays
end

class IfEssay < InverseFallbackRecord
  belongs_to :if_writer
end

# A scope hides the inverse unless automatic_scope_inversing is on.
class IfList < InverseFallbackRecord
  has_many :if_entries, -> { order(:rank) }
end

class IfEntry < InverseFallbackRecord
  belongs_to :if_list
end

# class_name: / foreign_key: hide the inverse.
class IfAuthor < InverseFallbackRecord
  has_many :edited_articles, class_name: "IfArticle", foreign_key: :editor_id
  has_many :reviewed_articles, class_name: "IfArticle", foreign_key: :reviewer_id, inverse_of: :reviewer
end

class IfArticle < InverseFallbackRecord
  belongs_to :editor, class_name: "IfAuthor"
  belongs_to :reviewer, class_name: "IfAuthor", optional: true # inverse_of: only on the has_many
end

# Self-referential.
class IfEmployee < InverseFallbackRecord
  has_many :subordinates, class_name: "IfEmployee", foreign_key: :manager_id
  belongs_to :manager, class_name: "IfEmployee", optional: true
end

# Rails never finds the inverse of a has_and_belongs_to_many.
class IfStudent < InverseFallbackRecord
  has_and_belongs_to_many :if_courses
end

class IfCourse < InverseFallbackRecord
  has_and_belongs_to_many :if_students
end

# A belongs_to without a has_many / has_one pointing back.
class IfCountry < InverseFallbackRecord
end

class IfCity < InverseFallbackRecord
  belongs_to :if_country
end

# Two belongs_to share the foreign key, so the has_many is ambiguous.
class IfBox < InverseFallbackRecord
  has_many :if_items
end

class IfItem < InverseFallbackRecord
  belongs_to :box, class_name: "IfBox", foreign_key: :if_box_id, optional: true
  belongs_to :container, class_name: "IfBox", foreign_key: :if_box_id, optional: true
end

# Polymorphic, with a scope hiding the inverse.
class IfPost < InverseFallbackRecord
  has_many :if_comments, -> { order(:id) }, as: :target
end

class IfComment < InverseFallbackRecord
  belongs_to :target, polymorphic: true
end

# The belongs_to is declared only on an STI subclass of the has_many target.
class IfZoo < InverseFallbackRecord
  has_many :if_animals
end

class IfAnimal < InverseFallbackRecord
end

class IfDog < IfAnimal
  belongs_to :if_zoo, optional: true
end

# The belongs_to is redeclared on an STI subclass, and a scope hides the
# inverse from Rails.
class IfPark < InverseFallbackRecord
  has_many :if_trees, -> { order(:id) }
end

class IfTree < InverseFallbackRecord
  belongs_to :if_park, optional: true
end

class IfOak < IfTree
  belongs_to :if_park
end

# An STI subclass declares another belongs_to on the same foreign key.
class IfEditor < InverseFallbackRecord
  has_many :written_drafts, class_name: "IfDraft", foreign_key: :author_id
end

class IfDraft < InverseFallbackRecord
  belongs_to :author, class_name: "IfEditor", optional: true
end

class IfMemo < IfDraft
  belongs_to :writer, class_name: "IfEditor", foreign_key: :author_id, optional: true
end

IF_MODELS = [
  IfWriter, IfEssay, IfList, IfEntry, IfAuthor, IfArticle, IfEmployee, IfStudent, IfCourse,
  IfCountry, IfCity, IfBox, IfItem, IfPost, IfComment, IfZoo, IfAnimal, IfDog, IfPark, IfTree, IfOak,
  IfEditor, IfDraft, IfMemo
].freeze

describe "associations whose inverse Rails cannot find" do
  include MermaidAssertions

  def collect(models = IF_MODELS)
    result = nil
    _, err = capture_io { result = Arerd::ErdGenerator.collect(models) }
    [result, err]
  end

  def lines(*models)
    collected, _ = collect
    collected[:associations]
      .select { |a| models.include?(a.left_model) && models.include?(a.right_model) }
      .map { |a| [a.left_model.name, a.left_association_name, a.right_model.name, a.right_association_name] }
  end

  it "keeps drawing an association whose inverse Rails finds" do
    assert_equal [["IfWriter", :if_essays, "IfEssay", :if_writer]], lines(IfWriter, IfEssay)
  end

  it "matches a scoped has_many with the belongs_to of the same foreign key" do
    assert_equal [["IfList", :if_entries, "IfEntry", :if_list]], lines(IfList, IfEntry)
  end

  it "matches a has_many with class_name: and foreign_key: with its belongs_to, once each" do
    assert_equal [
      ["IfAuthor", :edited_articles, "IfArticle", :editor],
      ["IfAuthor", :reviewed_articles, "IfArticle", :reviewer]
    ], lines(IfAuthor, IfArticle)
  end

  it "matches a self-referential has_many with its belongs_to" do
    assert_equal [["IfEmployee", :subordinates, "IfEmployee", :manager]], lines(IfEmployee)

    collected, _ = collect
    subordinates = collected[:associations].find { |a| a.left_association_name == :subordinates }
    assert_equal :optional_one, subordinates.left_side_multiplicity
  end

  it "pairs has_and_belongs_to_many sides by join table and draws them once" do
    assert_equal [["IfCourse", :if_students, "IfStudent", :if_courses]], lines(IfStudent, IfCourse)
  end

  it "matches a polymorphic has_many with the belongs_to named in as:" do
    assert_equal [["IfPost", :if_comments, "IfComment", :target]], lines(IfPost, IfComment)
  end

  it "matches a has_many with a belongs_to declared on an STI subclass of its target" do
    assert_equal [["IfZoo", :if_animals, "IfAnimal", :if_zoo]], lines(IfZoo, IfAnimal)
  end

  it "takes a belongs_to redeclared on an STI subclass as the same one, not as another candidate" do
    assert_equal [["IfPark", :if_trees, "IfTree", :if_park]], lines(IfPark, IfTree)
  end

  it "prefers a belongs_to of the target itself to one on its STI subclasses" do
    assert_equal [
      ["IfEditor", nil, "IfDraft", :writer],
      ["IfEditor", :written_drafts, "IfDraft", :author]
    ], lines(IfEditor, IfDraft)
  end

  it "draws a belongs_to without has_many / has_one from the parent, labelled with the belongs_to only" do
    association, = lines(IfCountry, IfCity)
    assert_equal ["IfCountry", nil, "IfCity", :if_country], association

    collected, _ = collect
    city = collected[:associations].find { |a| a.right_model == IfCity }
    assert_equal :one, city.left_side_multiplicity
    assert_equal :optional_many, city.right_side_multiplicity
    assert_includes Arerd::ErdGenerator.generate_mermaid(**collected), %("IfCountry" ||--o{ "IfCity" : "if_country")
  end

  it "warns about a has_many that matches several belongs_to and leaves it to them" do
    collected, err = collect

    assert_match(/\[arerd\] IfBox#if_items: skipped, .*several belongs_to of IfItem .*(box, container|container, box)/, err)
    refute(collected[:associations].any? { |a| a.left_association_name == :if_items })
  end

  it "does not warn about associations it can draw" do
    _, err = collect(IF_MODELS - [IfBox, IfItem])

    assert_empty err
  end

  it "renders valid Mermaid" do
    collected, _ = collect

    assert_valid_mermaid Arerd::ErdGenerator.generate_mermaid(**collected)
  end
end
