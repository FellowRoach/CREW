<div align="center">

# CREW

### Content Resource Editing Workbench for Godot

Author, inspect, query, validate, and organize game content using the Godot
`Resource` system you already use in your project.

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godot-engine&logoColor=white)](https://godotengine.org)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Release: 0.9.x](https://img.shields.io/badge/release-0.9.x-f59e0b)](docs/guide/compatibility.md)

[Documentation](https://joaofranciscoguarda.github.io/GDSQL-spin-off/) ·
[Getting started](docs/guide/getting-started.md) ·
[Examples](examples_CREW/README.md) ·
[Roadmap](docs/development-roadmap.md)

</div>

## What CREW does

CREW is a resource-first editor workbench for Godot. It adds the browsing,
querying, validation, and authoring ergonomics that become useful when a
project has more than a handful of custom Resources, while keeping Godot's
native files and Inspector as the authority.

| Need | CREW provides |
| --- | --- |
| Browse authored content | Resource discovery, type navigation, projections, and pagination |
| Find definitions | Typed WHERE filters, ordering, identity lookup, and paging |
| Make semantics explicit | Sparse metadata for identity, validation, relationships, localization, and patch policy |
| Edit safely | Native Inspector editing plus explicit create, duplicate, move, and delete operations |
| Use content in game code | An opt-in repository and collection facade over ordinary Resources |
| Build content variations | Optional in-memory catalogs, data-only packages, and semantic patches |
| Support coding agents | Self-contained agent guidance and optional bounded MCP integration |

## Resource-first by design

The project-owned Resource script is the structural schema. A `.tres` or `.res`
file is an ordinary Godot asset that the game can load normally:

```gdscript
@tool
class_name UpgradeDefinition
extends Resource

@export var id: StringName
@export var display_name: StringName
@export var cost: int = 0
@export var icon: Texture2D
```

CREW metadata adds only semantics that the project chooses to declare:

```gdscript
static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity(),
		&"display_name": CREWPropertyMetadata.new().shown_as("Display Name"),
		&"cost": CREWPropertyMetadata.new().required(),
	})
```

Metadata does not duplicate the Resource schema or infer domain rules from
property names. The game decides which values are identities, relationships,
localized keys, or patchable fields.

## Quick start

1. Copy `addons/crew` into your Godot project.
2. Enable CREW under **Project → Project Settings → Plugins**.
3. Define a project-owned script extending `Resource`.
4. Optionally add `static func crew_metadata()`.
5. Configure a `res://` content folder under **Project → Project Settings →
   CREW → Content Folder**.
6. Open CREW, select a Resource type, and inspect or query its instances.

The default workflow needs no autoload and no database. CREW uses the same
`.tres` and `.res` files that the game uses at runtime. The default feature
configuration is `res://.crew/project_configuration.tres`.

## Runtime usage

Runtime services are explicitly composed by the game when useful:

```gdscript
var source := CREWResourceSource.new("res://content/items")
var repository := CREWResourceRepository.new(source)

var swords := repository.collection(UpgradeDefinition) \
	.where_column(&"id").equals(&"iron_sword") \
	.all()
```

A project may expose its own domain library or singleton, or inject separate
libraries into gameplay systems. CREW does not install a global runtime service
and does not own saves, progression, availability rules, or lifecycle policy.

## Content layers and agents

The optional content layer can build stable-ID catalogs and apply data-only
packages to copied in-memory Resources. It does not overwrite authored files,
execute code from package data, or decide how a game discovers or trusts mods.

The addon also ships with [`addons/crew/README.md`](addons/crew/README.md) and
[`addons/crew/AGENTS.md`](addons/crew/AGENTS.md). They give coding agents the
necessary CREW context even when only the addon folder is present. MCP is an
optional integration for live, structured agent operations; it is not required
for using CREW or editing project definitions.

## Product boundary

CREW focuses on authoring and querying Godot Resources. The game remains the
authority for:

- runtime state, saves, and progression;
- mod discovery, trust, ordering, and lifecycle;
- executable code loading and runtime interception;
- game-specific validation and availability rules;
- translation runtime behavior and arbitrary UI changes.

## Development

CREW currently targets Godot 4.7.x and is released on the `0.9.x` line while
the public API continues to mature.

Run the test suite from the repository root:

```sh
godot --headless --path . \
  -s addons/gdUnit4/bin/GdUnitCmdTool.gd \
  --ignoreHeadlessMode -a res://tests
```

Build the documentation locally:

```sh
cd docs
pnpm install --frozen-lockfile
pnpm build
pnpm dev
```

CREW is available under the [MIT License](LICENSE).
