class_name CREWContentPatchContext
extends RefCounted
## Game-owned context for resolving resources referenced by custom patch handlers.
##
## CREW supplies a conservative default ResourceLoader path. Games may inject a
## loader when mods use a mounted PCK or a virtual filesystem.
## that needs additional validation.

var mod_root: String = ""
var source_label: String = ""
var data: Dictionary = {}
var _resource_loader: Callable


func _init(
		_root: String = "",
		_loader: Callable = Callable(),
		_context_data: Dictionary = {},
) -> void:
	mod_root = _root.strip_edges().simplify_path()
	_resource_loader = _loader
	data = _context_data.duplicate(true)


## Resolves a package-relative path against the injected mod root.
func resolve_path(relative_path: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var requested := relative_path.strip_edges()
	if requested.is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_RESOURCE_PATH_REQUIRED",
			"A custom patch resource reference requires a path.",
		)
		return result
	var normalized := requested.simplify_path()
	if normalized == ".." or normalized.begins_with("../"):
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_RESOURCE_PATH_OUTSIDE_ROOT",
			"Resource reference '%s' escapes the mod root." % relative_path,
		)
		return result
	if normalized.begins_with("res://") or normalized.begins_with("user://"):
		result.value = normalized
		return result
	if mod_root.is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_MOD_ROOT_REQUIRED",
			"A relative resource reference requires a patch mod root.",
		)
		return result
	result.value = mod_root.path_join(normalized).simplify_path()
	return result


## Loads and validates a Resource through the injected or default loader.
func resolve_resource(
		relative_path: String,
		expected_class: String = "",
) -> CREWOperationResult:
	if _resource_loader.is_valid():
		var injected: Variant = _resource_loader.call(relative_path, expected_class)
		if injected is CREWOperationResult:
			return injected
		var injected_result := CREWOperationResult.new()
		injected_result.value = injected
		if injected == null:
			injected_result.diagnostics.add_error(
				&"CREW_CONTENT_PATCH_RESOURCE_LOAD_FAILED",
				"The injected patch loader returned no Resource for '%s'." % relative_path,
			)
			return injected_result
		return _validate_resource(injected as Resource, relative_path, expected_class, injected_result)

	var result := resolve_path(relative_path)
	if not result.is_successful():
		return result
	var resource := ResourceLoader.load(String(result.get_value())) as Resource
	return _validate_resource(resource, relative_path, expected_class, result)


func _validate_resource(
		resource: Resource,
		relative_path: String,
		expected_class: String,
		result: CREWOperationResult,
) -> CREWOperationResult:
	if resource == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_RESOURCE_LOAD_FAILED",
			"Resource '%s' could not be loaded." % relative_path,
		)
		return result
	if not expected_class.is_empty() and not _matches_class(resource, expected_class):
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_RESOURCE_TYPE_MISMATCH",
			"Resource '%s' is '%s', not '%s'." % [relative_path, resource.get_class(), expected_class],
		)
		return result
	result.value = resource
	return result


func _matches_class(resource: Resource, expected_class: String) -> bool:
	if resource.get_class() == expected_class or resource.is_class(expected_class):
		return true
	var script := resource.get_script() as Script
	return script != null and String(script.get_global_name()) == expected_class
