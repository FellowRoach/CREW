# Public API reference

This page documents the stable, project-facing classes in the current
Resource-first architecture. Internal reflection, projection, editor, and
query implementation classes are intentionally omitted unless they are needed
to compose a public service.

All public classes use the `CREW` prefix. Results that can fail return
`CREWOperationResult` or `CREWProjectionQueryResult`; inspect diagnostics
before consuming their values.

## Composition overview

```text
Resource script + .tres/.res files
        │
        ▼
CREWDefinitionSource
        │
        ├── CREWResourceRepository → CREWResourceCollection → projection result
        │
        └── CREWContentCatalogBuilder → CREWContentCatalog
                                      → CREWContentLibrary
                                      → repository/query results
```

The normal workflow is read-only. Native Godot Inspector editing remains the
single-resource authoring workflow. The content patch resolver creates an
in-memory view and does not save or modify authored Resources.

## Metadata classes

### `CREWDefinitionMetadata`

Optional metadata returned by a Resource script's static
`crew_metadata()` method. It supplements Godot declarations and must not
duplicate their types, defaults, or structure.

Properties and methods:

| Member | Description |
| --- | --- |
| `default_collection_key: StringName` | Logical collection key resolved by project configuration; empty means use the caller's default source. |
| `properties: Dictionary` | Sparse mapping of property names to `CREWPropertyMetadata`. |
| `create(values)` | Static factory from a property-to-metadata dictionary. |
| `set_property(name, metadata)` | Adds or replaces one property's metadata. |
| `property(name)` / `has_property(name)` | Reads metadata for one declared property. |
| `default_collection(key)` | Fluent setter for the logical collection key. |
| `validate(declared_properties, require_identity)` | Returns typed metadata diagnostics. |

### `CREWPropertyMetadata`

Sparse semantics for one declared property.

Important properties include `is_identity`, `is_required`, `is_unique`,
`is_localized`, `relationship_target`, `patch_policy`,
`collection_item_property`, `validation_id`, `display_label`, and
`widget`.

Fluent methods include `identity()`, `required()`, `unique()`, `localized()`,
`relationship(target_type)`, `patchable()`, `replace_only()`, `immutable()`,
`collection_item_key(key_property)`, `validated_by(rule_id)`, `shown_as(label, control)`,
and no ordering directive; reflected declaration order is authoritative.

`unique()` is currently valid only on an explicit identity property because
that is the source-backed lookup index. CREW reports non-identity usage as a
metadata diagnostic. `required()` rejects null values; empty strings and empty
collections remain valid unless a consuming project adds a separate rule.

`relationship(target_type)` identifies a scalar relationship value that can be
resolved by the workbench with Enter. Nested Resource values already carry a
native Godot reference and can be opened directly, so they do not need this
metadata.

`collection_item_key(key_property)` describes the logical key of items inside
an Array or Dictionary. It does not write a physical index or alter the
serialized Resource.

`patch_policy` controls semantic patches:

| Policy | Meaning |
| --- | --- |
| `DEFAULT` | Patchable unless another source policy rejects the operation. |
| `PATCHABLE` | Explicitly allows patch operations. |
| `REPLACE_ONLY` | Allows only a root `set` operation. |
| `IMMUTABLE` | Rejects patch operations and authoring updates. |

## Source and repository classes

### `CREWDefinitionSource`

Base source contract. Sources expose `discover()` and `read(locator,
expected_revision)` plus capability-dependent `create`, `update`, `move`, and
`delete` operations.

Use a concrete source rather than subclassing it for ordinary files:

- `CREWResourceSource(root_path)` reads and writes `.tres`/`.res` files;
- `CREWMemoryResourceSource(resources)` holds non-persistent runtime Resources;
- `CREWResourceAvailabilitySource(base_source, evaluator, context)` exposes a
  filtered, read-only view;
- `CREWContentCatalogSource(catalog)` exposes a resolved catalog to queries.

