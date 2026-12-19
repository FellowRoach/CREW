@tool
class_name CREWWhereConditionRow
extends VBoxContainer
## One typed condition in the reusable Resource WHERE editor.

signal changed
signal remove_requested(row: CREWWhereConditionRow)
signal move_requested(row: CREWWhereConditionRow, direction: int)

const WHERE_IS_NULL := 100
const WHERE_CONTAINS := 101
const WHERE_STARTS_WITH := 102
const WHERE_ENDS_WITH := 103
const WHERE_IS_EMPTY := 104
const WHERE_REPEATS := 105
const VALUE_FIELD_SCENE := preload(
		"res://addons/crew/editor/pages/resources/where_filter/crew_resource_where_value_field.tscn"
)

var _fields: Array[CREWEditorWhereField] = []
var _value_field: CREWResourceWhereValueField
var _field_popup: PopupMenu
var _field_submenus: Array[PopupMenu] = []
var _field_ids: Dictionary = {}
var _next_field_id := 1
var _selected_field_key := ""
var _rebuilding := false
var _default_non_null_condition := false

@onready var _first_marker: Label = %FirstMarker
@onready var _connector: OptionButton = %Connector
@onready var _invert: CheckButton = %Invert
@onready var _column: MenuButton = %Column
@onready var _operator: OptionButton = %Operator
@onready var _value_host: HBoxContainer = %ValueHost
@onready var _move_up: Button = %MoveUp
@onready var _move_down: Button = %MoveDown
@onready var _remove: Button = %Remove


func _ready() -> void:
	_populate_connectors()
	_populate_operators()
	_connector.item_selected.connect(_on_control_changed)
	_invert.toggled.connect(_on_invert_toggled)
	_field_popup = _column.get_popup()
	_field_popup.id_pressed.connect(_on_field_id_pressed)
	_operator.item_selected.connect(_on_operator_selected)
	_move_up.pressed.connect(move_requested.emit.bind(self, -1))
	_move_down.pressed.connect(move_requested.emit.bind(self, 1))
	_remove.pressed.connect(remove_requested.emit.bind(self))


func configure(
		fields: Array[CREWEditorWhereField],
		preserve_state: bool = false,
) -> void:
	var selected_field := get_selected_field_key()
	var selected_operator := get_operator_id()
	var selected_connector := get_connector()
	var was_inverted := _invert.button_pressed
	var value_state := _capture_value()
	_rebuilding = true
	_fields = fields.duplicate()
	_populate_fields(selected_field if preserve_state else "")
	_select_metadata(
			_operator,
			selected_operator if preserve_state else WHERE_IS_NULL,
	)
	_select_metadata(
			_connector,
			selected_connector if preserve_state else CREWLogicalExpression.LogicalOperator.AND,
	)
	_invert.button_pressed = was_inverted if preserve_state else true
	_default_non_null_condition = not preserve_state
	_rebuild_value(value_state if preserve_state else {})
	_rebuilding = false


func capture_state() -> Dictionary:
	return {
		"field": get_selected_field_key(),
		"operator": get_operator_id(),
		"connector": get_connector(),
		"invert": _invert.button_pressed,
		"value": _capture_value(),
	}


func restore_state(state: Dictionary) -> void:
	_rebuilding = true
	_populate_fields(String(state.get("field", "")))
	_select_metadata(_operator, int(state.get("operator", WHERE_IS_NULL)))
	_select_metadata(
			_connector,
			int(state.get("connector", CREWLogicalExpression.LogicalOperator.AND)),
	)
	_invert.set_pressed_no_signal(bool(state.get("invert", false)))
	_default_non_null_condition = false
	var value_state: Variant = state.get("value", {})
	var value_dictionary: Dictionary = {}
	if value_state is Dictionary:
		value_dictionary = value_state
	_rebuild_value(value_dictionary)
	_rebuilding = false


func set_first(is_first: bool) -> void:
	_first_marker.visible = is_first
	_connector.visible = not is_first
	_move_up.disabled = is_first


func set_last(is_last: bool) -> void:
	_move_down.disabled = is_last


