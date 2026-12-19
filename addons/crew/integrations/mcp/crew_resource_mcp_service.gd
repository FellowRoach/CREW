class_name CREWResourceMcpService
extends RefCounted
## Optional source-oriented MCP facade backed by the editor's application services.

const DEFAULT_PAGE_SIZE := 25
const MAX_PAGE_SIZE := 100
const MAX_INSPECT_ITEMS := 64
const MAX_VALUE_STRING_LENGTH := 512

var _source: CREWResourceSource
var _projection_service: CREWResourceProjectionService
var _authoring_service: CREWResourceAuthoringService
var _reflector: CREWResourceReflector
var _query_service: CREWProjectionQueryService


func _init(
		resource_source: CREWResourceSource,
		resource_projection_service: CREWResourceProjectionService,
		resource_authoring_service: CREWResourceAuthoringService,
) -> void:
	_source = resource_source
	_projection_service = resource_projection_service
	_authoring_service = resource_authoring_service
	_reflector = CREWResourceReflector.new()
	_query_service = CREWProjectionQueryService.new()


func list_sources() -> CREWOperationResult:
	var required := _source_required()
	if required != null:
		return required
	var result := CREWOperationResult.new()
	result.value = [{
		"source_id": _source.source_id,
		"root_path": _source.root_path,
		"capabilities": _capabilities_as_dictionary(_source.capabilities),
	}]
	return result


func list_types() -> CREWOperationResult:
	var required := _source_required()
	if required != null:
		return required
	var indexed := _source.discover_index()
	if not indexed.is_successful():
		return indexed
	var source_index := indexed.get_value() as CREWResourceSourceIndex
	if source_index == null:
		var missing_index := CREWOperationResult.new()
		missing_index.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_MCP_INDEX_UNAVAILABLE",
				"The Resource source did not return an index for type listing.",
			)
		)
		return missing_index
	var result := CREWOperationResult.new()
	var types: Array[Dictionary] = []
	var seen_scripts: Dictionary = {}
	for entry in source_index.entries:
		var script := _script_for_entry(entry)
		if script == null:
			continue
		var script_key := script.resource_path if not script.resource_path.is_empty() else String(script.get_global_name())
		if seen_scripts.has(script_key):
			continue
		seen_scripts[script_key] = true
		var reflected := _reflector.reflect(script)
		result.diagnostics.merge(reflected.diagnostics)
		var descriptor := reflected.get_value() as CREWDefinitionDescriptor
		if descriptor == null:
			continue
		var columns: Array[String] = []
		for property_descriptor in descriptor.properties:
			columns.append(String(property_descriptor.property_name))
		types.append({
			"type": descriptor.type_name,
			"columns": columns,
			"has_identity": descriptor.has_explicit_identity(),
		})
	result.value = types
	return result


func list_definitions() -> CREWOperationResult:
	## Deprecated compatibility wrapper. MCP hosts should use list_definitions_page().
	var page := list_definitions_page(0, DEFAULT_PAGE_SIZE)
	if not page.is_successful():
		return page
	var result := CREWOperationResult.new()
	result.diagnostics.merge(page.diagnostics)
	var page_value := page.get_value() as Dictionary
	result.value = page_value.get("definitions", []) if page_value != null else []
	return result


func list_definitions_page(
		offset: int = 0,
		limit: int = DEFAULT_PAGE_SIZE,
		script_filter: Script = null,
) -> CREWOperationResult:
	## Lists lightweight source entries without loading Resource instances.
	##
	## The response is bounded for tool and LLM callers. Use `offset` and the
	## returned `has_more` flag to continue instead of requesting an unbounded
	## project scan.
	var required := _source_required()
	if required != null:
		return required
	var result := CREWOperationResult.new()
	var indexed := _source.discover_index()
	result.diagnostics.merge(indexed.diagnostics)
	var source_index := indexed.get_value() as CREWResourceSourceIndex
	if source_index == null or result.diagnostics.has_errors():
		return result
	var matching: Array[CREWResourceSourceIndexEntry] = []
	for entry in source_index.entries:
		if script_filter != null and not _entry_matches_script(entry, script_filter):
			continue
		matching.append(entry)
	var effective_offset := maxi(offset, 0)
	var effective_limit := clampi(limit, 1, MAX_PAGE_SIZE)
	var end := mini(effective_offset + effective_limit, matching.size())
	var definitions: Array[Dictionary] = []
	for index in range(effective_offset, end):
		var entry := matching[index]
		definitions.append({
			"locator": entry.locator,
			"source_id": entry.source_id,
			"row_key": entry.row_key,
			"revision": entry.index_revision,
			"content_revision": entry.revision,
			"uid": entry.uid,
			"resource_type": String(entry.resource_type),
			"script_class": String(entry.script_class_name),
			"script_path": entry.script_path,
		})
	result.value = {
		"offset": effective_offset,
		"limit": effective_limit,
		"total_count": matching.size(),
		"has_more": end < matching.size(),
		"definitions": definitions,
	}
	return result


