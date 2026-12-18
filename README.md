# Arerd

**English** | [日本語](README.ja.md) | [Português (Brasil)](README.pt-BR.md) | [Español](README.es.md)

Arerd generates an Entity-Relationship diagram of a Rails app's Active Record models in Mermaid `erDiagram` syntax.

## Requirements

- Ruby >= 3.2
- Rails (`activerecord` and `railties`) >= 7.1, < 9
- A database with the schema loaded

CI tests Ruby 3.2, 3.3, 3.4, and 4.0 with Rails 7.1, 7.2, 8.0, and 8.1.

## Installation

Add arerd to the development group:

```sh
bundle add arerd --group development
```

You can also add this line to your Gemfile:

```ruby
gem "arerd", group: :development
```

## Usage

Both rake tasks read the models and database columns and indexes, then print to STDOUT.

```sh
bin/rails db:erd:mermaid
```

Prints raw Mermaid `erDiagram` syntax.

```sh
bin/rails db:erd:markdown
```

Prints the same diagram inside a `mermaid` fenced code block. It renders on GitHub, GitLab, and many Markdown viewers. See [Mermaid](https://mermaid.js.org/) or the [Mermaid Live Editor](https://mermaid.live/).

## Example

These models produce the diagram below:

```ruby
class User < ApplicationRecord
  has_many :posts, inverse_of: :user
  has_one :profile, inverse_of: :user
  has_many :notifications, inverse_of: :user
  has_many :sent_notifications, class_name: "Notification", foreign_key: :sender_id, inverse_of: :sender
  has_many :tags, as: :taggable, inverse_of: :taggable
  has_and_belongs_to_many :communities, inverse_of: :users
end

class Post < ApplicationRecord
  belongs_to :user, inverse_of: :posts
  has_many :tags, as: :taggable, inverse_of: :taggable
end

class Profile < ApplicationRecord
  belongs_to :user, inverse_of: :profile
end

class Notification < ApplicationRecord
  belongs_to :user, inverse_of: :notifications
  belongs_to :sender, class_name: "User", optional: true, inverse_of: :sent_notifications
end

class Tag < ApplicationRecord
  belongs_to :taggable, polymorphic: true, inverse_of: :tags
end

class Community < ApplicationRecord
  has_and_belongs_to_many :users, inverse_of: :communities
end
```

```mermaid
erDiagram
  "Community"["Community (Community)"] {
    integer id PK "Id"
    string name "Name"
    datetime created_at "Created at"
    datetime updated_at "Updated at"
  }
  "Notification"["Notification (Notification)"] {
    integer id PK "Id"
    integer user_id FK "User (indexed)"
    integer sender_id FK "Sender (nullable, indexed)"
    string message "Message"
    datetime created_at "Created at"
    datetime updated_at "Updated at"
  }
  "Post"["Post (Post)"] {
    integer id PK "Id"
    string title "Title"
    text body "Body"
    integer user_id FK "User (indexed)"
    datetime created_at "Created at"
    datetime updated_at "Updated at"
  }
  "Profile"["Profile (Profile)"] {
    integer id PK "Id"
    integer user_id FK "User (indexed)"
    string bio "Bio (nullable)"
    datetime created_at "Created at"
    datetime updated_at "Updated at"
  }
  "Tag"["Tag (Tag)"] {
    integer id PK "Id"
    string name "Name"
    string taggable_type "Taggable type (indexed)"
    integer taggable_id FK "Taggable (indexed)"
    datetime created_at "Created at"
    datetime updated_at "Updated at"
  }
  "User"["User (User)"] {
    integer id PK "Id"
    string name UK "Name (indexed)"
    datetime created_at "Created at"
    datetime updated_at "Updated at"
  }

  "Community" }o--o{ "User" : "users / communities"
  "Post" ||--o{ "Tag" : "tags / taggable"
  "User" ||--o{ "Notification" : "notifications / user"
  "User" |o--o{ "Notification" : "sent_notifications / sender"
  "User" ||--o{ "Post" : "posts / user"
  "User" ||--o| "Profile" : "profile / user"
  "User" ||--o{ "Tag" : "tags / taggable"
```

## Reading the diagram

Entity labels show the class name and human model name, such as `User (User)` or `User (ユーザー)`. Attribute lines show the Active Record type, column name, keys, and human attribute name with notes. Unknown Active Record types use a Mermaid-safe form of the SQL type, for example `geometry(4326)` becomes `geometry_4326`. Column names that Mermaid does not accept, such as `full name`, `2fa`, or the key markers `PK`, `FK`, and `UK` (also followed by a character such as `-` or `é`, as in `pk-x`), are shown as Mermaid-safe names such as `full_name`, `_2fa`, and `_PK` (with a suffix such as `_2` if another column already has that name), and the note `column: full name` keeps the column name.

| Key or note | Meaning |
| --- | --- |
| `PK` | Primary key, including every column of a composite primary key |
| `FK` | Foreign key of a `belongs_to`, including composite foreign keys |
| `UK` | Unique index on exactly that column. A partial index (`where:`) does not count, because rows outside its condition may repeat a value, unless the condition is only `<column> IS NOT NULL` |
| `nullable` | Column allows NULL |
| `indexed` | Column is part of an index; expression indexes are ignored |

Keys may be combined, such as `PK, FK`.

Relationship lines have the form `Left <cardinality> Right : "association / inverse"`. A relationship drawn from a `belongs_to` alone is labelled with the `belongs_to` name only, and a `has_and_belongs_to_many` without a pair with its own name only.

| Symbol | Meaning |
| --- | --- |
| Left `||` | Exactly one required parent |
| Left `|o` | Zero or one optional parent |
| Left `}o` | Zero or more, for `has_and_belongs_to_many` |
| Right `o{` | Zero or more children, for `has_many`, `has_and_belongs_to_many`, or a `belongs_to` that no `has_many` or `has_one` points back to |
| Right `o|` | Zero or one child, for `has_one` |

Labels escape `"` as `#quot;`, `#` as `#35;`, `%` as `#37;`, `\` as `#92;`, `` ` `` as `#96;`, and `~` as `#126;`, so translated labels may contain any characters.

## What is included

- Arerd eager loads the Rails application and includes every non-abstract descendant of `ApplicationRecord`. Abstract classes are skipped, but associations declared on them are drawn for each model that inherits them.
- Models whose table does not exist, such as a model whose migration has not run yet, are left out with a warning, together with their relationships. The rest of the diagram is still printed.
- Single Table Inheritance produces one entity per table, named after the base class. A subclass with a table of its own (`self.table_name = ...`) is an entity of its own. Associations declared on a subclass are drawn from the base class entity, and the foreign keys of their `belongs_to` are marked `FK` there.
- Models that do not inherit from `ApplicationRecord`, such as `ActiveStorage::Attachment`, `ActionText::RichText`, and Solid Queue models, are not entities. Relationships to them are omitted, including `has_one_attached` and `has_rich_text`.
- Namespaced model IDs replace `::` with `-`. For example, `Admin::User` has ID `Admin-User` and label `Admin::User`. IDs are always quoted, so models named like Mermaid keywords, such as `Style` or `End`, are fine.
- Entities and relationships are sorted, so output is stable between runs.
- Each relationship is drawn once. A `has_many` or `has_one` draws it together with its inverse `belongs_to`, which determines whether the parent side is required.
- The inverse is the one Rails resolves, through `inverse_of:` or automatically. When Rails cannot find it, as with custom `class_name:` and `foreign_key:`, scopes, or self-references, Arerd takes the `belongs_to` of the other model that uses the same foreign key and points back to the model. If several do, the association is skipped with a warning; name one in `inverse_of:`. An `inverse_of:` that names a missing association is also skipped with a warning.
- A `belongs_to` that no `has_many` or `has_one` points back to is drawn by itself. How many children a parent has is then unknown, so the child side is zero or more (`o{`).
- The two sides of a `has_and_belongs_to_many` are paired by their join table and foreign keys, and one of them draws the relationship. `inverse_of:` is not needed. A side without a pair draws it alone, and so does a side whose pair is paired with another side of the same join table (when several match, name one in `inverse_of:`).
- `has_many :through` and `has_one :through` are omitted because they derive from other associations.
- A polymorphic `belongs_to` is drawn from each `has_many ... as:` or `has_one ... as:` that points to it.
- The parent side is required (`||`) when Rails enforces the `belongs_to` or its foreign key columns are all `NOT NULL`. Otherwise it is optional (`|o`). Arerd reads the presence validation Rails registers, respecting `optional:`, legacy `required:`, and `belongs_to_required_by_default`; a presence validation with `if:`, `unless:`, `on:`, `allow_nil:`, or `allow_blank:` does not count. A `NOT NULL` foreign key makes the parent required even with `optional: true`, because the database rejects a row without it. For a polymorphic `belongs_to`, only the validation counts.
- Warnings go to STDERR with the `[arerd]` prefix and name the model and association.

For example:

```text
[arerd] WarnParent#typo_children: skipped, inverse_of: :no_such_association does not name an association of WarnChild.
```

## Internationalization (I18n)

Entity labels use `Model.model_name.human`. Attribute labels use `Model.human_attribute_name`. Add standard `activerecord.models.*` and `activerecord.attributes.*.*` translations to your locale files. Class and column names remain next to the translated labels.

The active locale is `I18n.default_locale` (`config.i18n.default_locale`) when the rake task runs. Arerd has no separate locale option.

```yaml
ja:
  activerecord:
    models:
      user: ユーザー
    attributes:
      user:
        name: 名前
```

This gives `"User"["User (ユーザー)"]` and `string name UK "名前 (indexed)"`.

## Keeping the diagram up to date in CI

Load the app schema into its database before generating the diagram. In this GitHub Actions example, use the database service configured for your app:

```yaml
name: Check ER diagram
on: [push, pull_request]
jobs:
  diagram:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
      - uses: ruby/setup-ruby@v1
        with:
          bundler-cache: true
      # Configure the database service used by the app.
      - run: bin/rails db:schema:load
      - run: bin/rails db:erd:markdown > docs/erd.md
      - run: git diff --exit-code docs/erd.md
```

Regenerate locally with the same command:

```sh
bin/rails db:erd:markdown > docs/erd.md
```

## Development

Run tests and StandardRB with:

```sh
bundle exec rake
```

To test one Rails version:

```sh
BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle install && BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle exec rake test
```

Generated diagrams are also checked with the real Mermaid parser. Run `npm ci` in `test/mermaid` once; this needs Node.js. Without it, that test is skipped locally. CI requires it.

## License

MIT. See [LICENSE](LICENSE).