func get_connector() -> CREWLogicalExpression.LogicalOperator:
	if _connector == null or _connector.selected < 0:
		return CREWLogicalExpression.LogicalOperator.AND
	return int(_connector.get_item_metadata(_connector.selected)) \
			as CREWLogicalExpression.LogicalOperator


func get_selected_column_name() -> StringName:
	var field := _get_selected_field()
	return field.column_name if field != null else &""


func get_selected_field_key() -> String:
	return _selected_field_key


func get_operator_id() -> int:
	if _operator == null or _operator.selected < 0:
		return CREWComparisonExpression.ComparisonOperator.EQUAL
	return int(_operator.get_item_metadata(_operator.selected))


func build_expression() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var field := _get_selected_field()
	if field == null:
		return _error(
				&"CREW_WHERE_COLUMN_REQUIRED",
				"Choose a property for this WHERE condition.",
		)
	var left := field.expression()
	var operator_id := get_operator_id()
	var expression: CREWQueryExpression
	if operator_id == WHERE_IS_NULL:
		expression = left.is_null()
	elif operator_id == WHERE_REPEATS:
		expression = CREWExpr.scalar(
			&"crew_editor_repeats",
			[left, field.key()],
		)
	else:
		if operator_id == WHERE_IS_EMPTY:
			var empty_value: Variant = ""
			if field.data_type == TYPE_ARRAY:
				empty_value = []
			elif field.data_type == TYPE_DICTIONARY:
				empty_value = {}
			expression = left.equals(empty_value)
		elif _value_field == null:
			return _error(
				&"CREW_WHERE_VALUE_REQUIRED",
				"Enter a value for this WHERE condition.",
			)
		else:
			var converted := _value_field.get_value_result(
				TYPE_NIL if operator_id in [WHERE_CONTAINS, WHERE_STARTS_WITH, WHERE_ENDS_WITH] \
				and field.data_type in [TYPE_ARRAY, TYPE_DICTIONARY] else field.data_type,
			)
			if not converted.get("valid", false):
				return _error(
					&"CREW_WHERE_VALUE_INVALID",
					"The value for '%s' must be %s." % [
						field.display_name(),
						type_string(field.data_type),
					],
				)
			expression = _build_comparison(left, operator_id, converted.value)
			if field.localized and field.data_type in [TYPE_STRING, TYPE_STRING_NAME]:
				var translated_left := CREWExpr.scalar(&"crew_editor_translate", [left])
				expression = CREWExpr.or_(
						expression,
						_build_comparison(translated_left, operator_id, converted.value),
				)
		if expression == null:
			return _error(
					&"CREW_WHERE_OPERATOR_UNSUPPORTED",
					"The selected WHERE operator is not supported.",
				)
	result.value = CREWExpr.not_(expression) if _invert.button_pressed else expression
	return result


func get_summary() -> String:
	var field := _get_selected_field()
	if field == null or _operator.selected < 0:
		return "<incomplete condition>"
	var summary := "%s %s" % [field.display_name(), _operator.get_item_text(_operator.selected)]
	if get_operator_id() not in [
		WHERE_IS_NULL,
		WHERE_IS_EMPTY,
		WHERE_REPEATS,
	]:
		var converted := _value_field.get_value_result() if _value_field != null else {}
		summary += " %s" % (
				var_to_str(converted.value) if converted.get("valid", false) else "<invalid>"
		)
	return "NOT (%s)" % summary if _invert.button_pressed else summary


func _populate_connectors() -> void:
	_connector.clear()
	_connector.add_item("AND")
	_connector.set_item_metadata(_connector.item_count - 1, CREWLogicalExpression.LogicalOperator.AND)
	_connector.add_item("OR")
	_connector.set_item_metadata(_connector.item_count - 1, CREWLogicalExpression.LogicalOperator.OR)


func _populate_operators() -> void:
	_populate_operators_for_field()


