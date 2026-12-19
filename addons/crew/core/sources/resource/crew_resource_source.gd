class_name CREWResourceSource
extends CREWDefinitionSource
## File-first source for project-owned .tres and .res Resource instances.

var root_path: String
var script_filter: Script
var _reflector: CREWResourceReflector
var _index: CREWResourceSourceIndex
var _identity_lookup_cache: Dictionary = {}


func _init(
		_root_path: String = "res://",
		_script_filter: Script = null,
		_resource_reflector: CREWResourceReflector = null,
) -> void:
	super(&"resource", CREWSourceCapabilities.resource_source())
	root_path = _root_path.simplify_path()
	script_filter = _script_filter
	_reflector = (
			_resource_reflector
			if _resource_reflector != null
			else CREWResourceReflector.new()
	)


func discover() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var resources: Array[CREWDefinitionSourceRecord] = []
	var directory := DirAccess.open(root_path)
	if directory == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_ROOT_MISSING",
				"Content folder '%s' could not be opened." % root_path,
			),
		)
		return result
	_scan_directory(root_path, resources, result)
	resources.sort_custom(func(a: CREWDefinitionSourceRecord, b: CREWDefinitionSourceRecord) -> bool:
		return a.locator.naturalnocasecmp_to(b.locator) < 0
	)
	result.value = resources
	return result


func discover_index(force_rebuild: bool = false) -> CREWOperationResult:
	## Returns the in-memory source index, rebuilding it only after a cheap
	## file-set/signature check detects a change or the caller requests it.
	var result := CREWOperationResult.new()
	if not force_rebuild and _index != null and _index.is_current():
		result.value = _index
		return result
	if _index != null:
		invalidate_index()
	var built := CREWResourceSourceIndex.new(root_path, script_filter).build()
	result.diagnostics.merge(built.diagnostics)
	if built.is_successful():
		_index = built.get_value() as CREWResourceSourceIndex
		result.value = _index
	return result


func cached_index() -> CREWResourceSourceIndex:
	## Returns the last installed index without performing a filesystem check.
	##
	## Editor callers use this after the folder watcher has invalidated the source;
	## runtime callers should use discover_index() when freshness is not otherwise
	## managed by an application-owned watcher.
	return _index


func install_index(index: CREWResourceSourceIndex) -> bool:
	if index == null or index.root_path != root_path:
		return false
	if index.script_filter != script_filter:
		return false
	_index = index
	_identity_lookup_cache.clear()
	return true


func invalidate_index() -> void:
	## Invalidates derived index and identity lookup state after source changes.
	_index = null
	_identity_lookup_cache.clear()


func find_by_uid(uid: String) -> CREWOperationResult:
	## Finds the source record identified by a Godot Resource UID.
	var result := CREWOperationResult.new()
	if uid.strip_edges().is_empty():
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_UID_REQUIRED",
				"A non-empty Resource UID is required for lookup.",
			)
		)
		return result
	var indexed := discover_index()
	result.diagnostics.merge(indexed.diagnostics)
	var index := indexed.get_value() as CREWResourceSourceIndex
	if index == null:
		return result
	var matches := index.entries_for_uid(uid)
	if matches.is_empty():
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_UID_NOT_FOUND",
				"No Resource with UID '%s' was found below '%s'." % [uid, root_path],
			)
		)
		return result
	if matches.size() > 1:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_UID_DUPLICATE",
				"Resource UID '%s' appears more than once below '%s'." % [uid, root_path],
			)
		)
		return result
	var read_result := read_indexed(matches[0].locator, matches[0].index_revision)
	result.diagnostics.merge(read_result.diagnostics)
	result.value = read_result.get_value()
	return result


