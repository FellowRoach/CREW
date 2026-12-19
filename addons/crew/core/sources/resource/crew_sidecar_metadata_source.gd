class_name CREWSidecarMetadataSource
extends RefCounted
## ResourceLoader adapter for optional metadata sidecars.

func read(sidecar_locator: String, script: Script = null) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var sidecar := ResourceLoader.load(sidecar_locator, "", ResourceLoader.CACHE_MODE_IGNORE) as CREWMetadataSidecar
	if sidecar == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_METADATA_SIDECAR_LOAD_FAILED",
				"Metadata sidecar '%s' could not be loaded." % sidecar_locator,
			),
		)
		return result
	if script != null and sidecar.definition_script_path != "" \
				and sidecar.definition_script_path != script.resource_path:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_METADATA_SIDECAR_TARGET_MISMATCH",
				"Metadata sidecar '%s' targets '%s', not '%s'." \
						% [sidecar_locator, sidecar.definition_script_path, script.resource_path],
			),
		)
		return result
	result.value = sidecar.to_metadata()
	return result
