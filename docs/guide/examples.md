# Examples

These examples show the three normal ways to use CREW. The first two are
ordinary Resource workflows. The last one is an optional data-only content
layer for games that want a resolved library or mod input.

## Authored definition and lookup

Create a project-owned Resource script:

```gdscript
@tool
class_name ItemDefinition
extends Resource

@export var id: StringName = &""
@export var display_name: StringName = &""
@export var price: int = 0
@export var tags: Array[StringName] = []


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().required().unique(),
		&"display_name": CREWPropertyMetadata.new().localized().required(),
		&"tags": CREWPropertyMetadata.new().collection_item_key(&"tag"),
	}).default_collection(&"items")
```

Create `.tres` instances in the configured `res://content/items` folder. The
game can still load one directly:

```gdscript
var item := load("res://content/items/iron_sword.tres") as ItemDefinition
print(item.display_name)
```

Or use the explicit repository facade:

```gdscript
var configuration := preload("res://.crew/project_configuration.tres")
var repository := CREWResourceRepository.from_project_configuration(configuration)
var result := repository.collection(ItemDefinition) \
	.where(CREWExpr.column(&"price").less_than(100)) \
	.order_by(&"display_name") \
	.page(0, 20) \
	.all()

if result.is_successful():
	for item in result.resources():
		print(item.display_name)
else:
	result.diagnostics.print_to_debug()
```

## Runtime availability

Keep authored definitions and player progress separate. The game owns the
evaluator and progress source:

```gdscript
var available_source := CREWResourceAvailabilitySource.new(
	definition_source,
	func(item: Resource, progress: Variant) -> bool:
		return progress.has_milestone(item.unlock_milestone),
	player_progress,
)
var available_items := CREWResourceRepository.new(available_source) \
	.collection(ItemDefinition) \
	.where(CREWExpr.column(&"price").less_than(100)) \
	.all()
```

CREW does not define milestone, quest, counter, or save semantics. It only
provides the source and projection boundary.

## Optional resolved content library

Build a stable-ID catalog from authored Resources, load a package, then expose
the resolved view through a game-owned library:

```gdscript
var source := CREWResourceSource.new("res://content")
var catalog_result := CREWContentCatalogBuilder.new().build(
	source,
	{ItemDefinition.resource_path: &"items"},
)

var package_result := CREWJsonContentPackageSource.new(
	"",
	"res://mods/balance.json",
).load_package()

var library := CREWContentLibrary.new(catalog_result.get_value())
var resolved := library.apply_packages([package_result.get_value()])
if resolved.is_successful():
	var items := library.repository().collection(ItemDefinition).all()
```

The JSON package is data only:

```json
{
  "mod_id": "balance_mod",
  "priority": 10,
  "patches": [
    {
      "target": {"collection": "items", "id": "iron_sword"},
      "operations": [
        {"op": "set", "path": "price", "value": 85},
        {"op": "insert", "path": "tags", "value": "fire"}
      ]
    }
  ]
}
```

The resolver deep-duplicates the authored Resource, applies packages by
priority, records provenance, and leaves the original `.tres` unchanged. The
game decides which package files are trusted and whether the library is kept in
an autoload. A composed catalog can also be exported as a native Resource
manifest when a game wants an explicit build artifact:

```gdscript
var manifest_result := CREWContentLibraryManifestBuilder.new().build(
	library.catalog(),
	&"items",
	"resolved-items",
)
if manifest_result.is_successful():
	CREWContentLibraryManifestStore.new().save(
		manifest_result.get_value(),
		"res://content/generated/items_library.tres",
	)
```

Load it later with `CREWContentLibraryManifestStore.load()` and
`CREWContentLibrary.from_manifest()`. See [the API reference](./api-reference)
for all public members.

## Public manual examples

The root-level `examples_CREW` folder contains focused, optional datasets for
editor verification. It is outside the addon so users can inspect and copy the
examples without treating them as plugin internals. Open one scenario at a
time:

- `res://examples_CREW/01-workbench` — type navigation, nested Resources,
  relationships, filtering, paging, and policy feedback;
- `res://examples_CREW/02-content-layers` — JSON package shape and resolved
  catalog notes, with `content/`, `mods/`, and a runnable
  `demo/content_layers_demo.tscn` walkthrough;
- `res://examples_CREW/03-custom-patch-handlers` — a game-owned handler for a
  complex `CanvasTexture` icon operation, with separate `content/`, `handlers/`,
  `mods/`, and a runnable `demo/custom_patch_handlers_demo.tscn` walkthrough.

These fixtures are not required by the addon. Keep private screenshots,
recordings, and machine-specific experiments in the ignored `local/` folder.
