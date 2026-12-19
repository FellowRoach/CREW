# CREW Resource-first architecture

CREW is a workbench for Godot-authored game content. A custom Resource script
declares structure and types; `.tres` and `.res` files contain instances. The
workbench adds database-quality browsing, projection, query, validation, and
bulk-editing ergonomics without becoming the game's persistence layer.

## Default product

The default composition contains only:

- `core.workbench`;
- `core.query`;
- `source.resource`.

It requires no autoload, runtime service, database, migration, package, patch,
or MCP integration. A project can load the same Resources
directly with normal Godot APIs.

An opt-in repository/collection facade may be constructed by game or editor
code with injected sources and projection services. It is a convenience API,
not a global runtime service. It reads authored Resources and can query
in-memory projections, while the game remains responsible for runtime progress,
availability rules, save data, and persistence policy.

## Dependency direction

```text
metadata core
    ↓
reflection and source contracts
    ↓
Resource adapters
    ↓
tabular projections, query services, validation
    ↓
editor workbench and optional MCP adapter
```

The arrows describe dependency ownership: upper layers depend on contracts
below them, while the metadata core knows nothing about the workbench or
storage. Optional package, patch, catalog, and MCP features depend on
the core and are never imported by it.

## Repository layout

The addon mirrors those boundaries so a contributor can find a feature by its
role rather than by its historical implementation name:

```text
addons/crew/
├── core/                  # reusable runtime contracts and services
│   ├── common/            # diagnostics, identifiers, operation results
│   ├── configuration/     # composition and editor settings resources
│   ├── metadata/          # reflection, descriptors, and property catalogs
│   ├── projection/        # tabular projections and projection queries
│   ├── query/             # fluent, graph, SQL, and execution models
│   ├── sources/           # Resource and in-memory source adapters
│   ├── storage/           # tabular row records
│   └── validation/        # metadata policy validation
├── content/               # optional catalogs, packages, and patch layers
├── integrations/mcp/      # optional bounded MCP facade
└── editor/
    ├── shell/             # workspace host and document navigation
    ├── pages/             # Resources, Logs, Docs, and query-graph surfaces
    ├── shared/            # reusable editor controls, such as WHERE editing
    └── services/          # editor-only filesystem and composition services
```

`core/metadata/catalog` contains derived property/column catalog helpers;
`content/catalog` contains the optional runtime content catalog. The distinction
keeps the two meanings of “catalog” explicit. File paths are organized for
maintenance, while globally registered `CREW` class names and public behavior
remain unchanged.

## Metadata core

The stable core consists of `CREWDefinitionMetadata`,
`CREWPropertyMetadata`, `CREWPropertyDescriptor`,
`CREWDefinitionDescriptor`, typed builders, and structured validation results.

Reflection copies declared Godot information into derived descriptors:

```text
Resource script
  + property reflection
  + optional CREW metadata
      → CREWPropertyDescriptor
      → CREWTabularProjection
      → query/workbench services
```

Metadata is sparse. It can describe identity, requiredness, uniqueness,
localization, relationships, patch policy, collection item keys,
validation IDs, labels, and widgets. Missing metadata means an ordinary
property. Declaring identity also marks the property as required; uniqueness is
still opt-in. No semantic meaning is inferred from names, values, or paths.

Definition metadata may optionally declare a logical
`default_collection_key`. The key is portable semantic intent; project-owned
configuration maps it to a physical `res://` folder. Metadata never embeds a
project path, and an unresolved configured key is a diagnostic rather than a
fallback scan.

Inline metadata is a static `crew_metadata()` method on a project Resource
script. Sidecars are an adapter for third-party or otherwise unmodifiable
scripts; both forms resolve to the same typed metadata object.

The reflector caches derived descriptors by script path and invalidates them
when the source changes. Metadata keys must match current declarations. Invalid
types, incompatible policies, renamed properties, duplicate identities, and
recursive Resource graphs produce diagnostics rather than editor exceptions.

## Source contracts

`CREWDefinitionSource` exposes capabilities and structured operations:

```text
discover · read · create · update · move · delete · watch/rescan (when supported)
```

`CREWResourceSource` is the first adapter. It owns all ResourceLoader,
ResourceSaver, FileAccess, and path/revision concerns for `.tres` and `.res`.
It discovers recursively, groups instances by declared script, preserves
nested values and subresources through native Resource serialization, and uses
the source locator as an internal row key when no explicit identity exists.
It also exposes an optional path-first `CREWResourceSourceIndex`: indexing
reads bounded text headers and cheap file signatures without retaining
Resource instances, while `read_page()` materializes only the requested index
window. Full content fingerprints remain the authoritative revision used by
`read()` and mutation operations. The workbench consumes these windows for
large folders; the existing `discover()` contract remains the eager
compatibility path for the fluent collection and other consumers. The
`CREWResourceLoadingPolicy` composition value selects `AUTO`, `EAGER`, or
`INDEXED` behavior for the workbench and Resource collection facade. It is an
in-memory loading choice only: CREW does not write a physical cache or a
property-level index. A source instance reuses its index after cheap file-set
and signature checks, invalidates it after source mutations, and rebuilds it
after external edits. Explicit UID and identity lookup use the same index;
identity values are materialized once per requested script/property and held
only in the source instance's derived lookup map. Identity uniqueness remains
metadata policy rather than an assumption of the lookup API.
The editor builds a replacement index incrementally in bounded main-thread
steps, keeps the last completed projection visible during the build, and swaps
the candidate in only after completion. The status strip reports indexing
progress; this is deliberately not a background ResourceLoader thread.
Editor folder watching is provided by the editor-only
`CREWResourceFolderWatcher` composition service. It listens to Godot's
project-wide `EditorFileSystem` signal, debounces bursts, and requests a refresh
for the configured root only. The Resource source still owns recursive
discovery and does not claim a source-level watch capability; this keeps editor
filesystem concerns out of the source and runtime layers.

