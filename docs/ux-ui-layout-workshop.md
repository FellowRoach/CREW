# CREW UI layout workshop

This is a planning worksheet for scene arrangement, not a statement that every
listed control is currently implemented. For the current user-facing behavior,
see [Resource workbench](./guide/workbench), [Indexing and performance](./guide/performance),
and the [development roadmap](./development-roadmap).

This document is the UI contract and arrangement worksheet for the
Resource-first CREW editor. It intentionally does not prescribe a final
layout. The developer chooses the composition; implementation follows the
approved arrangement.

The arrangement worksheet remains the authority for the final visual layout.
A provisional scene-backed skeleton is implemented so the developer can open
the actual components in Godot and rearrange them without rewriting the
workbench controller. Underlying services, state handling, and focused tests
remain independent of that final composition.

## Product boundary

The UI helps a developer inspect, query, validate, and author ordinary Godot
.tres and .res Resources. It does not present or recreate the removed database,
save-slot, migration, Direct Content, Managed Content, runtime hydration, or
package/patch authoring product surfaces.

| UI concern | Service/domain owner |
| --- | --- |
| Source discovery, read, capabilities, watch | CREWDefinitionSource / CREWResourceSource |
| Resource declarations | CREWResourceReflector, CREWDefinitionDescriptor, CREWPropertyDescriptor |
| Tabular browser data | CREWResourceProjectionService, CREWTabularProjection, CREWTabularRow |
| Filtering and ordering | CREWProjectionQueryService |
| Create/update/move/delete | CREWResourceAuthoringService and mutation preview/ticket types |
| Diagnostics | CREWDiagnostics and CREWQueryDiagnostic |
| Query document | Canonical query builders and projection query contracts |
| Logs/history | Editor/session state only; never a second storage authority |

Physical source locators may be shown as editor provenance. They must not be
embedded into query specifications or treated as authored schema identity.

## User journeys

1. Open CREW and understand the active source and next action.
2. Choose a Resource folder and rescan it.
3. Find a Resource type without reading its script.
4. Understand declarations, defaults, hints, usage, metadata, and diagnostics.
5. Find a definition by locator or property value.
6. Inspect scalar, nested Resource, collection, asset, and localized values.
7. Create a definition from a selected constructible Resource script.
8. Edit a supported property through a typed control.
9. Move or delete only after reviewing a preview.
10. Detect an external/stale change and recover safely.
11. Run a projection query and understand rows, columns, diagnostics, and provenance.
12. Locate validation, metadata, asset, relationship, and operation problems.
13. Review scans, previews, commits, failures, and filesystem refresh activity.

## Element inventory

The IDs below are the movable pieces for the arrangement worksheet. MVP means
required for the first usable layout. Later IDs remain part of the complete UI
plan, but can be implemented after the first layout slice.

### Application shell and orientation

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| APP-01 | MVP | CREW main-screen host | Opens as the editor-facing entry point and owns the active workspace. |
| APP-02 | MVP | Application menu | File/source, edit, query, help, and explanatory optional-feature entries. |
| APP-03 | MVP | Workspace navigation | Switches Resource browser, Query, Diagnostics, and Logs surfaces while preserving context. |
| APP-04 | MVP | Context breadcrumb | Shows source → Resource type → definition/query context. |
| APP-05 | MVP | Global status strip | Shows operation, scan, pending preview, stale state, and fatal errors. |
| APP-06 | MVP | Help/context action | Explains the current surface, capabilities, and Resource-first workflow. |
| APP-07 | Later | Command/search palette | Finds types, definitions, actions, and diagnostics. |

### Source selection and state

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| SRC-01 | MVP | Source selector | Identifies and switches the active source when more sources exist. |
| SRC-02 | MVP | Source path/folder control | Shows the active folder and opens a Godot resource-folder chooser. |
| SRC-03 | MVP | Capability badges | Shows discover/read/create/update/move/delete/watch support. |
| SRC-04 | MVP | Scan/rescan action | Starts discovery, reports loading, and preserves safe selection where possible. |
| SRC-05 | MVP | Source state indicator | Distinguishes loading, ready, empty, unavailable, read-only, stale, and failed. |
| SRC-06 | MVP | Definition count | Shows discovered definitions and filtered/query result counts. |
| SRC-07 | Later | Watch status | Shows filesystem watching active, paused, or requiring manual rescan. |
| SRC-08 | Later | Source scan history | Shows recent source roots and scan outcomes for this editor session. |

