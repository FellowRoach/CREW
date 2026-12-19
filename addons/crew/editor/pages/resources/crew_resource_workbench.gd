@tool
class_name CREWResourceWorkbench
extends Control
## Resource-first workbench coordinator.
##
## The visual hierarchy lives in child scenes. This script coordinates source,
## projection, query, authoring, and layout-independent presentation state.

const FolderWatcher := preload(
	"res://addons/crew/editor/services/filesystem/crew_resource_folder_watcher.gd"
)
const DATA_COLUMN_OFFSET := 1
const INDEX_FILES_PER_FRAME := 32

signal resource_types_changed(projections: Array[CREWTabularProjection])
signal activity_reported(status: String, action: String, message: String)

var _source: CREWResourceSource
var _projection_service: CREWResourceProjectionService
var _query_service: CREWProjectionQueryService
var _authoring_service: CREWResourceAuthoringService
var _configuration: CREWProjectConfiguration
var _configuration_path: String = ""
var _source_configured := false
var _records: Array[CREWDefinitionSourceRecord] = []
var _projections: Array[CREWTabularProjection] = []
var _resource_index: CREWResourceSourceIndex
var _index_build: CREWResourceSourceIndex
var _index_build_diagnostics := CREWDiagnostics.new()
var _index_build_timer: Timer
var _indexed_entries_by_projection: Dictionary = {}
var _indexed_order_cache: Dictionary = {}
var _indexed_materialized_projections: Dictionary = {}
var _lazy_index_active := false
var _selected_projection: CREWTabularProjection
var _selected_row: CREWTabularRow
var _selected_resource: Resource
var _native_inspector: EditorInspector
var _folder_watcher
var _state := CREWResourceWorkbenchState.new()
var _resource_refresh_queued := false
var _pending_changed_resource: Resource
var _pending_changed_property := ""
var _pending_inspector_resource: Resource
var _pending_inspector_property := ""
var _expression_function_registry := CREWQueryFunctionRegistry.new()
var _expression_evaluator := CREWExpressionEvaluator.new(_expression_function_registry)
var _policy_validator := CREWResourcePolicyValidator.new()
var _repeat_counts: Dictionary = {}
var _type_drawer_split_offset := 240
var _last_reported_status := ""

@onready var _setup_panel: CREWResourceSourceSetupPanel = %SourceSetup
@onready var _type_list: CREWResourceTypeList = %TypeList
@onready var _main_split: HSplitContainer = $Layout/MainSplit
@onready var _definitions: CREWResourceDefinitionPanel = %Definitions
@onready var _folder_dialog: FileDialog = %FolderDialog
@onready var _resource_path_dialog: FileDialog = %ResourcePathDialog
@onready var _index_status: Label = %IndexStatus

var _pending_creation_script: Script
var _pending_duplicate_record: CREWDefinitionSourceRecord


func configure(
	resource_source: CREWResourceSource,
	projection_service: CREWResourceProjectionService,
	query_service: CREWProjectionQueryService,
	authoring_service: CREWResourceAuthoringService,
	project_configuration: CREWProjectConfiguration = null,
	project_configuration_path: String = "",
) -> void:
	_source = resource_source
	_projection_service = projection_service
	_query_service = query_service
	_authoring_service = authoring_service
	_configuration = project_configuration if project_configuration != null else CREWProjectConfiguration.new()
	_configuration_path = project_configuration_path
	_source_configured = _configuration.has_resource_source_root()
	if _source_configured:
		_source.root_path = _configuration.resource_source_root.strip_edges().simplify_path()
	_state.configure_source(_source)
	if not is_node_ready():
		return
	_present_source_state()


func show_configuration_error(message: String) -> void:
	if _setup_panel != null:
		_setup_panel.show_error(message)
		$Layout/MainSplit.visible = false
	_show_status(message, "Error", "Configuration")


func rescan() -> void:
	if _source_configured:
		_cancel_index_build()
		_source.invalidate_index()
		_scan()


func reload_from_project_settings() -> void:
	var loaded := CREWConfigurationService.new().load_project_configuration()
	var configuration := loaded.get_value() as CREWProjectConfiguration
	if configuration == null:
		_show_result_status("CREW configuration reload failed", loaded)
		return
	_configuration = configuration
	_configuration_path = CREWConfigurationService.new().project_configuration_path()
	_source_configured = _configuration.has_resource_source_root()
	if _source_configured:
		_source.root_path = _configuration.resource_source_root.strip_edges().simplify_path()
		_state.configure_source(_source)
		_configure_folder_watcher()
		_present_source_state()
		rescan()
		return
	_cancel_index_build()
	_source.root_path = "res://"
	_state.configure_source(_source)
	_present_source_state()


func open_resource_type(script_path: String) -> void:
	for index in _projections.size():
		var projection := _projections[index]
		if projection.definition == null or projection.definition.declared_script == null:
			continue
		if projection.definition.declared_script.resource_path != script_path:
			continue
		_type_list.select(index)
		_select_type(index)
		return
	_show_status("Resource type is no longer available. Rescan the configured folder.")


func _open_type_script(script_path: String) -> void:
	if not Engine.is_editor_hint() or script_path.is_empty():
		return
	var script := ResourceLoader.load(script_path) as Script
	if script == null:
		_show_status("The Resource type script could not be loaded: %s" % script_path)
		return
	EditorInterface.select_file(script_path)
	EditorInterface.edit_script(script)
	_show_status("Opened the Resource type script: %s" % script_path)


func focus_table() -> void:
	if _definitions != null:
		_definitions.focus_table()


func request_new_resource() -> void:
	_on_new_resource_requested()


func change_source_folder() -> void:
	_choose_folder()


func inspect_selected_resource() -> void:
	if _selected_resource == null or not Engine.is_editor_hint():
		_show_status("Select a Resource row before opening the native Inspector.")
		return
	EditorInterface.edit_resource(_selected_resource)
	EditorInterface.inspect_object(_selected_resource)


func select_selected_source() -> void:
	if _selected_row == null:
		_show_status("Select a Resource row before selecting its source file.")
		return
	if Engine.is_editor_hint():
		EditorInterface.select_file(_selected_row.row_key)
		_show_status("Selected %s in the FileSystem dock." % _selected_row.row_key)


func copy_where_code() -> void:
	_definitions.copy_where_code()


func copy_where_layout() -> void:
	_definitions.copy_where_layout()


func paste_where_layout() -> void:
	_definitions.paste_where_layout()


func handle_navigation_input(event: InputEvent) -> bool:
	if not is_visible_in_tree() or not event is InputEventKey:
		return false
	if not CREWEditorSettings.keyboard_navigation_enabled():
		return false
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return false
	var navigation_key := key_event.keycode
	if navigation_key == KEY_NONE:
		navigation_key = key_event.physical_keycode
	var arrow_key := navigation_key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
	if CREWEditorSettings.shortcut_matches(
			key_event,
			CREWEditorSettings.SHORTCUT_PREVIOUS_RESOURCE_TYPE,
		):
		return _move_resource_type(-1)
	if CREWEditorSettings.shortcut_matches(
			key_event,
			CREWEditorSettings.SHORTCUT_NEXT_RESOURCE_TYPE,
		):
		return _move_resource_type(-1 if navigation_key == KEY_UP else 1)
	if CREWEditorSettings.shortcut_matches(
			key_event,
			CREWEditorSettings.SHORTCUT_PROPERTY_ACCESS,
		):
		if _activate_selected_related_cell():
			return true
		return _focus_inspector_from_table()
	if CREWEditorSettings.shortcut_matches(
			key_event,
			CREWEditorSettings.SHORTCUT_SELECT_SOURCE,
		):
		# Reuse the source-locator action instead of trying to drive the
		# FileSystemDock's private rename UI. The dock remains the authority for
		# filesystem operations, and its public API can select the source safely.
		select_selected_source()
		return true
	if CREWEditorSettings.shortcut_matches(
			key_event,
			CREWEditorSettings.SHORTCUT_RETURN_TO_TABLE,
		):
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner == null or not _definitions.is_ancestor_of(focus_owner):
			focus_table()
			return true
		return false
	if CREWEditorSettings.shortcut_matches(
			key_event,
			CREWEditorSettings.SHORTCUT_FOCUS_TABLE,
		):
		focus_table()
		return true
	if key_event.alt_pressed and arrow_key:
		# Keep the arrow event available to Tree after moving focus back to it.
		focus_table()
	return false


