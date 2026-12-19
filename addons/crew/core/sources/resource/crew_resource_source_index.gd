class_name CREWResourceSourceIndex
extends RefCounted
## Lightweight, path-first index for a Resource source.
##
## Building the index reads Resource headers and file fingerprints but does not
## deserialize Resource instances. Use read_page() to materialize only the
## requested window through the source adapter.

const HEADER_BYTES := 64 * 1024

var root_path: String = ""
var script_filter: Script
var entries: Array[CREWResourceSourceIndexEntry] = []
var _source_locators: Array[String] = []
var _source_revisions: Dictionary = {}
var _entries_by_locator: Dictionary = {}
var _entries_by_uid: Dictionary = {}
var _build_directories: Array[String] = []
var _build_files: Array[String] = []
var _build_diagnostics := CREWDiagnostics.new()
var _build_started := false
var _build_complete := false
var _build_processed_files := 0


func _init(_root_path: String = "res://", _script_filter: Script = null) -> void:
	root_path = _root_path.simplify_path()
	script_filter = _script_filter


func build() -> CREWOperationResult:
	var result := begin_build()
	if not result.is_successful():
		return result
	while true:
		var step_result := build_step(256)
		result.diagnostics.merge(step_result.diagnostics)
		var state := step_result.get_value() as Dictionary
		if state != null and bool(state.get("done", false)):
			result.value = self
			return result
	return result


func begin_build() -> CREWOperationResult:
	## Starts an incremental index build without scanning the project in one call.
	var result := CREWOperationResult.new()
	entries.clear()
	_source_locators.clear()
	_source_revisions.clear()
	_entries_by_locator.clear()
	_entries_by_uid.clear()
	_build_directories.clear()
	_build_files.clear()
	_build_diagnostics = CREWDiagnostics.new()
	_build_started = false
	_build_complete = false
	_build_processed_files = 0
	var directory := DirAccess.open(root_path)
	if directory == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_ROOT_MISSING",
				"Content folder '%s' could not be opened." % root_path,
			),
		)
		return result
	_build_directories.append(root_path)
	_build_started = true
	result.value = self
	return result


func build_step(file_budget: int = 32) -> CREWOperationResult:
	## Processes at most `file_budget` Resource files and yields state for a UI loop.
	##
	## The index is not complete until `done` is true. Callers can keep using a
	## previously installed index while this candidate is being built.
	var result := CREWOperationResult.new()
	if not _build_started:
		return begin_build()
	if _build_complete:
		result.value = _build_state()
		return result
	var budget := maxi(file_budget, 1)
	var processed := 0
	var prior_diagnostic_count := _build_diagnostics.size()
	while processed < budget:
		if _build_files.is_empty():
			if _build_directories.is_empty():
				_finish_build()
				break
			_queue_directory(_build_directories.pop_front())
			if _build_files.is_empty():
				continue
		var locator: String = String(_build_files.pop_front())
		_source_locators.append(locator)
		var entry := _index_file(locator)
		if entry == null:
			_build_diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_RESOURCE_SOURCE_INDEX_FAILED",
					"Resource '%s' could not be indexed." % locator,
				)
			)
		elif script_filter == null or _entry_matches_filter(entry):
			entries.append(entry)
		_build_processed_files += 1
		processed += 1
	if not _build_complete and _build_files.is_empty() and _build_directories.is_empty():
		_finish_build()
	for diagnostic_index in range(prior_diagnostic_count, _build_diagnostics.size()):
		result.diagnostics.add(_build_diagnostics.entries[diagnostic_index])
	result.value = _build_state()
	return result


func is_build_complete() -> bool:
	return _build_complete


func build_processed_files() -> int:
	return _build_processed_files


func _build_state() -> Dictionary:
	return {
		"done": _build_complete,
		"processed_files": _build_processed_files,
		"queued_files": _build_files.size(),
		"queued_directories": _build_directories.size(),
		"index": self,
	}


func _queue_directory(path: String) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		_build_diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_SCAN_FAILED",
				"Could not scan content folder '%s'." % path,
			)
		)
		return
	var files := directory.get_files()
	files.sort()
	for file_name in files:
		if _is_resource_file(file_name):
			_build_files.append(path.path_join(file_name).simplify_path())
	var directories := directory.get_directories()
	directories.sort()
	for directory_name in directories:
		_build_directories.append(path.path_join(directory_name).simplify_path())


func _entry_matches_filter(entry: CREWResourceSourceIndexEntry) -> bool:
	if script_filter == null:
		return true
	if entry.script_path.is_empty():
		return false
	return entry.script_path == script_filter.resource_path


func _finish_build() -> void:
	if _build_complete:
		return
	for locator in _source_locators:
		_source_revisions[locator] = CREWResourceSource.calculate_index_revision(locator)
	entries.sort_custom(func(a: CREWResourceSourceIndexEntry, b: CREWResourceSourceIndexEntry) -> bool:
		return a.locator.naturalnocasecmp_to(b.locator) < 0
	)
	_rebuild_lookup_maps()
	_build_complete = true


func is_current() -> bool:
	## Checks the cheap source signature without opening Resource headers.
	##
	## A changed file set or modification-time/size signature invalidates the
	## index. The bounded header scan is performed only when a rebuild is needed.
	var current_locators: Array[String] = []
	_collect_resource_locators(root_path, current_locators)
	if current_locators.size() != _source_locators.size():
		return false
	var known_locators := {}
	for locator in _source_locators:
		known_locators[locator] = true
	for locator in current_locators:
		if not known_locators.has(locator):
			return false
		if _source_revisions.get(locator, "") != CREWResourceSource.calculate_index_revision(locator):
			return false
	return true