func find_by_identity(
		resource_script: Script,
		property_name: StringName,
		identity_value: Variant,
) -> CREWOperationResult:
	## Finds all source records matching an explicit metadata identity.
	##
	## Each identity value is cached independently after matching-type resources
	## are materialized. A lookup for one value must never be reused for another
	## value, because identity fields are user-authored and may be invalid or
	## duplicated. Identity is not assumed to be unique; callers that require
	## uniqueness should declare `.unique()` and validate the result.
	var result := CREWOperationResult.new()
	if resource_script == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SCRIPT_REQUIRED",
				"A Resource script is required for identity lookup.",
			)
		)
		return result
	if property_name == &"":
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_IDENTITY_PROPERTY_REQUIRED",
				"An identity property is required for identity lookup.",
			)
		)
		return result
	var reflected := _reflector.reflect(resource_script)
	result.diagnostics.merge(reflected.diagnostics)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if descriptor == null or descriptor.identity_property_name != property_name:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_IDENTITY_PROPERTY_INVALID",
				"Resource script '%s' does not declare '%s' as its identity property." \
						% [resource_script.resource_path, property_name],
			)
		)
		return result
	var indexed := discover_index()
	result.diagnostics.merge(indexed.diagnostics)
	var index := indexed.get_value() as CREWResourceSourceIndex
	if index == null:
		return result
	var cache_key := "%s|%s" % [resource_script.resource_path, property_name]
	var identity_cache: Dictionary = {}
	var cached_identity_cache: Variant = _identity_lookup_cache.get(cache_key, null)
	var has_identity_cache := cached_identity_cache is Dictionary
	if has_identity_cache:
		identity_cache = cached_identity_cache
	var identity_key := _identity_cache_key(identity_value)
	var locators: Array = identity_cache.get(identity_key, [])
	if not has_identity_cache:
		for entry in index.entries:
			if not _entry_matches_script(entry, resource_script):
				continue
			var loaded := load_indexed_resource(entry.locator, entry.index_revision)
			result.diagnostics.merge(loaded.diagnostics)
			var resource := loaded.get_value() as Resource
			if resource == null:
				continue
			var entry_identity_key := _identity_cache_key(resource.get(String(property_name)))
			var entry_locators: Array = identity_cache.get(entry_identity_key, [])
			entry_locators.append(entry.locator)
			identity_cache[entry_identity_key] = entry_locators
		_identity_lookup_cache[cache_key] = identity_cache
		locators = identity_cache.get(identity_key, [])
	var records: Array[CREWDefinitionSourceRecord] = []
	for locator in locators:
		var entry := index.entry_for_locator(String(locator))
		if entry == null:
			continue
		var read_result := read_indexed(entry.locator, entry.index_revision)
		result.diagnostics.merge(read_result.diagnostics)
		var record := read_result.get_value() as CREWDefinitionSourceRecord
		if record != null:
			records.append(record)
	result.value = records
	return result


func read(locator: String, expected_revision: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result):
		return result
	var current_revision := _revision(locator)
	if expected_revision != "" and expected_revision != current_revision:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_STALE",
				"Resource '%s' changed since it was read." % locator,
			),
		)
		return result
	var loaded := ResourceLoader.load(locator, "", _content_read_cache_mode()) as Resource
	if loaded == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_READ_FAILED",
				"Resource '%s' could not be loaded." % locator,
			),
		)
		return result
	result.value = CREWDefinitionSourceRecord.new(source_id, locator, loaded, current_revision)
	return result


func read_indexed(locator: String, expected_index_revision: String = "") -> CREWOperationResult:
	## Reads a Resource after checking its cheap index revision.
	##
	## The returned record still receives the full content revision used by
	## authoring operations. The index revision only avoids hashing every file
	## before a page is requested.
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result):
		return result
	var current_index_revision := index_revision(locator)
	if expected_index_revision != "" and expected_index_revision != current_index_revision:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_STALE",
				"Resource '%s' changed since it was indexed." % locator,
			)
		)
		return result
	return read(locator)


func load_indexed_resource(
		locator: String,
		expected_index_revision: String = "",
) -> CREWOperationResult:
	## Loads a Resource for index planning without calculating its full revision.
	##
	## This is intended for transient ordering or classification work. Call
	## read_indexed() when a source record with an authoring-safe revision is
	## required.
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result):
		return result
	var current_index_revision := index_revision(locator)
	if expected_index_revision != "" and expected_index_revision != current_index_revision:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_STALE",
				"Resource '%s' changed since it was indexed." % locator,
			)
		)
		return result
	var loaded := ResourceLoader.load(locator, "", _content_read_cache_mode()) as Resource
	if loaded == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_READ_FAILED",
				"Resource '%s' could not be loaded." % locator,
			)
		)
		return result
	result.value = loaded
	return result


func index_revision(locator: String) -> String:
	return calculate_index_revision(locator)


func _content_read_cache_mode() -> int:
	# The editor workbench and Godot's native Inspector must operate on the same
	# in-memory Resource instance so Inspector edits, undo/redo, and Resource.changed
	# are observable by the table. Runtime callers retain the isolated read path.
	return (
		ResourceLoader.CACHE_MODE_REUSE
		if Engine.is_editor_hint()
		else ResourceLoader.CACHE_MODE_IGNORE
	)


