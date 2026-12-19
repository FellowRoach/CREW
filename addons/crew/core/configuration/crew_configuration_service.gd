class_name CREWConfigurationService
extends RefCounted
## Composition-boundary service. This is the only new core entry point that
## reads ProjectSettings or loads the project feature Resource.

const PROJECT_SETTINGS_KEY := "crew/project_configuration"
const DEFAULT_CONFIGURATION_PATH := "res://.crew/project_configuration.tres"
const CONTENT_FOLDER_SETTING := "crew/content_folder"

var _registry: Dictionary[StringName, CREWFeatureDefinition]


func _init() -> void:
	_registry = CREWFeatureRegistry.by_id()


static func register_project_settings() -> void:
	if not ProjectSettings.has_setting(CONTENT_FOLDER_SETTING):
		# Registering metadata for an unknown ProjectSettings key is rejected by
		# Godot. Keep the default in memory; it is written only when the user
		# chooses a folder or explicitly edits Project Settings.
		ProjectSettings.set_setting(CONTENT_FOLDER_SETTING, "")
	ProjectSettings.add_property_info({
		"name": CONTENT_FOLDER_SETTING,
		"type": TYPE_STRING,
		"hint": PROPERTY_HINT_DIR,
		"hint_string": "res://",
	})
	ProjectSettings.set_initial_value(CONTENT_FOLDER_SETTING, "")


static func configured_content_folder() -> String:
	if not ProjectSettings.has_setting(CONTENT_FOLDER_SETTING):
		return ""
	return _normalize_content_folder(String(ProjectSettings.get_setting(CONTENT_FOLDER_SETTING)))


