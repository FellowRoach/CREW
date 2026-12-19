class_name CREWTabularRow
extends RefCounted
## One Resource instance projected into a source-independent row.

var row_key: String = ""
var source_record: CREWDefinitionSourceRecord
var values: Dictionary[StringName, Variant] = {}


func _init(
		_key: String = "",
		_record: CREWDefinitionSourceRecord = null,
		_values: Dictionary[StringName, Variant] = {},
) -> void:
	row_key = _key
	source_record = _record
	values = _values.duplicate()


func get_value(property_name: StringName, fallback: Variant = null) -> Variant:
	return values.get(property_name, fallback)


func has_value(property_name: StringName) -> bool:
	return values.has(property_name)

