# frozen_string_literal: true

require "test_helper"

# A class made with Class.new has no name, so it has no entity ID and cannot
# be drawn. Libraries and tests make such classes (e.g. Class.new(ApplicationRecord)
# with a table name), and they show up in ApplicationRecord.descendants.
describe "anonymous model classes" do
  let(:anonymous) { Class.new(ActiveRecord::Base) { self.table_name = "users" } }
  let(:collected) { Arerd::ErdGenerator.collect([User, Post, anonymous]) }

  it "are left out of the diagram" do
    expect(collected[:models]).must_equal [Post, User]
  end

  it "render without errors" do
    mermaid = Arerd::ErdGenerator.generate_mermaid(**collected)

    assert_includes mermaid, %("User"[)
  end
end