func _move_resource_type(direction: int) -> bool:
	if _type_list == null:
		return false
	# The drawer can be collapsed while the table owns focus. Restore the
	# logical selection before moving so the shortcut does not depend on the
	# ItemList retaining its transient focus selection.
	if not _type_list.has_selection():
		_type_list.select(_state.selected_projection_index)
	if not _type_list.move_selection(direction):
		return false
	focus_table()
	return true


func _on_type_list_collapsed_changed(collapsed: bool) -> void:
	if _main_split == null:
		return
	if collapsed:
		_type_drawer_split_offset = _main_split.split_offset
		_main_split.split_offset = 32
		return
	_main_split.split_offset = maxi(_type_drawer_split_offset, 190)


func _on_main_split_dragged(offset: int) -> void:
	if _type_list == null or _type_list.is_collapsed() or offset >= 150:
		return
	_type_list.set_collapsed(true)


func focus_context() -> String:
	var owner := get_viewport().gui_get_focus_owner()
	if owner == null:
		return "none"
	if owner == _definitions or _definitions.is_ancestor_of(owner):
		return "table"
	if owner is LineEdit or owner is TextEdit or owner is SpinBox:
		return "editor field"
	if _native_inspector != null and _native_inspector.get_edited_object() == _selected_resource:
		return "native Inspector (focus is owned by Godot)"
	return "editor control"


func _ready() -> void:
	_index_build_timer = Timer.new()
	_index_build_timer.one_shot = true
	_index_build_timer.wait_time = 0.01
	_index_build_timer.timeout.connect(_process_index_build_step)
	add_child(_index_build_timer)
	_expression_function_registry.register_function(
			&"crew_editor_translate",
			_translate_for_filter,
			1,
			1,
			TYPE_STRING,
	)
	_expression_function_registry.register_function(
			&"crew_editor_repeats",
			_repeats_for_filter,
			2,
			2,
			TYPE_BOOL,
	)
	_type_list.type_selected.connect(_select_type)
	_type_list.type_script_requested.connect(_open_type_script)
	_type_list.collapsed_changed.connect(_on_type_list_collapsed_changed)
	_type_list.reload_requested.connect(reload_from_project_settings)
	_main_split.dragged.connect(_on_main_split_dragged)
	_definitions.row_selected.connect(_select_row)
	_definitions.row_activated.connect(_activate_row)
	_definitions.new_resource_requested.connect(_on_new_resource_requested)
	_definitions.duplicate_resource_requested.connect(_on_duplicate_resource_requested)
	_definitions.filter_expression_applied.connect(_on_filter_expression_applied)
	_definitions.filter_status_changed.connect(_show_status)
	_definitions.sort_requested.connect(_on_sort_changed)
	_definitions.column_visibility_changed.connect(_on_column_visibility_changed)
	_definitions.page_changed.connect(_on_page_changed)
	_definitions.page_size_changed.connect(_on_page_size_changed)
	_resource_path_dialog.file_selected.connect(_on_resource_path_selected)
	if Engine.is_editor_hint():
		_folder_watcher = FolderWatcher.new()
		add_child(_folder_watcher)
		_folder_watcher.refresh_requested.connect(_on_folder_refresh_requested)
		_native_inspector = EditorInterface.get_inspector()
		if _native_inspector != null:
			var property_edited := Callable(self, "_on_native_property_edited")
			if not _native_inspector.property_edited.is_connected(property_edited):
				_native_inspector.property_edited.connect(property_edited, CONNECT_DEFERRED)
	_setup_panel.choose_requested.connect(_choose_folder)
	_folder_dialog.dir_selected.connect(_folder_selected)
	if _source == null:
		var default_source := CREWResourceSource.new("res://")
		configure(
			default_source,
			CREWResourceProjectionService.new(),
			CREWProjectionQueryService.new(),
			CREWResourceAuthoringService.new(default_source),
			CREWProjectConfiguration.new(),
			CREWConfigurationService.DEFAULT_CONFIGURATION_PATH,
		)
	else:
		_present_source_state()
	_configure_folder_watcher()


func _choose_folder() -> void:
	_folder_dialog.current_dir = "res://"
	_folder_dialog.popup_centered_ratio(0.7)


func _folder_selected(path: String) -> void:
	var normalized := path.strip_edges().simplify_path()
	if not normalized.begins_with("res://"):
		_show_status(
			"Choose a project folder inside res://; user:// is not a Resource source root."
		)
		return
	if not _save_source_root(normalized):
		return
	_source.root_path = normalized
	_state.configure_source(_source)
	_source_configured = true
	_configure_folder_watcher()
	_present_source_state()
	_scan()


func _save_source_root(path: String) -> bool:
	if _configuration == null:
		_show_status("CREW configuration is unavailable; Resource source setup was not saved.")
		return false
	var previous_root := _configuration.resource_source_root
	var saved := CREWConfigurationService.save_content_folder(path)
	if not saved.is_successful():
		_configuration.resource_source_root = previous_root
		_show_result_status("Resource source setup failed", saved)
		return false
	_configuration.resource_source_root = path
	return true


func _on_filter_applied(property_name: StringName, operator: StringName, value: String) -> void:
	_state.set_filter_condition(property_name, operator, value)
	_render_projection()


func _on_filter_expression_applied(expression: CREWQueryExpression, summary: String) -> void:
	_state.set_filter_expression(expression, summary)
	_render_projection()


func _on_page_changed(request: int) -> void:
	var page_count := _page_count(
		_selected_projection.total_count
		if _can_render_indexed_page()
		else _filtered_rows().size()
	)
	var target := request
	if request == -1:
		target = _state.page_index - 1
	elif request == 1:
		target = _state.page_index + 1
	elif request == -2:
		target = page_count - 1
	_state.set_page(clampi(target, 0, page_count - 1))
	_render_projection()


func _on_page_size_changed(page_size: int) -> void:
	_state.set_page_size(page_size)
	_render_projection()


func _on_sort_changed(property_name: StringName, descending: bool) -> void:
	_state.set_sort(property_name, descending)
	_render_projection()


func _on_column_visibility_changed(_property_names: Array[StringName]) -> void:
	_render_projection()


func _on_new_resource_requested() -> void:
	_pending_duplicate_record = null
	_open_resource_creator(_state.selected_projection_index)


func _on_duplicate_resource_requested() -> void:
	if _selected_row == null or _selected_row.source_record == null:
		_show_status("Select a Resource before duplicating it.")
		return
	var record := _selected_row.source_record
	_pending_creation_script = null
	_pending_duplicate_record = record
	_resource_path_dialog.title = "Duplicate Resource"
	_resource_path_dialog.current_dir = record.locator.get_base_dir()
	_resource_path_dialog.current_file = "%s_copy.%s" % [
		record.locator.get_file().get_basename(),
		record.locator.get_extension(),
	]
	_resource_path_dialog.popup_centered_ratio(0.7)
	call_deferred("_focus_resource_path_dialog")


func _open_resource_creator(projection_index: int) -> void:
	if projection_index < 0 or projection_index >= _projections.size():
		_show_status("Select a Resource type before creating a definition.")
		return
	var projection := _projections[projection_index]
	if projection.definition == null or projection.definition.declared_script == null:
		_show_status("The selected Resource type has no constructible script.")
		return
	_pending_creation_script = projection.definition.declared_script
	_pending_duplicate_record = null
	_resource_path_dialog.title = "Create Resource"
	_resource_path_dialog.current_dir = _suggest_creation_folder(projection)
	_resource_path_dialog.current_file = "%s.tres" % String(projection.projection_id).to_snake_case()
	_resource_path_dialog.popup_centered_ratio(0.7)
	call_deferred("_focus_resource_path_dialog")


func _focus_resource_path_dialog() -> void:
	if _resource_path_dialog == null or not is_instance_valid(_resource_path_dialog):
		return
	var file_name := _resource_path_dialog.get_line_edit()
	if file_name == null:
		return
	file_name.grab_focus()
	file_name.select(0, -4)


