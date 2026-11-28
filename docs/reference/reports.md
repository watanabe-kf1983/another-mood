# Reports

The **reports** file configures report output. It lives at `{project}/definition/reports.yaml` and is required — every project must have it. `mood init` and every blueprint produce a starter copy.

```yaml
# definition/reports.yaml
file_per:
  - erds.item
  - erds.item.entities.item
```

`file_per:` lists the **type IDs** whose nodes are split out as separate files. A node whose type is not listed expands inline instead; an empty list (or an omitted `file_per:`) inlines everything into a single `index.md`. See [Template — Split vs inline](template.md#split-vs-inline) for how a subtemplate chooses between the two, and [Type IDs](#type-ids) below for the values to list here.

## Type IDs

A **type ID** names a type in the schema — the value you list under `file_per:`. Two forms cover the usual list-and-detail layout:

- `X.item` — **each record** of a type (e.g. `members.item`): one detail page per record (`default/members/alice.md`).
- `X.item[]` — the **collection** of those records (e.g. `members.item[]`): one list page for the whole collection (`default/members.md`). It is the record form with `[]` appended — the array *of* `X.item`.

So a member list plus per-member detail pages is `file_per: [members.item[], members.item]`. Nesting extends the path one level per array — each task within a category is `categories.item.tasks.item`, and that task list is `categories.item.tasks.item[]`.

To find the exact values, read the database pages. `output/__db/__defs/entities/{entity}.md` shows each record type as a `Type:` heading and each array field's collection type in the attributes table; `output/__db/__defs/views/{view}.md` does the same for view shapes. Copy the value verbatim.

## Editions

A report can be published in more than one **edition** — body variants of the same report, built side by side. The two forms are mutually exclusive:

- **Form A** (the top-level `file_per` shown above): a single implicit edition named `default`, written under `default/`.
- **Form B** (an `editions:` map): one edition per entry, each written under its own `{edition}/` directory.

```yaml
# definition/reports.yaml — form B
editions:
  web:               # browse online: split into pages
    file_per:
      - erds.item
      - erds.item.entities.item
    vars:
      links: "on"
  print:             # read as one document: everything inlined
    file_per: []
    vars:
      links: "off"
```

Every edition renders the same data through the same templates. They differ in `file_per` (split granularity) and in `vars`.

### Per-edition values

`vars:` gives an edition values of its own, which a template reads back through [`build_info`](template.md#build_info) under `vars.<name>`:

```jinja2
{% if build_info("vars.links", "on") == "on" %}{{ erd | link }}{% else %}{{ erd | label }}{% endif %}
```

A value [injected](cli.md#injected-values-vars) under the same name wins in every edition.

## Output paths

A split page is written at its **anchor-derived path** under the edition's output directory (`default/` for a single-edition report): the directory follows the view the node came from and the filename is the record's `id` (so a record from the `erds` view lands at `default/erds/{id}.md`). See [Template — Output path](template.md#output-path).

## Schema

The schema is mirrored at [schemas/reports-schema.yaml](schemas/reports-schema.yaml) for direct reference.

Open `definition/reports.yaml` with this comment, and editors built on [yaml-language-server](https://github.com/redhat-developer/yaml-language-server) validate and complete it as you type:

```yaml
# yaml-language-server: $schema=https://watanabe-kf1983.github.io/another-mood/schemas/1/reports-schema.yaml
```