### Resource type navigation

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| TYPE-01 | MVP | Resource type list/tree | Lists reflected Resource types and definition counts. |
| TYPE-02 | MVP | Type search/filter | Filters by declared type, script, or documented display label. |
| TYPE-03 | MVP | Type summary | Shows script, definition count, identity mode, and source association. |
| TYPE-04 | MVP | Declaration/metadata panel | Shows properties, Variant/native types, defaults, hints, usage, metadata, diagnostics. |
| TYPE-05 | MVP | Identity/provenance explanation | Distinguishes explicit metadata identity from the source locator row key. |
| TYPE-06 | Later | Property groups | Uses available Godot export documentation/grouping without inventing schema. |
| TYPE-07 | Later | Type comparison | Compares declarations or metadata states without editing either. |

### Definition browser

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| DEF-01 | MVP | Definition surface | Hosts filtering, column actions, selection, and pagination. |
| DEF-02 | MVP | Definition filter | Searches locator, Resource UID, and projected values and explains filtering behavior. |
| DEF-03 | MVP | Header ordering | Clicking a table header orders by that declared property with stable ties. |
| DEF-04 | MVP | Typed definition grid | Distinguishes scalar, nested Resource, collection, asset, and localized values. |
| DEF-05 | MVP | Source locator column | Shows optional muted provenance, exposes the Resource UID in its hover, and keeps both as editor lookup values without adding them to authored Resource schema. |
| DEF-06 | MVP | Row selection | Selects a definition and keeps it stable through safe refreshes. |
| DEF-07 | Later | Multi-selection | Selects an explicit set for future bulk previews. |
| DEF-08 | MVP | Column chooser | Opens from the `#` header and changes visible authored columns plus Source locator without changing the Resource schema; row number stays fixed. |
| DEF-09 | Later | Row state markers | Marks invalid, unreadable, changed-on-disk, and pending-edit rows. |
| DEF-10 | MVP | Pagination | Keeps large folders navigable with 10/25/50/100-row pages and reports the current page and range. |

### Definition inspector and typed authoring

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| INS-01 | MVP | Inspector header | Shows locator, Resource type, revision/fingerprint, write state, stale status. |
| INS-02 | MVP | Property/value inspector | Shows every declared property without flattening complex values. |
| INS-03 | MVP | Read-only complex-value viewer | Inspects nested Resources, arrays, dictionaries, assets, and localized values. |
| INS-04 | UX-3 | String/number/bool editors | Uses typed controls and validates before preview. |
| INS-05 | UX-3 | Enum/editor-hint control | Uses declared property hints and hint strings. |
| INS-06 | UX-3 | Resource picker | Selects compatible assets using declared native type information. |
| INS-07 | UX-3 | Collection/nested editor | Edits arrays, dictionaries, and nested Resources explicitly. |
| INS-08 | UX-3 | Property metadata drawer | Shows identity, required, unique, localized, relationship, asset, patch, widget, validation semantics. |
| INS-09 | UX-3 | Property diagnostics | Places diagnostics beside the affected property and links to the diagnostics panel. |
| INS-10 | Later | Open in Godot inspector | Delegates complex/native editing when CREW lacks a safe typed editor. |

### Mutation and preview

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| MUT-01 | MVP | New definition action | Requires a constructible script and explicit target path. |
| MUT-02 | MVP | Move action | Requires an explicit target and preserves source/extension constraints. |
| MUT-03 | MVP | Delete action | Is visibly destructive and never commits directly from a row action. |
| MUT-04 | MVP | Preview card/dialog | Shows operation, target, old/new values, revision, capability, diagnostics. |
| MUT-05 | MVP | Confirm/cancel controls | Makes commit explicit and clears only the pending operation on cancel. |
| MUT-06 | MVP | Stale conflict state | Offers rescan/reload and explains why the write was refused. |
| MUT-07 | Later | Multi-row dry run | Shows exact affected locators, conflicts, unchanged, and unsupported rows. |
| MUT-08 | Later | Session mutation history | Offers undo only through the authoring service. |
| MUT-09 | Later | Filesystem refresh status | Confirms Godot filesystem refresh after successful writes. |

