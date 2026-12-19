class_name CREWResourceRepository
extends RefCounted
## Explicit composition root for Resource collections.
##
## This is intentionally constructed by the project or game. It is not an
## autoload, does not read ProjectSettings, and never owns runtime progress.
## `library_roots` maps logical metadata keys to project-owned res:// folders.

const ResourceSource = preload("res://addons/crew/core/sources/resource/crew_resource_source.gd")
const ContentCatalogSource = preload("res://addons/crew/content/source/crew_content_catalog_source.gd")

var _default_source: CREWDefinitionSource
var _source_factory: Callable
var _library_roots: Dictionary
var _source_cache: Dictionary = {}
var _reflector: CREWResourceReflector
var _projection_service: CREWResourceProjectionService
var _query_service: CREWProjectionQueryService
var _function_registry: CREWQueryFunctionRegistry
var _loading_policy: CREWResourceLoadingPolicy


func _init(
		default_source: CREWDefinitionSource,
		library_roots: Dictionary = {},
		source_factory: Callable = Callable(),
		resource_reflector: CREWResourceReflector = null,
		resource_projection_service: CREWResourceProjectionService = null,
		projection_query_service: CREWProjectionQueryService = null,
		function_registry: CREWQueryFunctionRegistry = null,
		loading_policy: CREWResourceLoadingPolicy = null,
) -> void:
	_default_source = default_source
	_library_roots = library_roots.duplicate()
	_source_factory = source_factory
	_reflector = resource_reflector if resource_reflector != null else CREWResourceReflector.new()
	_projection_service = (
		resource_projection_service
		if resource_projection_service != null
		else CREWResourceProjectionService.new(_reflector)
	)
	_query_service = (
		projection_query_service
		if projection_query_service != null
		else CREWProjectionQueryService.new()
	)
	_function_registry = (
		function_registry
		if function_registry != null
		else CREWQueryFunctionRegistry.new()
	)
	_loading_policy = (
		loading_policy
		if loading_policy != null
		else CREWResourceLoadingPolicy.auto()
	)


static func from_resource_folder(
		root_path: String,
		library_roots: Dictionary = {},
		function_registry: CREWQueryFunctionRegistry = null,
		loading_policy: CREWResourceLoadingPolicy = null,
) -> CREWResourceRepository:
	var factory := func(path: String) -> CREWDefinitionSource:
		return ResourceSource.new(path)
	return CREWResourceRepository.new(
		ResourceSource.new(root_path),
		library_roots,
		factory,
		null,
		null,
		null,
		function_registry,
		loading_policy,
	)


static func from_project_configuration(
		configuration: CREWProjectConfiguration,
		function_registry: CREWQueryFunctionRegistry = null,
) -> CREWResourceRepository:
	var root_path := ""
	var library_roots: Dictionary = {}
	if configuration != null:
		root_path = configuration.resource_source_root
		library_roots = configuration.library_roots()
	var loading_policy := (
		configuration.resource_loading_policy()
		if configuration != null
		else CREWResourceLoadingPolicy.auto()
	)
	return from_resource_folder(
		root_path,
		library_roots,
		function_registry,
		loading_policy,
	)


static func from_catalog(
		catalog,
		function_registry: CREWQueryFunctionRegistry = null,
) -> CREWResourceRepository:
	## Compose the normal fluent repository over a resolved in-memory catalog.
	## The repository remains source-independent; the catalog is only an adapter.
	return CREWResourceRepository.new(
		ContentCatalogSource.new(catalog),
		{},
		Callable(),
		null,
		null,
		null,
		function_registry,
		CREWResourceLoadingPolicy.auto(),
	)


func collection(
		resource_script: Script,
		source_root: String = "",
) -> CREWResourceCollection:
	var source_result := _resolve_source(resource_script, source_root)
	var collection := CREWResourceCollection.new(
		source_result.get("source") as CREWDefinitionSource,
		resource_script,
		_reflector,
		_projection_service,
		_query_service,
		_function_registry,
		_loading_policy,
	)
	var diagnostics := source_result.get("diagnostics") as CREWDiagnostics
	if diagnostics != null:
		collection.add_diagnostics(diagnostics)
	var diagnostic := source_result.get("diagnostic") as CREWQueryDiagnostic
	if diagnostic != null:
		collection.add_diagnostic(diagnostic)
	return collection


