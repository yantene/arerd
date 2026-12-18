# Arerd

[English](README.md) | [日本語](README.ja.md) | [Português (Brasil)](README.pt-BR.md) | **Español**

Esta es una traducción de README.md. El README en inglés es la versión de referencia y esta traducción puede quedar desactualizada; agradecemos las correcciones mediante pull request.

Arerd genera un diagrama entidad-relación de los modelos Active Record de una aplicación Rails en sintaxis Mermaid `erDiagram`.

## Requisitos

- Ruby >= 3.2
- Rails (`activerecord` y `railties`) >= 7.1, < 9
- Una base de datos con el esquema cargado

CI prueba Ruby 3.2, 3.3, 3.4 y 4.0 con Rails 7.1, 7.2, 8.0 y 8.1.

## Instalación

Agrega arerd al grupo de desarrollo:

```sh
bundle add arerd --group development
```

También puedes agregar esta línea a tu Gemfile:

```ruby
gem "arerd", group: :development
```

## Uso

Ambas rake tasks leen los modelos y las columnas e índices de la base de datos, y luego imprimen el resultado en STDOUT.

```sh
bin/rails db:erd:mermaid
```

Imprime la sintaxis Mermaid `erDiagram` sin formato adicional.

```sh
bin/rails db:erd:markdown
```

