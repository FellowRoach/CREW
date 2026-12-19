class_name CREWContentPatch
extends RefCounted
## A named, ordered collection of typed operations for one stable content item.

var target: CREWContentPatchTarget
var operations: Array = []
var package_id: StringName = &""
var source_label: String = ""


static func from_dictionary(
		data: Dictionary,
		patch_package_id: StringName = &"",
		patch_source_label: String = "",
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not data.get("target", {}) is Dictionary:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_TARGET_REQUIRED",
			"A content patch requires a target object.",
		)
		return result
	var target_result := CREWContentPatchTarget.from_dictionary(data.get("target", {}))
	result.diagnostics.merge(target_result.diagnostics)
	if not target_result.is_successful():
		return result
	var raw_operations: Variant = data.get("operations", [])
	if not raw_operations is Array or (raw_operations as Array).is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_OPERATIONS_REQUIRED",
			"A content patch requires at least one operation.",
		)
		return result
	var patch := CREWContentPatch.new()
	patch.target = target_result.get_value() as CREWContentPatchTarget
	patch.package_id = patch_package_id
	patch.source_label = patch_source_label
	for raw_operation in raw_operations as Array:
		if not raw_operation is Dictionary:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PATCH_OPERATION_OBJECT_REQUIRED",
				"Every content patch operation must be an object.",
			)
			continue
		var operation_result := CREWContentPatchOperation.from_dictionary(raw_operation)
		result.diagnostics.merge(operation_result.diagnostics)
		if operation_result.is_successful():
			patch.operations.append(operation_result.get_value())
	if result.is_successful():
		result.value = patch
	return result
