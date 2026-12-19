# Runtime Resource usage

CREW is optional at runtime. Your game loads the same `.tres` and `.res`
files whether CREW is enabled in the editor or not.

| You need | Use |
| --- | --- |
| One known asset | Godot `load()` or `preload()` |
| Typed filtering, ordering, or paging | A game-owned `CREWResourceRepository` |
| Different domain APIs | Small injected libraries over one repository |
| Runtime progress or unlocks | A game-owned source and evaluator |

::: tip Recommended default
Start with ordinary `load()` calls for simple content. Add a repository when
the project genuinely benefits from repeated typed queries or page-scoped
loading. CREW does not install an autoload or database for you.
:::

## One-minute runtime query

CREW does not need to be installed as an autoload for runtime convenience.
Construct a repository where the game composes its content services:

```gdscript
var configuration := preload("res://.crew/project_configuration.tres")
var resources := CREWResourceRepository.from_project_configuration(configuration)
var result := resources.collection(ItemDefinition) \
	.where(CREWExpr.column(&"cost").less_than(100)) \
	.order_by(&"display_name") \
	.page(0, 20) \
	.all()

for item in result.resources():
	print(item.display_name)
```

This query still operates on ordinary Godot Resources. The repository chooses
a source and projection strategy; it does not change the Resource class or
create a second data format.

## Compose runtime access

### Option A: one game-owned content service

The recommended default is one game-owned content service that composes a
single repository and exposes separate, typed domain libraries. The service
may be an autoload in a small or medium project, but it belongs to the game,
not to the CREW plugin:

```gdscript
class_name GameContentService
extends Node

const CONFIG := preload("res://.crew/project_configuration.tres")

var repository: CREWResourceRepository
var items: ItemLibrary
var quests: QuestLibrary


func _ready() -> void:
	repository = CREWResourceRepository.from_project_configuration(CONFIG)
	items = ItemLibrary.new(repository)
	quests = QuestLibrary.new(repository)
```

Each library owns the queries for one domain rather than exposing one large
global query API:

```gdscript
class_name ItemLibrary
extends RefCounted

var _repository: CREWResourceRepository


func _init(repository: CREWResourceRepository) -> void:
	_repository = repository


func page(page_index: int, page_size: int = 25) -> CREWProjectionQueryResult:
	return _repository \
		.collection(ItemDefinition) \
		.page(page_index, page_size) \
		.all()


func affordable(max_cost: float) -> CREWProjectionQueryResult:
	return _repository \
		.collection(ItemDefinition) \
		.where_column(&"cost").less_than(max_cost) \
		.all()
```

Daily game code then uses the domain facade:

```gdscript
var page := GameContent.items.page(0)
var affordable := GameContent.items.affordable(100.0)
```

### Option B: dependency injection for larger projects

Pass only the required library into each system instead of making every system
depend on the global service:

```gdscript
func setup_shop(item_library: ItemLibrary) -> void:
	_item_library = item_library
```

This keeps the convenience of one composition point while preserving
dependency injection, test isolation, and clear domain boundaries. Separate
repositories are only needed when libraries use different sources or
lifecycles, such as authored Resources, runtime memory data, or a resolved
modded catalog.

::: warning Keep authored and runtime state separate
CREW can query an in-memory source, but it must not overwrite authored
Resources with player progress. The game owns saves, milestones, counters, and
availability rules.
:::

The `ItemDefinition` script may optionally return metadata with
`default_collection(&"items")`. The project mapping controls the physical
folder; an explicit `collection(ItemDefinition, "res://other/items")` path
overrides that default. An unresolved logical key produces a diagnostic and
does not fall back to scanning the project.

## Choose a loading policy

The repository is an execution-deferred query facade. It does not run source
discovery until the game asks for a result, and it does not save or mutate
Resources during reads. Most fluent queries use eager discovery because their
predicates and ordering require actual property values.

Simple unfiltered `page()` reads use the configured
`CREWResourceLoadingPolicy`:

