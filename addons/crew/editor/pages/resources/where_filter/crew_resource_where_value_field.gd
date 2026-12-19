@tool
class_name CREWResourceWhereValueField
extends HBoxContainer
## Compact typed literal editor used by the Resource WHERE condition row.

signal changed

var data_type: Variant.Type = TYPE_NIL
var property_hint: PropertyHint = PROPERTY_HINT_NONE
var hint_string: String = ""
var _rebuilding := false
var _enum_value: OptionButton

@onready var _value: LineEdit = %Value


func _ready() -> void:
	_value.text_changed.connect(_on_value_changed)


func configure(
		target_type: Variant.Type,
		initial_value: Variant = null,
		target_hint: PropertyHint = PROPERTY_HINT_NONE,
		target_hint_string: String = "",
) -> void:
	_rebuilding = true
	data_type = target_type
	property_hint = target_hint
	hint_string = target_hint_string
	_value.placeholder_text = _placeholder_for_type(data_type)
	_value.tooltip_text = "Enter %s using Godot Variant syntax." % type_string(data_type)
	_value.text = _format_value(initial_value) if initial_value != null else ""
	_rebuild_typed_controls(initial_value)
	_rebuilding = false
	_update_value_enabled()


func get_value_result(expected_type: Variant.Type = TYPE_NIL) -> Dictionary:
	if _enum_value != null:
		if _enum_value.selected < 0:
			return {"valid": false, "value": null}
		return {"valid": true, "value": _enum_value.get_item_metadata(_enum_value.selected)}
	var text := _value.text
	var value_type := data_type if expected_type == TYPE_NIL else expected_type
	if expected_type == TYPE_NIL and data_type in [TYPE_ARRAY, TYPE_DICTIONARY]:
		return {"valid": not text.strip_edges().is_empty(), "value": text}
	match value_type:
		TYPE_STRING:
			return {"valid": true, "value": text}
		TYPE_STRING_NAME:
			return {"valid": true, "value": StringName(text)}
		TYPE_INT:
			return {"valid": text.is_valid_int(), "value": text.to_int()}
		TYPE_FLOAT:
			return {"valid": text.is_valid_float(), "value": text.to_float()}
		TYPE_BOOL:
			var normalized := text.strip_edges().to_lower()
			if normalized in ["true", "1"]:
				return {"valid": true, "value": true}
			if normalized in ["false", "0"]:
				return {"valid": true, "value": false}
		_:
			var parsed: Variant = str_to_var(text)
			return {"valid": typeof(parsed) == data_type, "value": parsed}
	return {"valid": false, "value": null}


func _on_value_changed(_text: String) -> void:
	if _rebuilding:
		return
	_update_value_enabled()
	changed.emit()


func _on_enum_selected(_index: int) -> void:
	if _rebuilding:
		return
	_update_value_enabled()
	changed.emit()


func _update_value_enabled() -> void:
	_value.editable = _enum_value == null
	if _enum_value != null:
		_enum_value.disabled = false


func _rebuild_typed_controls(initial_value: Variant) -> void:
	if _enum_value != null and is_instance_valid(_enum_value):
		remove_child(_enum_value)
		_enum_value.free()
	_enum_value = null
	var is_enum := property_hint == PROPERTY_HINT_ENUM
	if data_type == TYPE_BOOL or is_enum:
		_enum_value = OptionButton.new()
		_enum_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_enum_value.tooltip_text = "Choose a typed value from the declared Resource hint."
		if data_type == TYPE_BOOL and not is_enum:
			_enum_value.add_item("true")
			_enum_value.set_item_metadata(0, true)
			_enum_value.add_item("false")
			_enum_value.set_item_metadata(1, false)
		else:
			_populate_enum_values()
		_select_enum_value(initial_value)
		_enum_value.item_selected.connect(_on_enum_selected)
		add_child(_enum_value)
		move_child(_enum_value, 0)
		_value.visible = false
	else:
		_value.visible = true


func _populate_enum_values() -> void:
	if _enum_value == null:
		return
	var values: PackedStringArray = hint_string.split(",") if not hint_string.is_empty() else PackedStringArray()
	for index in values.size():
		var raw: String = values[index].strip_edges()
		var label := raw
		var value: int = index
		if raw.contains(":"):
			var parts: PackedStringArray = raw.split(":", false, 1)
			label = parts[0].strip_edges()
			value = int(parts[1].strip_edges())
		_enum_value.add_item(label)
		var metadata: Variant = value
		if data_type == TYPE_STRING:
			metadata = label
		elif data_type == TYPE_STRING_NAME:
			metadata = StringName(label)
		_enum_value.set_item_metadata(index, metadata)
	if _enum_value.item_count == 0:
		_enum_value.add_item("(no declared options)")
		_enum_value.disabled = true


func _select_enum_value(initial_value: Variant) -> void:
	if _enum_value == null or _enum_value.item_count == 0:
		return
	for index in _enum_value.item_count:
		if _enum_value.get_item_metadata(index) == initial_value:
			_enum_value.select(index)
			return
	_enum_value.select(0)


func _format_value(value: Variant) -> String:
	if value is String or value is StringName or value is NodePath:
		return String(value)
	return var_to_str(value)


func _placeholder_for_type(type: Variant.Type) -> String:
	match type:
		TYPE_BOOL:
			return "true or false"
		TYPE_INT:
			return "integer"
		TYPE_FLOAT:
			return "number"
		TYPE_STRING, TYPE_STRING_NAME:
			return "text"
	return type_string(type)
