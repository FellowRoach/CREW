class_name CREWContentPackageSource
extends RefCounted
## Boundary for loading external, data-only content packages.

func load_package() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.diagnostics.add_error(
		&"CREW_CONTENT_PACKAGE_SOURCE_UNSUPPORTED",
		"This content package source does not implement loading.",
	)
	return result
