class_name CREWResourceAvailabilitySource
extends CREWDefinitionSource
## Read-only derived source that exposes currently available Resources.
##
## The evaluator is project-owned. It receives `(resource, context)` and must
## return bool, or a CREWOperationResult whose value is bool. This lets a game
## express milestones, counters, quests, DLC rules, or any other domain policy
## without adding gameplay vocabulary to CREW metadata core.

var _base_source: CREWDefinitionSource
var _availability_evaluator: Callable
var _context: Variant


func _init(
		base_source: CREWDefinitionSource,
		availability_evaluator: Callable,
		context: Variant = null,
) -> void:
	var capabilities := CREWSourceCapabilities.new()
	capabilities.can_discover = base_source != null and base_source.capabilities.can_discover
	capabilities.can_read = base_source != null and base_source.capabilities.can_read
	capabilities.supports_human_readable_output = true
	capabilities.supports_external_assets = true
	capabilities.supports_subresources = true
	super(&"availability", capabilities)
	_base_source = base_source
	_availability_evaluator = availability_evaluator
	_context = context


func discover() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_configuration(result):
		return result
	var discovered := _base_source.discover()
	result.diagnostics.merge(discovered.diagnostics)
	if discovered.get_value() == null:
		return result
	result.value = _filter_records(discovered.get_value() as Array, result)
	return result


func read(locator: String, expected_revision: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_configuration(result):
		return result
	var read_result := _base_source.read(locator, expected_revision)
	result.diagnostics.merge(read_result.diagnostics)
	if read_result.get_value() == null:
		return result
	var filtered := _filter_records([read_result.get_value()], result)
	if filtered.is_empty() and result.is_successful():
		result.diagnostics.add_error(
			&"CREW_RESOURCE_UNAVAILABLE",
			"Resource '%s' is not available under the current runtime context." % locator,
		)
		return result
	result.value = filtered[0] if not filtered.is_empty() else null
	return result


func set_context(context: Variant) -> void:
	_context = context


func _filter_records(records: Array, result: CREWOperationResult) -> Array[CREWDefinitionSourceRecord]:
	var available: Array[CREWDefinitionSourceRecord] = []
	for candidate in records:
		if not candidate is CREWDefinitionSourceRecord:
			continue
		var evaluated: Variant = _availability_evaluator.call(
			(candidate as CREWDefinitionSourceRecord).resource,
			_context,
		)
		if evaluated is CREWOperationResult:
			var operation := evaluated as CREWOperationResult
			result.diagnostics.merge(operation.diagnostics)
			evaluated = operation.get_value()
		if not evaluated is bool:
			result.diagnostics.add_error(
				&"CREW_AVAILABILITY_RESULT_INVALID",
				"Availability evaluators must return bool or CREWOperationResult<bool>.",
				candidate,
			)
			continue
		if evaluated:
			available.append(candidate as CREWDefinitionSourceRecord)
	return available


func _validate_configuration(result: CREWOperationResult) -> bool:
	if _base_source == null:
		result.diagnostics.add_error(
			&"CREW_AVAILABILITY_SOURCE_REQUIRED",
			"An availability source requires a base definition source.",
		)
		return false
	if not _availability_evaluator.is_valid():
		result.diagnostics.add_error(
			&"CREW_AVAILABILITY_EVALUATOR_REQUIRED",
			"An availability source requires a project-owned evaluator.",
		)
		return false
	return true
