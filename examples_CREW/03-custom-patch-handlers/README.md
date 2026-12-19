# Custom patch handlers

Generic `set` is deliberately conservative. When a property is a composed
asset, the game can register a handler that understands the asset's meaning.
This example replaces a `CanvasTexture` with an `AtlasTexture` region without
asking CREW to infer how the asset should be rebuilt.

For a plug-and-play walkthrough, open `demo/custom_patch_handlers_demo.tscn` and
press F6. The scene registers the example handler, resolves the package, and
shows the authored and patched icon previews side by side.

The fixture uses a small pixel-art sheet. The demo previews use nearest-neighbor
filtering so enlarged pixels stay crisp, and the patch selects an `8×8` atlas
region instead of scaling a single source pixel. For photographic or painted
assets, use a higher-resolution source and keep linear filtering instead.

The scenario keeps authored content, game code, mod data, and the runnable
demo separate:

```text
03-custom-patch-handlers/
├── definitions/                         # Resource scripts owned by the game
├── content/cards/canvas_card.tres       # authored content
├── handlers/                             # game-owned custom patch code
├── mods/texture_mod/mod_content.json     # data-only mod manifest
└── demo/custom_patch_handlers_demo.tscn  # optional runnable walkthrough
```

The package remains data-only. The handler is game code and is registered
explicitly:

```gdscript
var handlers := CREWContentPatchHandlerRegistry.new()
handlers.register(CREWExampleCanvasIconPatchHandler.new())

var context := CREWContentPatchContext.new(
	"res://examples_CREW/03-custom-patch-handlers/mods/texture_mod"
)
var result := CREWContentPatchResolver.new().resolve(
	catalog,
	[package],
	handlers,
	context,
)
```

If the game keeps a `CREWContentLibrary`, pass the same `handlers` and
`context` to `library.apply_packages([package], handlers, context)`.

The resolver duplicates the authored Resource first. The handler changes only
the resolved copy. A game may replace the default Resource loader in the
context when content is mounted from a PCK, Workshop folder, or another
validated virtual source.

## Steam/Workshop-style asset loading

The package manifest should be discovered from the installed mod directory,
not assumed to be at the project root. Steamworks (or another game-owned
integration) supplies and validates that directory:

```gdscript
var mod_directory := workshop_install_directory
var package_result := CREWJsonContentPackageSource.new(
	"",
	mod_directory.path_join("mod_content.json"),
).load_package()

var handlers := CREWContentPatchHandlerRegistry.new()
handlers.register(MyGameIconPatchHandler.new())

# Use the installed directory for relative asset references. If the game
# mounts the mod as a PCK or uses a virtual filesystem, provide a Callable with
# signature (relative_path: String, expected_class: String) -> Variant here.
var context := CREWContentPatchContext.new(mod_directory)
var resolve_result := library.apply_packages(
	[package_result.get_value()],
	handlers,
	context,
)
```

The game owns the Workshop download, manifest validation, enabled-mod order,
and any conversion from an external install directory into `res://`, `user://`,
or a custom loader. A handler remains game code and is never supplied by the
JSON package. This makes the same boundary work for an added asset, an asset
replacement, or a composed value such as a `CanvasTexture`.
