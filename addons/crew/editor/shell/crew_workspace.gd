@tool
class_name CREWWorkspace
extends Control
## Resource-first editor shell for the CREW main screen.
##
## The document layout keeps one navigation model: document tabs, a central
## work area, a Logs surface, and concise in-editor documentation. The
## documents behind it are ordinary Resource workflows rather than database,
## save-slot, or migration documents.

const WORKBENCH_SCENE := preload(
	"res://addons/crew/editor/pages/resources/crew_resource_workbench.tscn"
)
const TAB_RESOURCES := 0
const TAB_LOGS := 1
const TAB_DOCS := 2

signal resource_types_changed(projections: Array[CREWTabularProjection])

@onready var _document_tabs: TabBar = %DocumentTabs
@onready var _document_host: Control = %DocumentHost
@onready var _logs: CREWLogsPanel = %Logs
@onready var _docs: Control = %Docs

var _source: CREWResourceSource
var _projection_service: CREWResourceProjectionService
var _query_service: CREWProjectionQueryService
var _authoring_service: CREWResourceAuthoringService
var _configuration: CREWProjectConfiguration
var _configuration_path: String = ""
var _workbench: CREWResourceWorkbench


func _ready() -> void:
	_document_tabs.tab_changed.connect(_on_tab_changed)
	_load_workbench()
	_show_log("CREW is ready. Configure a Resource source from the Resources tab.")
	_on_tab_changed(_document_tabs.current_tab)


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
	_configuration = project_configuration
	_configuration_path = project_configuration_path
	if _workbench != null:
		_workbench.configure(
			_source,
			_projection_service,
			_query_service,
			_authoring_service,
			project_configuration,
			project_configuration_path,
		)
		_workbench.rescan()


func show_configuration_error(message: String) -> void:
	_show_log(message)
	if _workbench != null:
		_workbench.show_configuration_error(message)


func rescan() -> void:
	if _workbench != null:
		_workbench.rescan()
	_show_log("Resource source rescanned.")


func open_resource_type(script_path: String) -> void:
	_document_tabs.current_tab = TAB_RESOURCES
	if _workbench == null:
		return
	_workbench.open_resource_type(script_path)


func handle_navigation_input(event: InputEvent) -> bool:
	if _workbench == null:
		return false
	return _workbench.handle_navigation_input(event)


func focus_resource_table() -> void:
	_document_tabs.current_tab = TAB_RESOURCES
	if _workbench != null:
		_workbench.focus_table()


func _load_workbench() -> void:
	if _workbench != null:
		return
	_workbench = WORKBENCH_SCENE.instantiate() as CREWResourceWorkbench
	_workbench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_workbench.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workbench.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_document_host.add_child(_workbench)
	_workbench.resource_types_changed.connect(
		func(projections: Array[CREWTabularProjection]) -> void:
			resource_types_changed.emit(projections)
	)
	_workbench.activity_reported.connect(_on_workbench_activity)
	if _source != null:
		_workbench.configure(
			_source,
			_projection_service,
			_query_service,
			_authoring_service,
			_configuration,
			_configuration_path,
		)


func _on_tab_changed(index: int) -> void:
	if _document_host == null or _logs == null or _docs == null:
		return
	_document_host.visible = index == TAB_RESOURCES
	_logs.visible = index == TAB_LOGS
	_docs.visible = index == TAB_DOCS


func _show_log(message: String) -> void:
	if _logs != null:
		_logs.append_message("Info", "Workspace", message)


func _on_workbench_activity(status: String, action: String, message: String) -> void:
	if _logs != null:
		_logs.append_message(status, action, message)
