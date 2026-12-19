class_name CREWContentLibraryManifestBuilder
extends RefCounted
## Builds a deterministic native Resource manifest from a catalog.


func build(
		catalog: CREWContentCatalog,
		library_id: StringName = &"",
		source_label: String = "",
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if catalog == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_CATALOG_REQUIRED",
			"A catalog is required before a content library manifest can be built.",
		)
		return result
	var manifest := CREWContentLibraryManifest.new()
	manifest.library_id = library_id
	manifest.source_label = source_label
	var sorted_entries: Array = catalog.all_entries()
	sorted_entries.sort_custom(func(left: Variant, right: Variant) -> bool:
		var left_entry := left as CREWContentCatalogEntry
		var right_entry := right as CREWContentCatalogEntry
		var left_collection := String(left_entry.collection_key)
		var right_collection := String(right_entry.collection_key)
		if left_collection != right_collection:
			return left_collection < right_collection
		if String(left_entry.content_id) != String(right_entry.content_id):
			return String(left_entry.content_id) < String(right_entry.content_id)
		return left_entry.script_path() < right_entry.script_path()
	)
	for entry in sorted_entries:
		if entry == null or entry.resource == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_MANIFEST_ENTRY_INVALID",
				"A catalog entry cannot be exported without a Resource reference.",
				entry,
			)
			continue
		if entry.content_id == &"":
			result.diagnostics.add_error(
				&"CREW_CONTENT_MANIFEST_ID_REQUIRED",
				"A catalog entry cannot be exported without a stable content ID.",
				entry,
			)
			continue
		var manifest_entry := CREWContentLibraryManifestEntry.new()
		manifest_entry.content_id = entry.content_id
		manifest_entry.collection_key = entry.collection_key
		manifest_entry.declared_script = entry.declared_script
		if manifest_entry.declared_script == null:
			manifest_entry.declared_script = entry.resource.get_script() as Script
		manifest_entry.locator = entry.locator
		manifest_entry.revision = entry.revision
		manifest_entry.resource = entry.resource
		manifest_entry.provenance = entry.provenance.duplicate()
		manifest.entries.append(manifest_entry)
	if result.is_successful():
		result.value = manifest
	return result