`CREWResourceSource.discover_index()` returns a cached
`CREWResourceSourceIndex` for path-first browsing. Its entries contain a
locator, cheap index revision, UID, and script identity without retaining the
loaded Resource. The source checks the file set and cheap signatures before
reusing the index, and invalidates it after create, duplicate, update, move, or
delete operations. `read_page(source, offset, limit)` materializes one window;
the resulting source records still carry full revisions for safe authoring.
`read_indexed(locator, index_revision)` checks the cheap signature before
loading a record. `load_indexed_resource()` is available for transient index
ordering and does not claim an authoring revision. `find_by_uid(uid)` resolves
one Godot UID, while `find_by_identity(script, property, value)` builds and
reuses an in-memory lookup for each requested explicit-identity value. A
missing or stale identity never falls back to another cached value; source
invalidation clears both the path index and identity lookups.

### `CREWResourceRepository`

Explicit composition root. It is not an autoload and does not read
`ProjectSettings`.

| Method | Result |
| --- | --- |
| `from_resource_folder(root_path, library_roots, function_registry, loading_policy)` | Repository over a configured Resource folder. |
| `from_project_configuration(configuration, function_registry)` | Repository using the project-owned configuration Resource. |
| `from_catalog(catalog, function_registry)` | Repository over a resolved in-memory content catalog. |
| `collection(resource_script, source_root)` | Typed `CREWResourceCollection` query facade. |
| `invalidate_sources(root_path, script_filter)` | Invalidates repository-scoped Resource sources after external changes. |
| `cached_source_count()` | Reports the number of cached folder/filter sources for diagnostics. |

`from_project_configuration()` passes the configuration's
`resource_loading_mode` to the repository. `CREWResourceLoadingPolicy` has
`AUTO`, `EAGER`, and `INDEXED` modes, plus `auto()`, `eager()`, and `indexed()`
constructors. `AUTO` uses the in-memory index at 128 or more entries;
`EAGER` always uses full discovery; `INDEXED` requests indexed paging even for
small collections. No mode writes a cache file.

`library_roots` maps logical metadata keys such as `&"items"` to physical
project-owned folders. An explicit `source_root` overrides that mapping.

### `CREWResourceCollection`

Immutable-style fluent query facade. Each query method returns a copied
collection with the additional intent.

| Method | Description |
| --- | --- |
| `where(expression)` | Adds a canonical `CREWQueryExpression` predicate. |
| `where_column(property)` | Starts a fluent predicate for one top-level Resource property, such as `.where_column(&"cost").less_than(100)`. |
| `where_property(property, path)` | Starts a fluent predicate for a nested Resource property. |
| `where_localized(property, text, translator_function)` | Filters through a registered localization function. |
| `project(columns)` | Selects reflected columns. |
| `order_by(property, descending)` | Orders projected rows. |
| `with_loading_policy(policy)` | Overrides the repository's loading policy for this immutable-style collection. |
| `page(index, size)` | Applies page-sized offset and limit; simple unfiltered Resource-source pages use the selected loading policy. |
| `limit(row_limit)` / `offset(row_offset)` | Applies explicit paging controls. |
| `find_by_id(value)` | Looks up rows through the Resource type's explicit identity metadata; Resource sources use their cached identity lookup. |
| `all()` | Executes and returns `CREWProjectionQueryResult`. |
| `first()` | Executes with a one-row limit. |
| `count()` | Executes and returns the total matching row count. |
| `count_result()` | Returns diagnostics and total count without rows. |
| `execute()` | Executes the composed query. |

Expressions are created through `CREWExpr`, for example:

```gdscript
var result := repository.collection(ItemDefinition) \
	.where(CREWExpr.column(&"cost").less_than(100.0)) \
	.order_by(&"display_name") \
	.page(0, 25) \
	.all()
```

For common Resource predicates, the collection offers equivalent shortcuts:

```gdscript
var result := repository.collection(ItemDefinition) \
	.where_column(&"cost").less_than(100.0) \
	.where_column(&"display_name").contains("sword") \
	.all()
```

