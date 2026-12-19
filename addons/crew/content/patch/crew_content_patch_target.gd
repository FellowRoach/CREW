class_name CREWContentPatchTarget
extends RefCounted
## Stable target selector for a data-only content patch.

var collection_key: StringName = &""
var content_id: StringName = &""
var resource_type: String = ""


func _init(
		_collection: StringName = &"",
		_id: StringName = &"",
		_type: String = "",
) -> void:
	collection_key = _collection
	content_id = _id
	resource_type = _type


static func from_dictionary(data: Dictionary) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var raw_id: Variant = data.get("id", data.get("content_id", ""))
	var id := String(raw_id).strip_edges()
	if id.is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PATCH_ID_REQUIRED",
			"A patch target requires a non-empty id.",
		)
		return result
	var collection := StringName(String(data.get("collection", data.get("collection_key", ""))).strip_edges())
	var resource_type := String(data.get("resource_type", data.get("type", ""))).strip_edges()
	result.value = CREWContentPatchTarget.new(collection, StringName(id), resource_type)
	return result
