# CREW development roadmap

CREW is delivered in vertical slices. The smallest useful workflow is:

1. Define a custom Resource script.
2. Optionally return typed sparse metadata.
3. Configure a content folder.
4. Create, inspect, edit, save, and query Resource instances.
5. Load the same files normally from game code.

## Completed foundation

- Godot 4.7-compatible typed metadata builders and validation diagnostics.
- Reflection into property and definition descriptors.
- Recursive `.tres`/`.res` Resource discovery and source records.
- Explicit source capabilities, creation paths, and stale-write fingerprints.
- Generated tabular projections and source-independent SELECT ergonomics.
- Explicit `CREWResourceRepository`/`CREWResourceCollection` read facade with
  logical collection-key resolution and source-backed results.
- Feature registry and one project configuration Resource for feature and
  runtime composition values.
- Native Project Settings integration for the shared Resource content folder,
  with compatibility fallback for the former Resource field.
- Native Editor Settings integration for per-developer workbench navigation
  and shortcut preferences.
- Default plugin composition with no CREW autoload or runtime database.
- Debounced editor-only Resource folder watcher scoped to the configured
  source root; the Resource source itself remains free of editor dependencies.
- Path-first Resource source index with bounded header reads, cheap signatures,
  UIDs, script identity, and page-scoped materialization.
- Shared `AUTO`/`EAGER`/`INDEXED` Resource loading policy for the workbench and
  runtime collection facade, without physical cache files or property indexes.
- Typed WHERE editor copy/layout actions and fluent collection shortcuts for
  top-level and nested Resource predicates.
- Hybrid large-folder workbench loading: indexed type counts, page-scoped
  browsing, identity-order planning, and eager fallback for predicates or
  unsupported ordering.
- Reusable in-memory Resource source indexes with cheap external-change
  detection, mutation invalidation, UID lookup, and cached explicit-identity
  lookup through `CREWResourceCollection.find_by_id()`.
- Incremental editor index builds that keep the last completed table visible,
  report indexing progress in the workbench, and install a candidate index only
  after its complete scan succeeds.
- Row-level metadata policy validation for required values and duplicate
  indexed identities, with tooltip policy details, cell feedback, and deferred
  uniqueness status while an indexed page is incomplete.
- Relationship Enter navigation for nested Resource references and scalar
  identity references declared with `relationship(TargetClass)` without
  changing the active spreadsheet.
- Repository Resource benchmark harness with light/heavy datasets and smoke,
  standard, full, and custom-size profiles.
- Restored developer-facing editor shell with menu, document tabs, Resources
  workbench, and Logs surface.
- Preserved base canonical-expression/query coverage alongside Resource source
  tests; database/storage-topic tests remain out of the Resource-first suite.
- Removed the unreachable database catalog, table-storage, binding/planning,
  result-materialization, and transaction pipeline. The canonical expression,
  SQL/fluent/graph description, Resource repository, and Resource projection
  APIs remain the supported query surface.

## Active sequence

### Resource workbench

The accessible Resource workbench now has a first-run source setup, a
type-first typed projection browser, conditional in-memory filtering, sorting,
explicit table pagination, declaration/metadata inspection, capability-aware
controls, and diagnostic/stale/empty states. Resource property editing is
delegated to Godot's native Inspector; the workbench detects native edits,
refreshes the table from the live Resource, and does not require a second
commit step or Ctrl+S for ordinary Resource authoring. Godot saves the
Inspector change and reports it in the Output panel. Preview
and commit tickets remain available behind the authoring service for the future
patching tab, bulk operations, and external integrations. The UX/UI phases are tracked in
[`ux-ui-execution-plan.md`](./ux-ui-execution-plan.md).

The current Resources surface keeps its space for type navigation, the inline
typed WHERE editor, the table, and pagination. Generic diagnostics and source
read/write badges are not shown there; detailed diagnostics belong in Logs or
the operation that produced them. Large folders use the path-first index for
type counts and page windows. WHERE predicates and unsupported ordering trigger
complete projection materialization before evaluation so the table never
returns an incomplete filtered result.

The remaining workbench hardening is manual verification of external edits,
watcher timing, and Inspector refresh behavior. The editor's incremental index
path is intentionally a main-thread, frame-budgeted scan. A worker-backed path
is a later scalability experiment, not part of the MVP, because Godot's
ResourceLoader and editor objects have thread-affinity constraints.

