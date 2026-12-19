# CREW examples

These are optional, public Godot Resource examples for the CREW workbench.
They live beside `addons/crew` on purpose: inspect them, run them from the
repository root, copy the scenarios into another project, or omit the folder
when distributing only the plugin.

## Scenarios

- `01-workbench` — authored Resources, nested Resources, relationships,
  duplicate and required-value policy feedback, filtering, paging, and
  keyboard navigation.
- `02-content-layers` — a data-only JSON package applied to an authored
  Resource in an in-memory resolved view. Run
  `demo/content_layers_demo.tscn` with F6 for a no-setup comparison of authored
  and resolved values.
- `03-custom-patch-handlers` — a game-owned handler that replaces a composed
  `CanvasTexture` value with an `AtlasTexture` region. Run
  `demo/custom_patch_handlers_demo.tscn` with F6 to see the authored and
  resolved previews side by side.

Open the repository root in Godot and choose the relevant folder as the CREW
content source. For the content-layer scenarios, the workbench source is the
scenario's `content/` folder; `mods/` and `demo/` are separate on purpose.
Each scenario contains its own README with the intended workflow. Private
recordings and machine-specific scratch files belong in the ignored `local/`
folder instead.