- `AUTO` indexes collections with at least 128 entries;
- `EAGER` always discovers the full set;
- `INDEXED` requests the path-first in-memory index even for small sets.

The project configuration supplies the default policy to repositories created
with `from_project_configuration()`. A collection can override it without
changing the query:

```gdscript
var result := repository.collection(ItemDefinition) \
	.with_loading_policy(CREWResourceLoadingPolicy.indexed()) \
	.page(0, 25) \
	.all()
```

For a small set, `AUTO` is usually the best default. Use `INDEXED` when the
library is deliberately page-oriented or loading dependencies is expensive;
use `EAGER` when a caller needs explicit full discovery. A project may wrap the
facade in its own library service or autoload if that is useful for the game,
but that global lifecycle remains the project's decision.

Repository instances reuse Resource sources by normalized folder and script
filter. Repeated calls such as `repository.collection(ItemDefinition)` share
the source index and identity lookup state for that repository lifetime. The
cache is not global and is invalidated explicitly after source mutations or an
editor filesystem refresh. Call `repository.invalidate_sources(root_path)`
when an application-owned watcher reports an external change.

Simple identity equality is routed through the same lookup used by
`find_by_id()`:

```gdscript
var result := repository.collection(ItemDefinition) \
	.where_column(&"id").equals(&"flame_edge") \
	.page(0, 1) \
	.all()
```

The optimization applies only to a canonical identity-column equality.
Compound predicates, negation, transformations, and other properties retain
the normal projection path so query behavior remains exact.

## Explicit page-scoped loading

For explicit page-scoped loading, the source also exposes a path-first index.
This is useful for a library browser or a custom loader that wants to inspect a
large folder without retaining every Resource in memory:

```gdscript
var source := CREWResourceSource.new(
	"res://content/items",
	ItemDefinition,
)
var index_result := source.discover_index()
if index_result.is_successful():
	var index: CREWResourceSourceIndex = index_result.get_value()
	var page_size := 25
	for offset in range(0, index.size(), page_size):
		var page_result := index.read_page(source, offset, page_size)
		if not page_result.is_successful():
			break
		for record in page_result.get_value() as Array:
			var item := (record as CREWDefinitionSourceRecord).resource as ItemDefinition
			print(item.display_name)
```

`discover_index()` reads file headers, cheap file signatures, and UIDs but does
not deserialize the instances. `read_page()` loads only that window and checks
the indexed signature before returning it; the returned records still carry
full revisions for safe authoring operations. Predicates, property ordering,
memory sources, catalogs, and incomplete script metadata retain their eager
path so the result remains exact. The editor workbench uses `AUTO` by default
and falls back to complete materialization when filtering or ordering requires
property values. Its identity sort may still deserialize every entry
transiently to determine the order.

### What the editor does during a rebuild

When the editor must rebuild an index, it builds a candidate in small
frame-sized steps, keeps the previously displayed table intact, and shows an
`Indexing Resource definitions…` status until the candidate is complete. This
avoids replacing a usable view with an empty table during watcher refreshes.
The current implementation is intentionally incremental on the editor's main
thread; it does not load Resources from a worker thread.

## Measure before optimizing

The isolated benchmark harness can be run with
`./scripts/run-resource-benchmark.sh smoke`, `standard`, or `full`.
The `full` profile includes a 50,000-resource case and can take substantially
longer and use more disk space. `CREW_RESOURCE_BENCHMARK_COUNTS` overrides the
profile when a custom set is needed. The suite compares index build/reuse,
eager discovery, indexed pages, and cold/warm identity lookups for light
definitions and definitions containing an external texture plus nested Resource.
The measurements are diagnostic rather than performance guarantees; use them
to decide whether a project needs further optimization.

