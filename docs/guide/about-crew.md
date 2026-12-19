# About CREW

CREW means **Content Resource Editing Workbench**. It is a Godot editor
workbench for inspecting, querying, validating, and authoring ordinary custom
Resources without replacing Godot's Resource system.

The public product name is CREW. The existing `CREW*` class names,
`addons/crew` folder, and `.crew` configuration paths are the current
technical API namespace for the 0.9.x release line.

## The normal workflow

1. Define a custom Godot `Resource`; its exported properties are the schema.
2. Add sparse `CREWDefinitionMetadata` only for semantics such as identity,
   localization, display labels, or patch policy.
3. Choose a project-owned `res://` folder as the Resource source.
4. Select a reflected Resource type, inspect its projected rows, and use the
   typed WHERE editor, ordering, and pagination when needed.
5. Select a row and press Enter, or double-click it, to open the Resource in
   Godot's native Inspector.
6. Continue loading the same `.tres` or `.res` files normally from game code.

The native Inspector is the authority for ordinary single-resource edits. CREW
refreshes its projection after the Resource changes and does not require a
second save or a separate database commit for that workflow.

## Patching and updating property data

Patching is an optional content-distribution and layered-data feature. It is
not the normal way to edit a Resource in the workbench and it is not a save
system.

There are two deliberately different update paths:

| Situation | Correct path | Result |
| --- | --- | --- |
| A developer edits one authored Resource | Native Godot Inspector | Godot undo/redo and Resource persistence update the authored `.tres`/`.res`. |
| A game or package wants a non-destructive content variation | Semantic patch package | CREW clones the catalog in memory and applies data operations to the resolved view; authored files remain unchanged. |
| A tool intentionally performs a bulk authoring operation | Authoring service with an explicit target and revision | Files are changed only through an explicit mutation workflow with diagnostics and stale-input checks. |

A semantic patch targets an explicit stable content ID and a property path. Its
operations are data-only: `set`, `unset`, `merge`, `insert`, and `remove`.
`CREWPropertyMetadata.patch_policy` can allow normal patching, restrict a
property to root replacement, or mark it immutable.

For example, a JSON package can change an item's cost without touching the
original file:

```json
{
  "mod_id": "balance_mod",
  "priority": 10,
  "patches": [
    {
      "target": {"collection": "items", "id": "iron_sword"},
      "operations": [
        {"op": "set", "path": "cost", "value": 15}
      ]
    }
  ]
}
```

Resolution is explicit and produces a new in-memory catalog with provenance
and conflict diagnostics. It does not call `ResourceSaver`, execute scripts,
modify arbitrary UI, or patch runtime code. A game decides when to construct
the resolved view and whether to expose it through a singleton or injected
library.

This separation is important: a content patch is not an updater for CREW, and
an updater for the plugin must not silently rewrite game content. They need
different trust, compatibility, preview, rollback, and user-confirmation
policies.

See [Optional features](./optional-features), [API reference](./api-reference),
and [Core boundaries](../architecture/core) for the current low-level API and
its limits.

## Version and update policy

CREW is released on the `0.9.x` line. There is no automatic updater: users
install a chosen release explicitly, and release notes should state the
supported Godot version and migration impact. A future updater is not part of
the current product boundary.
