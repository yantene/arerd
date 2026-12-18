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
end
