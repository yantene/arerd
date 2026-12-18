# frozen_string_literal: true

require "test_helper"

# Column names containing ".", which human_attribute_name reads as a path
# through associations. The model inherits its own abstract class so that it
# stays out of ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:dc_readings) do |t|
    t.string "x.y"
    t.string "a.b"
  end
end

class DottedColumnRecord < ActiveRecord::Base
  self.abstract_class = true
end

class DcReading < DottedColumnRecord
end

I18n.backend.store_translations(:en, activerecord: {attributes: {dc_reading: {"a.b": "A dot B"}}})

describe "labels of column names containing a dot" do
  let(:mermaid) { Arerd::ErdGenerator.generate_mermaid(models: [DcReading], associations: []) }

  def attribute_line(column)
    mermaid.lines.find { |line| line.split[1] == column }&.strip or flunk "column #{column} not found"
  end

  it "labels the whole column name, not its last segment" do
    assert_equal %(string x.y "X.y (nullable)"), attribute_line("x.y")
  end

  it "uses the translation of the whole column name" do
    assert_equal %(string a.b "A dot B (nullable)"), attribute_line("a.b")
  end
end
