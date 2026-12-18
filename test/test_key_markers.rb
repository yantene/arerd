# frozen_string_literal: true

require "test_helper"

describe "key markers and notes" do
  let(:models) { [Account, AccountSetting, Book, License, Page, User] }
  let(:mermaid) do
    collected = Arerd::ErdGenerator.collect(models)
    Arerd::ErdGenerator.generate_mermaid(**collected)
  end

  def attribute_line(entity, column)
    block = mermaid[/^  "#{Regexp.escape(entity)}"\[.*?\n  \}/m] or flunk "entity #{entity} not found"
    block.lines.find { |line| line.split[1] == column }&.strip or flunk "column #{entity}.#{column} not found"
  end

  it "marks every column of a composite primary key as PK" do
    assert_equal %(integer shelf_id PK "Shelf"), attribute_line("Book", "shelf_id")
    assert_equal %(integer book_no PK "Book no"), attribute_line("Book", "book_no")
  end

  it "does not mark the columns of a has_many foreign key on the owning table" do
    refute_includes attribute_line("Book", "shelf_id"), "FK"
  end

  it "marks every column of a composite foreign key as FK" do
    assert_equal %(integer shelf_id FK "Shelf"), attribute_line("Page", "shelf_id")
    assert_equal %(integer book_no FK "Book no"), attribute_line("Page", "book_no")
  end

  it "lists every marker of a column" do
    assert_equal %(integer account_id PK, FK "Account"), attribute_line("AccountSetting", "account_id")
  end

  it "marks UK only for columns unique on their own" do
    assert_equal %(string serial UK "Serial (indexed)"), attribute_line("License", "serial")
    assert_equal %(string code "Code (indexed)"), attribute_line("License", "code")
    assert_equal %(string country "Country (indexed)"), attribute_line("License", "country")
  end

  it "ignores expression indexes instead of matching column names as substrings" do
    assert_equal %(string region "Region (nullable)"), attribute_line("License", "region")
    assert_equal %(string region_code "Region code (nullable)"), attribute_line("License", "region_code")
    assert_equal %(integer id PK "Id"), attribute_line("License", "id")
  end
end
