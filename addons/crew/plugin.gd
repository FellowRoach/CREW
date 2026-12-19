@tool
extends EditorPlugin
## Minimal composition root for the Resource-first CREW workbench.

const WORKSPACE_SCENE := preload("res://addons/crew/editor/shell/crew_workspace.tscn")
const WORKSPACE_HOST_NAME := "CREWResourceWorkbenchHost"

var _workspace_host: MarginContainer
var _workspace: CREWWorkspace
var _configuration: CREWProjectConfiguration


func _enter_tree() -> void:
	CREWEditorSettings.register()
	var configuration_result := CREWConfigurationService.new().load_project_configuration()
	_configuration = configuration_result.get_value() as CREWProjectConfiguration
	_create_workspace()
	if _configuration == null or not _configuration.is_enabled(CREWFeatureRegistry.CORE_WORKBENCH):
		_workspace.call("show_configuration_error", "core.workbench is disabled in CREW project configuration.")
		return
	if not _configuration.is_enabled(CREWFeatureRegistry.SOURCE_RESOURCE):
		_workspace.call("show_configuration_error", "source.resource is disabled in CREW project configuration.")
		return
	var root_path := _configuration.resource_source_root.strip_edges()
	var source := CREWResourceSource.new(root_path if not root_path.is_empty() else "res://")
	_workspace.configure(
		source,
		CREWResourceProjectionService.new(),
		CREWProjectionQueryService.new(),
		CREWResourceAuthoringService.new(source),
		_configuration,
		CREWConfigurationService.new().project_configuration_path(),
	)


func _exit_tree() -> void:
	if is_instance_valid(_workspace_host):
		_workspace_host.free()
	_workspace_host = null
	_workspace = null


func _input(event: InputEvent) -> void:
	if _workspace == null or not is_instance_valid(_workspace_host) or not _workspace_host.visible:
		return
	if _workspace.handle_navigation_input(event):
		get_viewport().set_input_as_handled()


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if is_instance_valid(_workspace_host):
		_workspace_host.visible = visible


func _get_plugin_name() -> String:
	return "CREW"


func _get_plugin_icon() -> Texture2D:
	var theme := EditorInterface.get_editor_theme()
	return theme.get_icon(&"Script", &"EditorIcons")


func _create_workspace() -> void:
	var main_screen := EditorInterface.get_editor_main_screen()
	var stale_host := main_screen.get_node_or_null(WORKSPACE_HOST_NAME)
	if stale_host != null:
		stale_host.free()
	_workspace_host = MarginContainer.new()
	_workspace_host.name = WORKSPACE_HOST_NAME
	_workspace_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_workspace_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workspace_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_screen.add_child(_workspace_host)
	_workspace = WORKSPACE_SCENE.instantiate() as CREWWorkspace
	_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_workspace_host.add_child(_workspace)
	_workspace_host.hide()
