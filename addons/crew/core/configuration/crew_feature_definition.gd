class_name CREWFeatureDefinition
extends RefCounted
## One feature ID and its explicit dependencies.

var feature_id: StringName = &""
var dependencies: Array[StringName] = []
var optional: bool = false


func _init(
		_id: StringName = &"",
		_dependencies: Array[StringName] = [],
		_is_optional: bool = false,
) -> void:
	feature_id = _id
	dependencies = _dependencies.duplicate()
	optional = _is_optional

