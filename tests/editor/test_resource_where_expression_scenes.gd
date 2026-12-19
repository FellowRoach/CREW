class_name CREWResourceWhereExpressionScenesTest
extends GdUnitTestSuite

const ConditionRowScene := preload(
	"res://addons/crew/editor/shared/where_expression/where_condition_row.tscn"
)
const WhereFilterScene := preload(
	"res://addons/crew/editor/pages/resources/where_filter/crew_resource_where_filter.tscn"
)
const Definition := preload("res://tests/fixtures/crew_nested_definition.gd")


func test_deleted_condition_row_scene_is_available_at_historical_path() -> void:
	var scene := load(
			"res://addons/crew/editor/pages/query_graph/components/where_expression/where_condition_row.tscn"
	) as PackedScene
	assert_object(scene).is_not_null()
	var row := scene.instantiate()
	assert_object(row).is_instanceof(CREWWhereConditionRow)
	row.free()


func test_where_editor_scene_is_separate_from_definition_panel() -> void:
	var editor_scene := load(
			"res://addons/crew/editor/shared/where_expression/where_expression_editor.tscn"
	) as PackedScene
	var filter_scene := load(
			"res://addons/crew/editor/pages/resources/where_filter/crew_resource_where_filter.tscn"
	) as PackedScene
	assert_object(editor_scene).is_not_null()
	assert_object(filter_scene).is_not_null()
	var editor := editor_scene.instantiate()
	var filter := filter_scene.instantiate()
	assert_object(editor).is_instanceof(CREWWhereExpressionEditor)
	assert_object(filter).is_instanceof(CREWResourceWhereFilter)
	assert_object(filter.get_node("WhereEditor")).is_instanceof(CREWWhereExpressionEditor)
	assert_bool(filter.has_node("Popup")).is_false()
	editor.free()
	filter.free()


func test_where_editor_exposes_copy_and_paste_actions() -> void:
	var editor_scene := load(
			"res://addons/crew/editor/shared/where_expression/where_expression_editor.tscn"
	) as PackedScene
	var editor := editor_scene.instantiate() as CREWWhereExpressionEditor
	add_child(editor)
	var actions := editor.get_node("Header/Actions") as MenuButton
	var popup := actions.get_popup()

	assert_int(popup.item_count).is_equal(3)
	assert_str(popup.get_item_text(0)).is_equal("Copy WHERE as GDScript")
	assert_str(popup.get_item_text(1)).is_equal("Copy WHERE layout")
	assert_str(popup.get_item_text(2)).is_equal("Paste WHERE layout")
	editor.free()


func test_where_expression_code_generator_emits_fluent_gdscript() -> void:
	var expression := CREWExpr.column(&"cost").less_than(100.0) \
		.and_(CREWExpr.column(&"display_name").contains("sword"))
	var generated := CREWWhereExpressionCodeGenerator.new().generate(expression)

	assert_str(generated).is_equal(
		"CREWExpr.column(&\"cost\").less_than(100.0).and_(CREWExpr.column(&\"display_name\").contains(\"sword\"))"
	)


func test_condition_row_uses_not_toggle_and_exposes_repeats_without_redundant_negated_operators() -> void:
	var row := ConditionRowScene.instantiate() as CREWWhereConditionRow
	add_child(row)
	var fields: Array[CREWEditorWhereField] = [
		CREWEditorWhereField.new(&"id", [], TYPE_STRING, false, "Id"),
	]
	row.configure(fields)

	var operators := row.get_node("Fields/Operator") as OptionButton
	var repeats_index := -1
	for index in operators.item_count:
		var label := operators.get_item_text(index)
		assert_bool(label not in ["Not equal", "Is not null", "Is not empty"]).is_true()
		if label == "Repeats":
			repeats_index = index
	assert_bool(repeats_index >= 0).is_true()
	operators.select(repeats_index)
	row._on_operator_selected(repeats_index)

	var result := row.build_expression()
	assert_bool(result.is_successful()).is_true()
	assert_object(result.get_value()).is_instanceof(CREWFunctionExpression)
	assert_str(row.get_summary()).is_equal("Id Repeats")
	row.free()


func test_condition_row_groups_nested_resource_properties_in_native_submenus() -> void:
	var row := ConditionRowScene.instantiate() as CREWWhereConditionRow
	add_child(row)
	var fields: Array[CREWEditorWhereField] = [
		CREWEditorWhereField.new(&"id", [], TYPE_STRING, false, "Id"),
		CREWEditorWhereField.new(&"modifier", [&"kind"], TYPE_STRING, true, "Effect → Effect"),
		CREWEditorWhereField.new(&"modifier", [&"amount"], TYPE_FLOAT, true, "Effect → Amount"),
	]
	row.configure(fields)

	var field_button := row.get_node("Fields/Column") as MenuButton
	var popup := field_button.get_popup()
	assert_int(popup.item_count).is_equal(2)
	assert_str(popup.get_item_text(0)).is_equal("Id")
	assert_str(popup.get_item_text(1)).is_equal("Effect")
	var submenu := popup.get_item_submenu_node(1) as PopupMenu
	assert_object(submenu).is_not_null()
	assert_int(submenu.item_count).is_equal(2)
	assert_str(submenu.get_item_text(0)).is_equal("Effect")
	assert_str(submenu.get_item_text(1)).is_equal("Amount")

	row._on_field_id_pressed(submenu.get_item_id(0))
	assert_str(row.get_selected_field_key()).is_equal("modifier:kind")
	row.free()


func test_where_editor_state_is_scoped_to_each_projection() -> void:
	var filter := WhereFilterScene.instantiate() as CREWResourceWhereFilter
	add_child(filter)
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	var first := CREWTabularProjection.new(&"FirstDefinition", &"test", descriptor)
	var second := CREWTabularProjection.new(&"SecondDefinition", &"test", descriptor)

	filter.set_projection(first)
	var editor := filter.get_node("WhereEditor") as CREWWhereExpressionEditor
	editor._use_where.set_pressed_no_signal(true)
	editor._on_where_toggled(true)
	assert_bool(filter.is_enabled()).is_true()

	filter.set_projection(second, true)
	assert_bool(filter.is_enabled()).is_false()
	filter.set_projection(first, true)
	assert_bool(filter.is_enabled()).is_true()
	filter.free()
