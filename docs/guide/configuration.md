# Project and editor settings

CREW uses the native Godot settings surfaces for values that belong to the
project or to an individual developer. The content folder is a project setting:

```text
Project → Project Settings → CREW → Content Folder
```

It must be a folder inside `res://`. The workbench's first-run setup button
writes the same setting, so there is no separate setup document to maintain.
The choice is project-owned and can be committed with the project settings.

CREW still has one small project configuration Resource for feature selection,
loading policy, and logical library mappings. It is referenced by the Project
Settings key `crew/project_configuration`:

```text
res://.crew/project_configuration.tres
```

The default feature IDs are:

- `core.workbench`
- `core.query`
- `source.resource`

Older projects may still have `resource_source_root` in that Resource. CREW
uses it as a compatibility fallback and adopts it into the project setting in
memory; choosing a folder persists the new setting. The browser does not use
`user://` as a content source.

Developer-local workbench preferences are under one navigation section:

```text
Editor → Editor Settings → CREW
```

Keyboard navigation can be disabled there, and the resource-type navigation,
table-focus, source-selection, property-access, and return-to-table shortcuts
can be changed as native Godot `Shortcut` Resources. Expand a shortcut's
`Events` array to inspect or change its `InputEventKey`; the defaults are
`Ctrl+Shift+Up`, `Ctrl+Shift+Down`, `Alt` plus `Escape`, `F2`, `Enter`, and
`Escape`.
Double-click opens a relationship or focuses the selected property in Godot's
Inspector, but remains a fixed native mouse interaction. These preferences are
intentionally not project data:
each developer
can use a layout and key bindings that suit their editor.

After changing the content folder in Project Settings, click the reload button
beside `Resource types` in the CREW workbench. It reloads the current project
configuration and rebuilds the source index without requiring a plugin reload.

`resource_loading_mode` controls how the workbench and repositories composed
from this configuration materialize simple paginated Resource reads:

- `Auto` uses the in-memory source index at 128 or more entries and eager
  discovery below that threshold;
- `Eager` always performs complete Resource discovery;
- `Indexed` requests the in-memory path-first index even for small folders.

This is an in-memory loading choice, not a persisted cache or property index.
Runtime code can override it for one collection with
`with_loading_policy(CREWResourceLoadingPolicy.indexed())`. Queries that need
property values, such as filtering or ordering, still materialize the complete
matching source so their results remain exact.

It may also contain optional `resource_libraries` entries. Each entry maps a
logical key such as `items` to a project-owned `res://content/items` folder.
Resource scripts can request that key with
`CREWDefinitionMetadata.default_collection_key` (or
`default_collection(&"items")`). This mapping is for explicitly constructed
runtime repositories and does not install an autoload or make the editor scan
additional folders.

Optional IDs include `runtime.catalog`, `content.patching`,
`content.packages`, and `integration.mcp`. They are registered as explicit
extension points and are never required by the basic Resource workflow. Each
ID declares dependencies; invalid IDs or missing dependencies return
actionable diagnostics before composition.

Only configuration/composition code reads ProjectSettings. Optional features
are not preloaded when disabled, so a simple Resource workspace remains usable
without their integrations.
