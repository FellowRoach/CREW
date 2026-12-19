@tool
class_name CREWResourceWhereFilter
extends VBoxContainer
## Resource projection adapter for the reusable typed CREW WHERE editor.

signal expression_applied(expression: CREWQueryExpression, summary: String)
signal filter_status_changed(message: String)

const SOURCE_LOCATOR := &"__source_locator"
const SOURCE_UID := &"__source_uid"

@onready var _editor: CREWWhereExpressionEditor = %WhereEditor
var _projection: CREWTabularProjection
var _editor_states: Dictionary = {}
var _debounce: Timer


func _ready() -> void:
	_debounce = Timer.new()
	_debounce.one_shot = true
	_debounce.wait_time = 0.5
	add_child(_debounce)
	_debounce.timeout.connect(_apply_expression)
	_editor.changed.connect(_on_editor_changed)


func set_projection(
		projection: CREWTabularProjection,
		preserve_state: bool = false,
) -> CREWOperationResult:
	if _projection != null:
		_editor_states[_projection.projection_id] = _editor.capture_state()
	_projection = projection
	if _projection == null:
		_editor.configure_fields([])
		var empty_result := CREWOperationResult.new()
		empty_result.value = null
		return empty_result
	_editor.configure_fields(_build_fields(_projection), false)
	if preserve_state:
		var stored_state: Variant = _editor_states.get(_projection.projection_id, null)
		if stored_state is Dictionary:
			_editor.restore_state(stored_state)
	return _editor.build_expression()


func is_enabled() -> bool:
	return _editor.is_enabled()


func get_summary() -> String:
	return _editor.get_summary()


func clear_filter() -> void:
	_editor.clear_filter()


func copy_where_code() -> void:
	_editor.copy_expression_code()


func copy_where_layout() -> void:
	_editor.copy_expression_layout()


func paste_where_layout() -> void:
	_editor.paste_expression_layout()


func _on_editor_changed() -> void:
	if not _editor.is_enabled():
		_debounce.stop()
		_apply_expression()
		return
	_debounce.start()


func _apply_expression() -> void:
	var result: CREWOperationResult = _editor.build_expression()
	if not result.is_successful():
		var message := "Add a complete condition to apply the WHERE filter."
		if not result.diagnostics.is_empty():
			message = result.diagnostics.entries[0].message
		filter_status_changed.emit(message)
		return
	var expression := result.get_value() as CREWQueryExpression
	expression_applied.emit(expression, _editor.get_summary())


func _build_fields(projection: CREWTabularProjection) -> Array[CREWEditorWhereField]:
	var columns: Array[CREWColumnDefinition] = []
	var resource_types: Dictionary = {}
	for descriptor in projection.columns:
		if descriptor == null:
			continue
		var nullable := descriptor.metadata == null or not descriptor.metadata.is_required
		var resource_type: CREWResourceTypeConstraint
		if descriptor.value_type == TYPE_OBJECT:
			var declared_script := descriptor.declared_script
			if declared_script == null:
				declared_script = _resolve_global_script(descriptor.native_type_name)
			resource_type = CREWResourceTypeConstraint.new(
				descriptor.native_type_name,
				declared_script.resource_path if declared_script != null else "",
				declared_script,
			)
			resource_types[descriptor.property_name] = resource_type
		columns.append(
			CREWColumnDefinition.new(
				descriptor.property_name,
				descriptor.value_type,
				nullable,
				false,
				false,
				descriptor.default_value,
				resource_type,
			),
		)
	# Keep synthetic provenance fields after authored properties so their order
	# matches the fixed columns and remains predictable in the WHERE chooser.
	var uid := CREWColumnDefinition.new(SOURCE_UID, TYPE_STRING, false)
	columns.append(uid)
	var locator := CREWColumnDefinition.new(SOURCE_LOCATOR, TYPE_STRING, false)
	columns.append(locator)
	var fields := CREWEditorWhereFieldCatalog.new().build(columns)
	for field in fields:
		if not field.property_path.is_empty():
			var nested_descriptor := projection.column(field.column_name)
			if nested_descriptor != null:
				field.label = "%s → %s" % [
					nested_descriptor.display_name(),
					_nested_property_display_name(
						resource_types.get(field.column_name),
						field.property_path[0],
					),
				]
			continue
		for descriptor in projection.columns:
				if descriptor.property_name == field.column_name:
					field.localized = descriptor.metadata != null and descriptor.metadata.is_localized
					field.property_hint = descriptor.property_hint
					field.hint_string = descriptor.hint_string
					break
	return fields


func _resolve_global_script(type_name: StringName) -> Script:
	if type_name == &"":
		return null
	for global_class in ProjectSettings.get_global_class_list():
		if StringName(global_class.get("class", &"")) != type_name:
			continue
		return load(String(global_class.get("path", ""))) as Script
	return null


func _nested_property_display_name(
		resource_type: CREWResourceTypeConstraint,
		property_name: StringName,
) -> String:
	if resource_type == null or resource_type.resolved_script == null:
		return String(property_name).capitalize()
	var reflected := CREWResourceReflector.new().reflect(resource_type.resolved_script)
	if not reflected.is_successful():
		return String(property_name).capitalize()
	var descriptor := (reflected.get_value() as CREWDefinitionDescriptor).property(property_name)
	return descriptor.display_name() if descriptor != null else String(property_name).capitalize()