func _suggest_creation_folder(projection: CREWTabularProjection) -> String:
	var default_key: StringName = &""
	if projection.definition != null and projection.definition.metadata != null:
		default_key = projection.definition.metadata.default_collection_key
	if default_key != &"":
		var roots := _configuration.library_roots() if _configuration != null else { }
		if roots.has(default_key):
			return String(roots[default_key])
		_show_status(
			"Collection '%s' is not configured. Choose an explicit project folder for this Resource."
			% default_key
		)
		return _source.root_path
	# Do not use EditorInterface.get_current_directory() here. That is the
	# FileSystem dock cursor, not a CREW content decision, and made creation
	# depend on whichever folder happened to be selected in the editor.
	return _source.root_path


func _on_resource_path_selected(path: String) -> void:
	if _pending_duplicate_record != null:
		_commit_duplicate_resource(path.strip_edges().simplify_path())
		return
	if _pending_creation_script == null or _authoring_service == null:
		_show_status("Resource creation is unavailable until the source is configured.")
		return
	var target := path.strip_edges().simplify_path()
	var preview_result := _authoring_service.preview_create(_pending_creation_script, target, { })
	if not preview_result.is_successful():
		_show_result_status("Resource creation was not started", preview_result)
		return
	var commit_result := _authoring_service.commit(
		preview_result.get_value() as CREWResourceMutationPreview,
	)
	if not commit_result.is_successful():
		_show_result_status("Resource creation failed", commit_result)
		return
	var record := commit_result.get_value() as CREWDefinitionSourceRecord
	if record == null:
		_show_status("Resource was created, but its source record was unavailable.")
		_scan()
		return
	var created_script := _pending_creation_script
	_pending_creation_script = null
	_scan()
	_select_created_resource(record.locator, created_script)


func _commit_duplicate_resource(target: String) -> void:
	var record := _pending_duplicate_record
	if record == null or _authoring_service == null:
		_show_status("Resource duplication is unavailable until the source is configured.")
		return
	var preview_result := _authoring_service.preview_duplicate(record, target)
	if not preview_result.is_successful():
		_show_result_status("Resource duplication was not started", preview_result)
		return
	var commit_result := _authoring_service.commit(
		preview_result.get_value() as CREWResourceMutationPreview,
	)
	if not commit_result.is_successful():
		_show_result_status("Resource duplication failed", commit_result)
		return
	_pending_duplicate_record = null
	_resource_path_dialog.title = "Create Resource"
	_scan()
	_select_created_resource(target, record.declared_script)


func _select_created_resource(locator: String, script: Script) -> void:
	var projection_index := -1
	for index in _projections.size():
		if _projections[index].definition != null \
				and _projections[index].definition.declared_script == script:
			projection_index = index
			break
	if projection_index < 0:
		_show_status("Resource created at %s. Select its Resource type to inspect it." % locator)
		return
	_type_list.select(projection_index)
	_select_type(projection_index, false)
	for row in _selected_projection.rows:
		if row.row_key != locator:
			continue
		_state.select_row(row, CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT)
		var filtered_rows := _filtered_rows()
		var filtered_index := filtered_rows.find(row)
		if filtered_index < 0:
			_select_row(row, DATA_COLUMN_OFFSET)
			_show_status("Resource created at %s; it is hidden by the current filter." % locator)
			return
		_state.set_page(filtered_index / _state.page_size)
		_render_projection()
		_definitions.select_row(locator, CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT)
		return


func _present_source_state() -> void:
	if _source == null:
		return
	if not _source_configured:
		_setup_panel.show_setup()
		$Layout/MainSplit.visible = false
		_show_status("Resource source setup required.")
		return
	_setup_panel.hide_setup()
	$Layout/MainSplit.visible = true
	_configure_folder_watcher()


func _configure_folder_watcher() -> void:
	if _folder_watcher == null:
		return
	if _source_configured and _source != null:
		var watched: CREWOperationResult = _folder_watcher.watch(_source.root_path)
		if not watched.is_successful():
			_show_result_status("Resource folder watching unavailable", watched)
		return
	_folder_watcher.unwatch()


func _on_folder_refresh_requested(root_path: String) -> void:
	if _source == null or not _source_configured:
		return
	if _source.root_path != root_path:
		return
	# EditorFileSystem does not provide the changed file. Invalidate the
	# source-level derived index before the workbench scans the watched root.
	# The source remains editor-agnostic; this connection belongs here.
	_source.invalidate_index()
	_scan()


func _scan() -> void:
	if not _source_configured or _source == null or _projection_service == null:
		return
	_cancel_index_build()
	_state.begin_scan(_source.root_path)
	if not _configuration.resource_loading_policy().is_eager():
		var cached := _source.cached_index()
		if cached != null and _should_use_lazy_index(cached):
			if _scan_from_index(cached):
				return
		var candidate := CREWResourceSourceIndex.new(
			_source.root_path,
			_source.script_filter,
		)
		var started := candidate.begin_build()
		if started.is_successful():
			_index_build = candidate
			_index_build_diagnostics = CREWDiagnostics.new()
			_show_status(
				"Indexing Resource definitions in %s…" % _source.root_path,
				"Indexing",
				"Resource index",
			)
			_process_index_build_step()
			return
		_show_result_status("Resource index could not start", started)
	_scan_eager()


func _process_index_build_step() -> void:
	if _index_build == null:
		return
	var step := _index_build.build_step(INDEX_FILES_PER_FRAME)
	_index_build_diagnostics.merge(step.diagnostics)
	var state := step.get_value() as Dictionary
	if state == null:
		_finish_index_build_with_error("Resource index returned no build state.")
		return
	if not bool(state.get("done", false)):
		_update_index_status(
			"Indexing Resource definitions… %d file(s) scanned"
			% int(state.get("processed_files", 0))
		)
		_index_build_timer.start()
		return
	var completed_index := state.get("index") as CREWResourceSourceIndex
	var diagnostics := CREWDiagnostics.new()
	diagnostics.merge(_index_build_diagnostics)
	_index_build = null
	_index_build_timer.stop()
	if completed_index == null or not _source.install_index(completed_index):
		_finish_index_build_with_error("The completed Resource index could not be installed.")
		return
	if not _scan_from_index(completed_index, diagnostics):
		# Binary .res files and resources without a readable script header still
		# require the authoritative ResourceLoader discovery path.
		_scan_eager()


func _finish_index_build_with_error(message: String) -> void:
	_cancel_index_build()
	_show_status(message, "Error", "Resource index")
	_scan_eager()


func _update_index_status(message: String) -> void:
	_state.status_message = message
	if _index_status != null:
		_index_status.text = message
		_index_status.visible = true


func _cancel_index_build() -> void:
	if _index_build_timer != null:
		_index_build_timer.stop()
	_index_build = null
	_index_build_diagnostics = CREWDiagnostics.new()
	if _index_status != null:
		_index_status.visible = false


func _scan_eager() -> void:
	var previous_selected_locator := _state.selected_row_key
	_resource_index = null
	_indexed_entries_by_projection.clear()
	_indexed_order_cache.clear()
	_indexed_materialized_projections.clear()
	_lazy_index_active = false
	var discovered := _source.discover()
	_records.clear()
	var raw_records: Variant = discovered.get_value()
	if raw_records is Array:
		for raw_record in raw_records:
			if raw_record is CREWDefinitionSourceRecord:
				_records.append(raw_record)
	var projected := _projection_service.project_discovered(_records)
	_projections.clear()
	var raw_projections: Variant = projected.get_value()
	if raw_projections is Array:
		for raw_projection in raw_projections:
			if raw_projection is CREWTabularProjection:
				_projections.append(raw_projection)
	resource_types_changed.emit(_projections.duplicate())
	var scan_diagnostics := CREWDiagnostics.new()
	scan_diagnostics.merge(discovered.diagnostics)
	scan_diagnostics.merge(projected.diagnostics)
	_state.apply_scan(_records, _projections, scan_diagnostics)
	var selection_was_lost := not previous_selected_locator.is_empty() \
			and _state.selected_row_key.is_empty()
	if selection_was_lost:
		_show_status(
			(
				"Selected Resource %s is no longer present after the refresh; it may "
				+ "have been moved, replaced, or deleted. Select another row to continue."
			) % previous_selected_locator,
			"Warning",
			"Selection recovery",
		)
	_type_list.set_projections(_projections, _state.selected_projection_index)
	if not _projections.is_empty():
		var selected_index := _state.selected_projection_index
		if selected_index < 0:
			selected_index = 0
		_type_list.select(selected_index)
		_select_type(selected_index)
		_show_status(
			_status_with_diagnostics(
				"Scanned %d definition(s) in %s." % [_records.size(), _source.root_path],
				scan_diagnostics,
			)
		)
		return
	_selected_projection = null
	_select_row(null)
	_type_list.clear_selection()
	_definitions.clear_definition_info()
	_definitions.clear()
	if _records.is_empty():
		_show_status(
			_status_with_diagnostics(
				"No Resource definitions found in %s." % _source.root_path,
				scan_diagnostics,
			)
		)
	else:
		_show_status(
			_status_with_diagnostics(
				"Definitions were found, but no Resource projections could be built.",
				scan_diagnostics,
			)
		)


