# frozen_string_literal: true

require "test_helper"

# Unique indexes with a WHERE clause. The model inherits its own abstract
# class so that it stays out of ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:pu_members) do |t|
    t.string :email
    t.string :login
    t.string :handle
    t.string :nickname
    t.datetime :deleted_at
    t.index :email, unique: true, where: "deleted_at IS NULL"
    t.index :login, unique: true, where: "login IS NOT NULL"
    t.index :handle, unique: true, where: %((("handle" is not null)))
    t.index :nickname, unique: true, where: "nickname IS NOT NULL AND deleted_at IS NULL"
  end
end

class PartialUniqueIndexRecord < ActiveRecord::Base
  self.abstract_class = true
end

class PuMember < PartialUniqueIndexRecord
end

describe "partial unique indexes" do
  let(:mermaid) { Arerd::ErdGenerator.generate_mermaid(models: [PuMember], associations: []) }

  def attribute_line(column)
    mermaid.lines.find { |line| line.split[1] == column }&.strip or flunk "column #{column} not found"
  end

  it "does not mark a column UK when its unique index has a condition" do
    assert_equal %(string email "Email (nullable, indexed)"), attribute_line("email")
    assert_equal %(string nickname "Nickname (nullable, indexed)"), attribute_line("nickname")
  end

  it "marks a column UK when the condition only leaves out its own NULLs" do
    assert_equal %(string login UK "Login (nullable, indexed)"), attribute_line("login")
    assert_equal %(string handle UK "Handle (nullable, indexed)"), attribute_line("handle")
  end
end
