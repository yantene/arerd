# frozen_string_literal: true

require "test_helper"
require_relative "support/mermaid_parser"

# Column names Mermaid does not accept as attribute names. The model inherits
# its own abstract class so that it stays out of ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:cn_people) do |t|
    t.string "full name"
    t.string "full_name"
    t.string "2fa"
    t.string "名前"
    t.string "a-b"
    t.string "a²"
    t.string "a_"
    t.string 'say "hi"'
    t.string "pk"
    t.string "FK"
    t.string "Uk"
    t.string "nº"
    t.string "1ª"
  end
end

class ColumnNameRecord < ActiveRecord::Base
  self.abstract_class = true
end

class CnPerson < ColumnNameRecord
end

describe "column names" do
  include MermaidAssertions

  let(:mermaid) { Arerd::ErdGenerator.generate_mermaid(models: [CnPerson], associations: []) }

  def attribute_lines
    mermaid.lines.grep(/^    /).map(&:strip)
  end

  it "turns a name with a space into a Mermaid-safe name and keeps the column name in the comment" do
    assert_includes attribute_lines, %(string full_name_2 "Full name (column: full name, nullable)")
  end

  it "keeps a name that is already Mermaid-safe, and gives a converted name that collides a suffix" do
    assert_includes attribute_lines, %(string full_name "Full name (nullable)")
  end

  it "prefixes a name starting with a digit" do
    assert_includes attribute_lines, %(string _2fa "2fa (column: 2fa, nullable)")
  end

  it "keeps names Mermaid accepts" do
    assert_includes attribute_lines, %(string 名前 "名前 (nullable)")
    assert_includes attribute_lines, %(string a-b "A-b (nullable)")
  end

  it "avoids every name of the entity, including other converted names" do
    names = attribute_lines.map { |line| line.split[1] }

    assert_equal names.uniq, names
    assert_includes attribute_lines, %(string a__2 "A² (column: a², nullable)")
  end

  it "renames columns named like the key markers PK, FK and UK, in any case" do
    assert_includes attribute_lines, %(string _pk "Pk (column: pk, nullable)")
    assert_includes attribute_lines, %(string _FK "Fk (column: FK, nullable)")
    assert_includes attribute_lines, %(string _Uk "Uk (column: Uk, nullable)")
  end

  it "renames columns with º or ª, the only letters Mermaid rejects" do
    assert_includes attribute_lines, %(string n_ "Nº (column: nº, nullable)")
    assert_includes attribute_lines, %(string _1_ "1ª (column: 1ª, nullable)")
  end

  it "escapes the column name in the comment" do
    assert_includes attribute_lines, %(string say__hi_ "Say #quot;hi#quot; (column: say #quot;hi#quot;, nullable)")
  end

  it "renders valid Mermaid" do
    assert_valid_mermaid mermaid
  end
end
