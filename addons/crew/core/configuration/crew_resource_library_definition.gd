@tool
class_name CREWResourceLibraryDefinition
extends Resource
## Project-owned mapping from a logical Resource collection key to a folder.
##
## The key is referenced by CREWDefinitionMetadata.default_collection_key.
## The path belongs to the consuming project, not to the reusable definition
## script. This resource does not load or scan anything by itself.

@export var key: StringName = &""
@export var root_path: String = ""


func is_configured() -> bool:
	return key != &"" and root_path.strip_edges() != ""


func normalized_root_path() -> String:
	return root_path.strip_edges().simplify_path()