func _select_type(index: int, reset_filter: bool = false) -> void:
	if index < 0 or index >= _projections.size():
		return
	_selected_projection = _projections[index]
	var restored_filter := _definitions.prepare_projection(_selected_projection, true)
	if _definitions.is_where_enabled():
		var restored_expression := restored_filter.get_value() as CREWQueryExpression
		if restored_filter.is_successful() and restored_expression != null:
			_state.set_filter_expression(restored_expression, _definitions.get_where_summary())
		else:
			_state.set_filter_expression(null)
	else:
		_state.set_filter_expression(null)
	_state.select_projection(index)
	_ensure_sort_for_projection(_selected_projection)
	if reset_filter and _state.filter_expression != null:
		_state.set_filter_expression(null)
	if _state.filter_property != CREWResourceWorkbenchState.FILTER_ALL \
			and _state.filter_property != CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT \
			and _state.filter_property != CREWResourceWhereFilter.SOURCE_UID \
			and _selected_projection.column(_state.filter_property) == null:
		_state.set_filter_condition(
			CREWResourceWorkbenchState.FILTER_ALL,
			CREWResourceWorkbenchState.FILTER_CONTAINS,
			"",
		)
	_render_definition_info()
	_render_projection()


func _should_use_lazy_index(candidate: Variant) -> bool:
	if not candidate is CREWResourceSourceIndex:
		return false
	var index := candidate as CREWResourceSourceIndex
	var policy := _configuration.resource_loading_policy()
	if not policy.should_use_index(index.size()):
		return false
	# An index entry without script identity cannot be safely grouped into a
	# projection. Fall back to the authoritative eager discovery path instead of
	# silently hiding a .res or ordinary Resource file.
	for entry in index.entries:
		if not entry.has_script():
			return false
	return true


func _scan_from_index(
		index: CREWResourceSourceIndex,
		index_diagnostics: CREWDiagnostics = null,
) -> bool:
	var indexed_projections: Array[CREWTabularProjection] = []
	var entries_by_projection: Dictionary = {}
	var projection_scripts: Dictionary = {}
	var diagnostics := CREWDiagnostics.new()
	if index_diagnostics != null:
		diagnostics.merge(index_diagnostics)
	for entry in index.entries:
		var script := _script_for_index_entry(entry)
		if script == null:
			diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_RESOURCE_SOURCE_INDEX_SCRIPT_UNAVAILABLE",
					"Resource '%s' could not resolve its declared script." % entry.locator,
				)
			)
			continue
		var key := (
			script.resource_path
			if not script.resource_path.is_empty()
			else str(script.get_instance_id())
		)
		if not projection_scripts.has(key):
			var reflected := CREWResourceReflector.new().reflect(script)
			diagnostics.merge(reflected.diagnostics)
			var descriptor := reflected.get_value() as CREWDefinitionDescriptor
			if descriptor == null:
				continue
			var projection := CREWTabularProjection.new(
					descriptor.type_name,
					_source.source_id,
					descriptor,
			)
			projection_scripts[key] = projection
			entries_by_projection[projection.projection_id] = []
			indexed_projections.append(projection)
		var grouped: Array = entries_by_projection[projection_scripts[key].projection_id]
		grouped.append(entry)
		entries_by_projection[projection_scripts[key].projection_id] = grouped
	for projection in indexed_projections:
		projection.total_count = (entries_by_projection[projection.projection_id] as Array).size()
	if indexed_projections.is_empty():
		return false
	_resource_index = index
	_indexed_entries_by_projection = entries_by_projection
	_indexed_order_cache.clear()
	_indexed_materialized_projections.clear()
	_lazy_index_active = true
	_records.clear()
	_projections = indexed_projections
	resource_types_changed.emit(_projections.duplicate())
	_state.apply_scan(_records, _projections, diagnostics)
	_type_list.set_projections(_projections, _state.selected_projection_index)
	var selected_index := _state.selected_projection_index
	if selected_index < 0:
		selected_index = 0
	_type_list.select(selected_index)
	_select_type(selected_index)
	_show_status(
		_status_with_diagnostics(
			"Indexed %d Resource definition(s) in %s. Pages load on demand."
			% [index.size(), _source.root_path],
			diagnostics,
		)
	)
	return true


func _script_for_index_entry(entry: CREWResourceSourceIndexEntry) -> Script:
	if entry == null:
		return null
	if not entry.script_path.is_empty():
		if not ResourceLoader.exists(entry.script_path):
			return null
		return load(entry.script_path) as Script
	if entry.script_class_name == &"":
		return null
	for global_class in ProjectSettings.get_global_class_list():
		if StringName(global_class.get("class", &"")) != entry.script_class_name:
			continue
		var global_path := String(global_class.get("path", ""))
		if not ResourceLoader.exists(global_path):
			return null
		return load(global_path) as Script
	return null


func _can_render_indexed_page() -> bool:
	return _lazy_index_active \
			and _selected_projection != null \
			and not _indexed_materialized_projections.has(_selected_projection.projection_id) \
			and not _should_materialize_for_policy() \
			and not _has_filter() \
			and (
				_state.sort_property == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT
				or _state.sort_property == _default_sort_property(_selected_projection)
			)


func _should_materialize_for_policy() -> bool:
	## Small indexed collections are materialized when uniqueness needs an exact
	## answer. This keeps policy feedback useful without defeating large-folder
	## paging, where the workbench reports that uniqueness is deferred.
	if _selected_projection == null \
			or _selected_projection.total_count >= CREWResourceLoadingPolicy.DEFAULT_INDEX_THRESHOLD:
		return false
	for descriptor in _selected_projection.columns:
		if descriptor != null \
				and descriptor.metadata != null \
				and descriptor.metadata.is_unique:
			return true
	return false


func _load_indexed_page() -> bool:
	if not _can_render_indexed_page() or _resource_index == null:
		return false
	var entries: Array = _indexed_entries_by_projection.get(
		_selected_projection.projection_id,
		[],
	)
	if _state.sort_property != CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		entries = _indexed_entries_for_default_sort(entries)
		if entries.is_empty() and _selected_projection.total_count > 0:
			return false
	var page_result := _resource_index.read_page_from_entries(
		_source,
		entries,
		_state.page_index * _state.page_size,
		_state.page_size,
	)
	if not page_result.is_successful():
		_show_result_status("Resource page could not be loaded", page_result)
		return false
	_selected_projection.rows.clear()
	var page_records := page_result.get_value() as Array
	for raw_record in page_records:
		var record := raw_record as CREWDefinitionSourceRecord
		if record == null:
			continue
		_selected_projection.add_record(record)
		_upsert_loaded_record(record)
	return true


func _indexed_entries_for_default_sort(entries: Array) -> Array:
	var cache_key := "%s|%s" % [
		_selected_projection.projection_id,
		_state.sort_descending,
	]
	if _indexed_order_cache.has(cache_key):
		return _indexed_order_cache[cache_key]
	var identity := _default_sort_property(_selected_projection)
	if identity == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		return entries
	var sortable: Array = []
	for entry in entries:
		var loaded := _source.load_indexed_resource(entry.locator, entry.index_revision)
		if not loaded.is_successful():
			_show_result_status("Resource order could not be prepared", loaded)
			return []
		var resource := loaded.get_value() as Resource
		sortable.append({"entry": entry, "value": resource.get(String(identity))})
	sortable.sort_custom(
		func(left: Dictionary, right: Dictionary) -> bool:
			var before := _less_than_indexed_value(left.value, right.value)
			return not before if _state.sort_descending else before,
	)
	var ordered: Array = []
	for item in sortable:
		ordered.append(item.entry)
	_indexed_order_cache[cache_key] = ordered
	return ordered


