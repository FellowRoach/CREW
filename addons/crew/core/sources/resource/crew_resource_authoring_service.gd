class_name CREWResourceAuthoringService
extends RefCounted
## Source-oriented creation and property mutation used by both editor and MCP.

var _source: CREWResourceSource
var _reflector: CREWResourceReflector


func _init(
		resource_source: CREWResourceSource,
		resource_reflector: CREWResourceReflector = null,
) -> void:
	_source = resource_source
	_reflector = resource_reflector if resource_reflector != null else CREWResourceReflector.new()


func create(
		script: Script,
		target_locator: String,
		values: Dictionary = {},
	) -> CREWOperationResult:
	if target_locator.is_empty():
		return _error(&"CREW_AUTHORING_TARGET_REQUIRED", "Creation requires an explicit target path.")
	return _source.create(script, target_locator, values)


func preview_create(
		script: Script,
		target_locator: String,
		values: Dictionary = {},
	) -> CREWOperationResult:
	if script == null or not script.can_instantiate():
		return _error(&"CREW_AUTHORING_SCRIPT_REQUIRED", "A constructible Resource script is required.")
	if target_locator.is_empty():
		return _error(&"CREW_AUTHORING_TARGET_REQUIRED", "Creation requires an explicit target path.")
	var target_validation := _source.validate_create_target(target_locator)
	if not target_validation.is_successful():
		return target_validation
	var preview := CREWResourceMutationPreview.new()
	preview.ticket = CREWResourceMutationTicket.new()
	preview.ticket.operation = CREWResourceMutationTicket.Operation.CREATE
	preview.ticket.source_id = _source.source_id
	preview.ticket.locator = target_locator
	preview.ticket.target_locator = target_locator
	preview.ticket.definition_script = script
	preview.ticket.values = values.duplicate()
	preview.summary = "Create Resource '%s'." % target_locator
	var result := CREWOperationResult.new()
	result.value = preview
	return result


