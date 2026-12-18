# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Arerd is a Ruby gem that generates Entity-Relationship (ER) diagrams from ActiveRecord models in Mermaid format. It provides rake tasks (`db:erd:mermaid` and `db:erd:markdown`) that can be used in Rails applications.

## Common Commands

### Development Commands
- `bundle exec rake test` - Run all tests (Minitest)
- `bundle exec rake standard` - Run StandardRB linter
- `bundle exec rake standard:fix` - Auto-fix StandardRB violations
- `bundle exec rake` - Run both tests and linter (default task)

### Testing in a Rails Application
To test the gem in a Rails app during development:
- `bin/rails db:erd:mermaid` - Generate Mermaid diagram to stdout
- `bin/rails db:erd:markdown` - Generate Markdown-wrapped diagram to stdout

### Testing Against a Specific Rails Version
CI runs a Ruby × Rails matrix using `gemfiles/rails_*.gemfile`. To reproduce one cell locally:
```bash
BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle install
BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle exec rake test
```

### Mermaid Syntax Check
`test/test_mermaid_syntax.rb` parses the generated diagrams with the real Mermaid parser (Node.js, `test/mermaid`). Install it once with `npm ci` in `test/mermaid`; without it the test is skipped locally. CI sets `ARERD_REQUIRE_MERMAID_PARSER=1`, which turns the skip into a failure.

### Running a Single Test
```bash
bundle exec ruby -Ilib:test test/test_association.rb
```

## Code Architecture

### Core Components

#### 1. **Association Model** ([lib/arerd/association.rb](lib/arerd/association.rb))
The heart of the gem. Represents a bidirectional relationship between two ActiveRecord models. Key characteristics:
- Stores left/right model pairs with their association names and multiplicities
- `build` class method converts ActiveRecord reflection objects into Association instances
- Skips `:through` associations; polymorphic `belongs_to` is drawn from its `as:` side
- Normalizes both ends to the entity class (`entity_class`: the STI base class, or a subclass with a table of its own)
- **Important**: Every relationship is drawn once. has_many / has_one draw it with their inverse belongs_to; a belongs_to draws it only when no has_many / has_one does (`drawn_from_parent?`); of a has_and_belongs_to_many pair (matched by `habtm_pair`), only the side whose `[class name, association name]` sorts first draws it; a side whose pair pairs back with another side (or none) draws alone

#### 2. **ERD Generator** ([lib/arerd/erd_generator.rb](lib/arerd/erd_generator.rb))
Orchestrates the diagram generation:
- `collect_models_and_associations`: Eager loads Rails app, collects all ApplicationRecord descendants, builds Association objects
- `generate_mermaid`/`generate_markdown`: Renders ERB templates with collected data
- Templates use Rails I18n (`model_name.human`, `human_attribute_name`) for internationalization

#### 3. **Templates** ([lib/arerd/templates/](lib/arerd/templates/))
- `erd.mmd.erb`: Generates Mermaid erDiagram syntax
  - Column details (type, PK/FK/UK, nullable/indexed) come from `Arerd::Entity` ([lib/arerd/entity.rb](lib/arerd/entity.rb))
  - Maps association multiplicities to Mermaid relationship symbols (||, |o, }o, o{)
- `erd.md.erb`: Wraps Mermaid output in Markdown code fence

#### 4. **Railtie Integration** ([lib/arerd/railtie.rb](lib/arerd/railtie.rb))
Minimal Rails integration that loads rake tasks when Rails is present.

### Association Building Logic

The `Association.build` method handles different ActiveRecord association types:
- **has_many/has_one**: Creates Association from the "owning" side with its inverse (`find_inverse`): Rails' own (automatic or `inverse_of:`), else the one belongs_to of the target with the same foreign key pointing back (the polymorphic one named by `as:`)
- **has_and_belongs_to_many**: Pairs sides by join table and swapped foreign keys; one Association per pair, or one for a side without a pair
- **belongs_to**: Creates an Association (parent side `nil` label, child side `:optional_many`) only when no has_many / has_one draws it. Its presence validation, or NOT NULL foreign key columns, decide whether the parent side is required (`parent_multiplicity`)
- **Filtered out**: `:through` associations, polymorphic associations

### Test Structure

Tests use Minitest with an in-memory SQLite database:
- [test/test_helper.rb](test/test_helper.rb): Sets up ActiveRecord connection and I18n
- [test/support/schema.rb](test/support/schema.rb): Defines test database schema
- [test/support/models.rb](test/support/models.rb): Defines test ActiveRecord models

## Important Constraints

1. **has_many / has_one need an inverse belongs_to** - Rails' own or one matched by foreign key; when none or several match, or `inverse_of:` names a missing association, the gem warns (`[arerd] Model#assoc: ...`) and skips them
2. **has_many :through associations are ignored** - They're considered "virtual" associations
3. **ApplicationRecord descendants only** - Named, non-abstract descendants, STI folded into the base class (`ErdGenerator.collect`); relationships to other models are omitted
4. **Output must stay valid Mermaid** - Use `ErdGenerator.entity_ref` (quoted `entity_id`) / `ErdGenerator.escape` in templates; `test/test_mermaid_syntax.rb` checks every fixture diagram with the real parser
5. **README translations** - `README.md` is authoritative; `README.ja.md`, `README.pt-BR.md`, `README.es.md` must be updated alongside it, keeping code blocks identical

## StandardRB Linting

This project uses StandardRB for code style. Configuration is minimal (see [.standard.yml](.standard.yml)). Follow StandardRB conventions for all code changes.