func _less_than_indexed_value(left: Variant, right: Variant) -> bool:
	if left == right:
		return false
	if left == null:
		return true
	if right == null:
		return false
	return str(left) < str(right) if typeof(left) != typeof(right) else left < right


func _upsert_loaded_record(record: CREWDefinitionSourceRecord) -> void:
	for index in _records.size():
		if _records[index].locator != record.locator:
			continue
		_records[index] = record
		return
	_records.append(record)


func _ensure_sort_for_projection(projection: CREWTabularProjection) -> void:
	var default_sort := _default_sort_property(projection)
	if not _state.sort_is_explicit:
		_state.apply_default_sort(default_sort)
		return
	if _state.sort_property == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		return
	if projection == null or projection.column(_state.sort_property) == null:
		_state.reset_sort_to_default(default_sort)


func _default_sort_property(projection: CREWTabularProjection) -> StringName:
	if projection != null and projection.definition != null:
		var identity := projection.definition.identity_property_name
		if identity != &"" and projection.column(identity) != null:
			return identity
	return CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT


func _render_projection() -> void:
	if _selected_projection == null:
		_definitions.clear()
		_select_row(null)
		return
	if _can_render_indexed_page():
		if not _load_indexed_page():
			return
		var indexed_rows := _selected_projection.rows.duplicate()
		_definitions.set_policy_validation(
			_policy_validator.validate_projection(_selected_projection, false, false)
		)
		_definitions.set_projection(
			_selected_projection,
			indexed_rows,
			_state.filter_property,
			_state.filter_operator,
			_state.filter_text,
			_state.page_index,
			_state.page_size,
			_selected_projection.total_count,
			_state.sort_property,
			_state.sort_descending,
			_state.selected_row_key,
			_state.selected_column_property,
		)
		_select_visible_row()
		return
	var filtered_rows := _filtered_rows()
	var visible_rows := _page_rows(filtered_rows)
	_definitions.set_policy_validation(
		_policy_validator.validate_projection(_selected_projection, true, true)
	)
	_definitions.set_projection(
		_selected_projection,
		visible_rows,
		_state.filter_property,
		_state.filter_operator,
		_state.filter_text,
		_state.page_index,
		_state.page_size,
		filtered_rows.size(),
		_state.sort_property,
		_state.sort_descending,
		_state.selected_row_key,
		_state.selected_column_property,
	)
	var selected_row := _state.get_selected_row()
	if selected_row == null or not visible_rows.has(selected_row):
		_select_row(null)
	else:
		_select_row(
			selected_row,
			_column_index_for_property(_state.selected_column_property),
			false,
		)
	if visible_rows.is_empty():
		_show_status(
			(
				"No definitions match the current filter."
				if _has_filter()
				else "This Resource type has no definitions."
			)
		)


func _select_visible_row() -> void:
	var selected_row := _state.get_selected_row()
	if selected_row == null:
		_select_row(null)
		return
	_select_row(
		selected_row,
		_column_index_for_property(_state.selected_column_property),
		false,
	)


func _filtered_rows() -> Array[CREWTabularRow]:
	if _selected_projection == null:
		return []
	if _lazy_index_active and not _can_render_indexed_page():
		if not _materialize_indexed_projection():
			return []
	_repeat_counts.clear()
	var predicate := Callable()
	if _has_filter():
		predicate = func(row: CREWTabularRow) -> bool:
			return _row_matches_filter(row)
	var sort_property := _state.sort_property
	var descending := _state.sort_descending
	if sort_property == &"__row_key":
		var filtered: Array[CREWTabularRow] = []
		for row in _selected_projection.rows:
			if not predicate.is_valid() or bool(predicate.call(row)):
				filtered.append(row)
		filtered.sort_custom(
			func(left: CREWTabularRow, right: CREWTabularRow) -> bool:
				var before := left.row_key < right.row_key
				return not before if descending else before,
		)
		return filtered
	if _query_service == null:
		var fallback := _selected_projection.rows.duplicate()
		if predicate.is_valid():
			fallback = fallback.filter(
				func(row: CREWTabularRow) -> bool:
					return bool(predicate.call(row)),
			)
		fallback.sort_custom(
			func(left: CREWTabularRow, right: CREWTabularRow) -> bool:
				var before := str(left.get_value(sort_property)) < str(
					right.get_value(sort_property)
				)
				return not before if descending else before,
		)
		return fallback
	var selected := _query_service.select(
		_selected_projection,
		[],
		predicate,
		sort_property,
		descending,
	)
	return selected.rows if selected.is_successful() else []


func _materialize_indexed_projection() -> bool:
	if not _lazy_index_active or _resource_index == null or _selected_projection == null:
		return true
	if _indexed_materialized_projections.has(_selected_projection.projection_id):
		return true
	var entries: Array = _indexed_entries_by_projection.get(
		_selected_projection.projection_id,
		[],
	)
	var result := _resource_index.read_page_from_entries(_source, entries, 0, -1)
	if not result.is_successful():
		_show_result_status("Resource type could not be loaded", result)
		return false
	_selected_projection.rows.clear()
	for raw_record in result.get_value() as Array:
		var record := raw_record as CREWDefinitionSourceRecord
		if record == null:
			continue
		_selected_projection.add_record(record)
		_upsert_loaded_record(record)
	_indexed_materialized_projections[_selected_projection.projection_id] = true
	return true


func _page_rows(filtered_rows: Array[CREWTabularRow]) -> Array[CREWTabularRow]:
	var page_count := _page_count(filtered_rows.size())
	var page_index := clampi(_state.page_index, 0, page_count - 1)
	if page_index != _state.page_index:
		_state.set_page(page_index)
	var first_index := page_index * _state.page_size
	var last_index := mini(first_index + _state.page_size, filtered_rows.size())
	var page: Array[CREWTabularRow] = []
	for index in range(first_index, last_index):
		page.append(filtered_rows[index])
	return page


func _page_count(total_count: int) -> int:
	return maxi(1, ceili(float(total_count) / float(_state.page_size)))


func _row_matches_filter(row: CREWTabularRow) -> bool:
	if row == null:
		return false
	if _state.filter_expression != null:
		var values := row.values.duplicate(true)
		values[CREWResourceWhereFilter.SOURCE_LOCATOR] = row.row_key
		values[CREWResourceWhereFilter.SOURCE_UID] = _resource_uid(row.row_key)
		var record := CREWRowRecord.new(values)
		var evaluated: Variant = _expression_evaluator.evaluate(_state.filter_expression, record)
		return evaluated is bool and evaluated
	var values: Array[Variant] = []
	match _state.filter_property:
		CREWResourceWorkbenchState.FILTER_ALL:
			values.append(row.row_key)
			values.append(_resource_uid(row.row_key))
			for descriptor in _selected_projection.columns:
				var value: Variant = row.get_value(descriptor.property_name)
				values.append(value)
				if (
					descriptor.metadata != null
					and descriptor.metadata.is_localized and value != null
				):
					values.append(TranslationServer.translate(String(value)))
		CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
			values.append(row.row_key)
			values.append(_resource_uid(row.row_key))
		CREWResourceWhereFilter.SOURCE_UID:
			values.append(_resource_uid(row.row_key))
		_:
			if row.has_value(_state.filter_property):
				var value: Variant = row.get_value(_state.filter_property)
				values.append(value)
				if _is_localized_property(_state.filter_property) and value != null:
					values.append(TranslationServer.translate(String(value)))
	var expected := _state.filter_text.strip_edges().to_lower()
	for value in values:
		var candidate := _format_value(value).strip_edges().to_lower()
		if _matches_condition(candidate, expected, value):
			return true
	return false


func _matches_condition(candidate: String, expected: String, raw_value: Variant) -> bool:
	match _state.filter_operator:
		&"equals":
			return candidate == expected
		&"starts_with":
			return candidate.begins_with(expected)
		&"is_empty":
			return raw_value == null or candidate.is_empty()
		_:
			return candidate.contains(expected)