func preview_duplicate(
		record: CREWDefinitionSourceRecord,
		target_locator: String,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if record == null or record.resource == null:
		return _error(&"CREW_AUTHORING_RECORD_REQUIRED", "A source record is required for duplication.")
	if target_locator.is_empty():
		return _error(&"CREW_AUTHORING_TARGET_REQUIRED", "Duplication requires an explicit target path.")
	var target_validation := _source.validate_create_target(target_locator)
	if not target_validation.is_successful():
		return target_validation
	var preview := CREWResourceMutationPreview.new()
	preview.ticket = CREWResourceMutationTicket.new()
	preview.ticket.operation = CREWResourceMutationTicket.Operation.DUPLICATE
	preview.ticket.source_id = record.source_id
	preview.ticket.locator = record.locator
	preview.ticket.target_locator = target_locator
	preview.ticket.expected_revision = record.revision
	preview.summary = "Duplicate Resource '%s' as '%s'." % [record.locator, target_locator]
	result.value = preview
	return result


func update_property(
		record: CREWDefinitionSourceRecord,
		property_name: StringName,
		value: Variant,
	) -> CREWOperationResult:
	var preview_result := preview_update_property(record, property_name, value)
	if not preview_result.is_successful():
		return preview_result
	return commit(preview_result.get_value() as CREWResourceMutationPreview)


func preview_update_property(
		record: CREWDefinitionSourceRecord,
		property_name: StringName,
		value: Variant,
	) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if record == null or record.resource == null:
		return _error(&"CREW_AUTHORING_RECORD_REQUIRED", "A source record is required for update.")
	var descriptor_result := _reflector.reflect(record.declared_script)
	result.diagnostics.merge(descriptor_result.diagnostics)
	var definition := descriptor_result.get_value() as CREWDefinitionDescriptor
	var descriptor := definition.property(property_name) if definition != null else null
	if descriptor == null:
		result.add_diagnostic(CREWQueryDiagnostic.new(
			&"CREW_AUTHORING_UNKNOWN_PROPERTY",
			"Resource '%s' has no declared property '%s'." % [record.locator, property_name],
		))
		return result
	if not descriptor.accepts_value(value):
		result.add_diagnostic(CREWQueryDiagnostic.new(
			&"CREW_AUTHORING_VALUE_TYPE",
			"Value for '%s' does not match the reflected property type." % property_name,
		))
		return result
	if descriptor.metadata.patch_policy == CREWPropertyMetadata.PatchPolicy.IMMUTABLE:
		result.add_diagnostic(CREWQueryDiagnostic.new(
			&"CREW_AUTHORING_IMMUTABLE_PROPERTY",
			"Resource property '%s' is immutable." % property_name,
		))
		return result
	var candidate := record.resource.duplicate(true) as Resource
	if candidate == null:
		result.add_diagnostic(CREWQueryDiagnostic.new(
			&"CREW_AUTHORING_VALUE_REJECTED",
			"Resource '%s' rejected update of '%s'." % [record.locator, property_name],
		))
		return result
	candidate.set(String(property_name), value)
	var preview := CREWResourceMutationPreview.new()
	preview.ticket = CREWResourceMutationTicket.new()
	preview.ticket.operation = CREWResourceMutationTicket.Operation.UPDATE
	preview.ticket.source_id = record.source_id
	preview.ticket.locator = record.locator
	preview.ticket.expected_revision = record.revision
	preview.ticket.property_name = property_name
	preview.ticket.value = value
	preview.ticket.candidate_resource = candidate
	preview.summary = "Update '%s' in Resource '%s'." % [property_name, record.locator]
	preview.diagnostics.merge(result.diagnostics)
	result.value = preview
	return result


func preview_move(record: CREWDefinitionSourceRecord, target_locator: String) -> CREWOperationResult:
	if record == null:
		return _error(&"CREW_AUTHORING_RECORD_REQUIRED", "A source record is required for move.")
	if target_locator.is_empty():
		return _error(&"CREW_AUTHORING_TARGET_REQUIRED", "Move requires an explicit target path.")
	var target_validation := _source.validate_move_target(target_locator)
	if not target_validation.is_successful():
		return target_validation
	if record.locator.get_extension().to_lower() != target_locator.get_extension().to_lower():
		return _error(
			&"CREW_AUTHORING_EXTENSION_CHANGE",
			"Resource moves must preserve the source extension.",
		)
	var preview := CREWResourceMutationPreview.new()
	preview.ticket = CREWResourceMutationTicket.new()
	preview.ticket.operation = CREWResourceMutationTicket.Operation.MOVE
	preview.ticket.source_id = record.source_id
	preview.ticket.locator = record.locator
	preview.ticket.target_locator = target_locator
	preview.ticket.expected_revision = record.revision
	preview.summary = "Move Resource '%s' to '%s'." % [record.locator, target_locator]
	preview.diagnostics.merge(target_validation.diagnostics)
	var result := CREWOperationResult.new()
	result.value = preview
	return result


func move(record: CREWDefinitionSourceRecord, target_locator: String) -> CREWOperationResult:
	var preview := preview_move(record, target_locator)
	if not preview.is_successful():
		return preview
	return commit(preview.get_value() as CREWResourceMutationPreview)


func preview_delete(record: CREWDefinitionSourceRecord) -> CREWOperationResult:
	if record == null:
		return _error(&"CREW_AUTHORING_RECORD_REQUIRED", "A source record is required for delete.")
	var preview := CREWResourceMutationPreview.new()
	preview.ticket = CREWResourceMutationTicket.new()
	preview.ticket.operation = CREWResourceMutationTicket.Operation.DELETE
	preview.ticket.source_id = record.source_id
	preview.ticket.locator = record.locator
	preview.ticket.expected_revision = record.revision
	preview.summary = "Delete Resource '%s'." % record.locator
	preview.destructive = true
	var result := CREWOperationResult.new()
	result.value = preview
	return result


func delete(record: CREWDefinitionSourceRecord) -> CREWOperationResult:
	var preview := preview_delete(record)
	if not preview.is_successful():
		return preview
	return commit(preview.get_value() as CREWResourceMutationPreview)


func commit(preview: CREWResourceMutationPreview) -> CREWOperationResult:
	if preview == null or not preview.is_successful():
		return _error(&"CREW_AUTHORING_PREVIEW_REQUIRED", "A successful mutation preview is required.")
	if not preview.ticket.consume():
		return _error(&"CREW_AUTHORING_TICKET_CONSUMED", "Mutation tickets can only be committed once.")
	match preview.ticket.operation:
		CREWResourceMutationTicket.Operation.CREATE:
			return _source.create(
				preview.ticket.definition_script,
				preview.ticket.target_locator,
				preview.ticket.values,
			)
		CREWResourceMutationTicket.Operation.DUPLICATE:
			return _source.duplicate(
				preview.ticket.locator,
				preview.ticket.target_locator,
				preview.ticket.expected_revision,
			)
		CREWResourceMutationTicket.Operation.UPDATE:
			return _source.update(
				preview.ticket.locator,
				preview.ticket.candidate_resource,
				preview.ticket.expected_revision,
			)
		CREWResourceMutationTicket.Operation.MOVE:
			return _source.move(
				preview.ticket.locator,
				preview.ticket.target_locator,
				preview.ticket.expected_revision,
			)
		CREWResourceMutationTicket.Operation.DELETE:
			return _source.delete(
				preview.ticket.locator,
				preview.ticket.expected_revision,
			)
	return _error(&"CREW_AUTHORING_OPERATION_UNKNOWN", "Unknown Resource mutation operation.")


func _error(code: StringName, message: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.add_diagnostic(CREWQueryDiagnostic.new(code, message))
	return result
