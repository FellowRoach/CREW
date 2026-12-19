class_name CREWContentPatchResolver
extends RefCounted
## Resolves data-only packages over duplicated Resources.
##
## Original authored Resources are never modified and no ResourceSaver call is
## made here. A resolved catalog is a new view that can be queried or exposed
## to a game-owned content service.

var _reflector: CREWResourceReflector
var _handler_registry: CREWContentPatchHandlerRegistry
var last_report := CREWContentPatchResolutionReport.new()


func _init(
		resource_reflector: CREWResourceReflector = null,
		handler_registry: CREWContentPatchHandlerRegistry = null,
) -> void:
	_reflector = resource_reflector if resource_reflector != null else CREWResourceReflector.new()
	_handler_registry = handler_registry


func resolve(
		catalog: CREWContentCatalog,
		packages: Array = [],
		handler_registry: CREWContentPatchHandlerRegistry = null,
		context: CREWContentPatchContext = null,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	last_report = CREWContentPatchResolutionReport.new()
	if catalog == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_CATALOG_REQUIRED",
			"A catalog is required before content patches can be resolved.",
		)
		return result
	var order_result := CREWContentPackageOrderer.new().order(packages)
	result.diagnostics.merge(order_result.diagnostics)
	if not order_result.is_successful():
		return result
	var ordered: Array = order_result.get_value()
	for ordered_package in ordered:
		last_report.ordered_package_ids.append(String(ordered_package.package_id))
	var resolved := _duplicate_catalog(catalog, result)
	for package in ordered:
		if package == null:
			continue
		for patch_index in package.patches.size():
			var patch: CREWContentPatch = package.patches[patch_index]
			if patch == null or patch.target == null:
				result.diagnostics.add_error(
					&"CREW_CONTENT_PATCH_INVALID",
					"Package '%s' contains an invalid patch at index %d." % [package.package_id, patch_index],
				)
				continue
			var matches := resolved.find_matches(
				patch.target.content_id,
				patch.target.collection_key,
				patch.target.resource_type,
			)
			if matches.is_empty():
				var missing_diagnostic := CREWQueryDiagnostic.new(
					&"CREW_CONTENT_PATCH_TARGET_NOT_FOUND",
					"Package '%s' could not find content '%s'." % [package.package_id, patch.target.content_id],
				)
				missing_diagnostic.related_object = patch.target
				result.diagnostics.add(missing_diagnostic)
				_record_conflict(package, patch_index, -1, patch.target, "", missing_diagnostic)
				continue
			if matches.size() > 1:
				var ambiguous_diagnostic := CREWQueryDiagnostic.new(
					&"CREW_CONTENT_PATCH_TARGET_AMBIGUOUS",
					"Package '%s' matched %d entries for content '%s'; add collection or resource_type." % [package.package_id, matches.size(), patch.target.content_id],
				)
				ambiguous_diagnostic.related_object = patch.target
				result.diagnostics.add(ambiguous_diagnostic)
				_record_conflict(package, patch_index, -1, patch.target, "", ambiguous_diagnostic)
				continue
			var entry: CREWContentCatalogEntry = matches[0]
			var patch_succeeded := true
			for operation_index in patch.operations.size():
				var operation: CREWContentPatchOperation = patch.operations[operation_index]
				var applied := _apply_operation(
					entry,
					operation,
					handler_registry if handler_registry != null else _handler_registry,
					context,
				)
				result.diagnostics.merge(applied.diagnostics)
				if applied.is_successful():
					entry.provenance.append("%s:%d:%s" % [package.package_id, patch_index, operation.path])
					last_report.applied_operation_count += 1
				else:
					patch_succeeded = false
					_record_conflict(
						package,
						patch_index,
						operation_index,
						patch.target,
						operation.path,
						applied.diagnostics.first_error(),
					)
			if patch_succeeded:
				entry.revision = "%s+%s.%d" % [entry.revision, package.package_id, patch_index]
		result.value = resolved
	return result


func _record_conflict(
		package: CREWContentPackage,
		patch_index: int,
		operation_index: int,
		target: CREWContentPatchTarget,
		path: String,
		diagnostic: CREWQueryDiagnostic,
) -> void:
	if package == null or diagnostic == null:
		return
	last_report.add_conflict(CREWContentPatchConflict.new(
		package.package_id,
		patch_index,
		operation_index,
		target,
		path,
		diagnostic.code,
		diagnostic.message,
	))


