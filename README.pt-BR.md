# Arerd

[English](README.md) | [日本語](README.ja.md) | **Português (Brasil)** | [Español](README.es.md)

Esta é uma tradução de README.md. O README em inglês é a versão de referência, e esta tradução pode ficar desatualizada. Correções são bem-vindas por meio de pull requests.

Arerd gera um diagrama Entidade-Relacionamento dos modelos Active Record de um app Rails na sintaxe `erDiagram` do Mermaid.

## Requisitos

- Ruby >= 3.2
- Rails (`activerecord` e `railties`) >= 7.1, < 9
- Um banco de dados com o schema carregado

A CI testa Ruby 3.2, 3.3, 3.4 e 4.0 com Rails 7.1, 7.2, 8.0 e 8.1.

## Instalação

Adicione arerd ao grupo de desenvolvimento:

```sh
bundle add arerd --group development
```

Você também pode adicionar esta linha ao seu Gemfile:

```ruby
gem "arerd", group: :development
```

## Uso

As duas rake tasks leem os modelos e as colunas e índices do banco de dados, e então imprimem na STDOUT.

```sh
bin/rails db:erd:mermaid
```

Imprime a sintaxe Mermaid `erDiagram` sem formatação adicional.

```sh
bin/rails db:erd:markdown
```

