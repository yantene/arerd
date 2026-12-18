# frozen_string_literal: true

require "test_helper"
require_relative "support/mermaid_parser"

# Models named like Mermaid keywords. They inherit their own abstract class so
# that they stay out of ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:styles) { |t| t.string :name }
  create_table(:subgraphs) { |t| t.references :style }
  create_table(:many_items) { |t| t.references :style }
end

class MermaidKeywordRecord < ActiveRecord::Base
  self.abstract_class = true
end

class Style < MermaidKeywordRecord
  has_many :subgraphs
end

class Subgraph < MermaidKeywordRecord
  belongs_to :style
end

module Many
  def self.table_name_prefix = "many_"

  class Item < MermaidKeywordRecord
    belongs_to :style
  end
end

describe "models named like Mermaid keywords" do
  include MermaidAssertions

  let(:mermaid) { Arerd::ErdGenerator.generate_mermaid(**Arerd::ErdGenerator.collect([Style, Subgraph, Many::Item])) }

  it "quotes entity IDs in entities and relationships" do
    assert_includes mermaid, %("Style"["Style (Style)"] {)
    assert_includes mermaid, %("Many-Item"["Many::Item (Item)"] {)
    assert_includes mermaid, %("Style" ||--o{ "Subgraph" : "subgraphs / style")
    assert_includes mermaid, %("Style" ||--o{ "Many-Item" : "style")
  end

  it "renders valid Mermaid" do
    assert_valid_mermaid mermaid
  end
end
