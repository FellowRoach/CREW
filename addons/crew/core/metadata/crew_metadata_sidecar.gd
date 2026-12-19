class_name CREWMetadataSidecar
extends Resource
## Optional project-owned metadata for an unmodifiable Resource script.

@export_file("*.gd") var definition_script_path: String = ""
@export var entries: Array[CREWMetadataSidecarEntry] = []


## Converts sidecar entries into typed definition metadata.
func to_metadata() -> CREWDefinitionMetadata:
	var metadata := CREWDefinitionMetadata.new()
	for entry in entries:
		if entry != null and entry.property_name != &"":
			metadata.set_property(entry.property_name, entry.metadata)
	return metadata
