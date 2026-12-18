# frozen_string_literal: true

require "json"
require "open3"

# Runs generated diagrams through the real Mermaid parser (test/mermaid).
#
# The parser needs Node.js and `npm ci` in test/mermaid. When either is
# missing the check is skipped, unless ARERD_REQUIRE_MERMAID_PARSER is set
# (as in CI), in which case it fails instead.
module MermaidParser
  DIR = File.expand_path("../mermaid", __dir__)
  SCRIPT = File.join(DIR, "parse.mjs")

  def self.available?
    File.directory?(File.join(DIR, "node_modules", "mermaid")) &&
      system("node", "--version", out: File::NULL, err: File::NULL)
  end

  def self.required?
    !ENV.fetch("ARERD_REQUIRE_MERMAID_PARSER", "").empty?
  end

  # diagrams: {name => mermaid source}
  # returns: {name => nil (ok) or error message}
  def self.parse(diagrams)
    input = JSON.generate(diagrams.map { |name, source| {name:, source:} })
    stdout, stderr, status = Open3.capture3("node", SCRIPT, stdin_data: input, chdir: DIR)
    raise "Mermaid parser failed: #{stderr}" unless status.success?

    JSON.parse(stdout).to_h { |result| [result["name"], result["error"]] }
  end
end

# assert_valid_mermaid for tests that render diagrams of their own fixtures.
module MermaidAssertions
  def assert_valid_mermaid(source)
    unless MermaidParser.available?
      flunk "Mermaid parser is not installed (run `npm ci` in test/mermaid)" if MermaidParser.required?
      skip "Mermaid parser is not installed (run `npm ci` in test/mermaid)"
    end

    error = MermaidParser.parse("diagram" => source)["diagram"]
    assert_nil error, "#{error}\n\n#{source}"
  end
end
