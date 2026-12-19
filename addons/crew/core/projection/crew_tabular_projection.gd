class_name CREWTabularProjection
extends RefCounted
## Generated tabular view over reflected Resource properties.

var projection_id: StringName = &""
var source_id: StringName = &""
var definition: CREWDefinitionDescriptor
var columns: Array[CREWPropertyDescriptor] = []
var rows: Array[CREWTabularRow] = []
## Total rows represented by the projection, including rows not yet materialized.
var total_count: int = 0


func _init(
		_id: StringName = &"",
		_source_id: StringName = &"",
		_definition: CREWDefinitionDescriptor = null,
) -> void:
	projection_id = _id
	source_id = _source_id
	definition = _definition
	if definition != null:
		columns = definition.properties.duplicate()


func add_record(record: CREWDefinitionSourceRecord) -> CREWTabularRow:
	if record == null or record.resource == null:
		return null
	var values: Dictionary[StringName, Variant] = {}
	for column in columns:
		values[column.property_name] = record.resource.get(String(column.property_name))
	var row := CREWTabularRow.new(record.row_key, record, values)
	rows.append(row)
	total_count = maxi(total_count, rows.size())
	return row


func column(property_name: StringName) -> CREWPropertyDescriptor:
	for descriptor in columns:
		if descriptor.property_name == property_name:
			return descriptor
	return null


func column_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for column_descriptor in columns:
		names.append(column_descriptor.property_name)
	return names


func has_explicit_identity() -> bool:
	return definition != null and definition.has_explicit_identity()
