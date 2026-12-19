class_name CREWContentLibrary
extends RefCounted
## Explicit game-owned facade for a base catalog and its resolved view.
##
## A project may keep one of these in an autoload, construct one per mode, or
## create it only when a content screen needs it. CREW does not choose that
## lifecycle or load packages automatically.

var _base_catalog: CREWContentCatalog
var _resolved_catalog: CREWContentCatalog
var _function_registry: CREWQueryFunctionRegistry
var _last_resolution_report: CREWContentPatchResolutionReport = CREWContentPatchResolutionReport.new()


func _init(
		catalog: CREWContentCatalog = null,
		function_registry: CREWQueryFunctionRegistry = null,
) -> void:
	_base_catalog = catalog if catalog != null else CREWContentCatalog.new()
	_resolved_catalog = _base_catalog
	_function_registry = function_registry


func from_manifest(
		manifest: CREWContentLibraryManifest,
		function_registry: CREWQueryFunctionRegistry = null,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if manifest == null:
		result.diagnostics.add_error(
			&"CREW_CONTENT_MANIFEST_REQUIRED",
			"A content library manifest is required before a library can be created.",
		)
		return result
	var catalog_result := manifest.to_catalog()
	result.diagnostics.merge(catalog_result.diagnostics)
	if catalog_result.is_successful():
		result.value = CREWContentLibrary.new(catalog_result.get_value(), function_registry)
	return result


## Resolves packages over the base catalog without changing authored Resources.
##
## The optional handler registry and context are supplied by the game so
## complex operations remain explicit and do not become package capabilities.
func apply_packages(
		packages: Array = [],
		handler_registry: CREWContentPatchHandlerRegistry = null,
		context: CREWContentPatchContext = null,
) -> CREWOperationResult:
	var resolver := CREWContentPatchResolver.new()
	var result := resolver.resolve(_base_catalog, packages, handler_registry, context)
	_last_resolution_report = resolver.last_report
	if result.get_value() != null:
		_resolved_catalog = result.get_value() as CREWContentCatalog
	return result


func catalog() -> CREWContentCatalog:
	return _resolved_catalog


func authored_catalog() -> CREWContentCatalog:
	return _base_catalog


func last_resolution_report() -> CREWContentPatchResolutionReport:
	return _last_resolution_report


func repository() -> CREWResourceRepository:
	return CREWResourceRepository.from_catalog(_resolved_catalog, _function_registry)


func find(
		content_id: StringName,
		collection_key: StringName = &"",
		resource_type: String = "",
) -> CREWContentCatalogEntry:
	return _resolved_catalog.find(content_id, collection_key, resource_type)
