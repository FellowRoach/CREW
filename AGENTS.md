# CREW Agent Guide

CREW is a resource-first game-content workbench. The authoritative structural
schema is a project-owned Godot custom Resource script. `.tres` and `.res`
instances are ordinary project files that the game can load normally.

## Source of truth

- `docs/architecture/core.md` defines dependency direction and lifecycle rules.
- `docs/architecture/glossary.md` defines public concepts and their state.
- `docs/architecture/mermaid-diagram.md` is the dependency map.
- `docs/development-roadmap.md` records active delivery work.

If implementation and these documents disagree, update the architecture only
when the task explicitly changes the product direction. Do not reintroduce the
old database, save, migration, Direct Content, or Managed Content product
surface.

## Product boundary

CREW provides inspection, projection, querying, validation, relationship and
asset-reference assistance, and bulk authoring ergonomics over ordinary Godot
Resources. It does not own game saves, save slots, migrations, checkpointing,
runtime hydration, executable mod loading, runtime code interception, UI
patching, or TranslationServer behavior.

The default plugin must work without an autoload, runtime service, database,
migration, package, patch, or MCP integration.

The runtime convenience layer is opt-in by construction: a game may create a
repository or collection with injected services, but CREW must never install a
global singleton. Authored definitions, runtime progress, and derived gameplay
availability are separate concerns. CREW may provide read/projection building
blocks; the game owns progress rules, save data, and availability decisions.

## Dependency direction

```text
metadata core
    ← reflection and source contracts
    ← Resource/CFG source adapters
    ← projections, query services, validation
    ← editor workbench
    ← optional packages, patches, catalog, models, MCP
```

- The metadata core contains only typed value types, Resources, enums,
  builders, reflection-independent validation, and structured results.
- Metadata core must not import storage, query execution, editor, runtime,
  packages, models, or MCP.
- Queries operate on tabular projection contracts, never physical Resource or
  database paths.
- Direct `ResourceLoader`, `ResourceSaver`, and `FileAccess`
  operations belong in source/storage adapters and composition infrastructure.
- ProjectSettings is read only by configuration/composition code.
- Editor and MCP use the same application/source services. MCP must not create a
  second execution implementation.
- Use constructor injection for stable dependencies.

## Resource definitions and metadata

Godot declarations are authoritative: property name, Variant type, native
Resource type, declared script, default value, property hint, hint string,
usage flags, and available export documentation/grouping. Never infer identity,
localization, assets, collection keys, or relationships from names or values.

`CREWPropertyMetadata` is sparse typed semantics. Inline metadata is supplied by
`static func crew_metadata() -> CREWDefinitionMetadata`; sidecars may provide
the same value for scripts that cannot be edited. Metadata must not duplicate or
override declared type, default, or structure. Every metadata key must match a
declared property, and invalid/stale metadata returns diagnostics.

`CREWDefinitionMetadata.default_collection_key` is the one permitted
definition-level default for collection placement. It is a logical key, never a
physical path. Project configuration may map that key to a `res://` folder.
Explicit caller paths take precedence, an explicitly configured logical key is
resolved second, and an unresolved key returns a diagnostic rather than
silently scanning `res://` or `user://`.

`CREWPropertyDescriptor` and generated columns are derived descriptions, not
another authored schema. Query models are descriptive data and are immutable
after construction; builders reject mutation after `build()`.

## Sources and mutations

Sources expose explicit discover/read/create/update/move/delete/watch
capabilities. A simple workspace does not require an identity property; the
source locator is its internal row key. Packages, patches, and runtime catalogs
require explicit stable identity and report why they are unavailable otherwise.

The repository/collection facade is a composition API over these source and
projection contracts. It may discover ordinary Resources and evaluate the
canonical `CREWExpr` model, but it must not become an Active Record, mutate a
Resource during reads, or hide source diagnostics. Runtime state should be an
in-memory or game-owned source and must not overwrite authored `.tres` files.
An availability source may filter authored definitions with a project-owned
evaluator, but milestone, counter, quest, and save semantics remain outside
CREW core.

Resource mutations require an explicit target path and source capability.
Preview/commit tickets, revisions/fingerprints, stale-plan checks, structured
diagnostics, and mutation history are mandatory for destructive or bulk editor
operations. Do not claim multi-file atomicity unless the source provides it.

## Editor flow

The default navigation is:

```text
Sources → Resource types → Resource definitions
```

The simplest flow is: define a Resource script, optionally add typed metadata,
choose a folder, create/edit/query instances, and load them from game code.
Editor Controls and scenes are validated by headless parsing and focused manual
checks until a dedicated frontend harness exists.

## Optional features

Feature IDs are registered with explicit dependencies in one version-controlled
project configuration Resource at `res://.crew/project_configuration.tres`,
referenced by one Project Settings key. Core features are
`core.workbench`, `core.query`, and `source.resource`. Optional features are
`runtime.catalog`, `content.patching`, `content.packages`, and
`integration.mcp`.

Optional features must not be preloaded unconditionally or make the default
plugin fail when their integration is unavailable.

## Change protocol

- Inspect `git status` before editing and preserve unrelated changes.
- Keep one architectural boundary per change.
- Add focused tests at the changed boundary.
- Prefer one focused behavioral check plus parser/package smoke validation for a
  narrow slice. Do not grow a redundant automated suite for every fluent
  forwarding method; use manual editor/runtime verification for interaction,
  layout, native Inspector behavior, and filesystem timing.
- Use typed domain classes for stable concepts; use Dictionary only at dynamic
  serialization/import/external-data boundaries.
- Globally registered classes use the `CREW` prefix.
- Update glossary state when a concept moves from Planned to Scaffolded,
  Implemented, Tested, or Verified.
- Prefer deleting obsolete implementation after the replacement slice is
  working; do not keep large legacy copies in the shipped addon.
- Do not commit, tag, push, or publish unless explicitly requested.

## Validation

Godot tests run in headless mode when a changed contract needs behavioral
coverage. For narrow editor or API changes, prefer the smallest applicable
command and manual verification; run the full suite only for cross-cutting
changes or before a milestone handoff. The full command is:

```sh
godot --headless --path . \
  -s addons/gdUnit4/bin/GdUnitCmdTool.gd \
  --ignoreHeadlessMode -a res://tests
```

Also run `./scripts/validate-addon-package.sh` and
`./scripts/validate-exported-runtime.sh` when their fixtures match the current
architecture. Report baseline failures and missing environment dependencies
precisely; never hide them.
