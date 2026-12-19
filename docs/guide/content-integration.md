# Content integration

CREW can resolve a game-owned content view, but it does not become the game's
mod manager. The game chooses where content comes from, which packages are
trusted, how conflicts are ordered, and when the resolved view is used.

## Generic data changes

Use a JSON package for values whose meaning is already represented by the
declared Resource property:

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

The resolver duplicates authored Resources in memory, applies ordered data-only
operations, and records provenance. It does not save over the authored files.

## Complex values belong to the game

Direct assignment is not enough for every property. A `CanvasTexture` may wrap
an `AtlasTexture`, a region, and project-specific validation. Register a
handler for that semantic operation instead of teaching the generic JSON
adapter every asset shape:

```gdscript
var handlers := CREWContentPatchHandlerRegistry.new()
handlers.register(MyIconPatchHandler.new())

var context := CREWContentPatchContext.new("res://mods/my_mod")
var result := CREWContentPatchResolver.new().resolve(
	catalog,
	[package],
	handlers,
	context,
)
```

The same explicit arguments can be passed to
`CREWContentLibrary.apply_packages()` when the game uses the convenience
facade.

`MyIconPatchHandler` decides whether it accepts `custom_kind`, validates its
payload, loads assets through `context`, and changes the resolved Resource.
Handlers are explicit game code: CREW never discovers them or executes code
from a package. See the [public example](https://github.com/joaofranciscoguarda/CREW-spin-off/tree/main/examples_CREW/03-custom-patch-handlers)
for the API shape. The public `res://examples_CREW/03-custom-patch-handlers`
fixture provides a
composed `CanvasTexture` case for local screenshots and manual verification.
Its authored card is under `content/cards/`, the game-owned handler is under
`handlers/`, and the data-only manifest is under
`mods/texture_mod/mod_content.json`.

## A practical Workshop flow

The game can keep its manifest small and project-specific:

1. Download or mount a mod and validate its manifest.
2. Decide the enabled order and reject incompatible packages.
3. Give the package source and a validated asset root to CREW.
4. Register the game's trusted handlers.
5. Resolve a catalog and expose it through the game's own library or service.

The manifest, download rules, save data, lifecycle, and availability decisions
remain game-owned. CREW supplies the catalog, package ordering, diagnostics,
resource duplication, and handler boundary.

For example, a Steam/Workshop integration can discover a validated install
directory and pass its manifest to the JSON adapter:

```gdscript
func load_workshop_package(mod_directory: String) -> CREWOperationResult:
	# The game owns Steamworks, download verification, and compatibility checks.
	var manifest_path := mod_directory.path_join("mod_content.json")
	return CREWJsonContentPackageSource.new("", manifest_path).load_package()
```

The game then decides whether to apply the package, in which order, and which
resource root or loader should resolve its assets. A package can patch existing
IDs; for content additions, the game can discover the mod's validated content
root into a catalog and combine it with its authored catalog in a game-owned
service. CREW does not infer a mod folder layout or load executable mod code.

When an installed mod is outside `res://` and `user://`, use a mounted PCK or
pass a game-owned loader to `CREWContentPatchContext`. The default
`ResourceLoader` should not be treated as an arbitrary operating-system path
loader.

## What CREW intentionally does not do

CREW does not load executable mod scripts, intercept runtime code, patch UI,
replace translations, or decide whether a mod is safe. A game may use another
loader or a mounted PCK, then inject a validated resource loader into
`CREWContentPatchContext`.
