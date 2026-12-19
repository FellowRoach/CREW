class_name CREWResourceProjectionTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")


func test_resource_records_project_to_columns_and_select_supports_filter_order_and_limit() -> void:
	var first := Definition.new()
	first.id = &"a"
	first.display_name = &"Alpha"
	first.cost = 30.0
	var second := Definition.new()
	second.id = &"b"
	second.display_name = &"Beta"
	second.cost = 10.0
	var records: Array[CREWDefinitionSourceRecord] = [
		CREWDefinitionSourceRecord.new(&"fixture", "user://a.tres", first, "a"),
		CREWDefinitionSourceRecord.new(&"fixture", "user://b.tres", second, "b"),
	]
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var projection_result := CREWResourceProjectionService.new().project(
		records,
		reflected.get_value() as CREWDefinitionDescriptor,
	)
	var projection := projection_result.get_value() as CREWTabularProjection
	var selected := CREWProjectionQueryService.new().select(
		projection,
		[&"id", &"cost"],
		func(row: CREWTabularRow) -> bool: return row.get_value(&"cost") >= 10.0,
		&"cost",
		false,
		1,
	)

	assert_bool(projection_result.is_successful()).is_true()
	assert_bool(selected.is_successful()).is_true()
	assert_int(selected.columns.size()).is_equal(2)
	assert_int(selected.rows.size()).is_equal(1)
	assert_str(String(selected.rows[0].get_value(&"id"))).is_equal("b")


func test_discovered_projection_groups_preserve_typed_resource_records() -> void:
	var resource := Definition.new()
	resource.id = &"discovered"
	var records: Array[CREWDefinitionSourceRecord] = [
		CREWDefinitionSourceRecord.new(&"fixture", "user://discovered.tres", resource, "r1"),
	]
	var result := CREWResourceProjectionService.new().project_discovered(records)

	assert_bool(result.is_successful()).is_true()
	var projections := result.get_value() as Array[CREWTabularProjection]
	assert_int(projections.size()).is_equal(1)
	assert_int(projections[0].rows.size()).is_equal(1)
