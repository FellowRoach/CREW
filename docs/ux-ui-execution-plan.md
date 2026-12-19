# CREW UX and UI execution plan

This plan restores the familiar CREW editor shell while moving every
document and action onto the Resource-first application services. The UI is a
frontend: it presents descriptors, projections, diagnostics, and mutation
previews; it does not become a schema, storage, or runtime authority.

The visual arrangement is intentionally delegated to the developer. Use the
[UI layout workshop](./ux-ui-layout-workshop.md) to review and rearrange the
scene-backed component skeleton before treating the composition as final.

## User outcome

A developer can enable the plugin, open the CREW main screen, configure a
project-owned `res://` folder once, select a reflected Resource type, filter
its loaded definitions, inspect instances in a paged table, and open the
selected Resource in Godot's native Inspector. The same `.tres` or `.res` file
remains loadable through normal Godot APIs.

## Current delivery

- The previous menu/document-tab shell is available again through the CREW
  main screen.
- The Resources document hosts the Resource workbench and its source → type →
  definition flow.
- The Logs document gives the developer a visible feedback surface; it is
  currently a compact message surface, not yet the full severity-aware log
  feed planned for the next UI slice. The Resources browser does not spend
  space on generic diagnostic or source read/write badges.
- Resource property editing is delegated to Godot's native Inspector. The
  workbench detects `Resource.changed` and native Inspector property edits and
  refreshes the table from the live Resource; Godot saves Inspector changes
  automatically and reports them through the Output panel.
- Resource create, move, delete, revision checks, and preview/commit actions
  remain behind `CREWResourceAuthoringService` for the future patching tab,
  bulk operations, MCP, and other explicit source mutations.
- The UX-2 browser slice is available: typed projection columns, source
  locators in the final muted column, a muted row-number column, centered
  previews, filtering, header sorting, selection, declaration/metadata
  inspection, and stale/empty states. The definition action bar exposes New
  and Duplicate; pagination remains a separate navigation control. Detailed
  diagnostics belong in Logs or an operation-specific surface.
- Clicking the `#` row-number header opens a separate visible-column chooser.
  Authored projection columns can be hidden without changing the Resource
  schema; row numbers remain first and the muted Source locator remains last.
  The chooser is a scene-backed component so its layout can be adjusted in the
  editor.
- Resource Types are source-backed navigation entries. Embedded Resource
  classes appear through metadata-aware cell previews and native Inspector
  navigation, but do not become empty type entries until a component
  projection with embedded-value provenance is designed.
- Source locator hover details include the Godot Resource UID when available;
  the typed WHERE editor exposes `Source UID` and `Source locator` for
  provenance lookup, while the column chooser independently controls whether
  the physical locator is shown in the grid.
- `Ctrl+Shift+Up` and `Ctrl+Shift+Down` navigate the Resource type list only
  while the CREW workbench is visible, then return focus to the spreadsheet.
- Bulk duplication is planned as an overflow action with explicit row
  selection, destination, naming template, preview, conflict handling, and
  commit. Implicit `{number}` filename expansion is deferred because its
  meaning is ambiguous for ordinary resource names.
- Layout-independent workbench presentation state now separates scan,
  selection, conditional filter/sort/page, pending-preview, and stale
  transitions from Control geometry.
- First-run source setup is separate from the normal browser: the selected
  `res://` root is persisted in the project configuration Resource, and source
  path/Choose/Scan controls no longer consume the browser toolbar.
- The definition surface is type-first: its scene-backed typed WHERE editor
  builds `CREWExpr` predicates over the loaded projection, opens as a compact
  inline scene editor, applies changes after a 500 ms debounce, clears when
  WHERE is toggled off, and exposes typed string/number/array/dictionary
  operators, boolean selectors, enum dropdowns from Godot property hints, and
  explicit empty/null operators. `Repeats` is a projection-scoped duplicate
  predicate backed by one cached value-count pass per selected field. Its IF
  group stays open when the pointer leaves it or the Inspector receives focus;
  it collapses through its explicit control or an intentional outside click.
  The `NOT` toggle is the only negation
  affordance; redundant negative operators are not listed. Table headers toggle
  ordering; filtering stays in the shared typed WHERE editor, and the table
  still exposes 10/25/50/100-row paging.
