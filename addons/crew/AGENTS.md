# CREW agent guide

This file is the agent-facing context shipped with the addon. Read it before
editing a project that contains `addons/crew`. It is deliberately independent
from repository-level contributor instructions and must remain useful when
only this addon directory is copied into another project.

## What CREW is

CREW is a resource-first Godot editor workbench. It provides:

- reflection over project-owned custom `Resource` scripts;
- sparse typed metadata for identity, validation, relationships, display, and
  patch semantics;
- discovery of `.tres` and `.res` instances;
- table projections with filtering, ordering, paging, and column selection;
- native Inspector navigation and authoring ergonomics;
- explicit Resource create, update, move, duplicate, and delete services;
- an opt-in repository and collection facade for runtime or editor code;
- optional in-memory catalogs and data-only content packages and patches;
- an optional bounded MCP facade that uses the same application services as the
  editor.

The project remains the owner of runtime state, save data, progression rules,
availability decisions, mod discovery, trust policy, and executable behavior.
CREW does not replace the game's lifecycle or runtime architecture.

## What is authoritative

The project-owned Resource script is the structural schema. Treat these as
authoritative:

- exported property names and types;
- native Resource types;
- defaults and property hints;
- declared script and inheritance;
- export usage and documentation;
- actual Resource instances on disk.

CREW metadata is sparse semantic assistance. It must not duplicate or override
the Resource declaration. Metadata keys must match declared properties. If a
requested semantic is not obvious from the code or domain documentation, ask
the developer instead of guessing.

## How to discover a project

When asked to work on CREW content:

1. Confirm that `addons/crew/plugin.cfg` exists and inspect this guide and the
   addon README.
2. Find project-owned scripts containing `extends Resource`, excluding
   `addons/crew` and unrelated third-party addons.
3. Inspect their `@export` properties, inheritance, existing
   `crew_metadata()` methods, and representative `.tres`/`.res` instances.
4. Inspect `project.godot` for the enabled plugin and configured CREW content
   folder.
5. Use the CREW workbench or headless Godot validation to confirm assumptions.

Do not assume that a class name, filename, or property named `id` is a valid
identity without checking the game's domain. Do not edit the addon core to add
metadata to project definitions; metadata belongs in the project-owned
Resource script or an explicitly chosen sidecar integration.

## Adding metadata

The normal entry point is:

```gdscript
static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity(),
		&"display_name": CREWPropertyMetadata.new().shown_as("Display Name"),
	})
```

Use the installed API and existing examples as the source of truth for method
names. Common semantics include:

- `identity()` — stable definition identity; it also implies requiredness;
- `required()` — the property must contain a usable value;
- `unique()` — indexed identity values must not repeat;
- `localized()` — the value has a display/localization meaning defined by the
  game;
- `relationship(TargetClass)` — a Resource or identity points to another
  project-owned Resource type;
- `collection_item_key(key_property)` — identifies the key used for an item in
  a collection-like property;
- `shown_as("Label")` — changes the workbench display label only;
- `patchable()` — permits the optional semantic patch layer to address the
  property.

Do not add every available semantic to every property. In particular:

- `unique()` is meaningful only where the property is an indexed identity or
  the game explicitly requires uniqueness;
- relationships require a real target type and should not be inferred merely
  because a property contains a Resource;
- `patchable()` is a policy decision, not permission to mutate authored files;
- display labels must not be used to hide an ambiguous domain model.

After editing metadata, verify that every metadata key exists on the Resource,
the declared type is compatible, and the workbench reports no stale metadata
diagnostics. Use the native Inspector as the editing authority for individual
Resources.

## Public usage patterns

For simple runtime reads, use an explicitly constructed repository or
collection with injected sources. A game may expose its own domain library or
autoload, but CREW does not install a global singleton.

```gdscript
var repository := CREWResourceRepository.new(resource_source)
var swords := repository.collection(ItemDefinition) \
	.where_column(&"id").equals(&"iron_sword") \
	.all()
```

For larger projects, inject domain-specific libraries into systems instead of
making gameplay code depend directly on CREW everywhere. Authored definitions,
runtime progress, and derived availability should remain separate objects.

The editor uses the same source and projection services. A WHERE predicate,
ordering operation, or relationship lookup must return exact results; do not
replace an eager fallback with an incomplete indexed result merely for speed.

## Compact glossary

- **Definition** — the authored Resource type and one of its Resource files.
- **Metadata** — sparse typed semantics attached to a declared property or
  definition.
- **Source** — a capability-driven provider that discovers, reads, watches, or
  mutates definitions.
- **Projection** — a tabular view derived from source records and descriptors.
- **Collection** — an ergonomic query facade over one Resource type/source.
- **Identity** — a stable domain value used to refer to a definition.
- **Relationship** — a declared link to another Resource or stable identity.
- **Catalog** — an opt-in in-memory stable-ID view of authored definitions.
- **Package** — external data that describes deterministic content operations.
- **Patch** — a game-owned or data-only operation applied to a copied resolved
  Resource view; it does not overwrite authored files by itself.
- **Native Inspector** — Godot's normal Resource editing surface, including
  undo, redo, and save behavior.

## MCP and external agent tools

MCP is optional. If a host such as Godot-AI exposes CREW-aware tools, prefer
bounded operations backed by CREW's application services: list resource types,
inspect definitions, query a collection, validate metadata, and preview or
commit an explicit authoring operation. The MCP host must not create a second
query implementation or silently mutate files.

Without MCP, an agent can still operate through project files, the public
GDScript API, the native editor, and headless Godot commands. It must explain
uncertainty, avoid broad filesystem scans outside the configured content
folder, and ask before applying domain semantics that cannot be established
from the project.

## Verification

For a repository checkout, use the project's documented headless tests and
package smoke checks. For an installed addon without repository tests, enable
the plugin in a clean project, configure a `res://` content folder, load one
Resource type, and verify discovery, filtering, Inspector navigation, and
creation manually. Never require examples, scratch files, an autoload, or an
external MCP host for the basic plugin workflow.
