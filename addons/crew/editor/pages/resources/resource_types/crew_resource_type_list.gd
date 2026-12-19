@tool
class_name CREWResourceTypeList
extends VBoxContainer
## Scene-backed Resource type navigation.

signal type_selected(index: int)
signal type_script_requested(script_path: String)
signal collapsed_changed(collapsed: bool)
signal reload_requested

@onready var _collapse: Button = %Collapse
@onready var _title: Label = %Title
@onready var _count: Label = %Count
@onready var _reload: Button = %Reload
@onready var _filter: LineEdit = %Filter
@onready var _separator: HSeparator = %HSeparator
@onready var _types: ItemList = %Types

var _projections: Array[CREWTabularProjection] = []
var _collapsed := false
var _expanded_minimum_width := 190.0


func _ready() -> void:
	_types.item_selected.connect(_on_type_selected)
	_types.gui_input.connect(_on_types_gui_input)
	_filter.text_changed.connect(
		func(_value: String) -> void:
			_render_types(),
	)
	_collapse.pressed.connect(
		func() -> void:
			set_collapsed(not _collapsed),
	)
	_reload.pressed.connect(
		func() -> void:
			reload_requested.emit(),
	)
	_reload.tooltip_text = "Reload Resource types and rows from Project Settings"
	_expanded_minimum_width = maxf(custom_minimum_size.x, 190.0)
	_apply_collapsed_state()


func set_collapsed(value: bool) -> void:
	if _collapsed == value:
		return
	_collapsed = value
	_apply_collapsed_state()
	collapsed_changed.emit(_collapsed)


func is_collapsed() -> bool:
	return _collapsed


func set_projections(projections: Array[CREWTabularProjection], selected_index: int = -1) -> void:
	_projections = projections.duplicate()
	_render_types()
	select(selected_index)


func clear_selection() -> void:
	_types.deselect_all()


func has_selection() -> bool:
	return not _types.get_selected_items().is_empty()


func select(index: int) -> void:
	for item_index in _types.item_count:
		if int(_types.get_item_metadata(item_index)) == index:
			_types.select(item_index)
			return


func move_selection(direction: int) -> bool:
	var selected := _types.get_selected_items()
	if selected.is_empty():
		return false
	var target := clampi(selected[0] + direction, 0, _types.item_count - 1)
	if target == selected[0]:
		return false
	_types.select(target)
	_on_type_selected(target)
	return true


func _render_types() -> void:
	var selected_projection_index := -1
	var selected_items := _types.get_selected_items()
	if not selected_items.is_empty():
		var selected_metadata: Variant = _types.get_item_metadata(selected_items[0])
		if selected_metadata != null:
			selected_projection_index = int(selected_metadata)
	_types.clear()
	var filter_text := _filter.text.strip_edges().to_lower()
	for projection_index in _projections.size():
		var projection := _projections[projection_index]
		var type_text := String(projection.projection_id).to_lower()
		var source_text := String(projection.source_id).to_lower()
		if not filter_text.is_empty() \
				and not type_text.contains(filter_text) \
				and not source_text.contains(filter_text):
			continue
		var definition_count := projection.total_count if projection != null else 0
		var display_name := "%s (%d)" % [projection.projection_id, definition_count]
		_types.add_item(_short_type_name(projection.projection_id) if _collapsed else display_name)
		_types.set_item_metadata(_types.item_count - 1, projection_index)
		_types.set_item_tooltip(
			_types.item_count - 1,
			"%s\n%d definition(s)\nSource: %s"
			% [String(projection.projection_id), definition_count, String(projection.source_id)],
		)
	_count.text = str(_types.item_count)
	_count.tooltip_text = "%d of %d Resource type(s) match the current navigation filter." \
			% [_types.item_count, _projections.size()]
	if selected_projection_index < 0:
		return
	for item_index in _types.item_count:
		if int(_types.get_item_metadata(item_index)) != selected_projection_index:
			continue
		_types.select(item_index)
		break


func _on_type_selected(index: int) -> void:
	var metadata: Variant = _types.get_item_metadata(index)
	type_selected.emit(int(metadata) if metadata != null else index)


func _on_types_gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed \
			or mouse_event.button_index != MOUSE_BUTTON_LEFT \
			or not mouse_event.double_click:
		return
	var item_index := _types.get_item_at_position(mouse_event.position, true)
	if item_index >= 0:
		_request_type_script(item_index)


func _request_type_script(item_index: int) -> void:
	var metadata: Variant = _types.get_item_metadata(item_index)
	if metadata == null:
		return
	var projection_index := int(metadata)
	if projection_index < 0 or projection_index >= _projections.size():
		return
	var projection := _projections[projection_index]
	if projection == null \
			or projection.definition == null \
			or projection.definition.declared_script == null:
		return
	var script_path := projection.definition.declared_script.resource_path
	if script_path.is_empty():
		return
	type_script_requested.emit(script_path)


func _apply_collapsed_state() -> void:
	if not is_node_ready():
		return
	_title.visible = not _collapsed
	_count.visible = not _collapsed
	_filter.visible = not _collapsed
	_separator.visible = not _collapsed
	_reload.visible = true
	custom_minimum_size.x = 64.0 if _collapsed else _expanded_minimum_width
	_types.fixed_column_width = 56 if _collapsed else 0
	#_collapse.text = ">" if _collapsed else "<"
	_collapse.tooltip_text = ("Expand Resource types" if _collapsed else "Collapse Resource types")
	_render_types()


func _short_type_name(type_name: StringName) -> String:
	var candidate := String(type_name)
	if candidate.begins_with("CREW"):
		candidate = candidate.substr(4)
	if candidate.is_empty():
		return "?"
	var last_word_start := 0
	for index in range(1, candidate.length()):
		var character := candidate[index]
		if character == character.to_upper() and character != character.to_lower():
			last_word_start = index
	var short_name := candidate.substr(last_word_start)
	return short_name.left(7) if not short_name.is_empty() else "?"
