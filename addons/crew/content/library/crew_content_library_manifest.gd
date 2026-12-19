class_name CREWContentLibraryManifest
extends Resource
## Persisted, derived index of stable content entries.
##
## A manifest is useful when a game wants to assemble a library once and load
## that native Resource later. It does not make CREW own runtime lifecycle,
## save data, or package loading policy.

@export var format_version: int = 1
@export var library_id: StringName = &""
@export var source_label: String = ""
@export var entries: Array[CREWContentLibraryManifestEntry] = []


func to_catalog() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if format_version != 1:
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_VERSION_UNSUPPORTED",
			"Content library manifest version %d is not supported." % format_version,
		)
		return result
	var catalog := CREWContentCatalog.new()
	for index in entries.size():
		var manifest_entry := entries[index]
		if manifest_entry == null or manifest_entry.resource == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_MANIFEST_ENTRY_INVALID",
				"Content library manifest entry %d has no Resource reference." % index,
				manifest_entry,
			)
			continue
		var declared_script := manifest_entry.declared_script
		if declared_script == null:
			declared_script = manifest_entry.resource.get_script() as Script
		if declared_script == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_MANIFEST_SCRIPT_REQUIRED",
				"Content library manifest entry '%s' has no declared script." % manifest_entry.locator,
				manifest_entry,
			)
			continue
		if manifest_entry.content_id == &"":
			result.diagnostics.add_error(
				&"CREW_CONTENT_MANIFEST_ID_REQUIRED",
				"Content library manifest entry %d has no stable content ID." % index,
				manifest_entry,
			)
			continue
		var entry := CREWContentCatalogEntry.new(
			manifest_entry.content_id,
			manifest_entry.collection_key,
			declared_script,
			manifest_entry.locator,
			manifest_entry.revision,
			manifest_entry.resource,
		)
		entry.provenance = manifest_entry.provenance.duplicate()
		var duplicate := catalog.find_matches(entry.content_id, entry.collection_key, entry.script_path())
		if not duplicate.is_empty():
			result.diagnostics.add_error(
				&"CREW_CONTENT_MANIFEST_DUPLICATE_ID",
				"Content library manifest contains duplicate ID '%s' in collection '%s'." % [entry.content_id, entry.collection_key],
				manifest_entry,
			)
			continue
		catalog.add(entry)
	if result.is_successful():
		result.value = catalog
	return result