func query_page(
		resource_script: Script,
		page_index: int = 0,
		page_size: int = DEFAULT_PAGE_SIZE,
		selected_columns: Array[StringName] = [],
		predicate: CREWQueryExpression = null,
		order_property: StringName = &"",
		descending: bool = false,
) -> CREWOperationResult:
	## Executes one bounded projection page through the normal collection facade.
	##
	## This is an adapter-shaped API for MCP hosts: it returns stable column names,
	## source locators, and summarized values rather than raw Resource objects.
	var result := CREWOperationResult.new()
	var required := _source_required()
	if required != null:
		return required
	if resource_script == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_MCP_SCRIPT_REQUIRED",
				"A Resource script is required for a bounded query page.",
			)
		)
		return result
	var effective_page := maxi(page_index, 0)
	var effective_size := clampi(page_size, 1, MAX_PAGE_SIZE)
	var collection := CREWResourceCollection.new(
		_source,
		resource_script,
		_reflector,
		_projection_service,
		_query_service,
	)
	if predicate != null:
		collection = collection.where(predicate)
	if not selected_columns.is_empty():
		collection = collection.project(selected_columns)
	if order_property != &"":
		collection = collection.order_by(order_property, descending)
	var page_result := collection.page(effective_page, effective_size).all()
	return _serialize_page_result(page_result, effective_page, effective_size)


func find_by_identity(
		resource_script: Script,
		identity_value: Variant,
		selected_columns: Array[StringName] = [],
) -> CREWOperationResult:
	## Returns a bounded identity lookup through the Resource source index.
	var result := CREWOperationResult.new()
	var required := _source_required()
	if required != null:
		return required
	if resource_script == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_MCP_SCRIPT_REQUIRED",
				"A Resource script is required for identity lookup.",
			)
		)
		return result
	var collection := CREWResourceCollection.new(
		_source,
		resource_script,
		_reflector,
		_projection_service,
		_query_service,
	)
	if not selected_columns.is_empty():
		collection = collection.project(selected_columns)
	return _serialize_page_result(
		collection.limit(MAX_PAGE_SIZE).find_by_id(identity_value),
		0,
		MAX_PAGE_SIZE,
	)


func inspect_definition(locator: String) -> CREWOperationResult:
	var required := _source_required()
	if required != null:
		return required
	var read_result := _source.read(locator)
	if not read_result.is_successful():
		return read_result
	var record := read_result.get_value() as CREWDefinitionSourceRecord
	if record == null:
		var missing_record := CREWOperationResult.new()
		missing_record.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_MCP_RECORD_UNAVAILABLE",
				"Resource '%s' could not be represented as a source record." % locator,
			)
		)
		return missing_record
	var descriptor_result := _source.descriptor_for(record)
	var result := CREWOperationResult.new()
	result.diagnostics.merge(descriptor_result.diagnostics)
	var descriptor := descriptor_result.get_value() as CREWDefinitionDescriptor
	var properties: Dictionary[StringName, Variant] = {}
	if descriptor != null:
		for property_descriptor in descriptor.properties:
			properties[property_descriptor.property_name] = _summarize_value(
				record.resource.get(String(property_descriptor.property_name))
			)
	result.value = {
		"locator": record.locator,
		"source_id": record.source_id,
		"revision": record.revision,
		"type": descriptor.type_name if descriptor != null else &"",
		"properties": properties,
	}
	return result


func preview_create(
		script: Script,
		target_locator: String,
		values: Dictionary = {},
) -> CREWOperationResult:
	return _authoring_service.preview_create(script, target_locator, values)


func preview_update(
		locator: String,
		property_name: StringName,
		value: Variant,
) -> CREWOperationResult:
	var read_result := _source.read(locator)
	if not read_result.is_successful():
		return read_result
	return _authoring_service.preview_update_property(
		read_result.get_value() as CREWDefinitionSourceRecord,
		property_name,
		value,
	)


func preview_move(locator: String, target_locator: String) -> CREWOperationResult:
	var read_result := _source.read(locator)
	if not read_result.is_successful():
		return read_result
	return _authoring_service.preview_move(
		read_result.get_value() as CREWDefinitionSourceRecord,
		target_locator,
	)


func preview_delete(locator: String) -> CREWOperationResult:
	var read_result := _source.read(locator)
	if not read_result.is_successful():
		return read_result
	return _authoring_service.preview_delete(read_result.get_value() as CREWDefinitionSourceRecord)


func commit(preview: CREWResourceMutationPreview) -> CREWOperationResult:
	return _authoring_service.commit(preview)


