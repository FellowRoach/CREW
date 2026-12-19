class_name CREWEditorWhereField
extends RefCounted
## One selectable projection column or Resource-property leaf in the WHERE editor.

var column_name: StringName
var property_path: Array[StringName] = []
var data_type: Variant.Type = TYPE_NIL
var nullable := true
var label: String = ""
var localized := false
var property_hint: PropertyHint = PROPERTY_HINT_NONE
var hint_string: String = ""


func _init(
		target_column: StringName = &"",
		target_path: Array[StringName] = [],
		target_type: Variant.Type = TYPE_NIL,
		is_nullable: bool = true,
		target_label: String = "",
		is_localized: bool = false,
		target_hint: PropertyHint = PROPERTY_HINT_NONE,
		target_hint_string: String = "",
) -> void:
	column_name = target_column
	property_path = target_path.duplicate()
	data_type = target_type
	nullable = is_nullable
	label = target_label
	localized = is_localized
	property_hint = target_hint
	hint_string = target_hint_string


func key() -> String:
	return String(column_name) + (
			":" + serialized_property_path() if not property_path.is_empty() else ""
	)


func display_name() -> String:
	if not label.is_empty():
		return label
	var parts := PackedStringArray([String(column_name)])
	for part in property_path:
		parts.append(String(part))
	return " → ".join(parts)


func serialized_property_path() -> String:
	var parts := PackedStringArray()
	for part in property_path:
		parts.append(String(part))
	return ":".join(parts)


func expression() -> CREWQueryExpression:
	if property_path.is_empty():
		return CREWExpr.column(column_name)
	return CREWExpr.resource_property(column_name, property_path)