static func calculate_index_revision(locator: String) -> String:
	if not FileAccess.file_exists(locator):
		return ""
	var file := FileAccess.open(locator, FileAccess.READ)
	if file == null:
		return ""
	return "%d:%d" % [FileAccess.get_modified_time(locator), file.get_length()]


func create(script: Script, locator: String, values: Dictionary = {}) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if script == null or not script.can_instantiate():
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SCRIPT_REQUIRED",
				"A constructible Resource script is required to create a definition.",
			),
		)
		return result
	if not _validate_create_target(locator, result):
		return result
	var resource := script.new() as Resource
	if resource == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_CREATE_FAILED",
				"Resource script '%s' did not create a Resource." % script.resource_path,
			),
		)
		return result
	for property_name in values:
		if not _has_property(resource, StringName(property_name)):
			result.add_diagnostic(
				CREWQueryDiagnostic.new(
					&"CREW_RESOURCE_SOURCE_UNKNOWN_PROPERTY",
					"Resource '%s' has no writable property '%s'." % [locator, property_name],
				),
			)
			return result
		resource.set(String(property_name), values[property_name])
	var save_error := ResourceSaver.save(resource, locator)
	if save_error != OK:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SAVE_FAILED",
				"Could not save Resource '%s' (error %d)." % [locator, save_error],
			),
		)
		return result
	result.value = CREWDefinitionSourceRecord.new(source_id, locator, resource, _revision(locator))
	invalidate_index()
	return result


func duplicate(
		locator: String,
		target_locator: String,
		expected_revision: String = "",
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result) or not _validate_create_target(target_locator, result):
		return result
	var current_revision := _revision(locator)
	if expected_revision != "" and expected_revision != current_revision:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_STALE",
				"Resource '%s' changed before it was duplicated." % locator,
			)
		)
		return result
	var original := ResourceLoader.load(locator, "", ResourceLoader.CACHE_MODE_IGNORE) as Resource
	if original == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_READ_FAILED",
				"Resource '%s' could not be loaded for duplication." % locator,
			)
		)
		return result
	var copy := original.duplicate(true) as Resource
	if copy == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_DUPLICATE_FAILED",
				"Resource '%s' could not be duplicated." % locator,
			)
		)
		return result
	var save_error := ResourceSaver.save(copy, target_locator)
	if save_error != OK:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SAVE_FAILED",
				"Could not save duplicated Resource '%s' (error %d)." % [target_locator, save_error],
			)
		)
		return result
	result.value = CREWDefinitionSourceRecord.new(
		source_id,
		target_locator,
		copy,
		_revision(target_locator),
	)
	invalidate_index()
	return result


func update(
		locator: String,
		resource: Resource,
		expected_revision: String = "",
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result) or resource == null:
		return result
	var current_revision := _revision(locator)
	if expected_revision != "" and expected_revision != current_revision:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_STALE",
				"Resource '%s' changed before the update was committed." % locator,
			),
		)
		return result
	var save_error := ResourceSaver.save(resource, locator)
	if save_error != OK:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SAVE_FAILED",
				"Could not save Resource '%s' (error %d)." % [locator, save_error],
			),
		)
		return result
	result.value = CREWDefinitionSourceRecord.new(source_id, locator, resource, _revision(locator))
	invalidate_index()
	return result


func move(locator: String, target_locator: String, expected_revision: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result) or not _validate_locator(target_locator, result):
		return result
	if not _validate_resource_extension(target_locator, result):
		return result
	if locator.get_extension().to_lower() != target_locator.get_extension().to_lower():
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_EXTENSION_CHANGE",
				"Resource moves must preserve the source extension: '%s' to '%s'." \
						% [locator, target_locator],
			),
		)
		return result
	var current_revision := _revision(locator)
	if expected_revision != "" and expected_revision != current_revision:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_STALE",
				"Resource '%s' changed before it was moved." % locator,
			),
		)
		return result
	if FileAccess.file_exists(target_locator):
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_TARGET_EXISTS",
				"Move target '%s' already exists." % target_locator,
			),
		)
		return result
	var move_error := DirAccess.rename_absolute(locator, target_locator)
	if move_error != OK:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_MOVE_FAILED",
				"Could not move Resource '%s' to '%s' (error %d)." \
						% [locator, target_locator, move_error],
			),
		)
		return result
	result.value = target_locator
	invalidate_index()
	return result