Both `.tres` and `.res` files are valid runtime Resources. `.tres` is text and
source-control friendly; `.res` is binary and compact, which is useful for
generated or prebuilt content. `.res` is fully loadable in exported games when
included by the export configuration. The current bounded text-header index
may not extract script identity from binary `.res` files, in which case CREW
uses eager discovery instead of presenting an incomplete indexed result.

## Runtime-only and availability projections

For runtime-only state, use `CREWMemoryResourceSource`. It is non-persistent
and can be queried through the same repository. To expose only currently
available definitions, wrap an authored source in
`CREWResourceAvailabilitySource` and provide a project-owned evaluator:

```gdscript
var available_source := CREWResourceAvailabilitySource.new(
	definition_source,
	func(item: Resource, progress: Variant) -> bool:
		return progress.has_milestone(item.unlock_milestone),
	player_progress,
)
var available_items := CREWResourceRepository.new(available_source) \
	.collection(ItemDefinition) \
	.all()
```

The evaluator may return a `bool` or a `CREWOperationResult` containing a
`bool`, allowing domain diagnostics without coupling CREW to milestone or
counter concepts. Runtime progress persistence remains the game's job.

### Localized filtering is explicit

Localized filtering is also injected rather than owned by CREW:

```gdscript
var functions := CREWQueryFunctionRegistry.new()
functions.register_function(
	&"crew_translate",
	func(arguments: Array) -> Variant: return TranslationServer.translate(String(arguments[0])),
	1,
	1,
	TYPE_STRING,
)
var localized := CREWResourceRepository.from_project_configuration(
	configuration,
	functions,
).collection(ItemDefinition).where_localized(&"display_name", "sword").all()
```

### Unlockable content

Unlockable content should keep authored definitions, unlock policies, and
player progress separate. The game can evaluate a policy such as a milestone
plus counter threshold into an availability projection and then use the same
`where`, ordering, and paging operations. Progress persistence and
game-specific predicates remain outside CREW.

## Optional content libraries and mod patches

When a game wants a resolved content library, it can build a stable-ID catalog
from authored Resources and apply data-only packages before composing its own
library service:

```gdscript
var catalog_result := CREWContentCatalogBuilder.new().build(
	definition_source,
	{ItemDefinition.resource_path: &"items"},
)
var package_result := CREWJsonContentPackageSource.new(
	"",
	"res://mods/balance.json",
).load_package()
var resolved_result := CREWContentPatchResolver.new().resolve(
	catalog_result.get_value(),
	[package_result.get_value()],
)
var item_library := CREWContentLibrary.new(catalog_result.get_value())
item_library.apply_packages([package_result.get_value()])
var items := item_library.repository().collection(ItemDefinition).all()
```

The example package in
`res://examples_CREW/02-content-layers/mods/balance_mod/mod_content.json`
shows the shape. For composed assets, see
[Content integration](./content-integration), which keeps the handler and
asset-loading policy in game code.
The package selects an explicit collection and ID, then changes declared
properties through typed operations. Resolution works on duplicated Resources,
so authored files remain intact and can still be inspected or loaded normally.
The game decides which package files are trusted, when they load, how package
dependencies are handled, and whether the resolved view is exposed through an
autoload. If a game wants a native, loadable index for a composed catalog, it
can persist a derived manifest explicitly:

```gdscript
var manifest_result := CREWContentLibraryManifestBuilder.new().build(
	item_library.catalog(),
	&"items",
	"authored-items",
)
if manifest_result.is_successful():
	var manifest: CREWContentLibraryManifest = manifest_result.get_value()
	CREWContentLibraryManifestStore.new().save(
		manifest,
		"res://content/generated/items_library.tres",
	)

var loaded_manifest := CREWContentLibraryManifestStore.new().load(
	"res://content/generated/items_library.tres",
)
var loaded_library := CREWContentLibrary.new().from_manifest(
	loaded_manifest.get_value(),
)
```

The manifest is an explicit build/index artifact, not a database, save slot, or
replacement for the authored `.tres` files. Package dependency ordering and
signature verification remain game-owned policy boundaries.
