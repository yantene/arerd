# Arerd

[English](README.md) | **日本語** | [Português (Brasil)](README.pt-BR.md) | [Español](README.es.md)

これは README.md の翻訳です。英語版が正式な内容であり、この翻訳は更新が遅れる場合があります。修正は pull request でお寄せください。

Arerd は Rails アプリの Active Record モデルから、Mermaid の `erDiagram` 構文による ER 図を生成します。

## 要件

- Ruby 3.2 以上
- Rails (`activerecord` と `railties`) 7.1 以上 9 未満
- スキーマが読み込まれたデータベース

CI では Rails 7.1、7.2、8.0、8.1 と Ruby 3.2、3.3、3.4、4.0 の組み合わせをテストします。

## インストール

development グループに arerd を追加します。

```sh
bundle add arerd --group development
```

Gemfile に次の行を追加することもできます。

```ruby
gem "arerd", group: :development
```

## 使い方

どちらの rake task もモデル、データベースのカラムとインデックスを読み込み、STDOUT に出力します。

```sh
bin/rails db:erd:mermaid
```

Mermaid の `erDiagram` 構文をそのまま出力します。

```sh
bin/rails db:erd:markdown
```

同じ図を `mermaid` のフェンス付きコードブロック内に出力します。GitHub、GitLab、多くの Markdown ビューアで表示できます。[Mermaid](https://mermaid.js.org/) または [Mermaid Live Editor](https://mermaid.live/) を参照してください。

## 例

次のモデルから下の図が生成されます。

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

## 図の読み方

エンティティラベルにはクラス名と人間向けのモデル名が表示されます。例: `User (User)` または `User (ユーザー)`。属性行には Active Record の型、カラム名、キー、人間向けの属性名と注記が表示されます。不明な Active Record 型は SQL 型を Mermaid で安全な形式にして使用します。たとえば `geometry(4326)` は `geometry_4326` になります。`full name`、`2fa`、キーの印と同じ `PK`・`FK`・`UK` (`pk-x` のように後ろに `-` や `é` などが続くものも含む) のように Mermaid が受け付けないカラム名は、`full_name`、`_2fa`、`_PK` のような Mermaid で安全な名前で表示し (ほかのカラムと名前が重なる場合は `_2` などを付けます)、注記 `column: full name` に元のカラム名を残します。

| キーまたは注記 | 意味 |
| --- | --- |
| `PK` | 主キー。複合主キーのすべてのカラムを含みます |
| `FK` | `belongs_to` の外部キー。複合外部キーを含みます |
| `UK` | そのカラムだけを対象とするユニークインデックス。条件付きの部分インデックス (`where:`) は、条件の外の行で値が重複しうるため対象外です。ただし条件が `<カラム> IS NOT NULL` だけの場合は対象になります |
| `nullable` | カラムが NULL を許可します |
| `indexed` | カラムがインデックスに含まれます。式インデックスは無視されます |

キーは `PK, FK` のように組み合わせられます。

関係線の形式は `Left <cardinality> Right : "association / inverse"` です。`belongs_to` だけから描画した関係のラベルは `belongs_to` の関連名だけ、対になる側のない `has_and_belongs_to_many` のラベルはその関連名だけです。

| 記号 | 意味 |
| --- | --- |
| Left `||` | 必須の親がちょうど 1 つ |
| Left `|o` | 任意の親が 0 または 1 つ |
| Left `}o` | `has_and_belongs_to_many` における 0 個以上 |
| Right `o{` | `has_many`、`has_and_belongs_to_many`、または `has_many` や `has_one` から参照されない `belongs_to` における 0 個以上の子 |
| Right `o|` | `has_one` における 0 または 1 つの子 |

ラベルでは `"` を `#quot;` に、`#` を `#35;` に、`%` を `#37;` に、`\` を `#92;` に、`` ` `` を `#96;` に、`~` を `#126;` にエスケープするため、翻訳後のラベルには任意の文字を使用できます。

## 含まれるもの

- Arerd は Rails アプリケーションを eager load し、`ApplicationRecord` の非 abstract な子孫をすべて含めます。abstract クラスは除外しますが、そこで宣言された関連は、それを継承する各モデルの関連として描画します。
- マイグレーション前のモデルなど、テーブルが存在しないモデルは警告を出して除外し、そのモデルとの関係も除外します。残りのモデルの図は出力されます。
- Single Table Inheritance ではテーブルごとに 1 つのエンティティを生成し、基底クラスの名前を付けます。独自のテーブルを持つサブクラス (`self.table_name = ...`) は、それ自身が 1 つのエンティティになります。サブクラスで宣言された関連は基底クラスのエンティティから描画し、その `belongs_to` の外部キーにも基底クラスのエンティティで `FK` を付けます。
- `ActiveStorage::Attachment`、`ActionText::RichText`、Solid Queue のモデルなど、`ApplicationRecord` を継承しないモデルはエンティティになりません。それらへの関連も `has_one_attached` と `has_rich_text` を含めて省略されます。
- 名前空間付きモデルの ID では `::` を `-` に置き換えます。たとえば `Admin::User` の ID は `Admin-User`、ラベルは `Admin::User` です。ID は常に引用符でくくるため、`Style` や `End` のように Mermaid のキーワードと同じ名前のモデルも扱えます。
- エンティティと関係はソートされるため、実行間で出力が安定します。
- 関係は一度だけ描画します。`has_many` または `has_one` が、その inverse である `belongs_to` と組にして描画し、`belongs_to` は親側が必須かどうかを決定します。
- inverse は Rails が `inverse_of:` または自動検出で解決したものを使います。カスタムの `class_name:` と `foreign_key:`、scope、自己参照など Rails が検出できない場合は、相手のモデルの `belongs_to` のうち、同じ外部キーを使い、かつ元のモデルを指すものを inverse とみなします。該当するものが複数ある場合は警告を出して省略するので、`inverse_of:` でどれか 1 つを指定してください。存在しない関連を指す `inverse_of:` も警告を出して省略します。
- どの `has_many` や `has_one` からも参照されない `belongs_to` は、それ単独で描画します。この場合、親が持つ子の数は分からないため、子側は 0 個以上 (`o{`) とします。
- `has_and_belongs_to_many` の両側は、中間テーブルと外部キーで対にし、片側からだけ描画します。`inverse_of:` は不要です。対になる側がない場合や、対になる側が同じ中間テーブルを使う別の側と対になっている場合は、その側だけで描画します (候補が複数ある場合は `inverse_of:` でどれか 1 つを指定してください)。
- `has_many :through` と `has_one :through` は他の関連から導出されるため省略されます。
- polymorphic な `belongs_to` は、それを参照する各 `has_many ... as:` または `has_one ... as:` から描画します。
- Rails が `belongs_to` を必須として扱う場合、または外部キーのカラムがすべて `NOT NULL` の場合、親側は必須 (`||`) です。それ以外は任意 (`|o`) です。Arerd は Rails が登録する presence validation を読み取り、`optional:`、旧式の `required:`、`belongs_to_required_by_default` を反映します。`if:`、`unless:`、`on:`、`allow_nil:`、`allow_blank:` 付きの presence validation は数えません。外部キーが `NOT NULL` なら、親のない行をデータベースが拒否するため、`optional: true` でも親側は必須になります。polymorphic な `belongs_to` は validation だけで決めます。
- 警告は `[arerd]` 接頭辞とモデル名、関連名を付けて STDERR に出力されます。

たとえば次のとおりです。

```text
[arerd] WarnParent#typo_children: skipped, inverse_of: :no_such_association does not name an association of WarnChild.
```

## 国際化 (I18n)

エンティティラベルには `Model.model_name.human` を使用します。属性ラベルには `Model.human_attribute_name` を使用します。locale ファイルに標準の `activerecord.models.*` と `activerecord.attributes.*.*` の翻訳を追加してください。クラス名とカラム名は翻訳ラベルの隣に残ります。

rake task の実行時には、アクティブな locale として `I18n.default_locale` (`config.i18n.default_locale`) が使われます。Arerd に個別の locale オプションはありません。

```yaml
ja:
  activerecord:
    models:
      user: ユーザー
    attributes:
      user:
        name: 名前
```

これにより `"User"["User (ユーザー)"]` と `string name UK "名前 (indexed)"` が出力されます。

## CI で図を最新に保つ

図を生成する前に、アプリのスキーマをデータベースに読み込みます。次の GitHub Actions の例では、アプリに設定されているデータベースサービスを使用します。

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

同じコマンドでローカルに再生成できます。

```sh
bin/rails db:erd:markdown > docs/erd.md
```

## 開発

次のコマンドでテストと StandardRB を実行します。

```sh
bundle exec rake
```

特定の Rails バージョンだけをテストするには、次のコマンドを使います。

```sh
BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle install && BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle exec rake test
```

生成された図は実際の Mermaid パーサーでも検証されます。一度だけ `test/mermaid` で `npm ci` を実行してください。Node.js が必要です。実行しない場合、そのテストはローカルではスキップされます。CI では必須です。

## ライセンス

MIT です。[LICENSE](LICENSE) を参照してください。
