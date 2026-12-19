class_name CREWMetadataSidecarEntry
extends Resource
## Serializable name/metadata pair for a third-party Resource property.

@export var property_name: StringName = &""
@export var metadata: CREWPropertyMetadata


func _init(
		_name: StringName = &"",
		_property_metadata: CREWPropertyMetadata = null,
) -> void:
	property_name = _name
	metadata = _property_metadata

