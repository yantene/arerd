# frozen_string_literal: true

require "test_helper"

# A model without a primary key, such as one backed by a database view. The
# models inherit their own abstract class so that they stay out of
# ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:np_regions, id: false) do |t|
    t.string :code, null: false
    t.string :name
  end
  create_table(:np_shops) { |t| t.string :np_region_code }
  create_table(:np_kiosks) { |t| t.string :np_region_code }
end

class NoPrimaryKeyRecord < ActiveRecord::Base
  self.abstract_class = true
end

class NpRegion < NoPrimaryKeyRecord
  has_many :np_shops, foreign_key: :np_region_code, inverse_of: :np_region
end

class NpShop < NoPrimaryKeyRecord
  belongs_to :np_region, foreign_key: :np_region_code, optional: true
end

class NpKiosk < NoPrimaryKeyRecord # NpRegion has no has_many for it
  belongs_to :np_region, foreign_key: :np_region_code, optional: true
end

describe "a model without a primary key" do
  it "does not stop the diagram" do
    collected = Arerd::ErdGenerator.collect([NpRegion, NpShop])
    mermaid = Arerd::ErdGenerator.generate_mermaid(**collected)

    assert_includes mermaid, %("NpRegion" |o--o{ "NpShop" : "np_shops / np_region")
  end

  it "draws a belongs_to to it" do
    association = Arerd::Association.build(NpKiosk.reflect_on_association(:np_region))

    assert_equal [NpRegion, NpKiosk], [association.left_model, association.right_model]
    assert_nil association.left_key
  end
end