func _resolve_source(resource_script: Script, explicit_root: String) -> Dictionary:
	if not explicit_root.strip_edges().is_empty():
		var explicit := _source_for_root(explicit_root.strip_edges(), resource_script)
		return explicit
	if resource_script == null:
		return {"source": _default_source}
	var reflected := _reflector.reflect(resource_script)
	if not reflected.is_successful():
		return {
			"source": _default_source,
			"diagnostics": reflected.diagnostics,
		}
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	var key := descriptor.metadata.default_collection_key if descriptor != null else &""
	if key == &"":
		return {"source": _default_source}
	if not _library_roots.has(key):
		return {
			"source": _default_source,
			"diagnostic": CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_COLLECTION_LIBRARY_UNRESOLVED",
				"Resource collection key '%s' has no configured project folder." % key,
			),
		}
	return _source_for_root(String(_library_roots[key]), resource_script)


func _source_for_root(root_path: String, script_filter: Script = null) -> Dictionary:
	var normalized := root_path.simplify_path()
	var cache_key := _source_cache_key(normalized, script_filter)
	if _source_cache.has(cache_key):
		return {"source": _source_cache[cache_key] as CREWDefinitionSource}

	var source: CREWDefinitionSource = null
	if _source_factory.is_valid():
		var created: Variant = _source_factory.call(normalized)
		if created is CREWDefinitionSource:
			source = created as CREWDefinitionSource
	if source == null and _default_source is CREWResourceSource:
		source = ResourceSource.new(normalized)
	if source != null:
		# Resource sources can cheaply narrow their index to the requested script.
		# The cache key still includes the filter for custom source factories that
		# do not expose this property.
		if source is CREWResourceSource:
			(source as CREWResourceSource).script_filter = script_filter
		_source_cache[cache_key] = source
		return {"source": source}
	return {
		"source": _default_source,
		"diagnostic": CREWQueryDiagnostic.new(
			&"CREW_RESOURCE_COLLECTION_SOURCE_FACTORY_REQUIRED",
			"A source factory is required to resolve a Resource collection folder.",
		),
	}


func invalidate_sources(root_path: String = "", script_filter: Script = null) -> void:
	## Invalidates cached Resource sources below one folder.
	##
	## This is intentionally repository-scoped. Editor watchers and application
	## services may call it after external filesystem changes without making the
	## source layer depend on editor APIs.
	var normalized := root_path.strip_edges().simplify_path()
	var filter_key := _script_filter_key(script_filter)
	for raw_key in _source_cache.keys().duplicate():
		var cache_key := String(raw_key)
		var key_root := cache_key.get_slice("|", 0)
		var key_filter := cache_key.trim_prefix(key_root + "|")
		if not normalized.is_empty() and key_root != normalized:
			continue
		if script_filter != null and key_filter != filter_key:
			continue
		var cached := _source_cache[raw_key] as CREWDefinitionSource
		if cached is CREWResourceSource:
			(cached as CREWResourceSource).invalidate_index()
		_source_cache.erase(raw_key)

	if _default_source is CREWResourceSource:
		var default_resource_source := _default_source as CREWResourceSource
		if normalized.is_empty() or default_resource_source.root_path == normalized:
			if script_filter == null \
					or default_resource_source.script_filter == null \
					or default_resource_source.script_filter == script_filter:
				default_resource_source.invalidate_index()


func cached_source_count() -> int:
	## Returns the number of repository-scoped folder/filter source instances.
	return _source_cache.size()


func _source_cache_key(root_path: String, script_filter: Script) -> String:
	return "%s|%s" % [root_path, _script_filter_key(script_filter)]


func _script_filter_key(script_filter: Script) -> String:
	if script_filter == null:
		return ""
	var resource_path := script_filter.resource_path
	if not resource_path.is_empty():
		return resource_path
	return String(script_filter.get_global_name())
