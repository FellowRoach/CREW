# Optional features

CREW's public product name does not change the `CREW*` technical API names.

Packages, semantic patches, runtime catalogs, and MCP are progressive
additions. They are selected explicitly in the project configuration and are
never required by the core Resource workflow.

The first data-only catalog/package/patch layer is scaffolded in the low-level
API. It is opt-in and does not preload packages, install an autoload, or change
the normal Resource workflow. Native Resource manifests and dependency-aware
package ordering are available as explicit low-level contracts. Signature
verification and editor package controls remain later slices.

Packages may provide deterministic dependency and priority ordering. Semantic
patches operate on stable definition IDs and property paths with `set`, `unset`,
`merge`, `insert`, and `remove`. A game may additionally register an explicit
`CREWContentPatchHandler` for a complex, game-owned operation; package data
still cannot discover or execute that handler. Handlers and the resource-loading
context are documented in [Content integration](./content-integration).

The optional runtime catalog provides lookup by explicit definition identity and
contains no save handling. A catalog is built from a source whose definitions
declare an identity property, then can be resolved through ordered packages:

```gdscript
var catalog_result := CREWContentCatalogBuilder.new().build(
	resource_source,
	{ItemDefinition.resource_path: &"items"},
)
var package_result := CREWJsonContentPackageSource.new("", "res://mods/balance.json").load_package()
var resolved := CREWContentPatchResolver.new().resolve(
	catalog_result.get_value(),
	[package_result.get_value()],
)

var library := CREWContentLibrary.new(catalog_result.get_value())
library.apply_packages([package_result.get_value()])
var items := library.repository().collection(ItemDefinition) \
	.where(CREWExpr.column(&"id").equals(&"sword")) \
	.all()
```

JSON is only an input adapter. Patches use explicit `set`, `unset`, `merge`,
`insert`, and `remove` operations against `collection`, stable `id`, and
colon-separated property paths. Resolution duplicates Resources in memory,
records field provenance, and never calls `ResourceSaver`. A game may choose
when to construct this view and how to expose it through its own library or
autoload. MCP actions use the same bounded source and query services as the
workbench; the default plugin does not start a protocol host.