- The historical `where_condition_row.tscn` is available again through the
  query-graph component path and is reused by the Resource workbench adapter;
  it is not coupled to database storage.
- The Resource workbench is now composed from editable scenes for first-run
  source setup, type browser, and definition panel; double-click delegates
  editing to Godot's external native Inspector while the top-level script
  coordinates services, selection, refresh state, and non-visual diagnostics.
- Large Resource folders use a hybrid indexed path: type counts and simple
  pages are loaded on demand, while WHERE predicates and unsupported ordering
  materialize the selected projection before evaluation.
- The table–Inspector bridge now carries the selected declared property, uses
  the public `EditorInterface.inspect_object()` API for single-click
  inspection, preserves row/column selection on projection refresh, and offers
  programmatic table focus for keyboard recovery. Native command-palette
  integration remains deferred until a mature non-popup command surface is
  defined; the workbench remains available through the normal CREW editor
  entry point.
- Resource creation is type-scoped and immediate-save: the definition action bar
  chooses a constructible Resource type, suggests a configured
  logical collection folder when available, requires an explicit target path,
  validate/commit through `CREWResourceAuthoringService`, and rescan the
  source before opening the created Resource in the native Inspector.
- Database administration, save slots, migrations, runtime hydration, and
  package/patch authoring surfaces are not part of the default UI. The
  low-level package and patch contracts are used
  by game-owned composition code instead.

## Phase 0 implementation decision note — table, Inspector, commands, and creation

The current Godot APIs are sufficient for the first usability slice without
depending on private Inspector nodes. The definition table will remain a
single-selection `Tree`; its public selected item/column APIs and
`item_activated` signal provide row selection, column context, keyboard
navigation, and Enter/double-click activation. The source locator remains a
row key and is never presented as an editable property.

Selecting a row will call `EditorInterface.inspect_object()` for the selected
Resource. Selecting a property column will pass that declared property name;
selecting the locator will inspect the Resource without a property argument.
Double-click will continue to use Godot's normal resource editing path. The
public API does not guarantee that `inspect_object()` transfers keyboard focus
to the native Inspector. The workbench therefore has a guarded experimental
bridge that, after inspection, searches the live native `EditorProperty` for
the declared property and focuses an existing editor control when discoverable.
It falls back to the Inspector container and never simulates Tab or replaces
native controls. Nested Resource cells open the nested Resource on double-click;
scalar cells open the containing Resource.

Focus handling is deliberately local: the table owns arrow navigation and
Enter activation through its normal `Tree` input. When the CREW main screen is
visible, a single Alt press returns focus to the table and Alt+arrow returns
focus while preserving the arrow event for normal table navigation. The plugin
does not install this routing while another editor main screen is open and does
not inspect or manipulate private Inspector controls.

Command-palette integration is deferred. The previous popup-style launcher did
not provide a mature enough workflow, and the public command surface should be
revisited only after its discovery, lifecycle, and type-selection behavior are
defined without duplicating the Resource Types navigation. The workbench
remains available through the normal CREW editor entry point.
Resource creation continues from the definition header through the existing
authoring service's preview/commit boundary with an explicit target.

The optional stable-ID Inspector picker remains deferred. The current metadata
model has no explicit picker annotation, and ordinary String/StringName
properties already have a correct native Inspector editor. Adding an
`EditorInspectorPlugin` before a stable project-library contract exists would
make editor behavior depend on an unvalidated convention, so the next safe
slice is to define that annotation and its unavailable-state contract first.

## Execution phases

### UX-1 — Navigation and orientation

