class_name CREWResourceDefinitionPanelTest
extends GdUnitTestSuite

const DefinitionPanelScene := preload(
	"res://addons/crew/editor/pages/resources/data_table/crew_resource_definition_panel.tscn"
)
const WhereFilterScene := preload(
	"res://addons/crew/editor/pages/resources/where_filter/crew_resource_where_filter.tscn"
)
const Definition := preload("res://tests/fixtures/crew_nested_definition.gd")
const NestedResource := preload("res://tests/fixtures/crew_nested_resource_definition.gd")
const ExampleUpgrade := preload("res://examples_CREW/01-workbench/definitions/crew_example_upgrade.gd")


func test_nested_resource_preview_uses_nested_identity_and_metadata_labels() -> void:
	var resource := Definition.new()
	resource.id = &"outer"
	var nested := NestedResource.new()
	nested.label = &"Nested effect"
	nested.weights = [0.25, 0.75]
	resource.nested = nested
	var record := CREWDefinitionSourceRecord.new(
		&"test",
		"res://tests/fixtures/outer.tres",
		resource,
		"revision",
	)
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var projection := CREWTabularProjection.new(
		&"CREWNestedDefinitionFixture",
		&"test",
		reflected.get_value() as CREWDefinitionDescriptor,
	)
	var row := projection.add_record(record)
	var visible_rows: Array[CREWTabularRow] = [row]
	var panel := DefinitionPanelScene.instantiate()
	add_child(panel)

	panel.set_projection(projection, visible_rows, &"__all", &"contains", "", 0, 25, 1)

	var tree := panel.get_node("Grid") as Tree
	var item: TreeItem = tree.get_root().get_first_child()
	assert_bool(item.is_selectable(0)).is_true()
	assert_str(item.get_text(2)).is_equal("Nested effect")
	assert_str(item.get_tooltip_text(2)).contains("Label: Nested effect")
	assert_str(item.get_tooltip_text(2)).contains("Weights: 0.25, 0.75")
	panel.free()


func test_where_filter_exposes_nested_resource_properties_with_metadata_labels() -> void:
	var reflected := CREWResourceReflector.new().reflect(ExampleUpgrade)
	var projection := CREWTabularProjection.new(
		&"CREWExampleUpgrade",
		&"test",
		reflected.get_value() as CREWDefinitionDescriptor,
	)
	var where_filter := WhereFilterScene.instantiate() as CREWResourceWhereFilter
	add_child(where_filter)
	var fields := where_filter._build_fields(projection)
	var field_labels := PackedStringArray()
	var field_keys := PackedStringArray()
	for field in fields:
		field_labels.append(field.display_name())
		field_keys.append(field.key())
	assert_bool(field_keys.has("modifier:kind")).is_true()
	assert_bool(field_keys.has("modifier:amount")).is_true()
	assert_bool(field_keys.has("modifier:target")).is_true()
	assert_bool(field_labels.has("Effect → Effect")).is_true()
	assert_bool(field_labels.has("Effect → Amount")).is_true()
	assert_bool(field_labels.has("Effect → Target")).is_true()
	where_filter.free()


func test_grid_keeps_row_number_and_locator_fixed_and_orders_where_fields_like_grid() -> void:
	var resource := Definition.new()
	resource.id = &"outer"
	var record := CREWDefinitionSourceRecord.new(
		&"test",
		"res://tests/fixtures/outer.tres",
		resource,
		"revision",
	)
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var projection := CREWTabularProjection.new(
		&"CREWNestedDefinitionFixture",
		&"test",
		reflected.get_value() as CREWDefinitionDescriptor,
	)
	var row := projection.add_record(record)
	var visible_rows: Array[CREWTabularRow] = [row]

	var panel := DefinitionPanelScene.instantiate()
	add_child(panel)
	panel.set_projection(projection, visible_rows, &"__all", &"contains", "", 0, 25, 1)

	var tree := panel.get_node("Grid") as Tree
	assert_str(tree.get_column_title(0)).is_equal("#")
	assert_str(tree.get_column_title(tree.columns - 1)).starts_with("Source locator")
	var column_filter := panel.get_node("ColumnFilter") as CREWResourceColumnFilter
	var columns := column_filter.get_node("Margin/Columns") as Tree
	assert_str(columns.get_root().get_text(0)).is_equal("Visible columns")
	assert_int(columns.get_root().get_child_count()).is_equal(projection.columns.size() + 1)
	var first_column_item := columns.get_root().get_first_child()
	assert_bool(first_column_item != null).is_true()
	assert_bool(not first_column_item.get_text(0).is_empty()).is_true()
	var last_column_item := first_column_item
	while last_column_item.get_next() != null:
		last_column_item = last_column_item.get_next()
	assert_str(last_column_item.get_text(0)).is_equal("Source locator")

	var where_filter := WhereFilterScene.instantiate() as CREWResourceWhereFilter
	add_child(where_filter)
	var fields := where_filter._build_fields(projection)
	assert_bool(fields.size() >= 2).is_true()
	assert_str(fields[fields.size() - 2].display_name()).is_equal("Source UID")
	assert_str(fields[fields.size() - 1].display_name()).is_equal("Source locator")

	var visible_properties: Array[StringName] = []
	for index in range(1, projection.columns.size()):
		visible_properties.append(projection.columns[index].property_name)
	panel._on_column_visibility_changed(visible_properties)
	panel.set_projection(projection, visible_rows, &"__all", &"contains", "", 0, 25, 1)
	assert_int(tree.columns).is_equal(projection.columns.size())
	assert_str(tree.get_column_title(1)).is_equal(projection.columns[1].display_name())

	where_filter.free()
	panel.free()


