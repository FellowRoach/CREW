class_name CREWContentPatchOperation
extends RefCounted
## One typed, data-only operation applied to a cloned Resource.

enum Operation {
	SET,
	UNSET,
	MERGE,
	INSERT,
	REMOVE,
	CUSTOM,
}

# `custom_kind` is interpreted only by an explicitly registered game handler.
var operation: Operation = Operation.SET
var path: String = ""
var value: Variant
var index: int = -1
var custom_kind: StringName = &""


func _init(
		_kind: Operation = Operation.SET,
		_property_path: String = "",
		_patch_value: Variant = null,
		_array_index: int = -1,
		_custom_kind: StringName = &"",
) -> void:
	operation = _kind
	path = _property_path
	value = _patch_value
	index = _array_index
	custom_kind = _custom_kind


static func from_dictionary(data: Dictionary) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var kind := String(data.get("op", data.get("operation", ""))).to_lower().strip_edges()
	var operation := _parse_operation(kind)
	if operation < 0:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_OPERATION_UNKNOWN",
			"Unknown content patch operation '%s'." % kind,
		)
		return result
	var path := String(data.get("path", "")).strip_edges()
	if path.is_empty() and operation != Operation.CUSTOM:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_PATH_REQUIRED",
			"Content patch operations require a property path.",
		)
		return result
	var raw_custom_kind := String(data.get("kind", "")).strip_edges()
	if raw_custom_kind.is_empty():
		raw_custom_kind = String(data.get("handler", "")).strip_edges()
	var custom_kind := StringName(raw_custom_kind)
	if operation == Operation.CUSTOM and custom_kind == &"":
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_CUSTOM_KIND_REQUIRED",
			"Custom content patch operations require a kind.",
		)
		return result
	if operation in [Operation.SET, Operation.MERGE, Operation.INSERT] and not data.has("value"):
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_VALUE_REQUIRED",
			"Patch operation '%s' requires a value." % kind,
		)
		return result
	var array_index := int(data.get("index", -1))
	result.value = CREWContentPatchOperation.new(
		operation,
		path,
		data.get("value"),
		array_index,
		custom_kind,
	)
	return result


static func _parse_operation(kind: String) -> int:
	match kind:
		"set":
			return Operation.SET
		"unset":
			return Operation.UNSET
		"merge":
			return Operation.MERGE
		"insert":
			return Operation.INSERT
		"remove":
			return Operation.REMOVE
		"custom", "handler":
			return Operation.CUSTOM
	return -1