func _has_filter() -> bool:
	return _state.filter_expression != null \
			or not _state.filter_text.strip_edges().is_empty() \
			or _state.filter_operator == &"is_empty"


func _is_localized_property(property_name: StringName) -> bool:
	if _selected_projection == null:
		return false
	var descriptor := _selected_projection.column(property_name)
	return descriptor != null and descriptor.metadata != null and descriptor.metadata.is_localized


func _resource_uid(locator: String) -> String:
	if locator.is_empty():
		return ""
	var resource_uid := ResourceLoader.get_resource_uid(locator)
	if resource_uid == ResourceUID.INVALID_ID:
		return ""
	return ResourceUID.id_to_text(resource_uid)


func _repeats_for_filter(arguments: Array) -> Variant:
	if arguments.size() < 2:
		return false
	var field_key := String(arguments[1])
	if not _repeat_counts.has(field_key):
		_repeat_counts[field_key] = _build_repeat_counts(field_key)
	var counts: Dictionary = _repeat_counts[field_key]
	return int(counts.get(_repeat_key(arguments[0]), 0)) > 1


func _build_repeat_counts(field_key: String) -> Dictionary:
	var counts: Dictionary = {}
	if _selected_projection == null:
		return counts
	for row in _selected_projection.rows:
		var key := _repeat_key(_value_for_filter_key(row, field_key))
		counts[key] = int(counts.get(key, 0)) + 1
	return counts


func _value_for_filter_key(row: CREWTabularRow, field_key: String) -> Variant:
	if row == null:
		return null
	var segments := field_key.split(":")
	if segments.is_empty():
		return null
	var column_name := StringName(segments[0])
	var value: Variant
	if column_name == CREWResourceWhereFilter.SOURCE_LOCATOR:
		value = row.row_key
	elif column_name == CREWResourceWhereFilter.SOURCE_UID:
		value = _resource_uid(row.row_key)
	elif row.has_value(column_name):
		value = row.get_value(column_name)
	else:
		return null
	for segment_index in range(1, segments.size()):
		value = _read_filter_segment(value, segments[segment_index])
		if value == null:
			return null
	return value


func _read_filter_segment(value: Variant, segment: String) -> Variant:
	if value is Dictionary:
		var dictionary := value as Dictionary
		if dictionary.has(segment):
			return dictionary[segment]
		return dictionary.get(StringName(segment))
	if value is Array:
		if not segment.is_valid_int():
			return null
		var index := int(segment)
		var array := value as Array
		return array[index] if index >= 0 and index < array.size() else null
	if value is Object:
		return (value as Object).get(segment)
	return null


func _repeat_key(value: Variant) -> String:
	return "%d:%s" % [typeof(value), var_to_str(value)]


func _render_definition_info() -> void:
	if _selected_projection == null or _selected_projection.definition == null:
		_definitions.clear_definition_info()
		return
	var definition := _selected_projection.definition
	var script_path := "<built-in or unavailable>"
	if (
		definition.declared_script != null
		and not definition.declared_script.resource_path.is_empty()
	):
		script_path = definition.declared_script.resource_path
	var identity := (
		String(definition.identity_property_name)
		if definition.has_explicit_identity()
		else "source locator only"
	)
	var lines := PackedStringArray(
		[
			"Type: %s" % definition.type_name,
			"Script: %s" % script_path,
			"Definitions: %d" % _selected_projection.rows.size(),
			"Identity: %s" % identity,
		]
	)
	var metadata_diagnostics := CREWDiagnostics.new()
	if definition.metadata != null:
		var validation := definition.metadata.validate(definition.properties)
		metadata_diagnostics = validation.diagnostics
	if metadata_diagnostics.is_empty():
		lines.append("Metadata diagnostics: none")
	else:
		lines.append("Metadata diagnostics: %d" % metadata_diagnostics.size())
		for diagnostic in metadata_diagnostics.entries:
			lines.append("  [%s] %s" % [diagnostic.code, diagnostic.message])
	var details := lines.duplicate()
	details.append("")
	details.append("Declared properties:")
	for descriptor in definition.properties:
		var native_type := String(descriptor.native_type_name) if descriptor.native_type_name != &"" else "—"
		details.append(
			"  %s: %s | native=%s | default=%s | hint=%d:%s | usage=%d | metadata=%s"
			% [
				descriptor.display_name(),
				type_string(descriptor.value_type),
				native_type,
				_format_value(descriptor.default_value),
				descriptor.property_hint,
				descriptor.hint_string if not descriptor.hint_string.is_empty() else "—",
				descriptor.usage_flags,
				_metadata_summary(descriptor.metadata),
			]
		)
	var metadata_state := "not declared" if definition.metadata == null else "declared"
	var compact := PackedStringArray(
		[
			"%s  ·  %d loaded definition(s)"
			% [definition.type_name, _selected_projection.rows.size()],
			script_path,
			"Identity: %s  ·  Metadata: %s  ·  Diagnostics: %s"
			% [
				identity,
				metadata_state,
				"none" if metadata_diagnostics.is_empty() else "%d" % metadata_diagnostics.size(),
			],
		]
	)
	_definitions.set_definition_info("\n".join(compact), "\n".join(details))


func _metadata_summary(metadata: CREWPropertyMetadata) -> String:
	if metadata == null or metadata.is_empty():
		return "none"
	var values := PackedStringArray()
	if metadata.is_identity:
		values.append("identity")
	if metadata.is_required:
		values.append("required")
	if metadata.is_unique:
		values.append("unique")
	if metadata.is_localized:
		values.append("localized")
	if metadata.relationship_target != &"":
		values.append("relates-to=%s" % metadata.relationship_target)
	if metadata.patch_policy != CREWPropertyMetadata.PatchPolicy.DEFAULT:
		values.append("patch-policy=%d" % metadata.patch_policy)
	if metadata.collection_item_property != &"":
		values.append("item-key=%s" % metadata.collection_item_property)
	if metadata.validation_id != &"":
		values.append("validation=%s" % metadata.validation_id)
	if not metadata.widget.is_empty():
		values.append("widget=%s" % metadata.widget)
	return ", ".join(values)


func _select_row(
		row: CREWTabularRow,
		column: int = DATA_COLUMN_OFFSET,
		inspect_selection: bool = true,
) -> void:
	var next_resource: Resource = null
	if row != null and row.source_record != null:
		next_resource = row.source_record.resource
	if next_resource != _selected_resource:
		_disconnect_selected_resource()
		_selected_resource = next_resource
		if _selected_resource != null:
			var changed_callback := Callable(self, "_on_selected_resource_changed").bind(
				_selected_resource
			)
			_selected_resource.changed.connect(changed_callback, CONNECT_DEFERRED)
	_selected_row = row
	var column_property := _property_for_column(column)
	_state.select_row(_selected_row, column_property)
	if inspect_selection and _selected_resource != null and Engine.is_editor_hint():
		_inspect_selected_resource(column_property)


func _activate_row(row: CREWTabularRow, column: int = 0) -> void:
	_select_row(row, column)
	if column < DATA_COLUMN_OFFSET:
		return
	var property_name := _property_for_column(column)
	if property_name == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		if row != null and Engine.is_editor_hint():
			EditorInterface.select_file(row.row_key)
			_show_status("Selected %s in the FileSystem dock." % row.row_key)
		return
	var descriptor := _selected_projection.column(property_name) if _selected_projection != null else null
	if descriptor != null \
			and descriptor.metadata != null \
			and descriptor.metadata.relationship_target != &"":
		_inspect_relationship_value(row, descriptor)
		return
	var nested_resource := _resource_for_column(row, column)
	if nested_resource != null and nested_resource != _selected_resource and Engine.is_editor_hint():
		EditorInterface.edit_resource(nested_resource)
		EditorInterface.inspect_object(nested_resource)
		call_deferred(
			"_focus_native_property_editor",
			nested_resource,
			_inspector_identity_property(nested_resource),
		)
		return
	if _selected_resource != null and Engine.is_editor_hint():
		EditorInterface.edit_resource(_selected_resource)
		var selected_property := _property_for_column(column)
		_inspect_selected_resource(selected_property)
		call_deferred(
			"_focus_native_property_editor",
			_selected_resource,
			String(selected_property),
		)