func _capabilities_as_dictionary(capabilities: CREWSourceCapabilities) -> Dictionary:
	return {
		"discover": capabilities.can_discover,
		"read": capabilities.can_read,
		"create": capabilities.can_create,
		"update": capabilities.can_update,
		"move": capabilities.can_move,
		"delete": capabilities.can_delete,
		"watch": capabilities.can_watch,
		"external_assets": capabilities.supports_external_assets,
		"subresources": capabilities.supports_subresources,
	}


func _source_required() -> CREWOperationResult:
	if _source != null:
		return null
	var result := CREWOperationResult.new()
	result.add_diagnostic(
		CREWQueryDiagnostic.new(
			&"CREW_RESOURCE_MCP_SOURCE_REQUIRED",
			"A Resource source is required for the MCP operation.",
		)
	)
	return result


func _script_for_entry(entry: CREWResourceSourceIndexEntry) -> Script:
	if entry == null:
		return null
	if not entry.script_path.is_empty():
		if not ResourceLoader.exists(entry.script_path):
			return null
		return load(entry.script_path) as Script
	if entry.script_class_name == &"":
		return null
	for global_class in ProjectSettings.get_global_class_list():
		if StringName(global_class.get("class", &"")) != entry.script_class_name:
			continue
		var global_path := String(global_class.get("path", ""))
		if not ResourceLoader.exists(global_path):
			return null
		return load(global_path) as Script
	return null


func _entry_matches_script(
		entry: CREWResourceSourceIndexEntry,
		resource_script: Script,
) -> bool:
	if entry == null or resource_script == null:
		return false
	if not resource_script.resource_path.is_empty() \
			and entry.script_path == resource_script.resource_path:
		return true
	var global_name := StringName(resource_script.get_global_name())
	return entry.script_path.is_empty() \
			and global_name != &"" \
			and entry.script_class_name == global_name


func _serialize_page_result(
		page_result: CREWProjectionQueryResult,
		page_index: int,
		page_size: int,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.diagnostics.merge(page_result.diagnostics)
	if result.diagnostics.has_errors():
		return result
	var columns: Array[Dictionary] = []
	for column in page_result.columns:
		columns.append({
			"name": String(column.property_name),
			"type": type_string(column.value_type),
			"native_type": String(column.native_type_name),
		})
	var rows: Array[Dictionary] = []
	for row in page_result.rows:
		var values: Dictionary = {}
		for column in page_result.columns:
			values[String(column.property_name)] = _summarize_value(
				row.get_value(column.property_name),
			)
		var record := row.source_record
		var source_uid := ""
		if record != null:
			var uid := ResourceLoader.get_resource_uid(record.locator)
			if uid != ResourceUID.INVALID_ID:
				source_uid = ResourceUID.id_to_text(uid)
		rows.append({
			"row_key": row.row_key,
			"source_locator": record.locator if record != null else row.row_key,
			"source_uid": source_uid,
			"values": values,
		})
	var offset := maxi(page_index, 0) * page_size
	result.value = {
		"page": maxi(page_index, 0),
		"page_size": page_size,
		"offset": offset,
		"total_count": page_result.total_count,
		"has_more": offset + rows.size() < page_result.total_count,
		"columns": columns,
		"rows": rows,
	}
	return result


func _summarize_value(value: Variant, depth: int = 0) -> Variant:
	if depth > 2:
		return "<nested value>"
	if value == null:
		return null
	if value is StringName:
		return String(value)
	if value is String:
		var text_value := String(value)
		return text_value if text_value.length() <= MAX_VALUE_STRING_LENGTH else \
			text_value.substr(0, MAX_VALUE_STRING_LENGTH) + "…"
	if value is Array:
		var array_value: Array = value
		var summarized_array: Array[Variant] = []
		for index in mini(array_value.size(), MAX_INSPECT_ITEMS):
			summarized_array.append(_summarize_value(array_value[index], depth + 1))
		if array_value.size() > MAX_INSPECT_ITEMS:
			summarized_array.append("<%d more item(s)>" % (array_value.size() - MAX_INSPECT_ITEMS))
		return summarized_array
	if value is Dictionary:
		var dictionary_value: Dictionary = value
		var summarized_dictionary: Dictionary = {}
		var keys := dictionary_value.keys()
		for index in mini(keys.size(), MAX_INSPECT_ITEMS):
			var key: Variant = keys[index]
			summarized_dictionary[_summarize_value(key, depth + 1)] = _summarize_value(
				dictionary_value[key],
				depth + 1,
			)
		if keys.size() > MAX_INSPECT_ITEMS:
			summarized_dictionary["<truncated>"] = "%d more item(s)" % (keys.size() - MAX_INSPECT_ITEMS)
		return summarized_dictionary
	if typeof(value) != TYPE_OBJECT:
		return value
	if value is Resource:
		var resource := value as Resource
		return {
			"kind": "resource",
			"type": resource.get_class(),
			"path": resource.resource_path,
		}
	return str(value)