Selecting a table cell already calls Godot's `EditorInterface.inspect_object()`
with the matching property so the native Inspector can reveal and select it.
Enter on a relationship column can additionally resolve a nested Resource or a
scalar identity through the declared target class and open that Resource in
the native Inspector without switching the active table. Missing or ambiguous
targets are reported as workbench status. Required-null and duplicate indexed
identity problems are shown in the table; uniqueness remains explicitly
deferred while only an indexed page is materialized. Small indexed collections
with unique metadata are materialized automatically so their feedback remains
exact without imposing that cost on large folders.
Directly focusing the Inspector's private editor widget is not part of the
stable plugin contract. CREW has a guarded best-effort bridge for Enter:
after Godot creates the native Inspector property editor, it locates the live
`EditorProperty` by its own declared property name and focuses an existing
child control. If the editor is still rebuilding or its internal shape is not
discoverable, CREW falls back to focusing the Inspector container. It never
simulates Tab and never creates or replaces an `EditorProperty`. Dynamic
Inspector plugins, groups, arrays, subresources, and reordered/hidden
properties can still limit this behavior, so the bridge requires manual editor
verification across representative property types. It remains a convenience,
not a stable private-widget API.

### Query integration

The first Resource repository slice is now scaffolded. It supports explicit
construction, `where`, `project`, `order_by`, `page`, `limit`, `offset`,
`all`, `first`, and `count` over ordinary Resource instances. Continue by
adding only the ergonomics proven useful in game code; do not turn it into a
mandatory model, singleton, or persistence layer.

The collection also provides `where_column()` and `where_property()` helpers
for common typed predicates. The recommended runtime composition is one
game-owned repository/facade with separate domain libraries; larger projects
should inject those libraries into systems rather than making every system
depend on a global service.

Simple unfiltered `CREWResourceCollection.page()` reads over a
`CREWResourceSource` use the shared loading policy and reuse the source's
in-memory index while its cheap file signatures remain current. `AUTO` selects
indexed paging at the editor/runtime threshold of 128 entries, `EAGER` forces
complete discovery, and `INDEXED` requests indexed paging for any collection.
Source mutations invalidate the index, and external file changes trigger a
rebuild on the next indexed operation. `find_by_id()` uses a cached explicit
identity lookup after its first scan. Predicates, property ordering, memory
sources, catalogs, and incomplete script metadata retain the eager path so the
result remains exact. No physical cache or property-level index is part of
this slice.

Keep SQL, fluent, and graph frontends as descriptive translations into the
canonical query model, then execute Resource reads through projections and the
repository/collection facade. Resource create/update/move/delete remains an
explicit `CREWResourceAuthoringService` concern with source capabilities and
stale-write protection; do not recreate the removed database planner or
transaction pipeline.

### Optional definition features

Keep metadata sparse and typed. Identity, localization, patch policy,
validation, and relationship assistance should continue to derive from
declared Resource properties rather than from a second schema. The runtime
catalog remains opt-in and independent of direct Resource loading.

Gameplay unlocks are intentionally a domain-layer example rather than a core
feature: definitions and optional policies may be Resources, progress belongs
to the game, and availability is a derived projection that can reuse the same
query facade. No generic milestone/counter vocabulary is added to metadata
core yet.

### Packages and semantic patches

The first data-only catalog/package/patch slice is scaffolded. It builds a
stable-ID catalog from ordinary Resources, loads a narrow JSON package shape,
resolves deterministic `set`, `unset`, `merge`, `insert`, and `remove`
operations over deep-cloned Resources, reports target/type/policy diagnostics,
and carries field provenance into the queryable resolved view. An explicit
game-owned handler registry/context now provides the narrow escape hatch for
complex values such as composed textures without loading code from package
data. Persistent catalog export UI, package signatures, conflict reports, and
richer keyed collection operations remain backlog items. A manifest is an
optional derived index of a composed library, not a database, save file, or
replacement for authored Resources. Runtime mod discovery, trust policy, and
arbitrary UI patching remain game-owned or out of scope.

### Shared integrations and hardening

Expose bounded source-oriented MCP listing/query/identity operations plus
inspection and preview/commit operations through the same application services
as the editor. The facade is a supported agent integration, but the protocol
host remains external and is not instantiated by the default plugin. The
repository benchmark is the gate for any more elaborate large-collection
identity ordering or native extension work; no worker or C/Rust implementation
is justified by the current benchmark slice. Background indexing and private
Inspector-widget access remain backlog items.

### Documentation and distribution

Keep the VitePress guide aligned with implemented behavior. The documentation
must distinguish eager fluent runtime queries, hybrid editor pagination,
optional catalog/package services, and bounded MCP actions. Retire
duplicate execution plans after their active decisions are represented in the
architecture and roadmap documents.

## Removed direction

The product no longer develops database lifecycle management, save slots,
migrations, fixed content/save/settings roles, runtime hydration, checkpointing,
Direct/Managed Content setup, or a mandatory runtime service. The game owns
those responsibilities.