func _activate_selected_related_cell() -> bool:
	if not _table_has_focus() or _selected_row == null or _selected_projection == null:
		return false
	var column := _definitions.selected_column()
	if column < DATA_COLUMN_OFFSET:
		return false
	var property_name := _property_for_column(column)
	if property_name == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		return false
	var descriptor := _selected_projection.column(property_name)
	if descriptor == null:
		return false
	var value: Variant = _selected_row.get_value(property_name)
	var is_relationship := descriptor.metadata != null \
			and descriptor.metadata.relationship_target != &""
	if not is_relationship and not value is Resource:
		return false
	# Enter is the primary activation key for relationship and nested Resource
	# cells. This runs before the generic native-Inspector focus shortcut.
	_activate_row(_selected_row, column)
	return true


func _focus_inspector_from_table() -> bool:
	if not _table_has_focus() or _selected_resource == null:
		return false
	var property_name := _property_for_column(_definitions.selected_column())
	if property_name == &"" or property_name == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		return false
	_inspect_selected_resource(property_name)
	# Let Godot finish rebuilding its native EditorProperty, then focus the
	# existing editor widget for this declared property. No synthetic key event
	# is injected into the Inspector.
	call_deferred("_focus_native_property_editor", _selected_resource, String(property_name))
	_show_status("Native Inspector editor focused; subsequent Tab navigation is handled by Godot.")
	return true


func _grab_native_inspector_focus() -> void:
	if is_instance_valid(_native_inspector):
		_native_inspector.grab_focus()


func _focus_native_property_editor(resource: Resource, property_name: String = "") -> void:
	## Experimental bridge to the native Inspector's already-created editor.
	##
	## EditorInspectorPlugin does not expose a stable focus API for generic
	## EditorProperty widgets. This bridge only discovers the live widget after
	## inspection, never creates or replaces it, and falls back to the Inspector
	## container whenever Godot is still rebuilding or its internal shape differs.
	if _native_inspector == null or resource == null or not is_instance_valid(resource):
		return
	if _native_inspector.get_edited_object() != resource:
		return
	var property_editor := _find_native_property_editor(_native_inspector, property_name)
	if property_editor == null:
		_grab_native_inspector_focus()
		return
	var control := _find_native_editor_control(property_editor, true)
	if control == null:
		control = _find_native_editor_control(property_editor, false)
	if control == null or not is_instance_valid(control):
		_grab_native_inspector_focus()
		return
	control.grab_focus()


func _find_native_property_editor(node: Node, property_name: String) -> Node:
	if node == null or not is_instance_valid(node):
		return null
	if node.has_method("get_edited_property"):
		var edited_property: Variant = node.call("get_edited_property")
		if property_name.is_empty() or String(edited_property) == property_name:
			return node
	for child in node.get_children():
		if not child is Node:
			continue
		var property_editor := _find_native_property_editor(child, property_name)
		if property_editor != null:
			return property_editor
	return null


func _find_native_editor_control(node: Node, preferred_only: bool) -> Control:
	if node == null or not is_instance_valid(node):
		return null
	for child in node.get_children():
		if not child is Node:
			continue
		if child is Control:
			var control := child as Control
			if _can_focus_native_control(control) \
					and (not preferred_only or _is_preferred_native_control(control)):
				return control
		var nested := _find_native_editor_control(child, preferred_only)
		if nested != null:
			return nested
	return null


func _can_focus_native_control(control: Control) -> bool:
	return is_instance_valid(control) \
			and control.is_visible_in_tree() \
			and control.focus_mode != Control.FOCUS_NONE


func _is_preferred_native_control(control: Control) -> bool:
	return control.get_class() in [
		"LineEdit",
		"TextEdit",
		"SpinBox",
		"OptionButton",
		"CheckBox",
		"CheckButton",
		"EditorResourcePicker",
	]


func _inspector_identity_property(resource: Resource) -> String:
	if resource == null:
		return ""
	var script := resource.get_script() as Script
	if script == null:
		return ""
	var reflected := CREWResourceReflector.new().reflect(script)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if descriptor == null or not descriptor.has_explicit_identity():
		return ""
	return String(descriptor.identity_property_name)


func _table_has_focus() -> bool:
	var focus_owner := get_viewport().gui_get_focus_owner()
	return focus_owner == _definitions or (
		focus_owner != null and _definitions.is_ancestor_of(focus_owner)
	)


func _resource_for_column(row: CREWTabularRow, column: int) -> Resource:
	if row == null or column < 0:
		return null
	var property_name := _property_for_column(column)
	if property_name == &"" or property_name == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		return null
	var value: Variant = row.get_value(property_name)
	return value if value is Resource else null


func _inspect_selected_resource(property_name: StringName) -> void:
	if _selected_resource == null or not Engine.is_editor_hint():
		return
	if property_name == &"" or property_name == CREWResourceWorkbenchState.SOURCE_LOCATOR_SORT:
		EditorInterface.inspect_object(_selected_resource)
		return
	# The native Inspector remains the editing authority. The previous
	# EditorInspectorPlugin experiment attempted to instantiate a replacement
	# editor while Inspector was already parsing the same object, which caused
	# recursive plugin parsing and stack overflows. Property-path inspection is
	# stable and keeps the normal Godot editor plugins intact.
	EditorInterface.inspect_object(_selected_resource, String(property_name))


func _inspect_relationship_value(
		row: CREWTabularRow,
		descriptor: CREWPropertyDescriptor,
) -> void:
	if row == null or descriptor == null or not Engine.is_editor_hint():
		return
	var value: Variant = row.get_value(descriptor.property_name)
	if value is Resource:
		EditorInterface.edit_resource(value)
		EditorInterface.inspect_object(value)
		call_deferred("_focus_native_property_editor", value, _inspector_identity_property(value))
		_show_status("Opened the related %s Resource in the native Inspector." % descriptor.display_name())
		return
	if value == null or (value is String and String(value).is_empty()) \
			or (value is StringName and value == &""):
		_focus_relationship_source_field(descriptor)
		_show_status("The relationship '%s' has no identity value to resolve." % descriptor.display_name())
		return
	var target_script := _script_for_class_name(descriptor.metadata.relationship_target)
	if target_script == null:
		_focus_relationship_source_field(descriptor)
		_show_status(
			"Relationship target '%s' could not be resolved; check its global class_name." \
					% descriptor.metadata.relationship_target,
			"Warning",
			"Relationship",
		)
		return
	var reflected := CREWResourceReflector.new().reflect(target_script)
	var target_descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if target_descriptor == null or not target_descriptor.has_explicit_identity():
		_focus_relationship_source_field(descriptor)
		_show_status(
			"Relationship target '%s' has no explicit identity metadata." \
					% descriptor.metadata.relationship_target,
			"Warning",
			"Relationship",
		)
		return
	if _source == null:
		_focus_relationship_source_field(descriptor)
		_show_status("The configured Resource source is unavailable for relationship lookup.", "Warning", "Relationship")
		return
	var lookup := _source.find_by_identity(
		target_script,
		target_descriptor.identity_property_name,
		value,
	)
	if not lookup.is_successful():
		_focus_relationship_source_field(descriptor)
		_show_result_status("Relationship lookup failed", lookup)
		return
	var records := lookup.get_value() as Array
	if records == null or records.is_empty():
		_focus_relationship_source_field(descriptor)
		_show_status(
			"No %s Resource matches identity '%s'." % [
				descriptor.metadata.relationship_target,
				value,
			],
			"Warning",
			"Relationship",
		)
		return
	if records.size() > 1:
		_focus_relationship_source_field(descriptor)
		_show_status(
			"Relationship identity '%s' is ambiguous (%d matching Resources)." % [value, records.size()],
			"Warning",
			"Relationship",
		)
		return
	var record := records[0] as CREWDefinitionSourceRecord
	if record == null or record.resource == null:
		_focus_relationship_source_field(descriptor)
		_show_status("The related Resource could not be loaded.", "Warning", "Relationship")
		return
	EditorInterface.edit_resource(record.resource)
	EditorInterface.inspect_object(record.resource)
	call_deferred(
		"_focus_native_property_editor",
		record.resource,
		String(target_descriptor.identity_property_name),
	)
	_show_status("Opened related %s '%s' in the native Inspector." % [
		descriptor.metadata.relationship_target,
		value,
	])