func _populate_operators_for_field() -> void:
	_operator.clear()
	var field := _get_selected_field()
	var operators: Array = [
		["Equals", CREWComparisonExpression.ComparisonOperator.EQUAL],
	]
	if field != null and field.data_type in [TYPE_INT, TYPE_FLOAT]:
		operators.append_array([
			["Greater than", CREWComparisonExpression.ComparisonOperator.GREATER_THAN],
			["Greater or equal", CREWComparisonExpression.ComparisonOperator.GREATER_THAN_OR_EQUAL],
			["Less than", CREWComparisonExpression.ComparisonOperator.LESS_THAN],
			["Less or equal", CREWComparisonExpression.ComparisonOperator.LESS_THAN_OR_EQUAL],
		])
	if field != null and field.data_type in [TYPE_STRING, TYPE_STRING_NAME]:
		operators.append_array([
			["Contains", WHERE_CONTAINS],
			["Starts with", WHERE_STARTS_WITH],
			["Ends with", WHERE_ENDS_WITH],
			["Is empty", WHERE_IS_EMPTY],
		])
	if field != null and field.data_type in [TYPE_ARRAY, TYPE_DICTIONARY]:
		operators.append_array([
			["Contains", WHERE_CONTAINS],
			["Is empty", WHERE_IS_EMPTY],
		])
	if field != null and field.data_type == TYPE_OBJECT:
		operators = []
	elif field != null:
		operators.append(["Repeats", WHERE_REPEATS])
	operators.append_array([
		["Is null", WHERE_IS_NULL],
	])
	for definition in operators:
		_operator.add_item(definition[0])
		_operator.set_item_metadata(_operator.item_count - 1, definition[1])


func _populate_fields(selected_field: String) -> void:
	_field_popup.clear()
	for submenu in _field_submenus:
		if is_instance_valid(submenu):
			if submenu.get_parent() != null:
				submenu.get_parent().remove_child(submenu)
			submenu.free()
	_field_submenus.clear()
	_field_ids.clear()
	_next_field_id = 1
	_selected_field_key = ""
	var nested_menus: Dictionary = {}
	for field in _fields:
		if field.property_path.is_empty():
			_add_field_menu_item(_field_popup, field, field.display_name())
			continue
		var group_key := String(field.column_name)
		var submenu: PopupMenu = nested_menus.get(group_key)
		if submenu == null:
			submenu = PopupMenu.new()
			submenu.name = "WhereFieldSubmenu%d" % _field_submenus.size()
			submenu.id_pressed.connect(_on_field_id_pressed)
			_field_submenus.append(submenu)
			nested_menus[group_key] = submenu
			_field_popup.add_submenu_node_item(_nested_group_label(field), submenu)
		_add_field_menu_item(submenu, field, _nested_leaf_label(field))
	_column.disabled = _fields.is_empty()
	if _fields.is_empty():
		_column.text = "Choose property"
		_column.tooltip_text = "Choose a property to filter."
	else:
		var preferred_key := selected_field
		if not _has_field_key(preferred_key):
			preferred_key = _fields[0].key()
		_set_selected_field(preferred_key)
	_populate_operators_for_field()


func _add_field_menu_item(
		menu: PopupMenu,
		field: CREWEditorWhereField,
		label: String,
) -> void:
	var item_id := _next_field_id
	_next_field_id += 1
	_field_ids[item_id] = field.key()
	menu.add_item(label, item_id)
	menu.set_item_tooltip(
		menu.item_count - 1,
		"%s (%s)" % [field.display_name(), type_string(field.data_type)],
	)


func _nested_group_label(field: CREWEditorWhereField) -> String:
	var display := field.display_name()
	var separator := display.find(" → ")
	return display.substr(0, separator) if separator >= 0 else String(field.column_name).capitalize()


func _nested_leaf_label(field: CREWEditorWhereField) -> String:
	var display := field.display_name()
	var separator := display.find(" → ")
	return display.substr(separator + 3) if separator >= 0 else display


func _has_field_key(field_key: String) -> bool:
	for field in _fields:
		if field.key() == field_key:
			return true
	return false


func _set_selected_field(field_key: String) -> void:
	_selected_field_key = field_key
	for field in _fields:
		if field.key() != field_key:
			continue
		_column.text = field.display_name()
		_column.tooltip_text = "%s (%s)" % [field.display_name(), type_string(field.data_type)]
		return


func _on_field_id_pressed(item_id: int) -> void:
	var field_key: Variant = _field_ids.get(item_id, "")
	if field_key is not String or String(field_key).is_empty():
		return
	_set_selected_field(String(field_key))
	_populate_operators_for_field()
	_rebuild_value()
	_emit_changed()


