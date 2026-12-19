class_name CREWResourceProjectionService
extends RefCounted
## Converts source records into projections without exposing physical paths to
## query consumers.

var _reflector: CREWResourceReflector


func _init(resource_reflector: CREWResourceReflector = null) -> void:
	_reflector = resource_reflector if resource_reflector != null else CREWResourceReflector.new()


func project(
		records: Array[CREWDefinitionSourceRecord],
		descriptor: CREWDefinitionDescriptor = null,
	) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if records.is_empty() and descriptor == null:
		result.value = null
		return result
	var selected_descriptor := descriptor
	if selected_descriptor == null:
		for record in records:
			if record != null and record.declared_script != null:
				var reflected := _reflector.reflect(record.declared_script)
				result.diagnostics.merge(reflected.diagnostics)
				selected_descriptor = reflected.get_value() as CREWDefinitionDescriptor
				if selected_descriptor != null:
					break
	if selected_descriptor == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_PROJECTION_DESCRIPTOR_REQUIRED",
				"A reflected definition descriptor is required to build a projection.",
			)
		)
		return result
	var source_id: StringName = records[0].source_id if not records.is_empty() else &""
	var projection := CREWTabularProjection.new(
			selected_descriptor.type_name,
			source_id,
			selected_descriptor,
		)
	for record in records:
		if record == null or record.resource == null:
			continue
		if record.declared_script != selected_descriptor.declared_script:
			continue
		projection.add_record(record)
	result.value = projection
	return result


func project_discovered(
		records: Array[CREWDefinitionSourceRecord],
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var grouped: Dictionary = {}
	for record in records:
		if record == null or record.declared_script == null:
			continue
		var key := record.declared_script.resource_path
		if not grouped.has(key):
			grouped[key] = []
		grouped[key].append(record)
	var projections: Array[CREWTabularProjection] = []
	for key in grouped:
		var group: Array[CREWDefinitionSourceRecord] = []
		for candidate in grouped[key]:
			if candidate is CREWDefinitionSourceRecord:
				group.append(candidate)
		var projected := project(group)
		result.diagnostics.merge(projected.diagnostics)
		if projected.get_value() != null:
			projections.append(projected.get_value() as CREWTabularProjection)
	result.value = projections
	return result
