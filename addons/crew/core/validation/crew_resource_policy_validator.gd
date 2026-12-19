class_name CREWResourcePolicyValidator
extends RefCounted
## Validates row-level semantics that cannot be checked by reflection alone.
##
## This validator never mutates Resources. A collection must be complete before
## uniqueness is reported as valid or invalid; indexed/lazy views therefore
## expose a deferred note instead of making a claim from one page.


func validate_projection(
		projection: CREWTabularProjection,
		complete: bool = true,
		include_unique: bool = true,
) -> CREWResourcePolicyValidationResult:
	var result := CREWResourcePolicyValidationResult.new()
	result.is_complete = complete
	if projection == null or projection.definition == null:
		return result
	result.checked_row_count = projection.rows.size()
	var unique_values: Dictionary = {}
	for descriptor in projection.columns:
		if descriptor == null or descriptor.metadata == null:
			continue
		var metadata := descriptor.metadata
		if metadata.is_unique and not metadata.is_identity:
			result.add_note(
				"Unique validation for '%s' is unavailable because only indexed identity properties are supported." \
						% descriptor.display_name()
			)
			continue
		if metadata.is_unique:
			unique_values[descriptor.property_name] = {}
	for row in projection.rows:
		if row == null:
			continue
		for descriptor in projection.columns:
			if descriptor == null or descriptor.metadata == null:
				continue
			var metadata := descriptor.metadata
			var value: Variant = row.get_value(descriptor.property_name)
			if metadata.is_required and value == null:
				result.add_issue(CREWResourcePolicyIssue.new(
					row.row_key,
					descriptor.property_name,
					&"CREW_RESOURCE_REQUIRED_VALUE_MISSING",
					"Required property '%s' is null." % descriptor.display_name(),
					CREWQueryDiagnostic.Severity.ERROR,
				))
			if not metadata.is_unique:
				continue
			if not complete or not include_unique:
				continue
			if value == null:
				continue
			var key := _value_key(value)
			var values: Dictionary = unique_values[descriptor.property_name]
			if not values.has(key):
				values[key] = []
			var matching_rows: Array = values[key]
			matching_rows.append(row.row_key)
			values[key] = matching_rows
	for descriptor in projection.columns:
		if descriptor == null or descriptor.metadata == null or not descriptor.metadata.is_unique:
			continue
		if not complete or not include_unique:
			result.add_note(
				"Unique validation for '%s' is deferred until the complete collection is loaded." \
						% descriptor.display_name()
			)
			continue
		var values: Dictionary = unique_values.get(descriptor.property_name, {})
		for key in values:
			var matching_rows: Array = values[key]
			if matching_rows.size() < 2:
				continue
			for row_key in matching_rows:
				result.add_issue(CREWResourcePolicyIssue.new(
					String(row_key),
					descriptor.property_name,
					&"CREW_RESOURCE_UNIQUE_VALUE_DUPLICATE",
					"Unique property '%s' is duplicated in this collection." % descriptor.display_name(),
					CREWQueryDiagnostic.Severity.ERROR,
				))
	return result


func _value_key(value: Variant) -> String:
	return "%d:%s" % [typeof(value), var_to_str(value)]
