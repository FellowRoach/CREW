class_name CREWProjectionQueryServiceTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")


func test_projection_query_service_filters_orders_offsets_and_limits() -> void:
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
	var selected := CREWProjectionQueryService.new().select(
		projection_result.get_value() as CREWTabularProjection,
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
