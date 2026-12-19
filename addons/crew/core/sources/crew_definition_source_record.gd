class_name CREWDefinitionSourceRecord
extends RefCounted
## One source-owned Resource instance and its stale-write revision.

var source_id: StringName = &""
var locator: String = ""
var row_key: String = ""
var resource: Resource
var declared_script: Script
var revision: String = ""
var diagnostics: CREWDiagnostics = CREWDiagnostics.new()


func _init(
		_source_id: StringName = &"",
		_locator: String = "",
		_resource: Resource = null,
		_revision: String = "",
) -> void:
	source_id = _source_id
	locator = _locator
	row_key = _locator
	resource = _resource
	revision = _revision
	if resource != null:
		declared_script = resource.get_script()


func has_explicit_identity(descriptor: CREWDefinitionDescriptor) -> bool:
	return descriptor != null and descriptor.has_explicit_identity()

