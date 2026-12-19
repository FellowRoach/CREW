# CREW glossary

| Concept | Responsibility | State |
| --- | --- | --- |
| Resource definition | Project-owned custom `Resource` script declaring structure and types | Implemented |
| Resource instance | `.tres` or `.res` content file loaded by Godot and the workbench | Implemented |
| `CREWPropertyMetadata` | Sparse typed semantics such as identity, localization, patch, and display policy | Tested |
| `CREWDefinitionMetadata` | Typed collection returned by inline or sidecar metadata | Tested |
| Default collection key | Optional logical key mapping a definition type to a project-owned Resource folder | Scaffolded |
| Resource library definition | Project configuration mapping a logical collection key to a `res://` folder | Scaffolded |
| `CREWPropertyDescriptor` | Derived read-only workbench description of one declared property | Tested |
| `CREWDefinitionDescriptor` | Derived description of a Resource script and its properties | Tested |
| Resource reflector | Converts Godot property declarations plus metadata into descriptors | Tested |
| Definition source | Contract for discovery and capability-driven file operations, with watching only when supported | Implemented |
| `CREWResourceSource` | `.tres`/`.res` adapter with path validation and revision checks | Tested |
| Resource source index | Reusable path-first locator/signature/UID index with page-scoped Resource materialization and derived identity lookup | Tested |
| Resource loading policy | `AUTO`, `EAGER`, or `INDEXED` choice for in-memory Resource materialization; never a persisted cache | Tested |
| Resource repository/collection facade | Explicit ergonomic fluent read API over injected Resource source and projection services | Scaffolded |
| Memory Resource source | Non-persistent source for runtime state and derived projections | Scaffolded |
| Availability source | Read-only derived source filtered by a project-owned evaluator and runtime context | Scaffolded |
| Content catalog | In-memory stable-ID index over ordinary Resources | Scaffolded |
| Content package | Ordered data-only package of semantic patches | Scaffolded |
| Content package orderer | Validates dependencies/conflicts and produces deterministic package order | Tested |
| Content library | Explicit game-owned facade over authored and resolved catalogs | Scaffolded |
| Content library manifest | Optional derived native Resource index of catalog entries | Tested |
| Resource folder watcher | Debounced editor-only refresh service scoped to the configured Resource source root | Tested |
| Source record | Locator, Resource, script, fingerprint, row key, and diagnostics | Tested |
| Tabular projection | Generated columns and one row per source Resource | Tested |
| Projection query service | Source-independent SELECT/filter/order/limit behavior | Tested |
| Project configuration | One version-controlled Resource selecting feature IDs, loading policy, and logical library mappings | Tested |
| Content folder setting | Project Settings value selecting the `res://` Resource source folder | Tested |
| Editor-local CREW settings | Per-developer Editor Settings for workbench navigation and shortcuts | Implemented |
| Feature registry | Typed feature IDs and dependency declarations | Tested |
| Workbench | Editor navigation from sources to types to definitions | Implemented |
| Authoring service | Shared create/update/move/delete service for editor and MCP | Tested |
| Relationship metadata | Optional semantics for scalar relationships not already represented by Godot Resource properties, with native Inspector navigation assistance | Scaffolded |
| Semantic patch | Optional format-independent property operation against stable IDs | Scaffolded |
| Content patch handler | Explicit game-owned code for validating or rebuilding a complex custom operation | Tested |
| Content patch context | Injected mod root and resource-loading boundary supplied to a patch handler | Tested |
| Content patch handler registry | Explicit allow-list of handlers used by a resolver | Tested |
| Patch resolution report | Typed summary of applied operations and rejected patch conflicts | Tested |
| Definition catalog | Optional runtime lookup service with no save handling | Scaffolded |
| Availability projection | Project-owned derived view combining authored definitions with runtime progress | Planned |
| MCP integration | Optional bounded adapter over the same source/workbench services; protocol hosting is external | Scaffolded |

## Naming rules

Public product documentation uses the CREW name. Godot classes currently use
the compatible `CREW` prefix. A descriptor is derived and is not an authored
schema. A source locator is a physical source concern and must not leak into
query specifications. Identity is explicit metadata; a locator is only the
fallback editor row key.