Imprime o mesmo diagrama dentro de um bloco de código cercado `mermaid`. Ele é renderizado no GitHub, GitLab e em muitos visualizadores Markdown. Consulte [Mermaid](https://mermaid.js.org/) ou o [Mermaid Live Editor](https://mermaid.live/).

## Exemplo

Estes modelos geram o diagrama abaixo:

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

## Como ler o diagrama

Os rótulos das entidades mostram o nome da classe e o nome legível do modelo, como `User (User)` ou `User (ユーザー)`. As linhas de atributos mostram o tipo Active Record, o nome da coluna, as chaves e o nome legível do atributo com observações. Tipos Active Record desconhecidos usam uma forma compatível com Mermaid do tipo SQL; por exemplo, `geometry(4326)` se torna `geometry_4326`. Nomes de colunas que o Mermaid não aceita, como `full name`, `2fa` ou os marcadores de chave `PK`, `FK` e `UK` (também seguidos de um caractere como `-` ou `é`, como em `pk-x`), aparecem com nomes compatíveis com Mermaid, como `full_name`, `_2fa` e `_PK` (com um sufixo como `_2` se outra coluna já tiver esse nome), e a observação `column: full name` mantém o nome da coluna.

| Chave ou observação | Significado |
| --- | --- |
| `PK` | Chave primária, incluindo todas as colunas de uma chave primária composta |
| `FK` | Chave estrangeira de um `belongs_to`, incluindo chaves estrangeiras compostas |
| `UK` | Índice único exatamente nessa coluna. Um índice parcial (`where:`) não conta, pois as linhas fora da condição podem repetir um valor, a menos que a condição seja apenas `<coluna> IS NOT NULL` |
| `nullable` | A coluna permite NULL |
| `indexed` | A coluna faz parte de um índice; índices de expressão são ignorados |

As chaves podem ser combinadas, como `PK, FK`.

As linhas de relacionamento têm o formato `Left <cardinality> Right : "association / inverse"`. Um relacionamento desenhado apenas a partir de um `belongs_to` tem como rótulo só o nome do `belongs_to`, e um `has_and_belongs_to_many` sem par, só o próprio nome.

| Símbolo | Significado |
| --- | --- |
| Left `||` | Exatamente um registro pai obrigatório |
| Left `|o` | Zero ou um registro pai opcional |
| Left `}o` | Zero ou mais, para `has_and_belongs_to_many` |
| Right `o{` | Zero ou mais registros filhos, para `has_many`, `has_and_belongs_to_many` ou um `belongs_to` para o qual nenhum `has_many` ou `has_one` aponta |
| Right `o|` | Zero ou um registro filho, para `has_one` |

Os rótulos escapam `"` como `#quot;`, `#` como `#35;`, `%` como `#37;`, `\` como `#92;`, `` ` `` como `#96;` e `~` como `#126;`, portanto podem conter quaisquer caracteres traduzidos.

## O que está incluído

- Arerd faz eager load do app Rails e inclui todos os descendentes não abstratos de `ApplicationRecord`. Classes abstratas são ignoradas, mas as associações declaradas nelas são desenhadas para cada modelo que as herda.
- Modelos cuja tabela não existe, como um modelo cuja migração ainda não foi executada, são deixados de fora com um aviso, junto com seus relacionamentos. O restante do diagrama continua sendo gerado.
- Single Table Inheritance produz uma entidade por tabela, nomeada conforme a classe base. Uma subclasse com tabela própria (`self.table_name = ...`) é uma entidade separada. Associações declaradas em uma subclasse são desenhadas a partir da entidade da classe base, onde as chaves estrangeiras dos seus `belongs_to` também são marcadas como `FK`.
- Modelos que não herdam de `ApplicationRecord`, como `ActiveStorage::Attachment`, `ActionText::RichText` e modelos do Solid Queue, não são entidades. Relacionamentos com eles são omitidos, incluindo `has_one_attached` e `has_rich_text`.
- IDs de modelos com namespace substituem `::` por `-`. Por exemplo, `Admin::User` tem ID `Admin-User` e rótulo `Admin::User`. Os IDs sempre ficam entre aspas, então modelos com nomes de palavras-chave do Mermaid, como `Style` ou `End`, funcionam.
- Entidades e relacionamentos são ordenados, então a saída permanece estável entre execuções.
- Cada relacionamento é desenhado uma vez. Um `has_many` ou `has_one` o desenha junto com o seu `belongs_to` inverso, que determina se o lado pai é obrigatório.
- O inverso é o que o Rails resolve, por `inverse_of:` ou automaticamente. Quando o Rails não consegue encontrá-lo, como com `class_name:` e `foreign_key:` personalizados, scopes ou autorreferências, Arerd usa o `belongs_to` do outro modelo que usa a mesma chave estrangeira e aponta de volta para o modelo. Se vários corresponderem, a associação é ignorada com um aviso; indique um em `inverse_of:`. Um `inverse_of:` que aponta para uma associação inexistente também é ignorado com um aviso.
- Um `belongs_to` para o qual nenhum `has_many` ou `has_one` aponta é desenhado sozinho. Como não se sabe quantos filhos um pai tem, o lado filho é zero ou mais (`o{`).
- Os dois lados de um `has_and_belongs_to_many` são pareados pela tabela de junção e pelas chaves estrangeiras, e apenas um deles desenha o relacionamento. `inverse_of:` não é necessário. Um lado sem par o desenha sozinho, assim como um lado cujo par está pareado com outro lado da mesma tabela de junção (se vários corresponderem, indique um em `inverse_of:`).
- `has_many :through` e `has_one :through` são omitidos porque derivam de outras associações.
- Um `belongs_to` polimórfico é desenhado a partir de cada `has_many ... as:` ou `has_one ... as:` que aponta para ele.
- O lado pai é obrigatório (`||`) quando o Rails exige o `belongs_to` ou quando todas as colunas da sua chave estrangeira são `NOT NULL`. Caso contrário, é opcional (`|o`). Arerd lê a validação de presença registrada pelo Rails, respeitando `optional:`, `required:` legado e `belongs_to_required_by_default`; uma validação de presença com `if:`, `unless:`, `on:`, `allow_nil:` ou `allow_blank:` não conta. Uma chave estrangeira `NOT NULL` torna o pai obrigatório mesmo com `optional: true`, porque o banco de dados rejeita uma linha sem ele. Para um `belongs_to` polimórfico, só a validação conta.
- Os avisos vão para STDERR com o prefixo `[arerd]` e indicam o modelo e a associação.

Por exemplo:

```text
[arerd] WarnParent#typo_children: skipped, inverse_of: :no_such_association does not name an association of WarnChild.
```

## Internacionalização (I18n)

Os rótulos das entidades usam `Model.model_name.human`. Os rótulos dos atributos usam `Model.human_attribute_name`. Adicione traduções padrão `activerecord.models.*` e `activerecord.attributes.*.*` aos arquivos de locale. Os nomes de classes e colunas permanecem ao lado dos rótulos traduzidos.

O locale ativo é `I18n.default_locale` (`config.i18n.default_locale`) quando a rake task é executada. Arerd não tem uma opção de locale separada.

```yaml
ja:
  activerecord:
    models:
      user: ユーザー
    attributes:
      user:
        name: 名前
```

Isso resulta em `"User"["User (ユーザー)"]` e `string name UK "名前 (indexed)"`.

## Como manter o diagrama atualizado na CI

Carregue o schema do app no banco de dados antes de gerar o diagrama. Neste exemplo do GitHub Actions, use o serviço de banco de dados configurado para seu app:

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

Gere novamente localmente com o mesmo comando:

```sh
bin/rails db:erd:markdown > docs/erd.md
```

## Desenvolvimento

Execute os testes e o StandardRB com:

```sh
bundle exec rake
```

Para testar uma versão específica do Rails:

```sh
BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle install && BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle exec rake test
```

Os diagramas gerados também são verificados com o parser real do Mermaid. Execute `npm ci` em `test/mermaid` uma vez; isso requer Node.js. Sem isso, esse teste é ignorado localmente. Na CI, ele é obrigatório.

## Licença

MIT. Consulte [LICENSE](LICENSE).
