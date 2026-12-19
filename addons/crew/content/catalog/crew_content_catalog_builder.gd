class_name CREWContentCatalogBuilder
extends RefCounted
## Builds a stable-ID catalog from an existing definition source.

var _reflector: CREWResourceReflector


func _init(resource_reflector: CREWResourceReflector = null) -> void:
	_reflector = resource_reflector if resource_reflector != null else CREWResourceReflector.new()


func build(
		source: CREWDefinitionSource,
		collection_key_overrides: Dictionary = {},
	) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if source == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_CATALOG_SOURCE_REQUIRED",
			"A definition source is required to build a content catalog.",
		)
		return result
	var discovered := source.discover()
	result.diagnostics.merge(discovered.diagnostics)
	if not discovered.is_successful():
		return result
	var catalog := CREWContentCatalog.new()
	for record in discovered.get_value() as Array:
		if record == null or record.resource == null:
			continue
		var reflected := _reflector.reflect(record.declared_script)
		result.diagnostics.merge(reflected.diagnostics)
		if not reflected.is_successful():
			continue
		var descriptor := reflected.get_value() as CREWDefinitionDescriptor
		if descriptor == null or not descriptor.has_explicit_identity():
			result.diagnostics.add_error(
				&"CREW_CONTENT_CATALOG_IDENTITY_REQUIRED",
				"Resource '%s' cannot enter a content catalog without explicit identity metadata." % record.locator,
				record,
			)
			continue
		var metadata_validation := descriptor.metadata.validate(descriptor.properties, true)
		result.diagnostics.merge(metadata_validation.diagnostics)
		if not metadata_validation.is_successful():
			continue
		var identity_value: Variant = record.resource.get(String(descriptor.identity_property_name))
		var content_id_result := _stable_id(identity_value)
		result.diagnostics.merge(content_id_result.diagnostics)
		if not content_id_result.is_successful():
			continue
		var collection_key := descriptor.metadata.default_collection_key
		var override_key := _collection_override(collection_key_overrides, descriptor)
		if override_key != &"":
			collection_key = override_key
		var entry := CREWContentCatalogEntry.new(
			content_id_result.get_value() as StringName,
			collection_key,
			record.declared_script,
			record.locator,
			record.revision,
			record.resource,
		)
		var duplicate := catalog.find_matches(entry.content_id, entry.collection_key, entry.script_path())
		if not duplicate.is_empty():
			result.diagnostics.add_error(
				&"CREW_CONTENT_CATALOG_DUPLICATE_ID",
				"Content ID '%s' is duplicated in collection '%s'." % [entry.content_id, entry.collection_key],
				entry,
			)
			continue
		catalog.add(entry)
	result.value = catalog
	return result


func _collection_override(overrides: Dictionary, descriptor: CREWDefinitionDescriptor) -> StringName:
	if descriptor == null:
		return &""
	var script_path := String(descriptor.declared_script.resource_path) if descriptor.declared_script != null else ""
	if not script_path.is_empty() and overrides.has(script_path):
		return StringName(overrides[script_path])
	if overrides.has(descriptor.type_name):
		return StringName(overrides[descriptor.type_name])
	return &""


func _stable_id(value: Variant) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if value == null or typeof(value) == TYPE_OBJECT or typeof(value) == TYPE_ARRAY or typeof(value) == TYPE_DICTIONARY:
		result.diagnostics.add_error(
			&"CREW_CONTENT_CATALOG_IDENTITY_TYPE",
			"Content identity must be a non-empty String, StringName, or integer.",
		)
		return result
	var converted := String(value).strip_edges()
	if converted.is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_CATALOG_IDENTITY_EMPTY",
			"Content identity cannot be empty.",
		)
		return result
	result.value = StringName(converted)
	return result
