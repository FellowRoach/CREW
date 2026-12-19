class_name CREWMemoryResourceSource
extends CREWDefinitionSource
## Non-persistent source for runtime state and derived projections.
##
## This source keeps Resource instances in memory only. It never calls
## ResourceSaver and is intentionally separate from authored Resource files.

var _records: Array[CREWDefinitionSourceRecord] = []
var _next_key := 1


func _init(
		initial_resources: Array[Resource] = [],
		memory_source_id: StringName = &"memory",
) -> void:
	super(memory_source_id, CREWSourceCapabilities.memory_source())
	for resource in initial_resources:
		upsert(resource)


func discover() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.value = _records.duplicate()
	return result


func read(locator: String, _expected_revision: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	for record in _records:
		if record.locator == locator:
			result.value = record
			return result
	result.diagnostics.add_error(
		&"CREW_MEMORY_SOURCE_NOT_FOUND",
		"In-memory Resource '%s' was not found." % locator,
	)
	return result


func upsert(resource: Resource, locator: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if resource == null:
		result.diagnostics.add_error(
			&"CREW_MEMORY_SOURCE_RESOURCE_REQUIRED",
			"An in-memory Resource source cannot store null.",
		)
		return result
	var resolved_locator := locator.strip_edges()
	if resolved_locator.is_empty():
		resolved_locator = "memory://%d" % _next_key
		_next_key += 1
	for index in _records.size():
		if _records[index].locator == resolved_locator:
			_records[index] = CREWDefinitionSourceRecord.new(
				source_id,
				resolved_locator,
				resource,
				"memory",
			)
			result.value = _records[index]
			return result
	var record := CREWDefinitionSourceRecord.new(
			source_id,
			resolved_locator,
			resource,
			"memory",
	)
	_records.append(record)
	result.value = record
	return result


func remove(locator: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	for index in _records.size():
		if _records[index].locator == locator:
			_records.remove_at(index)
			result.value = true
			return result
	result.diagnostics.add_error(
		&"CREW_MEMORY_SOURCE_NOT_FOUND",
		"In-memory Resource '%s' was not found." % locator,
	)
	return result


func clear() -> void:
	_records.clear()
