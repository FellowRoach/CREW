@tool
class_name CREWWhereExpressionEditor
extends VBoxContainer
## Reusable visual editor for a composed canonical WHERE predicate.
##
## The control only builds descriptive CREWExpr nodes. The caller decides
## whether those nodes are applied to a projection, query, or other view.

signal changed

const GROUP_SCENE := preload(
		"res://addons/crew/editor/shared/where_expression/where_expression_group.tscn"
)
const WHERE_STATE_PREFIX := "CREW_WHERE_STATE_V1\n"
const COPY_CODE := 1
const COPY_STATE := 2
const PASTE_STATE := 3

var _fields: Array[CREWEditorWhereField] = []
var _rebuilding := false
var _field_catalog := CREWEditorWhereFieldCatalog.new()

@onready var _use_where: CheckButton = %UseWhere
@onready var _header_summary: Label = %HeaderSummary
@onready var _actions: MenuButton = %Actions
@onready var _expression_body: VBoxContainer = %ExpressionBody
@onready var _root_group: CREWWhereExpressionGroup = %RootGroup
@onready var _validation_status: Label = %ValidationStatus


func _ready() -> void:
	_use_where.toggled.connect(_on_where_toggled)
	_configure_actions()
	_root_group.changed.connect(_on_group_changed)
	_root_group.mouse_entered.connect(_on_root_group_mouse_entered)
	_update_presentation()


func _input(event: InputEvent) -> void:
	if not _use_where.button_pressed or not _root_group.visible:
		return
	if event is InputEventMouseButton \
			and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed \
			and not _root_group.get_global_rect().has_point(event.position) \
			and not _use_where.get_global_rect().has_point(event.position):
		_root_group.collapse()


func set_header_actions_state(
		_apply_enabled: bool,
		_clear_enabled: bool,
		summary: String,
) -> void:
	_header_summary.text = summary


func configure(
		columns: Array[CREWColumnDefinition],
		preserve_state: bool = false,
) -> void:
	configure_fields(_field_catalog.build(columns), preserve_state)


func configure_fields(
		fields: Array[CREWEditorWhereField],
		preserve_state: bool = false,
) -> void:
	_rebuilding = true
	_fields = fields.duplicate()
	if not preserve_state:
		_use_where.button_pressed = false
	_root_group.configure(_fields, GROUP_SCENE, preserve_state, true)
	_use_where.disabled = _fields.is_empty()
	if _fields.is_empty():
		_use_where.button_pressed = false
	_rebuilding = false
	_update_presentation()


func capture_state() -> Dictionary:
	return {
		"enabled": _use_where.button_pressed,
		"group": _root_group.capture_state(),
	}


func restore_state(state: Dictionary) -> void:
	_rebuilding = true
	var group_state: Variant = state.get("group", {})
	if group_state is Dictionary:
		_root_group.restore_state(group_state)
	_use_where.set_pressed_no_signal(bool(state.get("enabled", false)))
	_rebuilding = false
	_update_presentation()


func clear_filter() -> void:
	_rebuilding = true
	_use_where.button_pressed = false
	_rebuilding = false
	_update_presentation()
	if not _rebuilding:
		changed.emit()


func build_expression() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not _use_where.button_pressed:
		result.value = null
		return result
	if _root_group.get_condition_count() == 0:
		return _error(
				&"CREW_WHERE_CONDITION_REQUIRED",
				"Add at least one WHERE condition.",
		)
	return _root_group.build_expression()


func get_summary() -> String:
	if not _use_where.button_pressed:
		return ""
	if _root_group.get_condition_count() == 0:
		return " WHERE <no conditions>"
	return " WHERE %s" % _root_group.get_summary()


func is_enabled() -> bool:
	return _use_where.button_pressed


func get_condition_count() -> int:
	return _root_group.get_condition_count()


func _update_presentation() -> void:
	_expression_body.visible = _use_where.button_pressed and not _fields.is_empty()
	_validation_status.visible = false
	_validation_status.text = ""
	_header_summary.text = "All loaded definitions" if not _use_where.button_pressed else get_summary()
	if not _use_where.button_pressed:
		return
	var result := build_expression()
	if not result.is_successful() and not result.diagnostics.entries.is_empty():
		_validation_status.text = result.diagnostics.entries[0].message
		_validation_status.visible = true


func _on_where_toggled(_enabled: bool) -> void:
	_update_presentation()
	_emit_changed()


func _on_group_changed() -> void:
	_update_presentation()
	_emit_changed()


func _on_root_group_mouse_entered() -> void:
	_root_group.expand()


func _emit_changed() -> void:
	if not _rebuilding:
		changed.emit()


func _configure_actions() -> void:
	var menu := _actions.get_popup()
	menu.add_item("Copy WHERE as GDScript", COPY_CODE)
	menu.add_item("Copy WHERE layout", COPY_STATE)
	menu.add_item("Paste WHERE layout", PASTE_STATE)
	menu.id_pressed.connect(_on_action_pressed)


func _on_action_pressed(action_id: int) -> void:
	match action_id:
		COPY_CODE:
			copy_expression_code()
		COPY_STATE:
			copy_expression_layout()
		PASTE_STATE:
			paste_expression_layout()


func copy_expression_code() -> void:
	var result := build_expression()
	if not result.is_successful():
		_validation_status.text = "Complete the WHERE condition before copying code."
		_validation_status.visible = true
		return
	var expression := result.get_value() as CREWQueryExpression
	DisplayServer.clipboard_set(
		CREWWhereExpressionCodeGenerator.new().generate(expression)
	)
	_validation_status.text = "WHERE code copied."
	_validation_status.visible = true


func copy_expression_layout() -> void:
	DisplayServer.clipboard_set(WHERE_STATE_PREFIX + var_to_str(capture_state()))
	_validation_status.text = "WHERE layout copied."
	_validation_status.visible = true


func paste_expression_layout() -> void:
	var clipboard := DisplayServer.clipboard_get()
	if not clipboard.begins_with(WHERE_STATE_PREFIX):
		_validation_status.text = "Clipboard does not contain a CREW WHERE layout."
		_validation_status.visible = true
		return
	var state: Variant = str_to_var(clipboard.substr(WHERE_STATE_PREFIX.length()))
	if not state is Dictionary:
		_validation_status.text = "The copied WHERE layout is invalid."
		_validation_status.visible = true
		return
	restore_state(state)
	_emit_changed()


func _error(code: StringName, message: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.add_diagnostic(CREWQueryDiagnostic.new(code, message))
	return result