func _duplicate_catalog(catalog: CREWContentCatalog, result: CREWOperationResult) -> CREWContentCatalog:
	var resolved := CREWContentCatalog.new()
	for entry in catalog.entries:
		if entry == null or entry.resource == null:
			continue
		var copy := entry.resource.duplicate(true) as Resource
		if copy == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PATCH_RESOURCE_DUPLICATE_FAILED",
				"Resource '%s' could not be duplicated for patch resolution." % entry.locator,
				entry,
			)
			continue
		var resolved_entry := CREWContentCatalogEntry.new(
			entry.content_id,
			entry.collection_key,
			entry.declared_script,
			entry.locator,
			entry.revision,
			copy,
		)
		resolved_entry.provenance = entry.provenance.duplicate()
		resolved.add(resolved_entry)
	return resolved


func _apply_operation(
		entry: CREWContentCatalogEntry,
		operation: CREWContentPatchOperation,
		handler_registry: CREWContentPatchHandlerRegistry = null,
		context: CREWContentPatchContext = null,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if operation == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_OPERATION_INVALID",
			"A content patch operation is required.",
		)
		return result
	if operation.operation == CREWContentPatchOperation.Operation.CUSTOM:
		if handler_registry == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PATCH_HANDLER_REQUIRED",
				"Custom patch '%s' requires an explicitly registered handler." % operation.custom_kind,
			)
			return result
		var handler := handler_registry.handler_for(entry, operation)
		if handler == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PATCH_HANDLER_NOT_FOUND",
				"No registered handler accepts custom patch '%s'." % operation.custom_kind,
			)
			return result
		return handler.apply(entry, operation, context if context != null else CREWContentPatchContext.new())
	if operation.path.is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_PATH_REQUIRED",
			"A content patch operation requires a property path.",
		)
		return result
	var segments := _path_segments(operation.path)
	if segments.is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_PATH_INVALID",
			"Content patch path '%s' is invalid." % operation.path,
		)
		return result
	var reflected := _reflector.reflect(entry.declared_script)
	result.diagnostics.merge(reflected.diagnostics)
	if not reflected.is_successful():
		return result
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	var top_descriptor := descriptor.property(StringName(segments[0])) if descriptor != null else null
	if top_descriptor == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_PROPERTY_UNKNOWN",
			"Resource '%s' has no declared property '%s'." % [entry.locator, segments[0]],
		)
		return result
	if top_descriptor.metadata.patch_policy == CREWPropertyMetadata.PatchPolicy.IMMUTABLE:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_IMMUTABLE_PROPERTY",
			"Property '%s' is immutable and cannot be patched." % segments[0],
			top_descriptor,
		)
		return result
	if top_descriptor.metadata.patch_policy == CREWPropertyMetadata.PatchPolicy.REPLACE_ONLY \
			and (operation.operation != CREWContentPatchOperation.Operation.SET or segments.size() != 1):
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_REPLACE_ONLY",
			"Property '%s' only accepts a root set operation." % segments[0],
			top_descriptor,
		)
		return result
	match operation.operation:
		CREWContentPatchOperation.Operation.SET:
			var current: Variant = _get_value(entry.resource, segments)
			var value: Variant = _coerce_value(operation.value, current, top_descriptor)
			if segments.size() == 1 and not top_descriptor.accepts_value(value):
				result.diagnostics.add_error(
					&"CREW_CONTENT_PATCH_VALUE_TYPE",
					"Value for '%s' does not match the declared Resource property type." % segments[0],
				)
				return result
			return _set_value(entry.resource, segments, value)
		CREWContentPatchOperation.Operation.UNSET:
			return _unset_value(entry.resource, segments, top_descriptor)
		CREWContentPatchOperation.Operation.MERGE:
			if not operation.value is Dictionary:
				result.diagnostics.add_error(
					&"CREW_CONTENT_PATCH_MERGE_OBJECT_REQUIRED",
					"Merge operation '%s' requires a dictionary value." % operation.path,
				)
				return result
			var merge_target: Variant = _get_value(entry.resource, segments)
			if not merge_target is Dictionary:
				result.diagnostics.add_error(
					&"CREW_CONTENT_PATCH_MERGE_TARGET_REQUIRED",
					"Merge target '%s' is not a dictionary." % operation.path,
				)
				return result
			(merge_target as Dictionary).merge(operation.value as Dictionary, true)
			return result
		CREWContentPatchOperation.Operation.INSERT:
			var insert_target: Variant = _get_value(entry.resource, segments)
			if not insert_target is Array:
				result.diagnostics.add_error(
					&"CREW_CONTENT_PATCH_INSERT_TARGET_REQUIRED",
					"Insert target '%s' is not an array." % operation.path,
				)
				return result
			var array := insert_target as Array
			var insert_at := operation.index if operation.index >= 0 else array.size()
			if insert_at > array.size():
				result.diagnostics.add_error(
					&"CREW_CONTENT_PATCH_INDEX_INVALID",
					"Insert index %d is outside array '%s'." % [insert_at, operation.path],
				)
				return result
			array.insert(insert_at, operation.value)
			return result
		CREWContentPatchOperation.Operation.REMOVE:
			return _remove_value(entry.resource, segments, operation.index)
	return result


