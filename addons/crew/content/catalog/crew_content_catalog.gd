class_name CREWContentCatalog
extends RefCounted
## In-memory catalog/index of ordinary Resources.
##
## The catalog is a view over Resources, not a database and not a save system.
## A resolved catalog may contain duplicated Resources layered from patches.

var entries: Array = []


func add(entry: CREWContentCatalogEntry) -> void:
	if entry != null:
		entries.append(entry)


func all_entries() -> Array:
	return entries.duplicate()


func find_matches(
		content_id: StringName,
		collection_key: StringName = &"",
		resource_type: String = "",
) -> Array:
	var matches: Array = []
	for entry in entries:
		if entry == null or entry.content_id != content_id:
			continue
		if collection_key != &"" and entry.collection_key != collection_key:
			continue
		if not resource_type.is_empty() and entry.script_path() != resource_type:
			continue
		matches.append(entry)
	return matches


func find(
		content_id: StringName,
		collection_key: StringName = &"",
		resource_type: String = "",
) -> CREWContentCatalogEntry:
	var matches := find_matches(content_id, collection_key, resource_type)
	return matches[0] if not matches.is_empty() else null
