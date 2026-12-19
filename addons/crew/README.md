# CREW addon

CREW (Content Resource Editing Workbench) is a Godot editor plugin for
authoring, inspecting, querying, validating, and organizing ordinary custom
Resources. The Resource script remains the authored schema and `.tres` and
`.res` remain normal Godot files.

This directory is intentionally self-describing so it remains useful when the
addon is copied into another project without the repository's examples or
documentation folder.

## For AI agents

Read [`AGENTS.md`](AGENTS.md) before changing a project that uses CREW. It
describes the product boundary, public API, metadata workflow, safe inference
rules, and validation expectations.

[`ABOUTME.md`](ABOUTME.md) is the short installed-package description. The
complete online guide is available at:

<https://joaofranciscoguarda.github.io/CREW/>

## Basic workflow

1. Enable CREW under **Project → Project Settings → Plugins**.
2. Define a project-owned script extending `Resource`.
3. Optionally add `static func crew_metadata()` to that script.
4. Configure a `res://` content folder under **Project → Project Settings →
   CREW → Content Folder**.
5. Open the CREW workbench to inspect, query, create, and organize instances.
6. Continue loading the same Resources normally from game code.

CREW does not install an autoload or require a database. MCP is an optional
external integration for agents; the addon remains usable through its editor,
public GDScript API, and ordinary project-file tooling without MCP.

## Metadata example

```gdscript
@tool
class_name ItemDefinition
extends Resource

@export var id: StringName
@export var display_name: StringName
@export var cost: int = 0


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity(),
		&"display_name": CREWPropertyMetadata.new().shown_as("Display Name"),
		&"cost": CREWPropertyMetadata.new().required(),
	})
```

Only add semantics that are true for the game's domain. CREW does not infer
identity, uniqueness, localization, relationships, or patch policy from a
property name alone.
