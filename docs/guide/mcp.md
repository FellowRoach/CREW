# MCP integration

MCP actions are a supported CREW integration for editor agents and developer
tools, feature-gated by `integration.mcp`. Its source-oriented facade uses the
same source and authoring services as the editor; it does not have a separate
execution implementation. The default CREW plugin does not start an MCP server
or install a host. A project can connect the facade to its chosen host, or
package that host as a separate plugin.

The optional `CREWResourceMcpService` provides the source-oriented base for
listing sources and definition types, bounded definition pages, bounded
projection pages, explicit-identity lookup, inspection, reflected metadata,
validation, preview/commit creation and property updates, and move/delete
planning. It is constructed with the same Resource source, projection, and
authoring services as the workbench.

Tool hosts should prefer the bounded methods:

```gdscript
var definitions := service.list_definitions_page(0, 25)
var rows := service.query_page(ItemDefinition, 0, 25, [&"id", &"display_name"])
var item := service.find_by_identity(ItemDefinition, &"flame_edge", [&"id", &"cost"])
```

`list_definitions_page()` reads lightweight index entries and does not retain
loaded Resources. `query_page()` materializes only the requested page and
returns compact column, locator, UID, and summarized-value dictionaries. Page
size is bounded by the service, and responses include `total_count` and
`has_more` so an MCP host can continue deliberately instead of requesting an
unbounded project scan. These methods are adapters over the normal repository,
source, projection, and identity-lookup paths; they are not a second query
implementation.

The older `list_definitions()` method is retained only as a bounded compatibility
wrapper over the first page. New hosts must use the paged method. Inspection
values are summarized recursively with item and string limits; MCP responses
must not contain raw Resources, unbounded arrays, or full asset payloads.

Mutations are bounded, preview-first, revision-aware, revalidated on commit,
and confirmed through one-use tickets. CREW loads normally when MCP or its
Godot-AI host is unavailable.
