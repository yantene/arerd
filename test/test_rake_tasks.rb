# frozen_string_literal: true

require "test_helper"
require "rake"

describe "rake tasks" do
  before do
    @previous_application = Rake.application
    Rake.application = Rake::Application.new
    Rake::TaskManager.record_task_metadata = true
    Rake::Task.define_task(:environment)
    load File.expand_path("../lib/arerd/tasks/erd.rake", __dir__)
  end

  after do
    Rake.application = @previous_application
  end

  it "describes every task so that rails -T lists them" do
    %w[db:erd:mermaid db:erd:markdown].each do |name|
      refute_nil Rake::Task[name].comment, "#{name} has no description"
    end
  end
end