### Query and projection workspace

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| QRY-01 | UX-4 | Projection/type selector | Selects a generated projection without physical paths in the query model. |
| QRY-02 | UX-4 | Column selector | Chooses declared projection columns and shows selected count. |
| QRY-03 | UX-4 | Predicate builder | Builds typed predicates with explicit null semantics. |
| QRY-04 | UX-4 | Ordering controls | Builds structured order clauses and direction. |
| QRY-05 | UX-4 | Offset/limit controls | Applies bounded controls and explains invalid values. |
| QRY-06 | UX-4 | Query/run action | Builds descriptive query intent and executes through the shared service. |
| QRY-07 | UX-4 | Query result grid | Shows columns, row count, selection, diagnostics, and provenance. |
| QRY-08 | UX-4 | Query specification view | Shows readable SQL/fluent/graph representations of canonical intent. |
| QRY-09 | Later | Mutation planning | Adds capability-aware changes only after projection execution is stable. |

### Diagnostics and assistance

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| DGN-01 | MVP | Diagnostic summary | Shows error/warning/info counts and affected surface. |
| DGN-02 | MVP | Diagnostics panel | Groups issues by source, type, definition, property, and operation. |
| DGN-03 | MVP | Diagnostic filters | Filters severity, code, source, type, and current selection. |
| DGN-04 | MVP | Diagnostic detail | Shows code, message, provenance, and a safe next action. |
| DGN-05 | Later | Relationship assistance | Uses explicit metadata and declared Resource types. |
| DGN-06 | Later | Asset-reference assistance | Identifies compatible or missing assets. |
| DGN-07 | Later | Localization guidance | Validates keys without owning TranslationServer behavior. |

### Logs and session feedback

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| ACT-01 | MVP | Logs surface | Records scans, projections, queries, previews, commits, failures, refreshes. |
| ACT-02 | MVP | Current-operation progress | Shows loading/working and prevents ambiguous duplicate actions. |
| ACT-03 | MVP | Last-operation summary | Shows outcome, duration if available, affected count, diagnostics. |
| ACT-04 | Later | Session timeline | Filters chronology and returns to the affected UI context. |
| ACT-05 | Later | Performance timings | Shows scan/projection/query/commit timings. |

### Overlays and confirmation

| ID | Priority | Element | Required behavior |
| --- | --- | --- | --- |
| OVR-01 | MVP | Folder chooser | Selects source folders through Godot editor resource access. |
| OVR-02 | MVP | Preview confirmation | Presents one pending mutation and diagnostics. |
| OVR-03 | MVP | Destructive confirmation | Requires explicit confirmation for delete and bulk operations. |
| OVR-04 | MVP | Error/recovery prompt | Offers rescan/reload/open-diagnostics rather than dismissing errors. |
| OVR-05 | Later | Keyboard/focus help | Makes focus order, escape/cancel, and selection behavior discoverable. |

## State matrix

A blank or disabled area is not an acceptable substitute for an explanation.

| Surface | Required states |
| --- | --- |
| Application | first-run, ready, running, succeeded, failed |
| Source | no source, selecting, loading, ready, empty, unavailable, read-only, watch paused |
| Type list | no types, loading, ready, filtered-empty, invalid declarations |
| Definition grid | loading, empty folder, empty filter, ready, stale row, unreadable row, multi-selected |
| Inspector | no selection, loading, ready, read-only, complex value, invalid property, stale selection |
| Mutation | no preview, preview ready, invalid preview, confirmation, committed, stale rejection, cancelled |
| Query | no projection, editing, invalid, running, empty result, ready, diagnostics |
| Diagnostics | no issues, filtered-empty, issues, issue selected, recovery running |
| Logs | no logs, running, completed, failed, filtered timeline |

## Layout primitives

These are spatial slots, not recommendations. Place element IDs from the
inventory into them.