func _focus_relationship_source_field(descriptor: CREWPropertyDescriptor) -> void:
	if descriptor == null or _selected_resource == null or not Engine.is_editor_hint():
		return
	var property_name := String(descriptor.property_name)
	EditorInterface.edit_resource(_selected_resource)
	EditorInterface.inspect_object(_selected_resource, property_name)
	call_deferred("_focus_native_property_editor", _selected_resource, property_name)


func _script_for_class_name(target_class_name: StringName) -> Script:
	if target_class_name == &"":
		return null
	for global_class in ProjectSettings.get_global_class_list():
		if StringName(global_class.get("class", &"")) != target_class_name:
			continue
		var global_path := String(global_class.get("path", ""))
		if not ResourceLoader.exists(global_path):
			return null
		return load(global_path) as Script
	return null


func _property_for_column(column: int) -> StringName:
	return _definitions.property_for_column(column)


func _column_index_for_property(property_name: StringName) -> int:
	return _definitions.column_index_for_property(property_name)


func _on_selected_resource_changed(resource: Resource) -> void:
	_queue_resource_refresh(resource)


func _on_native_property_edited(property: String) -> void:
	if _native_inspector == null:
		return
	var edited_resource := _native_inspector.get_edited_object() as Resource
	if edited_resource == null:
		return
	# Keep the actual Inspector target separate from the selected table row. A
	# nested Resource or resolved relationship is edited while the table row
	# still belongs to its parent Resource.
	_pending_inspector_resource = edited_resource
	_pending_inspector_property = property
	# Inspector edits bypass CREWResourceSource.update(). Invalidate the
	# source index before a later relationship lookup can reuse stale identity
	# entries or identity-value cache results.
	if _source != null:
		_source.invalidate_index()
	_queue_resource_refresh(edited_resource, property)


func _queue_resource_refresh(resource: Resource, property: String = "") -> void:
	if resource == null or not is_instance_valid(resource):
		return
	_pending_changed_resource = resource
	if not property.is_empty():
		_pending_changed_property = property
	if _resource_refresh_queued:
		return
	_resource_refresh_queued = true
	call_deferred("_flush_resource_refresh")


func _flush_resource_refresh() -> void:
	_resource_refresh_queued = false
	var resource := _pending_changed_resource
	var property := _pending_changed_property
	var inspector_resource := _pending_inspector_resource
	var inspector_property := _pending_inspector_property
	_pending_changed_resource = null
	_pending_changed_property = ""
	_pending_inspector_resource = null
	_pending_inspector_property = ""
	if resource == null or not is_instance_valid(resource):
		return
	if _lazy_index_active and not _materialize_indexed_projection():
		_restore_inspector_target(inspector_resource, inspector_property)
		return
	_synchronize_record_resource(resource)
	if _lazy_index_active and _refresh_lazy_projection_from_memory():
		_restore_inspector_target(inspector_resource, inspector_property)
		_show_status(
			"Resource changed in Godot's Inspector; Godot saved it. See the Output panel for details."
		)
		return
	_refresh_projection_from_memory(resource)
	_restore_inspector_target(inspector_resource, inspector_property)
	_show_status(
		(
			"Godot recorded '%s'; the Resource and table were updated. See the Output panel for details."
			% property
		)
		if not property.is_empty()
		else "Resource changed in Godot's Inspector; the table was updated. See the Output panel for details."
	)


func _restore_inspector_target(resource: Resource, property: String = "") -> void:
	if resource == null or not is_instance_valid(resource) or not Engine.is_editor_hint():
		return
	# Projection refreshes may reselect the parent row. Restore the Resource
	# that Godot reported as edited so nested/relationship editing remains in
	# the same Inspector context. The actual EditorProperty remains native.
	EditorInterface.edit_resource(resource)
	if property.is_empty():
		EditorInterface.inspect_object(resource)
	else:
		EditorInterface.inspect_object(resource, property)
	call_deferred("_focus_native_property_editor", resource, property)


func _synchronize_record_resource(resource: Resource) -> bool:
	if resource == null or not is_instance_valid(resource):
		return false
	var locator := resource.resource_path
	if locator.is_empty():
		return false
	for record in _records:
		if record == null or record.locator != locator:
			continue
		record.resource = resource
		record.declared_script = resource.get_script() as Script
		return true
	return false


func _disconnect_selected_resource() -> void:
	if _selected_resource == null or not is_instance_valid(_selected_resource):
		return
	var callback := Callable(self, "_on_selected_resource_changed").bind(_selected_resource)
	if _selected_resource.changed.is_connected(callback):
		_selected_resource.changed.disconnect(callback)


func _refresh_projection_from_memory(resource: Resource) -> void:
	if resource == null or _projection_service == null or _records.is_empty():
		return
	var projected := _projection_service.project_discovered(_records)
	var raw_projections: Variant = projected.get_value()
	if not raw_projections is Array:
		return
	_projections.clear()
	for raw_projection in raw_projections:
		if raw_projection is CREWTabularProjection:
			_projections.append(raw_projection)
	resource_types_changed.emit(_projections.duplicate())
	_state.apply_scan(_records, _projections, projected.diagnostics)
	_type_list.set_projections(_projections, _state.selected_projection_index)
	if _selected_projection != null:
		var selected_index := _state.selected_projection_index
		if selected_index >= 0 and selected_index < _projections.size():
			_select_type(selected_index, false)


func _refresh_lazy_projection_from_memory() -> bool:
	if _selected_projection == null or _projection_service == null:
		return false
	var selected_index := _state.selected_projection_index
	if selected_index < 0 or selected_index >= _projections.size():
		return false
	var records_for_projection: Array[CREWDefinitionSourceRecord] = []
	for record in _records:
		if record != null \
				and record.declared_script == _selected_projection.definition.declared_script:
			records_for_projection.append(record)
	var projected := _projection_service.project(
			records_for_projection,
		_selected_projection.definition,
	)
	var refreshed := projected.get_value() as CREWTabularProjection
	if refreshed == null:
		return false
	refreshed.total_count = _selected_projection.total_count
	_projections[selected_index] = refreshed
	_selected_projection = refreshed
	_state.projections = _projections.duplicate()
	resource_types_changed.emit(_projections.duplicate())
	_type_list.set_projections(_projections, selected_index)
	_render_definition_info()
	_render_projection()
	return true


func _show_result_status(prefix: String, result: CREWOperationResult) -> void:
	if result == null or result.diagnostics.is_empty():
		_show_status(prefix)
		return
	var diagnostic := result.diagnostics.entries[0]
	var state_prefix := (
		"Stale source; rescan before retry. "
		if diagnostic.code == &"CREW_RESOURCE_SOURCE_STALE"
		else ""
	)
	if diagnostic.code == &"CREW_RESOURCE_SOURCE_STALE":
		_state.mark_stale(_selected_row.source_record.locator if _selected_row != null else "")
	_show_status(
		"%s%s: %s" % [state_prefix, prefix, diagnostic.message],
		"Warning" if diagnostic.code == &"CREW_RESOURCE_SOURCE_STALE" else "Error",
		prefix,
	)


func _status_with_diagnostics(message: String, diagnostics: CREWDiagnostics) -> String:
	if diagnostics == null or diagnostics.is_empty():
		return message
	var first_message := diagnostics.entries[0].message if not diagnostics.entries.is_empty() else ""
	return "%s Diagnostics: %d%s" % [
		message,
		diagnostics.size(),
		(" (%s)" % first_message) if not first_message.is_empty() else "",
	]


func _show_status(
		message: String,
		status: String = "Info",
		action: String = "Workbench",
) -> void:
	_state.status_message = message
	if _index_status != null:
		_index_status.text = message
		_index_status.visible = status == "Indexing"
	var report_key := "%s|%s|%s" % [status, action, message]
	if report_key == _last_reported_status:
		return
	_last_reported_status = report_key
	activity_reported.emit(status, action, message)


func _format_value(value: Variant) -> String:
	if value is Resource:
		return "<%s>" % value.get_class()
	return str(value)


func _translate_for_filter(arguments: Array) -> Variant:
	if arguments.is_empty() or arguments[0] == null:
		return null
	return TranslationServer.translate(String(arguments[0]))
