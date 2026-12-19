class_name CREWProjectConfigurationTest
extends GdUnitTestSuite


func test_default_features_enable_only_the_resource_workbench_path() -> void:
	var configuration := CREWProjectConfiguration.new()
	var validation := CREWConfigurationService.new().validate(configuration)

	assert_bool(validation.is_successful()).is_true()
	assert_bool(configuration.is_enabled(&"core.workbench")).is_true()
	assert_bool(configuration.is_enabled(&"source.resource")).is_true()
	assert_bool(configuration.is_enabled(&"integration.mcp")).is_false()
	assert_bool(configuration.is_enabled(&"runtime.catalog")).is_false()
	assert_bool(configuration.has_resource_source_root()).is_false()
	assert_int(configuration.resource_loading_mode).is_equal(
		CREWResourceLoadingPolicy.Mode.AUTO
	)
	assert_bool(configuration.resource_loading_policy().should_use_index(127)).is_false()
	assert_bool(configuration.resource_loading_policy().should_use_index(128)).is_true()
	configuration.resource_source_root = "res://content"
	assert_bool(configuration.has_resource_source_root()).is_true()


func test_resource_loading_policy_can_be_explicitly_eager_or_indexed() -> void:
	var configuration := CREWProjectConfiguration.new()
	configuration.resource_loading_mode = CREWResourceLoadingPolicy.Mode.EAGER
	assert_bool(configuration.resource_loading_policy().is_eager()).is_true()
	assert_bool(configuration.resource_loading_policy().should_use_index(1000)).is_false()

	configuration.resource_loading_mode = CREWResourceLoadingPolicy.Mode.INDEXED
	assert_bool(configuration.resource_loading_policy().is_indexed()).is_true()
	assert_bool(configuration.resource_loading_policy().should_use_index(1)).is_true()


func test_optional_features_report_missing_dependencies() -> void:
	var configuration := CREWProjectConfiguration.new()
	configuration.enabled_features = PackedStringArray(["content.packages"])
	var validation := CREWConfigurationService.new().validate(configuration)

	assert_bool(validation.is_successful()).is_false()
	assert_bool(validation.diagnostics.entries.any(
		func(entry: CREWQueryDiagnostic) -> bool:
			return entry.code == &"CREW_CONFIGURATION_MISSING_DEPENDENCY"
	)).is_true()


func test_content_folder_rejects_user_paths() -> void:
	var result := CREWConfigurationService.save_content_folder("user://content")

	assert_bool(result.is_successful()).is_false()
	assert_bool(result.diagnostics.entries.any(
		func(entry: CREWQueryDiagnostic) -> bool:
			return entry.code == &"CREW_CONTENT_FOLDER_INVALID"
	)).is_true()


func test_editor_shortcuts_match_named_modifiers() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_UP
	event.pressed = true
	event.ctrl_pressed = true
	event.shift_pressed = true

	assert_bool(CREWEditorSettings.event_matches_spec(event, "Ctrl+Shift+Up")).is_true()
	assert_bool(CREWEditorSettings.event_matches_spec(event, "Ctrl+Up")).is_false()

	event.keycode = KEY_F2
	event.ctrl_pressed = false
	event.shift_pressed = false
	assert_bool(CREWEditorSettings.event_matches_spec(event, "F2")).is_true()

	event.keycode = KEY_ALT
	assert_bool(CREWEditorSettings.event_matches_spec(event, "Alt")).is_true()