func _path_segments(path: String) -> PackedStringArray:
	var segments := PackedStringArray()
	for segment in path.split(":"):
		var cleaned := segment.strip_edges()
		if cleaned.is_empty():
			return PackedStringArray()
		segments.append(cleaned)
	return segments


func _get_value(root: Variant, segments: PackedStringArray) -> Variant:
	var current: Variant = root
	for segment in segments:
		if current is Resource:
			current = (current as Resource).get(segment)
		elif current is Dictionary:
			current = _dictionary_get(current as Dictionary, segment)
		elif current is Array:
			var array_index := _array_index(segment, (current as Array).size())
			if array_index < 0:
				return null
			current = (current as Array)[array_index]
		else:
			return null
	return current


func _set_value(root: Variant, segments: PackedStringArray, value: Variant) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var parent_result := _parent_for(root, segments)
	result.diagnostics.merge(parent_result.diagnostics)
	if not parent_result.is_successful():
		return result
	var parent: Variant = parent_result.value
	var key := String(segments[segments.size() - 1])
	if parent is Resource:
		(parent as Resource).set(key, value)
	elif parent is Dictionary:
		_dictionary_set(parent as Dictionary, key, value)
	elif parent is Array:
		var index := _array_index(key, (parent as Array).size())
		if index < 0:
			result.diagnostics.add_error(&"CREW_CONTENT_PATCH_INDEX_INVALID", "Array index '%s' is invalid." % key)
			return result
		(parent as Array)[index] = value
	else:
		result.diagnostics.add_error(&"CREW_CONTENT_PATCH_TARGET_INVALID", "Patch path '%s' has no writable parent." % ":".join(segments))
	return result


func _unset_value(root: Variant, segments: PackedStringArray, descriptor: CREWPropertyDescriptor) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if segments.size() == 1 and not descriptor.accepts_value(null):
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_REQUIRED_PROPERTY",
			"Required property '%s' cannot be unset." % segments[0],
		)
		return result
	var parent_result := _parent_for(root, segments)
	result.diagnostics.merge(parent_result.diagnostics)
	if not parent_result.is_successful():
		return result
	var parent: Variant = parent_result.value
	var key := String(segments[segments.size() - 1])
	if parent is Resource:
		(parent as Resource).set(key, null)
	elif parent is Dictionary:
		_dictionary_erase(parent as Dictionary, key)
	else:
		result.diagnostics.add_error(&"CREW_CONTENT_PATCH_UNSET_INVALID", "Only Resource properties and dictionary keys can be unset.")
	return result


