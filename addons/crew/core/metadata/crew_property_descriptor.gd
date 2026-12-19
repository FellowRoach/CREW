class_name CREWPropertyDescriptor
extends RefCounted
## Derived, read-only workbench description of one declared Resource property.

var property_name: StringName
var value_type: Variant.Type = TYPE_NIL
var native_type_name: StringName = &""
var declared_script: Script
var default_value: Variant
var property_hint: PropertyHint = PROPERTY_HINT_NONE
var hint_string: String = ""
var usage_flags: int = 0
var metadata: CREWPropertyMetadata


func _init(
		_name: StringName = &"",
		_type: Variant.Type = TYPE_NIL,
		_native_type_name: StringName = &"",
		_script: Script = null,
		_default_value: Variant = null,
		_hint: PropertyHint = PROPERTY_HINT_NONE,
		_hint_string: String = "",
		_usage_flags: int = 0,
		_property_metadata: CREWPropertyMetadata = null,
) -> void:
	property_name = _name
	value_type = _type
	native_type_name = _native_type_name
	declared_script = _script
	default_value = _default_value
	property_hint = _hint
	hint_string = _hint_string
	usage_flags = _usage_flags
	metadata = _property_metadata if _property_metadata != null else CREWPropertyMetadata.new()


## Returns whether a Variant can be assigned to the declared property.
func accepts_value(value: Variant) -> bool:
	if value == null:
		return not metadata.is_required
	if value_type == TYPE_NIL or typeof(value) == value_type:
		return true
	if value_type == TYPE_FLOAT and typeof(value) == TYPE_INT:
		return true
	if value_type == TYPE_OBJECT:
		if not value is Object:
			return false
		if native_type_name == &"" or native_type_name == &"Object":
			return true
		return value.is_class(String(native_type_name))
	return false


## Returns the metadata label or a human-readable property name.
func display_name() -> String:
	if metadata.display_label != "":
		return metadata.display_label
	return String(property_name).capitalize()


## Returns whether this property is exposed to the Godot editor.
func is_exported() -> bool:
	return (usage_flags & PROPERTY_USAGE_EDITOR) != 0