func _select_metadata(button: OptionButton, metadata: int) -> void:
	for index in range(button.item_count):
		if int(button.get_item_metadata(index)) == metadata:
			button.select(index)
			return
	if button.item_count > 0:
		button.select(0)


func _capture_value() -> Dictionary:
	if _value_field == null:
		return {}
	var converted := _value_field.get_value_result()
	return {"has_value": true, "value": converted.value} if converted.valid else {}


func _rebuild_value(state: Dictionary = {}) -> void:
	for child in _value_host.get_children():
		_value_host.remove_child(child)
		child.queue_free()
	_value_field = null
	if get_operator_id() in [
		WHERE_IS_NULL,
		WHERE_IS_EMPTY,
		WHERE_REPEATS,
	]:
		_value_host.visible = false
		return
	var field := _get_selected_field()
	if field == null:
		_value_host.visible = false
		return
	_value_field = VALUE_FIELD_SCENE.instantiate() as CREWResourceWhereValueField
	_value_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_value_host.add_child(_value_field)
	var value_type := field.data_type
	if get_operator_id() == WHERE_CONTAINS and field.data_type in [TYPE_ARRAY, TYPE_DICTIONARY]:
		value_type = TYPE_STRING
	var initial_value: Variant = state.get("value") if state.get("has_value", false) else _default_value(value_type)
	if get_operator_id() == WHERE_CONTAINS and field.data_type in [TYPE_ARRAY, TYPE_DICTIONARY] \
			and not state.get("has_value", false):
		initial_value = ""
	_value_field.configure(
			value_type,
			initial_value,
			field.property_hint,
			field.hint_string,
	)
	_value_field.changed.connect(_on_value_changed)
	_value_host.visible = true


func _get_selected_field() -> CREWEditorWhereField:
	var selected_key := get_selected_field_key()
	for field in _fields:
		if field.key() == selected_key:
			return field
	return null


func _build_comparison(
		left: CREWQueryExpression,
		operator_id: int,
		value: Variant,
) -> CREWQueryExpression:
	match operator_id:
		CREWComparisonExpression.ComparisonOperator.EQUAL:
			return left.equals(value)
		CREWComparisonExpression.ComparisonOperator.NOT_EQUAL:
			return left.not_equals(value)
		CREWComparisonExpression.ComparisonOperator.GREATER_THAN:
			return left.greater_than(value)
		CREWComparisonExpression.ComparisonOperator.GREATER_THAN_OR_EQUAL:
			return left.greater_than_or_equal(value)
		CREWComparisonExpression.ComparisonOperator.LESS_THAN:
			return left.less_than(value)
		CREWComparisonExpression.ComparisonOperator.LESS_THAN_OR_EQUAL:
			return left.less_than_or_equal(value)
		WHERE_CONTAINS:
			return CREWExpr.scalar(&"contains", [left, value])
		WHERE_STARTS_WITH:
			return CREWExpr.scalar(&"starts_with", [left, value])
		WHERE_ENDS_WITH:
			return CREWExpr.scalar(&"ends_with", [left, value])
	return null


func _on_control_changed(_value: Variant) -> void:
	_emit_changed()


func _on_invert_toggled(_enabled: bool) -> void:
	_default_non_null_condition = false
	_emit_changed()


func _on_operator_selected(_index: int) -> void:
	if _default_non_null_condition and get_operator_id() != WHERE_IS_NULL:
		_invert.button_pressed = false
		_default_non_null_condition = false
	_rebuild_value()
	_emit_changed()


func _on_value_changed() -> void:
	_emit_changed()


func _emit_changed() -> void:
	if not _rebuilding:
		changed.emit()


func _error(code: StringName, message: String) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.add_diagnostic(CREWQueryDiagnostic.new(code, message))
	return result


func _default_value(type: Variant.Type) -> Variant:
	match type:
		TYPE_BOOL:
			return false
		TYPE_INT:
			return 0
		TYPE_FLOAT:
			return 0.0
		TYPE_STRING:
			return ""
		TYPE_STRING_NAME:
			return &""
		TYPE_NODE_PATH:
			return NodePath()
	return null