1. Keep the CREW main-screen entry point and the restored menu/tab layout.
2. Make the first-run state explain the three-step flow: choose a project
   source folder once, choose a Resource type, choose a definition.
3. Show the active source path, capability badges, scan state, and the number
   of discovered definitions.
4. Keep disabled or unavailable optional features visible only as explanatory
   roadmap entries, never as actions that appear implemented.

Acceptance: a developer can identify the active source and reach a definition
without reading project code.

### UX-2 — Resource browser and inspection

1. Replace the current single-column fallback grid with a reusable typed table
   that supports column sizing, the reusable typed WHERE editor, header sorting,
   selection, paging, a row-number column, a scene-backed column chooser, and a
   stable source-locator column placed last.
2. Keep complex values intact and open them in Godot's native Inspector rather
   than flattening or copying them into a second schema.
3. Show declared type, native Resource type, default, hint, usage, metadata,
   and diagnostics in the definition panel.
4. Add empty, loading, stale, read-only, and invalid-metadata states.

Acceptance: inspection never hides whether a value is scalar, a nested
Resource, an asset reference, or an invalid/stale declaration.

### UX-3 — Native authoring and patching safety

1. Keep ordinary property editing in Godot's native Inspector so all native
   Resource controls, nested Resources, assets, arrays, dictionaries, and
   localized keys use the engine's established UX.
2. Add a separate Patching document for explicit create, move, delete, bulk
   edits, preview cards, stale-plan checks, diagnostics, and commit history.
3. Refresh the workbench projection after native Inspector changes while
   preserving the selected source locator.
4. Refresh Godot's filesystem view after patch operations and preserve the
   current selection when possible.

Acceptance: ordinary Resource edits follow Godot's save/undo flow; explicit
patch operations have visible previews and stale external edits cannot be
silently overwritten.

### UX-4 — Query and projection workspace

1. Add a query document that selects a generated projection, columns,
   predicates, ordering, offset, and limit.
2. Use the canonical query model for SQL, fluent, and graph inputs; the UI
   only builds descriptive specifications.
3. Show result columns, row counts, diagnostics, and source provenance without
   exposing physical paths in query specifications.
4. Add capability-aware mutation planning only after query execution is
   connected to Resource projections.

Acceptance: the same query intent produces the same structured result from the
editor and code-facing query services.

### UX-5 — Validation, relationships, assets, and localization

1. Add a diagnostics panel grouped by source, definition, property, and
   operation.
2. Add explicit relationship and asset-reference affordances based only on
   metadata and declared Resource types.
3. Add localization-key validation and TranslationServer guidance without
   taking ownership of translations.
4. Make every warning actionable with a path, property, and suggested next
   inspection step.

Acceptance: a developer can find and fix invalid metadata or references from
   the UI without searching raw serialized files.

### UX-6 — Bulk authoring and performance

1. Add multi-selection, scoped bulk edits, dry-run summaries, and conflict
   reports.
2. Virtualize large grids and keep scans cancellable.
3. Add file-watch/rescan status and preserve pending edits when unrelated
   files change.
4. Measure scan, projection, query, and commit timings in the Logs view.

Acceptance: large Resource folders remain navigable and every bulk operation
   reports its exact affected set before commit.

## UI architecture rules

- Scene-backed controls own layout and input only.
- Application/source services own discovery, projection, validation, and writes.
- The editor and MCP adapter call the same authoring and query services.
- No Control reads `ProjectSettings`, constructs storage
  sessions, or invents Resource paths.
- New UI actions need a focused test at the service boundary and a headless
  scene-parse check.

## Delivery order and gates

The implementation order is UX-1 → UX-2 → UX-3 → UX-4 → UX-5 → UX-6. Each
phase is complete only when its focused tests, headless parsing, addon package
validation, and documentation remain green. New package/patch UI is a separate
future product decision, not a shortcut around the native Resource workflow.