`where_column()` and `where_property()` return the collection after the
predicate method is called, so multiple calls are combined with `AND`, just
like repeated `where()` calls. Use `where(CREWExpr.or_(...))` when explicit
OR grouping is required. Other shortcuts should be added only when they
remove repeated, stable patterns without hiding query semantics.

`find_by_id()` does not infer that a property named `id` is an identity. The
Resource script must declare identity metadata. Identity also does not imply
uniqueness; when `.unique()` is not declared, multiple matching rows may be
returned.

### `CREWProjectionQueryResult`

Read-only query result containing `columns`, `rows`, `total_count`, and
`diagnostics`.

Convenience methods:

- `is_successful()`;
- `first_row()`;
- `resources()` for source-backed Resource instances.

Each `CREWTabularRow` exposes `row_key`, `source_record`, `values`,
`get_value(property_name)`, and `has_value(property_name)`.

## Content library classes

### `CREWContentCatalogBuilder`

Builds a catalog from any discoverable source.

```gdscript
var result := CREWContentCatalogBuilder.new().build(
	resource_source,
	{ItemDefinition.resource_path: &"items"},
)
```

The builder requires exactly one explicit identity metadata property and
rejects empty, unsupported, or duplicate IDs. `collection_key_overrides` may
use the Resource script path or reflected type name as its key.

### `CREWContentCatalog` and `CREWContentCatalogEntry`

`CREWContentCatalog.entries` contains entries with:

- `content_id` — explicit stable ID;
- `collection_key` — logical collection selector;
- `declared_script` — authoritative Resource script;
- `locator` and `revision` — source provenance;
- `resource` — the authored or resolved Resource;
- `provenance` — patch operation labels on resolved entries.

Use `find(content_id, collection_key, resource_type)` for one entry or
`find_matches(...)` when handling ambiguity explicitly.

### `CREWContentPackage` and `CREWJsonContentPackageSource`

A package has `package_id`, `priority`, `patches`, and `source_label`.
`CREWJsonContentPackageSource(json_text, json_path)` loads one package from
memory or a file. JSON is only a data adapter: it cannot load scripts, call
methods, or execute mod code.

The accepted shape is:

```json
{
  "mod_id": "balance_mod",
  "priority": 10,
  "patches": [
    {
      "target": {"collection": "items", "id": "sword"},
      "operations": [
        {"op": "set", "path": "cost", "value": 15}
      ]
    }
  ]
}
```

### `CREWContentPatch`, `CREWContentPatchTarget`, and
`CREWContentPatchOperation`

Patch targets require an `id` and may include `collection` and `resource_type`
to disambiguate duplicate IDs across collections or scripts.

Operation paths use colon-separated segments such as `stats:damage` or
`tags:0`. The supported operations are:

| Operation | Behavior |
| --- | --- |
| `set` | Sets a Resource property, dictionary key, or array element. |
| `unset` | Clears a nullable Resource property or removes a dictionary key. |
| `merge` | Deeply replaces/merges dictionary keys at the target path. |
| `insert` | Inserts a value into an array, using optional `index`. |
| `remove` | Removes an array element or dictionary key. |
| `custom` | Dispatches an explicitly registered game-owned handler by `kind`. |

Operations are checked against reflected property declarations and patch
policies before mutation. A custom operation is checked by its handler.

### `CREWContentPatchResolver`

`resolve(catalog, packages)` returns a new catalog view. Dependencies are
validated and applied before `priority`; independent packages use ascending
`priority`, then `package_id`. The resolver deep-duplicates Resources, records
provenance, reports missing/ambiguous/type/policy errors, and never calls
`ResourceSaver`.

`last_report` is a `CREWContentPatchResolutionReport` for the most recent
resolution attempt. It includes the ordered package IDs, applied-operation
count, and typed `CREWContentPatchConflict` entries with package, patch,
operation, path, and diagnostic code details.

`CREWContentPackage.dependencies` and `.conflicts` are explicit package IDs.
The JSON adapter accepts `dependencies` (or `requires`) and `conflicts` arrays.

