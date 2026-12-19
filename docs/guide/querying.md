# Query projections

## The query model in one sentence

Queries consume generated tabular projections rather than physical files. The
current implementation is intentionally Resource-first; projects that need a
different source can implement an adapter outside CREW's metadata core.

```gdscript
var result := repository.collection(ItemDefinition) \
	.where_column(&"price").less_than(100) \
	.order_by(&"display_name") \
	.page(0, 25) \
	.all()
```

The chain describes a projection request. It does not open a database session
or expose a physical file path.

## What queries can do

SELECT supports projected columns, predicates, ordering, offsets, and limits.
The query layer never constructs a Resource path or loads a file directly.
Resource mutations are not query execution plans. Use the explicit
`CREWResourceAuthoringService` and source capabilities for create, update,
duplicate, move, and delete operations; destructive or bulk operations retain
preview, revision, and confirmation boundaries.

| Query concern | Example | Result |
| --- | --- | --- |
| Filter | `.where_column(&"price").less_than(100)` | Matching projection rows |
| Order | `.order_by(&"display_name")` | Ordered rows |
| Page | `.page(0, 25)` | One bounded window |
| Authoring | `CREWResourceAuthoringService` | Explicit mutation result |

## Frontends share one contract

SQL, fluent, and graph frontends continue to translate into the canonical query
model. Query specifications describe intent and contain no storage sessions,
controls, caches, or execution state.

::: warning Queries are read-oriented
Use the authoring service for mutations. Keeping reads and writes separate is
what lets the editor preserve revisions, previews, and diagnostics.
:::
