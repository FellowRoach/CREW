@tool
class_name CREWResourceFolderWatcher
extends Node
## Debounced editor filesystem refreshes scoped to one configured Resource root.
##
## EditorFileSystem emits a project-wide change signal without a changed path.
## The watcher therefore never claims to identify individual files: it debounces
## the signal and requests a refresh for the configured root only. The source
## remains responsible for the actual recursive discovery and diagnostics.

signal refresh_requested(root_path: String)
signal watch_started(root_path: String)
signal watch_stopped(root_path: String)

const DEFAULT_DEBOUNCE_SECONDS := 0.25

var _filesystem: EditorFileSystem
var _root_path: String = ""
var _debounce_seconds: float = DEFAULT_DEBOUNCE_SECONDS
var _timer: Timer


func _init(
		filesystem: EditorFileSystem = null,
		debounce_seconds: float = DEFAULT_DEBOUNCE_SECONDS,
) -> void:
	_filesystem = filesystem
	_debounce_seconds = maxf(debounce_seconds, 0.01)
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = _debounce_seconds
	_timer.timeout.connect(_on_debounce_timeout)
	add_child(_timer)


func watch(root_path: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var normalized := root_path.strip_edges().simplify_path()
	if normalized.is_empty() or not normalized.begins_with("res://"):
		result.diagnostics.add_error(
			&"CREW_RESOURCE_WATCH_ROOT_INVALID",
			"A Resource folder watcher requires a non-empty res:// root.",
		)
		return result
	if not Engine.is_editor_hint():
		result.diagnostics.add_error(
			&"CREW_RESOURCE_WATCH_EDITOR_ONLY",
			"Resource folder watching is only available inside the Godot editor.",
		)
		return result
	if _filesystem == null:
		_filesystem = EditorInterface.get_resource_filesystem()
	if _filesystem == null:
		result.diagnostics.add_error(
			&"CREW_RESOURCE_WATCH_FILESYSTEM_REQUIRED",
			"The Godot EditorFileSystem is unavailable; the Resource folder cannot be watched.",
		)
		return result
	if _root_path == normalized and _filesystem.filesystem_changed.is_connected(_on_filesystem_changed):
		return result
	_unwatch_internal()
	_root_path = normalized
	_filesystem.filesystem_changed.connect(_on_filesystem_changed)
	watch_started.emit(_root_path)
	return result


func unwatch() -> void:
	_unwatch_internal()


func is_watching() -> bool:
	return not _root_path.is_empty()


func watched_root() -> String:
	return _root_path


func _on_filesystem_changed() -> void:
	if _root_path.is_empty() or _timer == null:
		return
	_timer.start(_debounce_seconds)


func _on_debounce_timeout() -> void:
	if _root_path.is_empty():
		return
	refresh_requested.emit(_root_path)


func _unwatch_internal() -> void:
	var previous_root := _root_path
	if _filesystem != null and _filesystem.filesystem_changed.is_connected(_on_filesystem_changed):
		_filesystem.filesystem_changed.disconnect(_on_filesystem_changed)
	if _timer != null:
		_timer.stop()
	_root_path = ""
	if not previous_root.is_empty():
		watch_stopped.emit(previous_root)
