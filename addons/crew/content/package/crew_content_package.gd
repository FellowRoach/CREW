class_name CREWContentPackage
extends RefCounted
## Data-only package containing deterministic content patches.

var package_id: StringName = &""
var priority: int = 0
var dependencies: PackedStringArray = PackedStringArray()
var conflicts: PackedStringArray = PackedStringArray()
var patches: Array = []
var source_label: String = ""


static func from_dictionary(data: Dictionary, label: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var raw_id := String(data.get("mod_id", data.get("package_id", data.get("id", "")))).strip_edges()
	if raw_id.is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PACKAGE_ID_REQUIRED",
			"A content package requires a non-empty mod_id or package_id.",
		)
		return result
	var raw_patches: Variant = data.get("patches", [])
	if not raw_patches is Array:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PACKAGE_PATCHES_ARRAY_REQUIRED",
			"A content package's patches value must be an array.",
		)
		return result
	var package := CREWContentPackage.new()
	package.package_id = StringName(raw_id)
	package.priority = int(data.get("priority", 0))
	package.source_label = label
	package.dependencies = _string_list(
		data.get("dependencies", data.get("requires", [])),
		&"dependencies",
		result,
	)
	package.conflicts = _string_list(data.get("conflicts", []), &"conflicts", result)
	for raw_patch in raw_patches as Array:
		if not raw_patch is Dictionary:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_PATCH_OBJECT_REQUIRED",
				"Every content package patch must be an object.",
			)
			continue
		var patch_result := CREWContentPatch.from_dictionary(
			raw_patch,
			package.package_id,
			label,
		)
		result.diagnostics.merge(patch_result.diagnostics)
		if patch_result.is_successful():
			package.patches.append(patch_result.get_value())
	if result.is_successful():
		result.value = package
	return result


static func _string_list(
		raw_value: Variant,
		field_name: StringName,
		result: CREWOperationResult,
) -> PackedStringArray:
	var values := PackedStringArray()
	if raw_value == null:
		return values
	if not raw_value is Array and not raw_value is PackedStringArray:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PACKAGE_LIST_REQUIRED",
			"Content package '%s' must be an array of package IDs." % field_name,
		)
		return values
	for raw_value_item in raw_value:
		var value := String(raw_value_item).strip_edges()
		if value.is_empty():
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_ID_REQUIRED",
				"Content package '%s' cannot contain an empty package ID." % field_name,
			)
			continue
		values.append(value)
	return values