### `CREWContentPatchHandler`, `CREWContentPatchHandlerRegistry`, and
`CREWContentPatchContext`

Use these types when a patch needs game knowledge, such as rebuilding an
`AtlasTexture` or validating a mod-specific asset reference.

| Type/member | Description |
| --- | --- |
| `CREWContentPatchHandler.can_handle(entry, operation)` | Opts into a custom operation kind. |
| `CREWContentPatchHandler.apply(entry, operation, context)` | Applies the operation to the already duplicated catalog entry. |
| `CREWContentPatchHandlerRegistry.register(handler)` | Adds a handler to the explicit resolver allow-list. |
| `CREWContentPatchContext.new(mod_root, loader, data)` | Supplies a relative asset root, optional loader callback, and game context data. |
| `context.resolve_path(path)` | Resolves a safe package-relative or direct Godot path. |
| `context.resolve_resource(path, expected_class)` | Loads and validates a Resource through the injected/default loader. |

The package may contain `{"op": "custom", "kind": "replace_icon"}` but it
cannot select or load a handler. The game registers the handler and decides
which package and asset root are trusted.

### `CREWContentLibrary`

Game-owned facade over authored and resolved catalogs.

| Method | Description |
| --- | --- |
| `apply_packages(packages, handler_registry, context)` | Resolves packages over the authored catalog, optionally using explicit game-owned handlers. |
| `catalog()` | Returns the current resolved catalog. |
| `authored_catalog()` | Returns the unmodified base catalog. |
| `repository()` | Creates a normal fluent repository over the resolved view. |
| `find(id, collection, resource_type)` | Finds an entry in the resolved view. |

`from_manifest(manifest, function_registry)` reconstructs a library from an
explicit `CREWContentLibraryManifest`. It returns a structured operation result
and does not load files or select a lifecycle by itself.

### `CREWContentLibraryManifest`

A manifest is a derived native `Resource` index. It stores stable IDs,
collection keys, source provenance, revisions, patch provenance, declared
scripts, and references to the ordinary Resources in the catalog.

Use `CREWContentLibraryManifestBuilder.build(catalog, library_id,
source_label)` to create one deterministically. Use
`CREWContentLibraryManifestStore.save(manifest, path)` and
`CREWContentLibraryManifestStore.load(path)` at an explicit storage/build
boundary. `manifest.to_catalog()` validates the entries and creates a normal
`CREWContentCatalog` for querying.

The project may keep this facade in an autoload, construct it per game mode,
or create it on demand. CREW does not select that lifecycle.

## Diagnostics and mutation boundaries

`CREWDiagnostics` contains structured `CREWQueryDiagnostic` entries. Use
`has_errors()`, `first_error()`, `error_count()`, and `print_to_debug()` when
handling a result. `CREWOperationResult.value` is valid only after checking
diagnostics.

The source authoring service remains separate from repository reads. Native
Inspector changes use Godot's undo, save, and persistence behavior. Preview
tickets and commits are reserved for explicit create, move, delete, and future
bulk/patch workflows.

### `CREWResourceAuthoringService`

The authoring service is the explicit file-mutation boundary for editor tools,
MCP, and other injected integrations. It is not used for ordinary Inspector
editing.

`preview_update_property(record, property_name, value)` validates the reflected
property type and patch policy, creates a deep-duplicated candidate Resource,
and returns a one-use revision-aware preview ticket. `update_property(...)`
conveniently previews and commits that ticket. The service also provides
preview/commit operations for create, duplicate, move, and delete.

Use this boundary when a tool must deliberately write a file or perform a
bulk operation. Use the native Inspector when a developer is editing one
Resource interactively, so Godot remains responsible for the editor control,
undo/redo stack, and persistence. A failed or stale commit returns structured
diagnostics rather than silently overwriting the newer source.

## Stability note

The classes documented here are the current public foundation. Package
dependencies/signatures, editor package controls, and MCP protocol hosting are
not yet public contracts and should not be built against as if they were
implemented.
