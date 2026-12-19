# Indexing and performance

CREW supports two loading strategies. Eager discovery is the simplest choice
for small collections: it loads the matching Resources, projects them, and
lets Godot release temporary objects when the query finishes. Indexed paging
is useful when a folder is large, pages are navigated independently, or loading
each Resource also brings in expensive dependencies.

The workbench and runtime collection use the same loading policy. `AUTO` uses
the in-memory index at 128 or more entries and eager discovery below that
threshold. `EAGER` always materializes through `discover()`. `INDEXED` uses the
path-first index even for a small collection. The policy changes materialization
strategy only; it does not change query results or create a physical cache.
The editor workbench makes one narrow correctness exception: a small indexed
type with `.unique()` metadata is materialized so duplicate warnings can be
exact. Large indexed types keep page-scoped materialization and explicitly
defer that global check.

The repository includes a repeatable local benchmark for comparing these paths
on a project's target machines:

```sh
./scripts/run-resource-benchmark.sh smoke
./scripts/run-resource-benchmark.sh standard
./scripts/run-resource-benchmark.sh full
```

The `full` profile includes 50,000 light and heavy Resource cases. It reports
index construction/reuse, eager discovery, page reads, and cold/warm identity
lookup in JSON. The metric definitions and custom-size override are documented
in the repository file `scripts/benchmark/README.md`.

An indexed source is retained in memory by its `CREWResourceSource` instance.
Repeated page reads therefore reuse the header index. Before reuse, CREW
checks the source file set and cheap modification-time/size signatures. A
change rebuilds the index; source mutations invalidate it immediately. This
is an in-memory lifecycle optimization, not a persisted cache and not a
property-level index.

The project configuration Resource controls the default for the workbench and
repositories composed from it. A runtime collection can override that default
when a library has a known access pattern:

```gdscript
var result := repository.collection(ItemDefinition) \
	.with_loading_policy(CREWResourceLoadingPolicy.indexed()) \
	.page(0, 25) \
	.all()
```

For small collections, `AUTO` is the recommended default because eager loading
is simpler and avoids index bookkeeping. Use `INDEXED` when page-wise access is
intentional or Resource dependencies are expensive to deserialize. Use
`EAGER` when a caller wants the established full-discovery path explicitly.

## Editor workbench

The workbench indexes Resource paths, file signatures, UIDs, and script
identity first. It can then display a page while keeping the full count:

```text
index source folder
    → group entries by Resource script
    → load the requested page
    → project visible rows
```

The native Inspector still receives the factual Resource when a row is
selected. In the editor, page reads reuse Godot's ResourceLoader cache so the
workbench row and the native Inspector share the same Resource instance; this
is required for Inspector undo/redo and `Resource.changed` updates to reach the
table. Runtime reads keep the isolated cache mode. Index entries use a cheap
modification-time/length signature for navigation. A page read checks that
signature and then creates a full content revision for the returned source
records. The cheap signature is an invalidation hint, not a replacement for
the full revision used by authoring operations.

## When more data must be loaded

Filtering, duplicate detection, and arbitrary property ordering require actual
property values. Applying them only to the visible page would produce an
incorrect result, so the selected type is materialized before those operations
run. This is deliberate: correctness takes priority over a misleadingly fast
partial result.

The workbench keeps the path-first fast path for simple paging and falls back
to complete materialization for operations that need global knowledge. Default
identity ordering still loads each Resource transiently to obtain its identity
value before the requested page is read; this reduces retained memory but does
not avoid the initial deserialization work. A persisted catalog or manifest is
the future path for truly lazy identity ordering.

Explicit identity lookup is a separate fast path after its first use. The
source builds an in-memory identity-to-locator map for the requested Resource
script, property, and value, then reuses that value-specific result while the
source index remains current. This prevents a missing identity from reusing a
different identity's result:

```gdscript
var item := repository.collection(ItemDefinition).find_by_id(&"iron_sword")
if item.is_successful() and not item.rows.is_empty():
	var definition := item.first_row().source_record.resource as ItemDefinition
	print(definition.display_name)
```

The first lookup still materializes resources of that type to read their
identity values. Repeated lookups avoid that scan. This does not assume
identity uniqueness; declare `.unique()` when the domain requires one result.

## Runtime source example

Runtime code can opt into the same page-scoped source API:

```gdscript
var source := CREWResourceSource.new("res://content/items", ItemDefinition)
var indexed := source.discover_index()
if indexed.is_successful():
	var index := indexed.get_value() as CREWResourceSourceIndex
	var page := index.read_page(source, 0, 25)
	if page.is_successful():
		for record in page.get_value():
			var item := record.resource as ItemDefinition
			print(item.display_name)
```

Simple unfiltered `CREWResourceCollection.page()` reads over a
`CREWResourceSource` can use the same policy automatically. Predicates,
property ordering, memory sources, catalogs, and incomplete script metadata
retain their eager path so the result remains exact. `INDEXED` is therefore a
loading preference, not a promise that every query operation stays page-local.
This is an optimization of the source adapter, not a different data model.

## `.tres` and `.res`

Both formats are ordinary Godot Resources and both can be loaded by an
exported game when the files are included in the export.

- `.tres` is the text format. It is readable, diffable, convenient for source
  control, and usually the better authoring/modding format.
- `.res` is the binary format. It is compact, not human-readable, and useful
  for generated or prebuilt content where source readability is less important.

`.res` is not an editor-only or export-only format, and it is not a security
boundary. Export inclusion is controlled by Godot's export configuration and
resource references, not simply by the extension. CREW accepts both formats,
but its bounded header index is most effective for text `.tres` files. Binary
`.res` files or files whose script declaration is not available in the scanned
header safely fall back to eager discovery.
