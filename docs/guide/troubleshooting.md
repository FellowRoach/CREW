# Troubleshooting

If no definitions appear, verify that the selected folder contains `.tres` or
`.res` files and that each instance declares the expected custom Resource script.

If a Resource is edited in the native Inspector but the table does not update,
keep the workbench and Inspector in the same editor session so both use
Godot's ResourceLoader cache. The editor workbench reuses the cached Resource
instance and defers its refresh until the Inspector finishes emitting the edit
signal. Restarting or reloading the project is also a useful check if an older
plugin session loaded the same file through a separate cache mode.

If metadata reports an unknown property, update the metadata method or sidecar
after renaming/removing the Resource property. Ordinary edits should be made
in Godot's native Inspector; Godot owns undo/redo and persistence, and the
workbench mirrors the changed Resource automatically.

If an authoring operation reports a stale revision, another process or editor
operation changed the file after the operation was prepared. Re-read the
current Resource, review the operation, and create a new explicit preview.

For a large folder, the workbench may report indexed pages or a complete scan.
Indexed browsing loads only the visible page; WHERE predicates and non-default
ordering may materialize the complete projection to preserve exact results.

Missing identity is not an error for ordinary workbench editing. Packages,
patches, and runtime catalogs require explicit identity metadata and explain
that requirement in their diagnostics.
