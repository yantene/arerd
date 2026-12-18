# frozen_string_literal: true

require "test_helper"

# Associations declared on an abstract class, as in multi-tenant apps. The
# models inherit their own abstract class so that they stay out of
# ApplicationRecord.descendants.
ActiveRecord::Schema.define do
  create_table(:aa_accounts) { |t| t.string :name }
  create_table(:aa_projects) { |t| t.references :aa_account, null: false }
  create_table(:aa_tasks) { |t| t.references :aa_account, null: false }
  create_table(:aa_posts) { |t| t.string :title }
  create_table(:aa_comments) { |t| t.references :commentable, polymorphic: true }
end

class AbstractAssociationRecord < ActiveRecord::Base
  self.abstract_class = true
end

class AaTenantRecord < AbstractAssociationRecord
  self.abstract_class = true

  belongs_to :aa_account, optional: true # NOT NULL in every table
end

class AaAccount < AbstractAssociationRecord
  has_many :aa_projects
end

class AaProject < AaTenantRecord
end

class AaTask < AaTenantRecord # AaAccount declares no has_many for it
end

class AaCommentableRecord < AbstractAssociationRecord
  self.abstract_class = true

  has_many :aa_comments, as: :commentable
end

class AaPost < AaCommentableRecord
end

class AaComment < AbstractAssociationRecord
  belongs_to :commentable, polymorphic: true
end

describe "associations declared on an abstract class" do
  let(:collected) do
    Arerd::ErdGenerator.collect([AaTenantRecord, AaAccount, AaProject, AaTask, AaCommentableRecord, AaPost, AaComment])
  end

  def lines
    collected[:associations].map { |a| [a.left_model.name, a.left_association_name, a.right_model.name, a.right_association_name] }
  end

  it "draws an inherited belongs_to for each model that inherits it" do
    assert_includes lines, ["AaAccount", :aa_projects, "AaProject", :aa_account]
    assert_includes lines, ["AaAccount", nil, "AaTask", :aa_account]
  end

  it "reads the foreign key columns of the model that inherits the belongs_to" do
    task = collected[:associations].find { |a| a.right_model == AaTask }

    assert_equal :one, task.left_side_multiplicity
  end

  it "draws an inherited has_many from the model that inherits it" do
    assert_includes lines, ["AaPost", :aa_comments, "AaComment", :commentable]
  end

  it "draws nothing else" do
    assert_equal 3, lines.size
  end
end
