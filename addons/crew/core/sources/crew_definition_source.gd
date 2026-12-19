class_name CREWDefinitionSource
extends RefCounted
## Source contract consumed by the workbench and query services.

var source_id: StringName
var capabilities: CREWSourceCapabilities


func _init(
		_id: StringName = &"",
		_source_capabilities: CREWSourceCapabilities = null,
) -> void:
	source_id = _id
	capabilities = (
			_source_capabilities
			if _source_capabilities != null
			else CREWSourceCapabilities.new()
	)


func discover() -> CREWOperationResult:
	return _unsupported(&"discover", &"CREW_SOURCE_DISCOVER_UNSUPPORTED")


func read(_locator: String, _expected_revision: String = "") -> CREWOperationResult:
	return _unsupported(&"read", &"CREW_SOURCE_READ_UNSUPPORTED")


func create(_script: Script, _locator: String, _values: Dictionary = {}) -> CREWOperationResult:
	return _unsupported(&"create", &"CREW_SOURCE_CREATE_UNSUPPORTED")


func duplicate(
		_locator: String,
		_target_locator: String,
		_expected_revision: String = "",
) -> CREWOperationResult:
	return _unsupported(&"duplicate", &"CREW_SOURCE_DUPLICATE_UNSUPPORTED")


func update(
		_locator: String,
		_resource: Resource,
		_expected_revision: String = "",
) -> CREWOperationResult:
	return _unsupported(&"update", &"CREW_SOURCE_UPDATE_UNSUPPORTED")


func move(
		_locator: String,
		_target_locator: String,
		_expected_revision: String = "",
) -> CREWOperationResult:
	return _unsupported(&"move", &"CREW_SOURCE_MOVE_UNSUPPORTED")


func delete(_locator: String, _expected_revision: String = "") -> CREWOperationResult:
	return _unsupported(&"delete", &"CREW_SOURCE_DELETE_UNSUPPORTED")


func _unsupported(operation: StringName, code: StringName) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.add_diagnostic(
		CREWQueryDiagnostic.new(
			code,
			"Source '%s' does not support %s." % [source_id, operation],
		),
	)
	return result
