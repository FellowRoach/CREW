class_name CREWResourceSourceIndexEntry
extends RefCounted
## Lightweight locator metadata for one Resource source file.
##
## The entry deliberately does not retain the loaded Resource. Callers can use
## its locator with the source when the row or page is actually needed.

var source_id: StringName = &""
var locator: String = ""
var row_key: String = ""
var revision: String = ""
var index_revision: String = ""
var uid: String = ""
var resource_type: StringName = &""
var script_class_name: StringName = &""
var script_path: String = ""


func _init(
		_source_id: StringName = &"",
		_locator: String = "",
		_revision: String = "",
		_uid: String = "",
		_resource_type: StringName = &"",
		_script_class_name: StringName = &"",
		_script_path: String = "",
		_index_revision: String = "",
) -> void:
	source_id = _source_id
	locator = _locator
	row_key = _locator
	revision = _revision
	index_revision = _index_revision if not _index_revision.is_empty() else _revision
	uid = _uid
	resource_type = _resource_type
	script_class_name = _script_class_name
	script_path = _script_path


func has_script() -> bool:
	return not script_path.is_empty() or script_class_name != &""
