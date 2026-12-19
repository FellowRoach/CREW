# CREW for coding agents

Use CREW as a bounded Resource workbench, not as a database or a game runtime.
The authoritative project-owned Resource script defines the structure. CREW
derives descriptors, projections, diagnostics, and source records from it.

## What CREW does

- discovers and inspects ordinary `.tres` and `.res` Resources;
- provides bounded filtering, ordering, identity lookup, and pagination;
- validates typed metadata such as required and unique indexed properties;
- plans explicit create, duplicate, move, update, and delete operations;
- exposes the same source and authoring services to the editor and MCP facade;
- resolves optional data-only content packages into an in-memory catalog.

## What CREW does not do

CREW does not own save files, save slots, migrations, gameplay progress,
runtime hydration, executable mod code, UI interception, translation runtime
behavior, or a global autoload. It does not start an MCP server. A game owns
package discovery, trust, load order, lifecycle, and any custom patch handler.

## MCP usage rules

When an MCP host is available, prefer the bounded service methods:

```gdscript
service.list_definitions_page(page, page_size)
service.query_page(ItemDefinition, page, page_size, [&"id", &"display_name"])
service.find_by_identity(ItemDefinition, &"iron_sword", [&"id", &"cost"])
```

Use page sizes suitable for the response, follow `total_count` and `has_more`,
and request only the columns needed for the task. Inspection responses are
summaries and should not be treated as raw Resource objects. For mutations,
preview first, preserve the returned revision/ticket, and commit only after
the target and diagnostics have been checked. Do not invent a second query or
mutation implementation around MCP.

## Where to look next

- architecture and boundaries: `docs/architecture/core.md`;
- public terminology: `docs/architecture/glossary.md`;
- runtime composition: `docs/guide/runtime-resources.md`;
- content packages and handlers: `docs/guide/content-integration.md`;
- MCP service details: `docs/guide/mcp.md`;
- current delivery scope: `docs/development-roadmap.md`.

The online copy, when published, is
<https://joaofranciscoguarda.github.io/CREW/guide/agents>.
