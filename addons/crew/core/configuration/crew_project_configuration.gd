@tool
class_name CREWProjectConfiguration
extends Resource
## Version-controlled project feature selection.

@export var enabled_features: PackedStringArray = PackedStringArray([
	"core.workbench",
	"core.query",
	"source.resource",
])

## Project-owned Resource folder used by the Resource source.
##
## An empty value intentionally means that the editor is in first-run setup;
## it must not silently scan an arbitrary folder or user://.
@export var resource_source_root: String = ""

## Default Resource loading policy used by the workbench and composed runtime
## repositories. AUTO uses indexed paging for large collections, while EAGER
## and INDEXED make the choice explicit.
@export_enum("Auto", "Eager", "Indexed") var resource_loading_mode: int = (
	CREWResourceLoadingPolicy.Mode.AUTO
)

## Optional logical collection mappings used by explicitly constructed runtime
## repositories. No runtime singleton is installed from this configuration.
@export var resource_libraries: Array[CREWResourceLibraryDefinition] = []


func has_resource_source_root() -> bool:
	return not resource_source_root.strip_edges().is_empty()


func resource_loading_policy() -> CREWResourceLoadingPolicy:
	return CREWResourceLoadingPolicy.new(resource_loading_mode)


func library_roots() -> Dictionary:
	var roots: Dictionary = {}
	for library in resource_libraries:
		if library == null or not library.is_configured():
			continue
		roots[library.key] = library.normalized_root_path()
	return roots


func is_enabled(feature_id: StringName) -> bool:
	return enabled_features.has(String(feature_id))


func enable(feature_id: StringName) -> CREWProjectConfiguration:
	if not is_enabled(feature_id):
		enabled_features.append(String(feature_id))
	return self


func disable(feature_id: StringName) -> CREWProjectConfiguration:
	if is_enabled(feature_id):
		enabled_features.remove_at(enabled_features.find(String(feature_id)))
	return self