| Slot | Purpose | Typical capacity |
| --- | --- | --- |
| L-01 | Global chrome | menu, workspace navigation, global status |
| L-02 | Source context | selector, path, capabilities, scan |
| L-03 | Primary navigation | types, projections, diagnostic categories |
| L-04 | Context header | breadcrumb, title, counts, actions |
| L-05 | Primary work area | definition grid or query builder/result |
| L-06 | Secondary work area | inspector, declaration detail, query specification |
| L-07 | Persistent feedback | diagnostics summary, operation status, stale warning |
| L-08 | Bottom/drawer surface | logs, diagnostics, history, preview queue |
| L-09 | Modal/overlay layer | folder chooser, preview, confirmation, recovery |
| L-10 | Help surface | contextual workflow/help |

## Density rules

The Resource browser is the primary work surface. The default composition must
protect its grid and inspector before adding explanatory copy or secondary
actions.

1. Keep source setup as a separate first-run surface; it is not repeated in
   the browser after the project root is saved.
2. Use table headers and compact popups for reversible ordering and filtering;
   every ambiguous action must have a tooltip and remain understandable
   without relying on color.
3. Keep full capability lists, property type details, revisions, and
   diagnostics in tooltips, scrollable detail areas, or the mutation preview.
4. Keep Resource creation, move, and delete controls collapsed until the
   developer explicitly opens the authoring actions.
5. Give the definition grid and selected-definition inspector adjacent space;
   do not stack them vertically in the default browser layout.
6. Declaration summaries and inspector headers may be compact and scrollable,
   but they must not remove access to the complete metadata or value detail.
7. A visible label is required for ambiguous or destructive actions; symbols
   may abbreviate routine actions, not hide their safety consequences.

## Arrangement worksheet

Replace bracket contents with element IDs from the inventory. Multiple IDs may
share a slot when they are tabs or a stack. This is the layout decision.

### Global shell

| Slot | Your choice |
| --- | --- |
| Global chrome (L-01) | [APP-02, APP-03, ...] |
| Source context (L-02) | [SRC-01, SRC-02, ...] |
| Global status (L-07) | [APP-05, DGN-01, ...] |
| Logs placement (L-08) | [ACT-01, ACT-02, ...] |
| Help placement (L-10) | [APP-06, ...] |

### Resource browser

| Slot | Your choice |
| --- | --- |
| Primary navigation (L-03) | [TYPE-01, TYPE-02, ...] |
| Context header (L-04) | [APP-04, TYPE-03, DEF-01, ...] |
| Primary work area (L-05) | [DEF-04, DEF-05, DEF-06, ...] |
| Secondary work area (L-06) | [TYPE-04, INS-01, INS-02, ...] |
| Bottom/drawer (L-08) | [DGN-02, ACT-01, MUT-04, ...] |
| Overlay layer (L-09) | [OVR-01, OVR-02, OVR-03, ...] |

### Query workspace

| Slot | Your choice |
| --- | --- |
| Primary navigation (L-03) | [QRY-01, ...] |
| Context header (L-04) | [APP-04, QRY-06, ...] |
| Primary work area (L-05) | [QRY-02, QRY-03, QRY-04, QRY-05, ...] |
| Secondary work area (L-06) | [QRY-08, QRY-07, ...] |
| Bottom/drawer (L-08) | [DGN-02, ACT-01, ...] |

### Inspector and authoring

| Slot | Your choice |
| --- | --- |
| Inspector header | [INS-01, ...] |
| Property/value body | [INS-02, INS-03, ...] |
| Typed editing area | [INS-04, INS-05, INS-06, INS-07, ...] |
| Mutation action area | [MUT-01, MUT-02, MUT-03, ...] |
| Preview/commit area | [MUT-04, MUT-05, MUT-06, ...] |
| Property diagnostics | [INS-08, INS-09, DGN-04, ...] |

### Selection and transition rules

| Decision | Your choice |
| --- | --- |
| What persists while switching types? | [selection / filter / sort / inspector / other] |
| What opens the inspector? | [single click / double click / explicit action / other] |
| Where do previews appear? | [inline / drawer / modal / dedicated tab / other] |
| Where do diagnostics appear? | [inline / drawer / dedicated tab / multiple / other] |
| How does a stale row recover? | [reload row / rescan source / open diff / other] |
| How are destructive actions initiated? | [toolbar / row action / inspector / other] |
| Default first-run focus | [source / type / definitions / help / other] |