func delete(locator: String, expected_revision: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result):
		return result
	var current_revision := _revision(locator)
	if expected_revision != "" and expected_revision != current_revision:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_STALE",
				"Resource '%s' changed before deletion." % locator,
			),
		)
		return result
	var remove_error := DirAccess.remove_absolute(locator)
	if remove_error != OK:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_DELETE_FAILED",
				"Could not delete Resource '%s' (error %d)." % [locator, remove_error],
			),
		)
		return result
	result.value = true
	invalidate_index()
	return result


func descriptor_for(record: CREWDefinitionSourceRecord) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if record == null or record.declared_script == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SCRIPT_MISSING",
				"Resource '%s' does not declare a custom Resource script." % record.locator,
			),
		)
		return result
	return _reflector.reflect(record.declared_script)


func validate_create_target(locator: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	_validate_create_target(locator, result)
	return result


func validate_move_target(locator: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _validate_locator(locator, result):
		return result
	if not _validate_resource_extension(locator, result):
		return result
	if FileAccess.file_exists(locator):
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_TARGET_EXISTS",
				"Move target '%s' already exists." % locator,
			),
		)
	return result


func _scan_directory(path: String, resources: Array[CREWDefinitionSourceRecord], result: CREWOperationResult) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SCAN_FAILED",
				"Could not scan content folder '%s'." % path,
			)
		)
		return
	var files := directory.get_files()
	files.sort()
	for file_name in files:
		var locator := (path.path_join(file_name)).simplify_path()
		if not _is_resource_file(file_name):
			continue
		var loaded := _load_for_discovery(locator)
		if loaded == null:
			result.diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_RESOURCE_SOURCE_READ_FAILED",
					"Resource '%s' could not be loaded during discovery." % locator,
				)
			)
			continue
		var declared_script := loaded.get_script() as Script
		if script_filter != null and declared_script != script_filter:
			continue
		resources.append(
			CREWDefinitionSourceRecord.new(source_id, locator, loaded, _revision(locator))
		)
	var directories := directory.get_directories()
	directories.sort()
	for directory_name in directories:
		_scan_directory(path.path_join(directory_name).simplify_path(), resources, result)


func _load_for_discovery(locator: String) -> Resource:
	var cache_mode := (
		ResourceLoader.CACHE_MODE_REUSE
		if Engine.is_editor_hint()
		else ResourceLoader.CACHE_MODE_IGNORE
	)
	return ResourceLoader.load(locator, "", cache_mode) as Resource


func _validate_locator(locator: String, result: CREWOperationResult) -> bool:
	var normalized := locator.simplify_path()
	var root := root_path.trim_suffix("/")
	var inside := normalized == root or normalized.begins_with(root + "/")
	if root == "res:" or root == "res://":
		inside = normalized.begins_with("res://")
	if not inside:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_PATH_OUTSIDE_ROOT",
				"Resource path '%s' is outside source root '%s'." % [locator, root_path],
			),
		)
		return false
	return true


func _validate_create_target(locator: String, result: CREWOperationResult) -> bool:
	if not _validate_locator(locator, result) or not _validate_resource_extension(locator, result):
		return false
	if FileAccess.file_exists(locator):
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_EXISTS",
				"Resource target '%s' already exists." % locator,
			),
		)
		return false
	return true


func _validate_resource_extension(locator: String, result: CREWOperationResult) -> bool:
	var extension := locator.get_extension().to_lower()
	if extension != "tres" and extension != "res":
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_EXTENSION",
				"Resource definitions must use .tres or .res: '%s'." % locator,
			),
		)
		return false
	return true


func _revision(locator: String) -> String:
	if not FileAccess.file_exists(locator):
		return ""
	return FileAccess.get_sha256(locator)


func _has_property(resource: Object, property_name: StringName) -> bool:
	for property_info in resource.get_property_list():
		if StringName(property_info.get("name", &"")) == property_name:
			return true
	return false


func _is_resource_file(file_name: String) -> bool:
	var extension := file_name.get_extension().to_lower()
	return extension == "tres" or extension == "res"


func _entry_matches_script(entry: CREWResourceSourceIndexEntry, resource_script: Script) -> bool:
	if entry == null or resource_script == null:
		return false
	var global_name := StringName(resource_script.get_global_name())
	return entry.script_path == resource_script.resource_path \
			or (
				entry.script_path.is_empty()
				and global_name != &""
				and entry.script_class_name == global_name
			)


func _identity_cache_key(value: Variant) -> String:
	## Keeps semantically equal primitive identity values in one cache bucket.
	if value is StringName or value is String:
		return "string:%s" % String(value)
	return "%d:%s" % [typeof(value), var_to_str(value)]