func _remove_value(root: Variant, segments: PackedStringArray, requested_index: int) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var target: Variant = _get_value(root, segments)
	if target is Array and requested_index >= 0:
		var array := target as Array
		if requested_index >= array.size():
			result.diagnostics.add_error(&"CREW_CONTENT_PATCH_INDEX_INVALID", "Remove index %d is outside array '%s'." % [requested_index, ":".join(segments)])
			return result
		array.remove_at(requested_index)
		return result
	var parent_result := _parent_for(root, segments)
	result.diagnostics.merge(parent_result.diagnostics)
	if not parent_result.is_successful():
		return result
	var parent: Variant = parent_result.value
	var key := String(segments[segments.size() - 1])
	if parent is Array:
		var index := _array_index(key, (parent as Array).size())
		if index < 0:
			result.diagnostics.add_error(&"CREW_CONTENT_PATCH_INDEX_INVALID", "Array index '%s' is invalid." % key)
			return result
		(parent as Array).remove_at(index)
	elif parent is Dictionary:
		_dictionary_erase(parent as Dictionary, key)
	else:
		result.diagnostics.add_error(&"CREW_CONTENT_PATCH_REMOVE_INVALID", "Remove path '%s' does not address an array element or dictionary key." % ":".join(segments))
	return result


func _parent_for(root: Variant, segments: PackedStringArray) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if segments.size() <= 1:
		result.value = root
		return result
	var current: Variant = root
	for offset in range(segments.size() - 1):
		var segment := String(segments[offset])
		if current is Resource:
			if not _resource_has_property(current as Resource, segment):
				result.diagnostics.add_error(&"CREW_CONTENT_PATCH_PATH_UNKNOWN", "Resource path segment '%s' does not exist." % segment)
				return result
			current = (current as Resource).get(segment)
		elif current is Dictionary:
			if not _dictionary_has(current as Dictionary, segment):
				result.diagnostics.add_error(&"CREW_CONTENT_PATCH_PATH_UNKNOWN", "Dictionary path segment '%s' does not exist." % segment)
				return result
			current = _dictionary_get(current as Dictionary, segment)
		elif current is Array:
			var index := _array_index(segment, (current as Array).size())
			if index < 0:
				result.diagnostics.add_error(&"CREW_CONTENT_PATCH_INDEX_INVALID", "Array index '%s' is invalid." % segment)
				return result
			current = (current as Array)[index]
		else:
			result.diagnostics.add_error(&"CREW_CONTENT_PATCH_PATH_INVALID", "Path segment '%s' is not traversable." % segment)
			return result
		if current == null:
			result.diagnostics.add_error(&"CREW_CONTENT_PATCH_PATH_INVALID", "Path segment '%s' resolves to null." % segment)
			return result
	result.value = current
	return result


func _coerce_value(value: Variant, current: Variant, descriptor: CREWPropertyDescriptor) -> Variant:
	if value is String and descriptor != null and descriptor.value_type == TYPE_STRING_NAME:
		return StringName(value)
	if typeof(value) == TYPE_INT and descriptor != null and descriptor.value_type == TYPE_FLOAT:
		return float(value)
	if typeof(value) == TYPE_FLOAT and descriptor != null and descriptor.value_type == TYPE_INT:
		var integral_value := int(value)
		if is_equal_approx(value, float(integral_value)):
			return integral_value
	if value is String and current is StringName:
		return StringName(value)
	if typeof(value) == TYPE_INT and typeof(current) == TYPE_FLOAT:
		return float(value)
	return value


func _resource_has_property(resource: Resource, property_name: String) -> bool:
	for property in resource.get_property_list():
		if String(property.get("name", "")) == property_name:
			return true
	return false


func _dictionary_has(dictionary: Dictionary, key: String) -> bool:
	return dictionary.has(key) or dictionary.has(StringName(key))


func _dictionary_get(dictionary: Dictionary, key: String) -> Variant:
	if dictionary.has(key):
		return dictionary[key]
	return dictionary.get(StringName(key))


func _dictionary_set(dictionary: Dictionary, key: String, value: Variant) -> void:
	if dictionary.has(StringName(key)) and not dictionary.has(key):
		dictionary[StringName(key)] = value
	else:
		dictionary[key] = value


func _dictionary_erase(dictionary: Dictionary, key: String) -> void:
	dictionary.erase(key)
	dictionary.erase(StringName(key))


func _array_index(segment: String, size: int) -> int:
	if not segment.is_valid_int():
		return -1
	var index := int(segment)
	return index if index >= 0 and index < size else -1
