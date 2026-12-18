# frozen_string_literal: true

require "test_helper"

# A subclass with a table of its own, which is not Single Table Inheritance.
# The models inherit their own abstract class so that they stay out of
# ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:st_people) { |t| t.string :name }
  create_table(:st_archived_people) do |t|
    t.string :name
    t.references :st_reason, null: false
  end
  create_table(:st_reasons) { |t| t.string :text }
  create_table(:st_vehicles) { |t| t.string :type }
  create_table(:st_trucks) { |t| t.string :type }
end

class SubclassTableRecord < ActiveRecord::Base
  self.abstract_class = true
end

class StPerson < SubclassTableRecord
end

class StArchivedPerson < StPerson
  self.table_name = "st_archived_people"

  belongs_to :st_reason
end

class StReason < SubclassTableRecord
end

# A subclass of a subclass with a table of its own: Rails gives it the
# table of its base class, not that of its superclass.
class StVehicle < SubclassTableRecord
end

class StTruck < StVehicle
  self.table_name = "st_trucks"
end

class StBigTruck < StTruck
end

describe "a subclass with a table of its own" do
  let(:collected) { Arerd::ErdGenerator.collect([StPerson, StArchivedPerson, StReason]) }

  it "is an entity of its own, not folded into its superclass" do
    assert_equal [StArchivedPerson, StPerson, StReason], collected[:models]
  end

  it "draws its relationships from its own entity" do
    lines = collected[:associations].map { |a| [a.left_model.name, a.left_association_name, a.right_model.name, a.right_association_name] }

    assert_equal [["StReason", nil, "StArchivedPerson", :st_reason]], lines
  end

  it "marks its foreign keys on its own entity" do
    mermaid = Arerd::ErdGenerator.generate_mermaid(**collected)

    assert_includes mermaid, %(integer st_reason_id FK "St reason (indexed)")
  end

  it "folds its subclasses into the entity of the table they use" do
    assert_equal "st_vehicles", StBigTruck.table_name

    models = Arerd::ErdGenerator.collect([StVehicle, StTruck, StBigTruck])[:models]
    assert_equal [StTruck, StVehicle], models
  end
end
