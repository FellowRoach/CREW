class_name CREWContentLibraryManifestStore
extends RefCounted
## Optional ResourceSaver/ResourceLoader boundary for content manifests.


func save(manifest: CREWContentLibraryManifest, path: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if manifest == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_REQUIRED",
			"A content library manifest is required before saving.",
		)
		return result
	if path.strip_edges().is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_PATH_REQUIRED",
			"A content library manifest path is required before saving.",
		)
		return result
	var error := ResourceSaver.save(manifest, path)
	if error != OK:
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_SAVE_FAILED",
			"Content library manifest '%s' could not be saved (error %d)." % [path, error],
		)
		return result
	result.value = path
	return result


func load(path: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if path.strip_edges().is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_PATH_REQUIRED",
			"A content library manifest path is required before loading.",
		)
		return result
	if not ResourceLoader.exists(path):
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_FILE_NOT_FOUND",
			"Content library manifest '%s' was not found." % path,
		)
		return result
	var loaded := ResourceLoader.load(path)
	if not loaded is CREWContentLibraryManifest:
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_TYPE_INVALID",
			"Resource '%s' is not a CREWContentLibraryManifest." % path,
		)
		return result
	result.value = loaded
	return result
