class_name CREWContentCatalogEntry
extends RefCounted
## One stable, source-backed content item in a runtime catalog view.

var content_id: StringName = &""
var collection_key: StringName = &""
var declared_script: Script
var locator: String = ""
var revision: String = ""
var resource: Resource
var provenance: PackedStringArray = PackedStringArray()


func _init(
		_id: StringName = &"",
		_collection: StringName = &"",
		_script: Script = null,
		_locator: String = "",
		_revision: String = "",
		_value: Resource = null,
) -> void:
	content_id = _id
	collection_key = _collection
	declared_script = _script
	locator = _locator
	revision = _revision
	resource = _value


func script_path() -> String:
	return String(declared_script.resource_path) if declared_script != null else ""
