# Schema

The **schema** is the file that declares the types of structured data the project handles. A subset of JSON Schema (draft 2020-12) is written into a single file at `{project}/definition/schema.yaml`. Content files are validated against this declaration, and data written as maps is converted into arrays by **normalization** (covered below).

```yaml
# definition/schema.yaml
type: object
additionalProperties: false
properties:
  users:
    type: object
    additionalProperties:
      type: object
      additionalProperties: false
      properties:
        name: { type: string }
        email: { type: string }
      required: [name]
  orders:
    type: array
    items:
      type: object
      additionalProperties: false
      properties:
        title: { type: string }
        customer: { type: string }
```

## Root constraints

The root of the schema file must satisfy:

- `type: object` is required.
- `properties` is required. Each entry declares one top-level key of the data. Every collection (the map and array patterns below), top-level or nested, is an **entity**: records of the same shape.
- `additionalProperties: false` is required (any undeclared top-level key becomes an error). The same pairing is required wherever `properties:` appears — see [Other constraints](#other-constraints).

A [map pattern](#map-pattern) (`additionalProperties: <schema>` without accompanying `properties`) is not allowed at the root level (the meta-schema rejects it).

A single fixed file. Splitting into multiple files or `$ref`-based references to external schemas is not supported.

## Three top-level patterns

For the type of each top-level key (one entry under `properties`), choose from the following three patterns. The first two produce an entity; the third produces a plain value.

### Map pattern

Pattern for writing same-shaped records as a **map** (key-value pairs). When the schema describes a collection of homogeneous entries, this pattern is almost always the first choice.

Write a **schema object** (not `false`) as the value of `additionalProperties`:

```yaml
users:
  type: object
  additionalProperties:                  # ← map-pattern signal
    type: object
    additionalProperties: false
    properties:
      name: { type: string }
      email: { type: string }
    required: [name]
```

On the content file side, write a map:

```yaml
# contents/users.yaml
users:
  tanaka:
    name: Tanaka Taro
    email: tanaka@example.com
  suzuki:
    name: Suzuki Hanako
```

At build time this is **normalized**: the map keys are promoted to each record's `id` field, and the result becomes an array:

```yaml
users:
  - id: tanaka
    name: Tanaka Taro
    email: tanaka@example.com
  - id: suzuki
    name: Suzuki Hanako
```

What views and templates reference is this normalized form.

**Nesting**: when an `additionalProperties` contains another `additionalProperties`, each level is recursively turned into an array.

```yaml
screens:
  type: object
  additionalProperties:
    type: object
    additionalProperties: false
    properties:
      title: { type: string }
      buttons:                           # nested map pattern
        type: object
        additionalProperties:
          type: object
          additionalProperties: false
          properties:
            label: { type: string }
```

**Non-object values**: when `additionalProperties` is something other than an object (e.g., `type: string`), each entry is normalized to `{ id: <key>, value: <value> }`.

### Array pattern

Pattern for an ordered sequence. Use `type: array` and write the element schema under `items`.

```yaml
tags:
  type: array
  items:
    type: object
    additionalProperties: false
    properties:
      name: { type: string }
```

On the content file side, write an array directly:

```yaml
tags:
  - name: important
  - name: draft
```

Nothing is normalized at this level: unlike the map pattern, **there is no implicit `id`**.

### Single-record pattern

Pattern for an object with predetermined keys and exactly one record (e.g., site settings). Enumerate the keys under `properties` rather than `additionalProperties`.

```yaml
site_config:
  type: object
  additionalProperties: false
  properties:
    title: { type: string }
    base_url: { type: string }
```

```yaml
site_config:
  title: My Site
  base_url: https://example.com
```

Nothing is normalized at this level. The value is a plain value rather than an entity: views cannot name it in `from:`. A collection inside it is an entity named by its dotted path (`site_config.items`).

## Supported keywords

A subset of JSON Schema draft 2020-12. Only the keywords listed below are accepted (unknown keywords are rejected uniformly by the meta-schema's `additionalProperties: false`).

### Structural keywords (involved in normalization)

Keywords this tool interprets to determine the shape of data and the normalization behavior:

| Keyword | Role |
|---|---|
| `type` | The value's type (one of `object`, `array`, `string`, `number`, `integer`, `boolean`). |
| `properties` | Enumerated keys of an object. |
| `additionalProperties` | Map-pattern signal, or `false`. |
| `items` | Schema for array elements. |

### Validation keywords

Keywords that express constraints on values. The tool does not interpret these; they are passed through to the jsonschema library:

- **Required fields**: `required`
- **Enumeration / constant**: `enum`, `const`
- **Numbers**: `minimum`, `maximum`, `exclusiveMinimum`, `exclusiveMaximum`, `multipleOf`
- **Strings**: `minLength`, `maxLength`, `pattern`
- **Arrays**: `minItems`, `maxItems`, `uniqueItems`

### Metadata keywords

Annotation keywords that do not affect validation or normalization:

- **Descriptions**: `title`, `description`
- **Examples**: `default`, `examples`
- **Lifecycle**: `deprecated`, `readOnly`, `writeOnly`

### Format

- `format` (e.g., `email`, `uri`). Retained as an annotation, but values are not validated against it.

### Entity references (x-ref)

`x-ref` declares that a property's value references a record in another entity. It is an Another Mood extension (hence the `x-` prefix, following the OpenAPI/JSON Schema convention for non-standard fields).

```yaml
albums:
  type: object
  additionalProperties:
    properties:
      artist_id:
        type: string
        x-ref:
          entity: artists         # omitted attribute = target's `.id` (map pattern only)
      curator:
        type: string
        x-ref:
          entity: users
          attribute: name         # explicit attribute reference
```

Fields:

- `entity` (required) — name of an entity reached from the root without crossing another collection (`users`, `site_config.items`).
- `attribute` (optional) — name of an attribute on the target entity. When omitted, the synthetic `.id` of a map-pattern target is referenced; the target must therefore use the [map pattern](#map-pattern). When the target uses the [array pattern](#array-pattern) (no implicit `id`), `attribute` is required.

Constraints:

- `x-ref` is only allowed on `type: string` properties.
- `entity` and `attribute` must refer to a target that exists in the catalog (otherwise the build fails).

At build time, every reference value in content data must point to an existing record in the target entity. Dangling references are reported as warnings: the build continues, with them listed at `output/__warnings/` (linked from `output/index.md`). Use [`mood build --strict`](cli.md#--strict) to fail the build on warnings.

The declared references appear in `output/__db/__defs/entities/<entity>.md` as a `references` column.

## Unsupported keywords

Keywords that exist in JSON Schema draft 2020-12 but are rejected by the meta-schema:

- **Core**: `$id`, `$schema`, `$ref`, `$defs`, `$anchor`, `$comment`, etc.
- **Composition and conditions**: `allOf`, `anyOf`, `oneOf`, `not`, `if` / `then` / `else`
- **Advanced applicators**: `patternProperties`, `prefixItems`, `contains`, `propertyNames`, `dependentSchemas`
- **Unevaluated**: `unevaluatedProperties`, `unevaluatedItems`
- **Other validation**: `minProperties`, `maxProperties`
- **Content**: `contentMediaType`, `contentEncoding`, `contentSchema`

## Other constraints

- `type` accepts a single string only. The array form such as `type: [string, "null"]` and the `null` type are not allowed.
- Property names under `properties` must be identifiers (Unicode letters, digits, underscores; no leading digit).

**Exclusivity**: within the same object, `properties` and `additionalProperties: <schema>` cannot be combined. When `properties` is present, `additionalProperties: false` is required (the meta-schema raises an error otherwise). The recommended style is to write `additionalProperties: false` on the line directly above each `properties:`.

**Completeness**: every `type: object` must either enumerate its keys (`properties` with `additionalProperties: false`) or be a map (`additionalProperties: <schema>`), and every `type: array` must declare `items`. A bare `type: object` is rejected — there is no free-form object in this language. Data with no fixed shape belongs in a `string` attribute.

## Tip: naming the schema in a content file

A content file can name the schema it follows in a comment on its first line. The path is relative to the content file:

```yaml
# yaml-language-server: $schema=../definition/schema.yaml
users:
  alice:
    name: Alice
```

Editors built on [yaml-language-server](https://github.com/redhat-developer/yaml-language-server) read the comment and validate and complete the file as you type; anyone else opening the file learns where its schema is. Another Mood ignores the comment, and it is optional.

This works because each content file is validated against the schema on its own. An editor checks the shape of one file only: references between records ([`x-ref`](#entity-references-x-ref)) are checked by `mood build`.

## Built-in schema: prose

Markdown files under `contents/` (`.md`, case-insensitive) are automatically normalized according to the **built-in prose schema**, without requiring a user-declared schema. One file = one record, all collected into the `prose` entity.

Record shape:

```yaml
prose:
  - id: "guides/ordering"              # relative path from contents_dir (without extension)
    title: "Ordering flow"             # text of the first H1 heading
    order_key: "guides/ordering"       # sort key for reading order (folder pre-order)
    depth: 3                           # heading depth in the folder outline
    headings:                          # each heading, as a link target
      - id: "placing-an-order"         # GitHub-compatible slug of the heading text
        title: "Placing an order"
        level: 2
    mime_type: text/markdown
    content: |
      # Ordering flow
      ...                             # the entire file (including the H1)
```

| Field | Value |
|---|---|
| `id` | Relative path from `contents_dir` (without extension). |
| `title` | Text of the first H1 heading. Omitted when there is no H1. |
| `order_key` | Sort key for reading order, derived from `id`: sorting records by this string yields folder pre-order (each folder's `index` first, then its subtree). |
| `depth` | Heading depth of the record in the folder outline, derived from `id`: the root `index` is 1, and a folder's `index` sits one level above its files. |
| `headings` | The content's headings, in order, each a link target — `id` (the GitHub-compatible slug of the heading text, deduplicated within the content), `title` (the heading text), and `level` (1–6). A link to a heading resolves against these; see [Anchor paths](template.md#anchor-paths). |
| `mime_type` | Media type of the content — `text/markdown` for prose. |
| `content` | The full Markdown source. To embed it, reference `content` from a template (e.g., `{{ content }}`); resolve its cross-references with [`relink`](template.md#relink). |

The Markdown source files stay untouched on disk, so they remain browsable and traversable directly on GitHub or in your IDE. In the parsed `content`, relative links to other prose documents and [assets](#built-in-schema-blob) are normalized to their `node:` form (`[t](other.md)` → `[t](node:/prose/<id>)`) so the [`relink`](template.md#relink) filter resolves them to working URLs; every other link is kept as written.

## Built-in schema: blob

Every file under `contents/` that is **not** YAML, JSON, or Markdown — images, PDFs, audio, spreadsheets — is an **opaque** file the tool does not interpret, automatically collected into the built-in **`blob`** entity, one record per file, without a user-declared schema.

An unknown extension is kept as a blob, not skipped; the only files not read at all are hidden ones (see [Source layout](cli.md#source-layout)).

Record shape:

```yaml
blob:
  - id: "covers/neon_after_rain.png"   # relative path from contents_dir, extension included
    mime_type: image/png               # derived from the extension
```

| Field | Value |
|---|---|
| `id` | Relative path from `contents_dir`, **extension included**. |
| `mime_type` | Media type derived from the file extension, or `application/octet-stream` when the extension is unknown. |

At build time every blob is copied verbatim to `blob/<id>` under each edition's output root — both the Markdown output and the rendered HTML.

`blob` records come from files only: writing a `blob` record by hand in a YAML file fails validation — the file itself defines the record, and a hand-written one would have no bytes behind it.

## Full schema-schema

Everything above is a prose explanation of the meta-schema (schema-schema). The strict specification is the YAML at [`./schemas/schema-schema.yaml`](./schemas/schema-schema.yaml).

Open `definition/schema.yaml` with this comment, and editors built on [yaml-language-server](https://github.com/redhat-developer/yaml-language-server) validate and complete it as you type:

```yaml
# yaml-language-server: $schema=https://watanabe-kf1983.github.io/another-mood/schemas/1/schema-schema.yaml
```

## Full content-schema

The built-in schema that defines the structure of the [prose](#built-in-schema-prose) and [blob](#built-in-schema-blob) entities. The canonical specification is the YAML at [`./schemas/content-schema.yaml`](./schemas/content-schema.yaml).
