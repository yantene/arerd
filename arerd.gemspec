# frozen_string_literal: true

require_relative "lib/arerd/version"

Gem::Specification.new do |spec|
  spec.name = "arerd"
  spec.version = Arerd::VERSION
  spec.authors = ["Shuhei YOSHIDA"]
  spec.email = ["contact@yantene.net"]

  spec.summary = "A Rails gem for generating an ERD from ActiveRecord models in Mermaid format"
  spec.description = "Provides a Rake task that extracts entity-relationship information from ActiveRecord models and generates an ER diagram in Mermaid notation."
  spec.homepage = "https://github.com/yantene/arerd"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2.0"

  spec.metadata["allowed_push_host"] = "https://rubygems.org"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/v#{Arerd::VERSION}"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/releases"

  # Ship only the library, the READMEs and the license; development files
  # (CI, devcontainer, gemfiles, lockfile, tests) stay out of the gem.
  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").select do |f|
      f.start_with?("lib/") || f == "LICENSE" || f.match?(/\AREADME(\.[A-Za-z-]+)?\.md\z/)
    end
  end
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # The upper bound reflects what is actually verified. Raise it only after
  # confirming the test suite passes against the new Rails major, and add
  # a matching gemfiles/rails_*.gemfile to the CI matrix.
  spec.add_dependency "activerecord", ">= 7.1", "< 9"
  spec.add_dependency "railties", ">= 7.1", "< 9"

  # For more information and examples about making a new gem, check out our
  # guide at: https://bundler.io/guides/creating_gem.html
end
