# frozen_string_literal: true

require "test_helper"

# Models with broken or incomplete association declarations. They inherit
# ActiveRecord::Base directly so that they stay out of
# ApplicationRecord.descendants and do not leak warnings into other tests.
ActiveRecord::Schema.define do
  create_table(:warn_parents) { |t| t.string :name }
  create_table(:warn_children) do |t|
    t.references :warn_parent
    t.references :orphan_parent
    t.references :owner, polymorphic: true
  end
  create_table(:orphan_parents) { |t| t.string :name }
end

class WarnParent < ActiveRecord::Base
  has_many :warn_children # inverse found automatically
  has_many :typo_children, class_name: "WarnChild", inverse_of: :no_such_association
  has_many :uninverted_children, class_name: "WarnChild", inverse_of: false
  has_many :ghosts, class_name: "NoSuchModel", inverse_of: :warn_parent
  has_many :owned_children, class_name: "WarnChild", as: :owner, inverse_of: :owner
end

class WarnChild < ActiveRecord::Base
  belongs_to :warn_parent, inverse_of: :warn_children
  belongs_to :orphan_parent # OrphanParent declares no has_many back
  belongs_to :owner, polymorphic: true, inverse_of: :owned_children
end

class OrphanParent < ActiveRecord::Base
end

describe "Association.build warnings" do
  def build(model, name)
    result = nil
    _, err = capture_io { result = Arerd::Association.build(model.reflect_on_association(name)) }
    [result, err]
  end

  it "builds an association whose inverse Rails finds automatically, without warning" do
    association, err = build(WarnParent, :warn_children)

    refute_nil association
    assert_empty err
  end

  it "names the model and points at a typo in inverse_of:" do
    association, err = build(WarnParent, :typo_children)

    assert_nil association
    assert_match(/WarnParent#typo_children/, err)
    assert_match(/inverse_of: :no_such_association/, err)
    assert_match(/WarnChild/, err)
  end

  it "says that inverse_of: false disables the inverse" do
    association, err = build(WarnParent, :uninverted_children)

    assert_nil association
    assert_match(/WarnParent#uninverted_children/, err)
    assert_match(/inverse_of: false/, err)
  end

  it "skips an association to a class that does not exist instead of crashing" do
    association, err = build(WarnParent, :ghosts)

    assert_nil association
    assert_match(/WarnParent#ghosts/, err)
    assert_match(/NoSuchModel/, err)
  end

  it "does not warn about a belongs_to whose parent draws the relationship" do
    _, err = build(WarnChild, :warn_parent)

    assert_empty err
  end

  it "warns about a belongs_to that no has_many / has_one points back to" do
    association, err = build(WarnChild, :orphan_parent)

    assert_nil association
    assert_match(/WarnChild#orphan_parent/, err)
    assert_match(/OrphanParent/, err)
  end

  it "does not warn about a polymorphic belongs_to; the as: side draws it" do
    _, err = build(WarnChild, :owner)

    assert_empty err
  end

  it "warns about an unknown macro with the model name instead of raising" do
    reflection = Struct.new(:macro, :name, :active_record).new(:composed_of, :address, WarnParent)
    association = nil
    _, err = capture_io { association = Arerd::Association.build(reflection) }

    assert_nil association
    assert_match(/WarnParent#address/, err)
  end
end
