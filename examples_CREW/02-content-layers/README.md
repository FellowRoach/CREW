# Content layers

This scenario demonstrates the smallest data-only content layer. The authored
`content/items/iron_sword.tres` remains an ordinary Resource. The manifest in
`mods/balance_mod/mod_content.json` changes the resolved view in memory; it
does not modify the `.tres` file.

The folders deliberately mirror a normal project or mod layout:

```text
02-content-layers/
├── definitions/                 # Resource scripts owned by the game
├── content/items/iron_sword.tres # authored content
├── mods/balance_mod/             # one data-only mod
│   └── mod_content.json
└── demo/content_layers_demo.tscn # optional runnable walkthrough
```

For a plug-and-play walkthrough, open `demo/content_layers_demo.tscn` and press F6.
The scene builds the catalog, loads the JSON package, resolves it, and displays
the authored and resolved values without requiring a project singleton.

The package is intentionally not auto-loaded by the editor. Run the flow from
the game or a test harness:

1. Build a `CREWContentCatalog` from the `content/` folder.
2. Load `mods/balance_mod/mod_content.json` with `CREWJsonContentPackageSource`.
3. Resolve it with `CREWContentPatchResolver`.
4. Query the returned catalog or expose it through a game-owned library.

The demo uses explicit paths so moving `content/` or adding another mod does
not make the manifest appear to be a project-root file. Runtime code still
owns the decision to use the resolved catalog.

## Steam/Workshop-style discovery

CREW does not talk to Steamworks. A game-owned Steam integration downloads or
mounts a mod, validates its manifest, and gives the resulting directory to the
content layer. The manifest path is therefore discovered at runtime rather
than hard-coded in game logic:

```gdscript
func load_workshop_package(mod_directory: String) -> CREWOperationResult:
	# `mod_directory` comes from the game's validated Steam/Workshop layer.
	var manifest_path := mod_directory.path_join("mod_content.json")
	return CREWJsonContentPackageSource.new("", manifest_path).load_package()


var package_result := load_workshop_package(workshop_install_directory)
if package_result.is_successful():
	var resolve_result := library.apply_packages([package_result.get_value()])
```

The game still chooses enabled mods, priority rules, compatibility checks, and
the moment when the resolved catalog is exposed. If a mod adds new Resources
instead of patching existing IDs, the game can scan the mod's validated
`content/` directory into another catalog and combine those entries through its
own content service; a patch package is not treated as an implicit content
addition.

For a mod installed outside `res://` and `user://`, mount it as a Godot-loadable
PCK or inject a game-owned loader through `CREWContentPatchContext`. Do not
assume that `ResourceLoader` can load arbitrary operating-system paths.