func test_column_visibility_is_scoped_to_each_projection() -> void:
	var resource := Definition.new()
	resource.id = &"outer"
	var record := CREWDefinitionSourceRecord.new(
		&"test",
		"res://tests/fixtures/outer.tres",
		resource,
		"revision",
	)
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	var first := CREWTabularProjection.new(&"FirstDefinition", &"test", descriptor)
	var second := CREWTabularProjection.new(&"SecondDefinition", &"test", descriptor)
	first.add_record(record)
	second.add_record(record)

	var panel := DefinitionPanelScene.instantiate() as CREWResourceDefinitionPanel
	add_child(panel)
	panel.set_projection(first, [first.rows[0]], &"__all", &"contains", "", 0, 25, 1)
	panel._on_column_visibility_changed([
		first.columns[0].property_name,
		&"__row_key",
	])
	panel.set_projection(first, [first.rows[0]], &"__all", &"contains", "", 0, 25, 1)
	assert_int((panel.get_node("Grid") as Tree).columns).is_equal(3)

	panel.prepare_projection(second, true)
	panel.set_projection(second, [second.rows[0]], &"__all", &"contains", "", 0, 25, 1)
	assert_int((panel.get_node("Grid") as Tree).columns).is_equal(second.columns.size() + 2)

	panel.prepare_projection(first, true)
	panel.set_projection(first, [first.rows[0]], &"__all", &"contains", "", 0, 25, 1)
	assert_int((panel.get_node("Grid") as Tree).columns).is_equal(3)
	panel.free()


func test_grid_exposes_metadata_policies_and_row_validation_feedback() -> void:
	var first_resource := Definition.new()
	first_resource.id = &"duplicate"
	var second_resource := Definition.new()
	second_resource.id = &"duplicate"
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var projection := CREWTabularProjection.new(
		&"PolicyDefinition",
		&"test",
		reflected.get_value() as CREWDefinitionDescriptor,
	)
	projection.add_record(CREWDefinitionSourceRecord.new(
		&"first",
		"res://tests/fixtures/first.tres",
		first_resource,
		"revision-1",
	))
	projection.add_record(CREWDefinitionSourceRecord.new(
		&"second",
		"res://tests/fixtures/second.tres",
		second_resource,
		"revision-2",
	))

	var panel := DefinitionPanelScene.instantiate() as CREWResourceDefinitionPanel
	add_child(panel)
	panel.set_policy_validation(
		CREWResourcePolicyValidator.new().validate_projection(projection)
	)
	panel.set_projection(projection, projection.rows, &"__all", &"contains", "", 0, 25, 2)

	var tree := panel.get_node("Grid") as Tree
	assert_bool(not tree.get_column_title(1).contains("◆")).is_true()
	assert_bool(not tree.get_column_title(1).contains("≠")).is_true()
	assert_str(tree.get_column_title_tooltip_text(1)).contains("Policies:")
	var first_item := tree.get_root().get_first_child()
	assert_str(first_item.get_tooltip_text(1)).contains("Policy feedback")
	assert_str(first_item.get_tooltip_text(1)).contains("duplicated")
	panel.free()