## Layout acceptance gates

1. The first screen explains the next action without relying on placeholder text.
2. Navigation, source context, work area, inspector, diagnostics, and mutation
   feedback have unambiguous ownership.
3. Every write has a visible preview and explicit confirmation path.
4. Read-only, stale, empty, loading, invalid, and failed states are visible.
5. Complex values remain inspectable without becoming authored schema.
6. Selection, filter, sort, and pending mutation behavior are specified across
   navigation and rescans.
7. The arrangement can use scene-backed controls while services remain the
   authority.

## Implementation after approval

1. Review and rearrange the provisional scene-backed containers and stable
   control IDs according to the completed worksheet.
2. Add state adapters for source, type, definition, inspector, query,
   diagnostics, mutation, and Logs surfaces.
3. Connect controls through constructor-injected services; no Control creates
   storage or reads project configuration.
4. Add typed editors and preview/commit flows in the order selected.
5. Add focused service-boundary tests, headless scene parsing, package/runtime
   validation, and manual layout checks.

## Scene manipulation register

These are the scene files that require manual manipulation in the Godot
editor, or an explicitly approved scene-layout patch. Scripts should provide
behavior and state binding; they should not silently decide the final visual
composition.

| Scene | Manual work required | Why |
| --- | --- | --- |
| `addons/crew/editor/shell/crew_workspace.tscn` | Yes | Global navigation, source context, Logs placement, sizing, theme, and workspace proportions are visual decisions. |
| `addons/crew/editor/pages/resources/crew_resource_workbench.tscn` | Yes | Top-level proportions, type-browser/table balance, first-run setup placement, and table density need visual review. |
| `addons/crew/editor/pages/resources/source_setup/crew_resource_source_setup_panel.tscn` | Yes | First-run explanation, folder chooser prominence, and setup-to-browser transition need visual review. |
| `addons/crew/editor/pages/resources/where_filter/crew_resource_where_filter.tscn` | Yes | Collapsed-versus-expanded WHERE height, typed condition proportions, debounce feedback, and nested-condition scrolling need visual review. |
| `addons/crew/editor/pages/query_graph/components/where_expression/where_condition_row.tscn` | Yes | The historical typed condition row is restored as a reusable scene; its property/operator/value proportions and icon-only reorder/remove controls need visual review. |
| `addons/crew/editor/pages/resources/resource_types/crew_resource_type_list.tscn` | Yes | Type navigation width, search placement, count emphasis, and empty/filter states need visual review. |
| `addons/crew/editor/pages/resources/data_table/crew_resource_definition_panel.tscn` | Yes | Declaration summary height, grid density, column widths, fixed row-number/source-locator treatment, and empty-state treatment need visual review. |
| `addons/crew/editor/pages/resources/data_table/crew_resource_column_filter.tscn` | Yes | Visible-column popup width, check-button density, placement below the `#` header, and narrow-screen behavior need visual review. |
| `addons/crew/editor/pages/resources/authoring/crew_resource_mutation_preview_panel.tscn` | Yes | Preview emphasis, destructive confirmation styling, diagnostics wrapping, and button placement need visual review. |
| `addons/crew/editor/pages/logs/crew_logs_panel.tscn` | Yes, when the full Logs surface replaces the interim message panel | Dock/drawer size, diagnostic density, empty state, red error indicator, and interaction affordances need visual review. |
| `addons/crew/editor/pages/logs/crew_log_entry.tscn` | Yes, if log rows remain visible | Status emphasis, timestamp/action/message proportions, truncation, and context-menu affordances need visual review. |
| Any new query scene | Yes | Query builder/result composition has not been selected and must not be invented in code. |
| Any new inspector/editor scene | Yes | Typed editor density, nested-resource navigation, preview placement, and destructive confirmation need the approved arrangement. |

No manual manipulation is required for the Resource source, projection,
query, authoring, diagnostics, or state-service scripts. Those are behavior
and contract code and can be implemented independently of the final layout.

Edit the arrangement tables directly and return the selected slot mapping when
ready. The provisional layout is functional, but no visual composition is
treated as final before that choice.