Imprime el mismo diagrama dentro de un bloque de código delimitado como `mermaid`. Se representa en GitHub, GitLab y muchos visores de Markdown. Consulta [Mermaid](https://mermaid.js.org/) o el [editor Mermaid Live](https://mermaid.live/).

## Ejemplo

Estos modelos generan el siguiente diagrama:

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

## Cómo leer el diagrama

Las etiquetas de entidad muestran el nombre de la clase y el nombre legible del modelo, como `User (User)` o `User (ユーザー)`. Las líneas de atributos muestran el tipo de Active Record, el nombre de la columna, las claves y el nombre legible del atributo con notas. Los tipos de Active Record desconocidos usan una forma compatible con Mermaid del tipo SQL; por ejemplo, `geometry(4326)` se convierte en `geometry_4326`. Los nombres de columna que Mermaid no acepta, como `full name`, `2fa` o los marcadores de clave `PK`, `FK` y `UK` (también seguidos de un carácter como `-` o `é`, como en `pk-x`), se muestran con nombres compatibles con Mermaid, como `full_name`, `_2fa` y `_PK` (con un sufijo como `_2` si otra columna ya tiene ese nombre), y la nota `column: full name` conserva el nombre de la columna.

| Clave o nota | Significado |
| --- | --- |
| `PK` | Clave primaria, incluidas todas las columnas de una clave primaria compuesta |
| `FK` | Clave foránea de un `belongs_to`, incluidas las claves foráneas compuestas |
| `UK` | Índice único exactamente sobre esa columna. Un índice parcial (`where:`) no cuenta, porque las filas fuera de su condición pueden repetir un valor, salvo que la condición sea solo `<columna> IS NOT NULL` |
| `nullable` | La columna permite NULL |
| `indexed` | La columna forma parte de un índice; se ignoran los índices de expresión |

Las claves pueden combinarse, por ejemplo, `PK, FK`.

Las líneas de relación tienen la forma `Left <cardinality> Right : "association / inverse"`. Una relación dibujada solo a partir de un `belongs_to` se etiqueta solo con el nombre del `belongs_to`, y un `has_and_belongs_to_many` sin pareja, solo con su propio nombre.

| Símbolo | Significado |
| --- | --- |
| Left `||` | Exactamente un padre obligatorio |
| Left `|o` | Cero o un padre opcional |
| Left `}o` | Cero o más, para `has_and_belongs_to_many` |
| Right `o{` | Cero o más hijos, para `has_many`, `has_and_belongs_to_many` o un `belongs_to` al que no apunta ningún `has_many` ni `has_one` |
| Right `o|` | Cero o un hijo, para `has_one` |

Las etiquetas escapan `"` como `#quot;`, `#` como `#35;`, `%` como `#37;`, `\` como `#92;`, `` ` `` como `#96;` y `~` como `#126;`, por lo que las etiquetas traducidas pueden contener cualquier carácter.

## Qué se incluye

- Arerd hace eager loading de la aplicación Rails e incluye todos los descendientes no abstractos de `ApplicationRecord`. Se omiten las clases abstractas, pero las asociaciones declaradas en ellas se dibujan para cada modelo que las hereda.
- Los modelos cuya tabla no existe, como un modelo cuya migración aún no se ha ejecutado, se omiten con una advertencia, junto con sus relaciones. El resto del diagrama se sigue generando.
- Single Table Inheritance produce una entidad por tabla, con el nombre de la clase base. Una subclase con tabla propia (`self.table_name = ...`) es una entidad aparte. Las asociaciones declaradas en una subclase se muestran desde la entidad de la clase base, donde las claves foráneas de sus `belongs_to` también se marcan como `FK`.
- Los modelos que no heredan de `ApplicationRecord`, como `ActiveStorage::Attachment`, `ActionText::RichText` y los modelos de Solid Queue, no son entidades. Se omiten las relaciones con ellos, incluidas `has_one_attached` y `has_rich_text`.
- Los IDs de modelos con namespace reemplazan `::` por `-`. Por ejemplo, `Admin::User` tiene el ID `Admin-User` y la etiqueta `Admin::User`. Los IDs siempre van entre comillas, así que los modelos con nombres de palabras clave de Mermaid, como `Style` o `End`, funcionan.
- Las entidades y relaciones se ordenan, por lo que la salida es estable entre ejecuciones.
- Cada relación se dibuja una sola vez. Un `has_many` o `has_one` la dibuja junto con su `belongs_to` inverso, que determina si el lado del padre es obligatorio.
- La inversa es la que resuelve Rails, mediante `inverse_of:` o automáticamente. Cuando Rails no puede encontrarla, como con `class_name:` y `foreign_key:` personalizados, scopes o autorreferencias, Arerd toma el `belongs_to` del otro modelo que usa la misma clave foránea y apunta de vuelta al modelo. Si coinciden varios, la asociación se omite con una advertencia; indica uno en `inverse_of:`. Un `inverse_of:` que nombra una asociación inexistente también se omite con una advertencia.
- Un `belongs_to` al que no apunta ningún `has_many` ni `has_one` se dibuja por sí solo. Como no se sabe cuántos hijos tiene un padre, el lado del hijo es cero o más (`o{`).
- Los dos lados de un `has_and_belongs_to_many` se emparejan por su tabla de unión y sus claves foráneas, y solo uno de ellos dibuja la relación. No se necesita `inverse_of:`. Un lado sin pareja la dibuja solo, igual que un lado cuya pareja está emparejada con otro lado de la misma tabla de unión (si coinciden varios, indica uno en `inverse_of:`).
- Se omiten `has_many :through` y `has_one :through` porque derivan de otras asociaciones.
- Un `belongs_to` polimórfico se dibuja desde cada `has_many ... as:` o `has_one ... as:` que apunta a él.
- El lado del padre es obligatorio (`||`) cuando Rails exige el `belongs_to` o cuando todas las columnas de su clave foránea son `NOT NULL`. De lo contrario, es opcional (`|o`). Arerd lee la validación de presencia que registra Rails y respeta `optional:`, el antiguo `required:` y `belongs_to_required_by_default`; una validación de presencia con `if:`, `unless:`, `on:`, `allow_nil:` o `allow_blank:` no cuenta. Una clave foránea `NOT NULL` hace obligatorio al padre incluso con `optional: true`, porque la base de datos rechaza una fila sin él. Para un `belongs_to` polimórfico, solo cuenta la validación.
- Las advertencias se envían a STDERR con el prefijo `[arerd]` e indican el modelo y la asociación.

Por ejemplo:

```text
[arerd] WarnParent#typo_children: skipped, inverse_of: :no_such_association does not name an association of WarnChild.
```

## Internacionalización (I18n)

Las etiquetas de entidad usan `Model.model_name.human`. Las etiquetas de atributo usan `Model.human_attribute_name`. Agrega las traducciones estándar `activerecord.models.*` y `activerecord.attributes.*.*` a tus archivos de locale. Los nombres de clase y columna permanecen junto a las etiquetas traducidas.

El locale activo es `I18n.default_locale` (`config.i18n.default_locale`) cuando se ejecuta la rake task. Arerd no tiene una opción de locale independiente.

```yaml
ja:
  activerecord:
    models:
      user: ユーザー
    attributes:
      user:
        name: 名前
```

Esto produce `"User"["User (ユーザー)"]` y `string name UK "名前 (indexed)"`.

## Mantener el diagrama actualizado en CI

Carga el esquema de la aplicación en su base de datos antes de generar el diagrama. En este ejemplo de GitHub Actions, usa el servicio de base de datos configurado para tu aplicación:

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

Vuelve a generarlo localmente con el mismo comando:

```sh
bin/rails db:erd:markdown > docs/erd.md
```

## Desarrollo

Ejecuta las pruebas y StandardRB con:

```sh
bundle exec rake
```

Para probar una versión de Rails:

```sh
BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle install && BUNDLE_GEMFILE=gemfiles/rails_7.1.gemfile bundle exec rake test
```

Los diagramas generados también se verifican con el parser real de Mermaid. Ejecuta `npm ci` una vez en `test/mermaid`; se necesita Node.js. Sin él, esa prueba se omite localmente. CI lo requiere.

## Licencia

MIT. Consulta [LICENSE](LICENSE).
