# frozen_string_literal: true

require "test_helper"

# Models whose table is missing, as before a migration runs or after a table
# is dropped. They inherit their own abstract class so that they stay out of
# ApplicationRecord.descendants and do not leak warnings into other tests.
ActiveRecord::Schema.define do
  create_table(:mt_parents) { |t| t.string :name }
end

class MissingTableRecord < ActiveRecord::Base
  self.abstract_class = true
end

class MtParent < MissingTableRecord
  has_many :mt_ghosts, inverse_of: :mt_parent
end

class MtGhost < MissingTableRecord # no mt_ghosts table
  belongs_to :mt_parent, inverse_of: :mt_ghosts
end

describe "models without a table" do
  def collect
    result = nil
    _, err = capture_io { result = Arerd::ErdGenerator.collect([MtParent, MtGhost]) }
    [result, err]
  end

  it "leaves the model out with a warning instead of failing the whole diagram" do
    collected, err = collect

    assert_equal [MtParent], collected[:models]
    assert_match(/\[arerd\] MtGhost: skipped, its table mt_ghosts does not exist/, err)

    mermaid = Arerd::ErdGenerator.generate_mermaid(**collected)
    assert_includes mermaid, %("MtParent"[)
    refute_includes mermaid, "MtGhost"
  end

  it "leaves out the relationships of the model" do
    collected, _ = collect

    assert_empty collected[:associations]
  end

  it "does not read the indexes of the missing table" do
    # PostgreSQL raises for an unknown table; SQLite returns [].
    connection = MtParent.connection
    connection.singleton_class.prepend(Module.new do
      def indexes(table_name, *)
        raise ActiveRecord::StatementInvalid, "no table #{table_name}" if table_name.to_s == "mt_ghosts"

        super
      end
    end)

    collected, _ = collect
    assert_includes Arerd::ErdGenerator.generate_mermaid(**collected), %("MtParent"[)
  end
end