Every write may carry the last observed file fingerprint. A stale fingerprint
returns a structured conflict. Creation never invents a path from row values;
the caller supplies an explicit target.

## Projections and queries

`CREWTabularProjection` is generated from descriptors and source records. It
contains one row per Resource instance and exposes top-level reflected
properties as columns. Nested Resources, arrays, dictionaries, and other
complex values remain intact in row values and are inspected through a detail
surface when a cell is not appropriate. Embedded Resource types are component
schemas, not source-backed Resource types, unless they also have standalone
`.tres` or `.res` instances under the configured source root.

Queries consume projections, not physical paths. SELECT can project, filter,
sort, offset, and limit any tabular projection. Mutations are capability-driven:

- UPDATE requires a writable source and reflected property type compatibility;
- INSERT requires an explicit source and creation/path policy;
- DELETE requires preview and confirmation;
- MOVE/RENAME is a source operation;
- read-only sources return diagnostics.

`CREWResourceRepository` and `CREWResourceCollection` provide the first
ergonomic binding for ordinary Resource instances. They are explicitly
constructed, return projection results with source-backed Resource rows, and
reuse `CREWExpr` plus the projection query service. A repository reuses
folder/script-filter Resource sources for its own lifetime, and canonical
identity equality predicates may use the source identity lookup before
projection. External filesystem observers invalidate those sources explicitly;
the source layer remains independent of editor APIs. They do not create a
database, install an autoload, or persist runtime state.

`CREWMemoryResourceSource` is a non-persistent source for runtime state and
derived data. `CREWResourceAvailabilitySource` can filter another source with
a project-owned evaluator returning `bool` or a structured operation result.
These are infrastructure boundaries, not a generic unlock or save system.

### Catalogs, packages, and layered views

The optional content layer builds an in-memory `CREWContentCatalog` from a
normal definition source. Every catalog entry requires an explicit identity
property; a source locator remains provenance and is not promoted to a public
content ID. A logical collection key may come from definition metadata or an
explicit composition override.

`CREWContentPackage` contains ordered, data-only
`CREWContentPatch` operations. The JSON adapter is deliberately narrow: it
deserializes package data and never loads scripts, calls methods, or executes
mod code. `CREWContentPackageOrderer` validates package IDs, dependencies,
cycles, and conflicts; dependencies take precedence over priority, while
priority and package ID order independent packages deterministically.
`CREWContentPatchResolver` deep-duplicates each Resource, applies the ordered
packages, and returns a new catalog view with field-level provenance and a
typed conflict report. Original authored Resources are not mutated, and the
resolver never writes files.

When a value needs game knowledge rather than a direct typed assignment, the
game may pass an explicit `CREWContentPatchHandlerRegistry` and
`CREWContentPatchContext`. A handler can rebuild a composed asset or validate a
project-specific operation against the duplicated Resource. CREW never loads
handlers from package data, and the game remains responsible for package
trust, manifests, mounted asset roots, and lifecycle.

The resolved view is exposed to the same query pipeline through
`CREWContentCatalogSource`, `CREWResourceRepository.from_catalog()`, and the
optional `CREWContentLibrary` facade. This supports developer-owned runtime
libraries and mod-loading policies without
making CREW an autoload, save system, executable mod VM, or patcher of UI or
runtime code. `CREWContentLibraryManifest` is an optional derived Resource
artifact for persisting a catalog index and its Resource references; it is
loaded only when the game or an editor/build tool explicitly asks for it. It
does not replace authored files or choose a runtime lifecycle. Package
dependency ordering and signature policy remain separate composition concerns.

The existing canonical query model remains the place for SQL, fluent, and graph
translation. A query specification is descriptive data only: it contains no
storage sessions, file paths, controls, caches, or execution state.

## Configuration and composition

One version-controlled Resource at `res://.crew/project_configuration.tres`
selects feature IDs, loading policy, and logical library mappings. The Project
Settings key `crew/project_configuration` may point to another project-owned
configuration Resource. The physical Resource source folder is instead the
native Project Settings value `crew/content_folder`, shown under the CREW
section. It must be inside `res://`; an empty value means the editor must show
first-run setup and must not silently scan a fallback or `user://`.

Older configuration Resources may still contain `resource_source_root`. The
composition service uses it only as an in-memory compatibility fallback when
the new project setting has not been created. Only configuration/composition
code reads these ProjectSettings values. Editor-local shortcuts live in
EditorSettings and are never used as runtime configuration.

Dependencies are validated before optional services are created. Disabled or
unavailable features do not cause unconditional script preloads or parse/load
failures.

## Explicitly out of scope

The game owns save files, slots, migrations, runtime state hydration,
checkpoint policy, and game-specific persistence. Godot owns Resource loading,
runtime caching, and TranslationServer behavior. CREW does not load executable
mods, intercept runtime code, patch arbitrary UI, or replace translations.

Packages and semantic patches are optional data-only features. They may order
content deterministically and apply `set`, `unset`, `merge`, `insert`, and
`remove` operations against stable definition IDs. Explicit game-owned custom
handlers are an extension boundary for complex values; executable code loaded
from package data and arbitrary UI modification remain outside the product.

Unlocks and other gameplay availability are also outside metadata core. A game
may author definitions and unlock policies as Resources, keep player progress
in its own runtime source, and build an availability projection using the same
query/projection contracts. Gameplay-specific predicates such as milestone or
counter rules belong to that project or an optional domain package.
