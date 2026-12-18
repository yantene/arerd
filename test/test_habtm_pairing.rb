# frozen_string_literal: true

require "test_helper"

# has_and_belongs_to_many pairs declared in different ways. The models inherit
# their own abstract class so that they stay out of
# ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:hp_students) { |t| t.string :name }
  create_table(:hp_courses) { |t| t.string :name }
  create_join_table :hp_courses, :hp_students
  create_table(:hp_members) { |t| t.string :type }
  create_table(:hp_teams) { |t| t.string :name }
  create_join_table :hp_members, :hp_teams
  # One side against two (one of them scoped) on the same join table.
  %i[hp_authors hp_tags hp_zines hp_labels hp_books hp_shelves].each { |table| create_table(table) }
  create_join_table :hp_authors, :hp_tags, table_name: :hp_authors_tags # the name Rails derives
  create_join_table :hp_labels, :hp_zines, table_name: :hp_labels_zines # the name Rails derives
  create_join_table :hp_books, :hp_shelves, table_name: :hp_books_shelves # the name Rails derives
end

class HabtmPairingRecord < ActiveRecord::Base
  self.abstract_class = true
end

# inverse_of: only on one side; the class name of that side sorts last.
class HpStudent < HabtmPairingRecord
  has_and_belongs_to_many :hp_courses, inverse_of: :hp_students
end

class HpCourse < HabtmPairingRecord
  has_and_belongs_to_many :hp_students # no inverse_of
end

# One side declared on an STI subclass.
class HpMember < HabtmPairingRecord
end

class HpCoach < HpMember
  has_and_belongs_to_many :hp_teams, foreign_key: :hp_member_id
end

class HpTeam < HabtmPairingRecord
  has_and_belongs_to_many :hp_members
end

class HpCaptain < HpTeam # redeclares the same association (same keys)
  has_and_belongs_to_many :hp_members, foreign_key: :hp_team_id
end

# The single side sorts first.
class HpAuthor < HabtmPairingRecord
  has_and_belongs_to_many :hp_tags
end

class HpTag < HabtmPairingRecord
  has_and_belongs_to_many :hp_authors
  has_and_belongs_to_many :x_hp_authors, -> { where(id: 1) }, class_name: "HpAuthor", join_table: :hp_authors_tags,
    foreign_key: :hp_tag_id, association_foreign_key: :hp_author_id
end

# The single side sorts last.
class HpZine < HabtmPairingRecord
  has_and_belongs_to_many :hp_labels
end

class HpLabel < HabtmPairingRecord
  has_and_belongs_to_many :hp_zines
  has_and_belongs_to_many :x_hp_zines, -> { where(id: 1) }, class_name: "HpZine", join_table: :hp_labels_zines,
    foreign_key: :hp_label_id, association_foreign_key: :hp_zine_id
end

# The single side sorts first and names its pair.
class HpBook < HabtmPairingRecord
  has_and_belongs_to_many :hp_shelves, inverse_of: :hp_books
end

class HpShelf < HabtmPairingRecord
  has_and_belongs_to_many :hp_books
  has_and_belongs_to_many :x_hp_books, -> { where(id: 1) }, class_name: "HpBook", join_table: :hp_books_shelves,
    foreign_key: :hp_shelf_id, association_foreign_key: :hp_book_id
end

describe "has_and_belongs_to_many pairing" do
  def build(models)
    result = nil
    _, err = capture_io { result = Arerd::Association.build_associations_from_models(models) }
    [result, err]
  end

  it "draws a pair whose inverse_of: is declared on one side only, once and without a warning" do
    associations, err = build([HpCourse, HpStudent])

    assert_equal 1, associations.size
    association = associations.first
    assert_equal [HpCourse, HpStudent], [association.left_model, association.right_model].sort_by(&:name)
    assert_equal %i[hp_courses hp_students], [association.left_association_name, association.right_association_name].sort
    assert_empty err
  end

  it "pairs a side declared on an STI subclass with the side on the other model" do
    collected = nil
    _, err = capture_io { collected = Arerd::ErdGenerator.collect([HpMember, HpCoach, HpTeam, HpCaptain]) }

    names = collected[:associations].map { |a| [a.left_association_name, a.right_association_name].map(&:to_s).sort }
    assert_equal [%w[hp_members hp_teams]], names
    assert_empty err
  end

  def lines(models)
    associations, err = build(models)
    [associations.map { |a| [a.left_association_name, a.right_association_name] }.sort_by(&:to_s), err]
  end

  it "draws the sides of an ambiguous pair alone, whichever class name sorts first" do
    names, err = lines([HpAuthor, HpTag])
    assert_equal [[:hp_authors, nil], [:x_hp_authors, nil]], names
    assert_includes err, "HpAuthor#hp_tags: skipped"

    names, err = lines([HpZine, HpLabel])
    assert_equal [[:hp_zines, nil], [:x_hp_zines, nil]], names
    assert_includes err, "HpZine#hp_labels: skipped"
  end

  it "draws a side left out by the inverse_of: of its pair alone" do
    names, err = lines([HpBook, HpShelf])
    assert_equal [[:hp_shelves, :hp_books], [:x_hp_books, nil]], names
    assert_empty err
  end
end