static func save_content_folder(path: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var normalized := _normalize_content_folder(path)
	if not normalized.is_empty() and not normalized.begins_with("res://"):
		result.add_diagnostic(CREWQueryDiagnostic.new(
				&"CREW_CONTENT_FOLDER_INVALID",
				"The CREW content folder must be inside res://.",
		))
		return result
	ProjectSettings.set_setting(CONTENT_FOLDER_SETTING, normalized)
	var save_error := ProjectSettings.save()
	if save_error != OK:
		result.add_diagnostic(CREWQueryDiagnostic.new(
				&"CREW_CONTENT_FOLDER_SAVE_FAILED",
				"The CREW content folder could not be saved to Project Settings (error %d)."
						% save_error,
		))
	return result


func load_project_configuration() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var had_content_folder_setting := ProjectSettings.has_setting(CONTENT_FOLDER_SETTING)
	var configuration_path := String(ProjectSettings.get_setting(
			PROJECT_SETTINGS_KEY,
			DEFAULT_CONFIGURATION_PATH,
		))
	var configuration: CREWProjectConfiguration
	if ResourceLoader.exists(configuration_path):
		configuration = ResourceLoader.load(configuration_path) as CREWProjectConfiguration
	if configuration == null:
		configuration = CREWProjectConfiguration.new()
		if configuration_path != DEFAULT_CONFIGURATION_PATH:
			result.add_diagnostic(
				CREWQueryDiagnostic.new(
					&"CREW_CONFIGURATION_LOAD_FAILED",
					"Configured CREW project configuration '%s' could not be loaded; defaults are active." \
							% configuration_path,
					CREWQueryDiagnostic.Severity.WARNING,
				),
			)
	register_project_settings()
	# A project setting takes precedence when it exists. Older projects may only
	# have the Resource field, so migrate that value in memory until the user
	# chooses a folder and ProjectSettings.save() persists it.
	if had_content_folder_setting:
		configuration.resource_source_root = configured_content_folder()
	elif configuration.has_resource_source_root():
		ProjectSettings.set_setting(CONTENT_FOLDER_SETTING, configuration.resource_source_root)
	var validation := validate(configuration)
	result.diagnostics.merge(validation.diagnostics)
	result.value = configuration
	return result


static func _normalize_content_folder(path: String) -> String:
	var normalized := path.strip_edges().simplify_path()
	if normalized == ".":
		return ""
	return normalized


func project_configuration_path() -> String:
	return String(ProjectSettings.get_setting(
			PROJECT_SETTINGS_KEY,
			DEFAULT_CONFIGURATION_PATH,
		))


func save_project_configuration(
		configuration: CREWProjectConfiguration,
		configuration_path: String = "",
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if configuration == null:
		result.add_diagnostic(CREWQueryDiagnostic.new(
				&"CREW_CONFIGURATION_REQUIRED",
				"A project configuration is required before saving source setup.",
		))
		return result
	var target_path := configuration_path.strip_edges()
	if target_path.is_empty():
		target_path = project_configuration_path()
	var validation := validate(configuration)
	result.diagnostics.merge(validation.diagnostics)
	if validation.diagnostics.has_errors():
		return result
	var save_error := ResourceSaver.save(configuration, target_path)
	if save_error != OK:
		result.add_diagnostic(CREWQueryDiagnostic.new(
				&"CREW_CONFIGURATION_SAVE_FAILED",
				"Project configuration could not be saved to '%s' (error %d)." \
						% [target_path, save_error],
		))
	return result


func validate(configuration: CREWProjectConfiguration) -> CREWConfigurationValidationResult:
	var result := CREWConfigurationValidationResult.new()
	if configuration == null:
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_CONFIGURATION_REQUIRED",
				"A project configuration is required.",
			)
		)
		return result
	var library_keys: Dictionary[StringName, bool] = {}
	for library in configuration.resource_libraries:
		if library == null:
			result.diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_CONFIGURATION_LIBRARY_REQUIRED",
					"Resource library entries cannot be null.",
				)
			)
			continue
		if library.key == &"":
			result.diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_CONFIGURATION_LIBRARY_KEY_REQUIRED",
					"Every Resource library must declare a logical key.",
				)
			)
		elif library_keys.has(library.key):
			result.diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_CONFIGURATION_LIBRARY_DUPLICATE",
					"Resource library key '%s' is declared more than once." % library.key,
				)
			)
		else:
			library_keys[library.key] = true
		var library_root := library.normalized_root_path()
		if library_root.is_empty() or not library_root.begins_with("res://"):
			result.diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_CONFIGURATION_LIBRARY_ROOT_INVALID",
					"Resource library '%s' must use a non-empty res:// folder." % library.key,
				)
			)
	var enabled: Dictionary[StringName, bool] = {}
	for feature_string in configuration.enabled_features:
		var feature_id := StringName(feature_string)
		if not _registry.has(feature_id):
			result.diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_CONFIGURATION_UNKNOWN_FEATURE",
					"Unknown CREW feature '%s'." % feature_id,
				)
			)
			continue
		enabled[feature_id] = true
	for definition in _registry.values():
		if not enabled.has(definition.feature_id):
			continue
		for dependency in definition.dependencies:
			if not enabled.has(dependency):
				result.diagnostics.add(
					CREWQueryDiagnostic.new(
						&"CREW_CONFIGURATION_MISSING_DEPENDENCY",
						"Feature '%s' requires enabled feature '%s'." \
								% [definition.feature_id, dependency],
					)
				)
	CREWConfigurationService._add_in_dependency_order_static(
			CREWFeatureRegistry.CORE_WORKBENCH,
			enabled,
			result,
			_registry,
	)
	CREWConfigurationService._add_in_dependency_order_static(
			CREWFeatureRegistry.CORE_QUERY,
			enabled,
			result,
			_registry,
	)
	for feature_id in enabled:
		_add_in_dependency_order(feature_id, enabled, result)
	return result


func _add_in_dependency_order(
		feature_id: StringName,
		enabled: Dictionary[StringName, bool],
		result: CREWConfigurationValidationResult,
		visiting: Dictionary[StringName, bool] = {},
) -> void:
	if not enabled.has(feature_id) or result.ordered_features.has(feature_id):
		return
	if visiting.has(feature_id):
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_CONFIGURATION_CYCLE",
				"Feature dependency cycle includes '%s'." % feature_id,
			)
		)
		return
	var definition := _registry.get(feature_id) as CREWFeatureDefinition
	if definition == null:
		return
	var next_visiting := visiting.duplicate()
	next_visiting[feature_id] = true
	for dependency in definition.dependencies:
		_add_in_dependency_order(dependency, enabled, result, next_visiting)
	if not result.ordered_features.has(feature_id):
		result.ordered_features.append(feature_id)


static func _add_in_dependency_order_static(
		feature_id: StringName,
		enabled: Dictionary[StringName, bool],
		result: CREWConfigurationValidationResult,
		registry: Dictionary[StringName, CREWFeatureDefinition],
	) -> void:
	if not enabled.has(feature_id) or result.ordered_features.has(feature_id):
		return
	var definition := registry.get(feature_id) as CREWFeatureDefinition
	if definition == null:
		return
	for dependency in definition.dependencies:
		_add_in_dependency_order_static(dependency, enabled, result, registry)
	if not result.ordered_features.has(feature_id):
		result.ordered_features.append(feature_id)
