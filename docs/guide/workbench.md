# Resource workbench

The workbench navigation is:

```text
Sources → Resource types → Resource definitions
```

Each row is one Resource instance. Reflected top-level exported properties are
columns. Nested Resources, arrays, dictionaries, and complex Variant values
remain intact and can be inspected in a detail surface.

For large folders, the workbench first builds a lightweight path/type/UID
index. The current threshold is 128 entries, and the index path is used only
when script identity can be resolved for every entry. It loads the visible page
on demand and keeps the total row count without retaining every Resource.
Identity ordering still loads entries transiently to read their identity values;
it does not retain the full projection, but it is not fully deserialization
lazy. A WHERE predicate, duplicate check, or unsupported sort causes the
selected type to be materialized before evaluation; this is necessary to avoid
filtering or sorting only the visible page. Small folders and folders that
cannot be safely indexed use ordinary eager discovery.

Creation requires an explicit `.tres` or `.res` target. Updates, deletes, and
bulk operations go through source capabilities, preview/commit boundaries, and
revision checks. The source locator is only an internal fallback row key when
the definition has no explicit identity. Its hover details include the Godot
Resource UID when one is available, and the typed WHERE editor exposes that UID
as `Source UID` for provenance-oriented lookup.

The `#` header opens the visible-column chooser. Authored Resource columns and
the Source locator can be hidden for a focused view without changing the
reflected schema; the row number remains fixed. The typed WHERE editor
also provides `Repeats`, a projection-wide duplicate-value predicate. It builds
one value-count map for the selected projection, so it is useful for finding
duplicate IDs or labels but should be treated as a potentially more expensive
filter than a row-local comparison. Negation is represented by the `NOT`
toggle; separate `not equals`, `is not null`, and `is not empty` operators are
not exposed. `Source UID` and the physical `Source locator` are available as
the final synthetic WHERE fields for stable provenance and debugging lookup.

When the workbench has focus, `Ctrl+Shift+Up` and `Ctrl+Shift+Down` move between
Resource types and return focus to the table. The selected type keeps its WHERE
and visible-column configuration when another type is selected; fields that do
not exist on the new type are discarded safely.

The typed WHERE group stays open when the pointer leaves it or the Inspector
receives focus. It closes only through its explicit collapse control or an
intentional click outside the group.

Selecting a scalar cell opens the same Resource in Godot's native Inspector and
asks the stable editor API to select the matching property. `Enter` and
double-click are the native editing path; the workbench does not provide a
second cell editor for scalar, array, resource, or complex Variant values.
Pressing `Enter` on the selected cell focuses the matching native Inspector
property without injecting a synthetic Tab event. Subsequent Tab behavior
remains owned by Godot.

Pressing `F2` on a selected row selects its source file in Godot's FileSystem
dock. Godot's public `FileSystemDock` API does not expose a rename operation,
so the workbench does not simulate or bypass the dock's native rename flow.

The WHERE header menu provides three developer conveniences:

- `Copy WHERE as GDScript` copies a fluent `CREWExpr` expression that can be
  pasted into a repository or library query;
- `Copy WHERE layout` copies the editor's typed condition/group state;
- `Paste WHERE layout` restores a layout copied from another CREW WHERE
  editor, matching fields by their serialized property paths.

The layout clipboard format is editor state, not executable code. The copied
GDScript is a code suggestion and may still require the same localization or
custom function registration used by the editor expression.

Bulk duplication is intentionally reserved for a future overflow action. The
planned flow is an explicit row selection, target folder, naming template,
preview, conflict policy, and commit; arbitrary `{number}` expansion in a
filename is not currently interpreted.