func size() -> int:
	return entries.size()


func entry_at(index: int) -> CREWResourceSourceIndexEntry:
	return entries[index] if index >= 0 and index < entries.size() else null


func entry_for_locator(locator: String) -> CREWResourceSourceIndexEntry:
	return _entries_by_locator.get(locator) as CREWResourceSourceIndexEntry


func entries_for_uid(uid: String) -> Array[CREWResourceSourceIndexEntry]:
	var matches: Array[CREWResourceSourceIndexEntry] = []
	for entry in _entries_by_uid.get(uid, []) as Array:
		if entry is CREWResourceSourceIndexEntry:
			matches.append(entry as CREWResourceSourceIndexEntry)
	return matches


func read_page(
		source: CREWResourceSource,
		offset: int = 0,
		limit: int = 25,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if source == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_REQUIRED",
				"A Resource source is required to materialize an index page.",
			),
		)
		return result
	return read_page_from_entries(source, entries, offset, limit)


func read_page_from_entries(
		source: CREWResourceSource,
		selected_entries: Array,
		offset: int = 0,
		limit: int = 25,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if source == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_SOURCE_REQUIRED",
				"A Resource source is required to materialize an index page.",
			)
		)
		return result
	var start := clampi(offset, 0, selected_entries.size())
	var end := selected_entries.size()
	if limit >= 0:
		end = mini(start + limit, selected_entries.size())
	var records: Array[CREWDefinitionSourceRecord] = []
	for index in range(start, end):
		var entry := selected_entries[index] as CREWResourceSourceIndexEntry
		if entry == null:
			continue
		var read_result := source.read_indexed(
			entry.locator,
			entry.index_revision,
		)
		result.diagnostics.merge(read_result.diagnostics)
		var record := read_result.get_value() as CREWDefinitionSourceRecord
		if record != null:
			records.append(record)
	result.value = records
	return result


func _collect_resource_locators(path: String, locators: Array[String]) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		return
	var files := directory.get_files()
	for file_name in files:
		if _is_resource_file(file_name):
			locators.append(path.path_join(file_name).simplify_path())
	for directory_name in directory.get_directories():
		_collect_resource_locators(path.path_join(directory_name).simplify_path(), locators)


func _rebuild_lookup_maps() -> void:
	_entries_by_locator.clear()
	_entries_by_uid.clear()
	for entry in entries:
		_entries_by_locator[entry.locator] = entry
		if entry.uid.is_empty():
			continue
		var uid_entries: Array = _entries_by_uid.get(entry.uid, [])
		uid_entries.append(entry)
		_entries_by_uid[entry.uid] = uid_entries


func _index_file(locator: String) -> CREWResourceSourceIndexEntry:
	var file := FileAccess.open(locator, FileAccess.READ)
	if file == null:
		return null
	var header := file.get_buffer(HEADER_BYTES).get_string_from_utf8()
	var resource_type := StringName(&"")
	var script_class := StringName(&"")
	var script_paths: Dictionary = {}
	var in_resource := false
	var script_id := ""
	for line in header.split("\n"):
		var trimmed := line.strip_edges()
		if trimmed.begins_with("[gd_resource"):
			resource_type = StringName(_extract_attribute(trimmed, "[gd_resource", "type"))
			script_class = StringName(_extract_attribute(trimmed, "[gd_resource", "script_class"))
		elif trimmed.begins_with("[ext_resource") and trimmed.contains('type="Script"'):
			var ext_id := _extract_attribute(trimmed, "", "id")
			var ext_path := _extract_attribute(trimmed, "", "path")
			if not ext_id.is_empty() and not ext_path.is_empty():
				script_paths[ext_id] = ext_path
		elif trimmed == "[resource]":
			in_resource = true
		elif trimmed.begins_with("["):
			in_resource = false
		if in_resource and trimmed.begins_with("script = ExtResource"):
			script_id = _ext_resource_id(trimmed)
	var script_path: String = script_paths.get(script_id, "")
	var resource_uid := ResourceLoader.get_resource_uid(locator)
	var uid := ""
	if resource_uid != ResourceUID.INVALID_ID:
		uid = ResourceUID.id_to_text(resource_uid)
	return CREWResourceSourceIndexEntry.new(
			&"resource",
			locator,
			"",
			uid,
			resource_type,
			script_class,
			script_path,
			CREWResourceSource.calculate_index_revision(locator),
	)


func _extract_attribute(line: String, section_prefix: String, attribute: String) -> String:
	if not section_prefix.is_empty() and not line.begins_with(section_prefix):
		return ""
	var marker := attribute + '="'
	var start := line.find(marker)
	if start < 0:
		return ""
	start += marker.length()
	var end := line.find('"', start)
	return line.substr(start, end - start) if end >= start else ""


func _ext_resource_id(line: String) -> String:
	var marker := 'ExtResource("'
	var start := line.find(marker)
	if start < 0:
		return ""
	start += marker.length()
	var end := line.find('"', start)
	return line.substr(start, end - start) if end >= start else ""


func _is_resource_file(file_name: String) -> bool:
	var extension := file_name.get_extension().to_lower()
	return extension == "tres" or extension == "res"
