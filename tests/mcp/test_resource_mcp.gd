class_name CREWResourceMcpTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")

var _root: String


func before_test() -> void:
	_root = create_temp_dir("crew_resource_mcp")


func test_mcp_facade_uses_source_projection_and_authoring_services() -> void:
	var source := CREWResourceSource.new(_root)
	var locator := _root.path_join("mcp.tres")
	assert_bool(source.create(Definition, locator, {&"id": &"mcp"}).is_successful()).is_true()
	var service := CREWResourceMcpService.new(
		source,
		CREWResourceProjectionService.new(),
		CREWResourceAuthoringService.new(source),
	)

	var listed := service.list_definitions()
	var definitions := listed.get_value() as Array
	assert_bool(listed.is_successful()).is_true()
	assert_int(definitions.size()).is_equal(1)
	assert_str(String(definitions[0]["revision"])).is_not_empty()

	var inspected := service.inspect_definition(locator)
	assert_bool(inspected.is_successful()).is_true()
	assert_str(String((inspected.get_value() as Dictionary)["properties"][&"id"])).is_equal("mcp")

	var preview_result := service.preview_update(locator, &"cost", 9.0)
	assert_bool(preview_result.is_successful()).is_true()
	var committed := service.commit(preview_result.get_value() as CREWResourceMutationPreview)
	assert_bool(committed.is_successful()).is_true()


func test_mcp_bounded_listing_and_query_return_compact_pages() -> void:
	var bounded_root := create_temp_dir("crew_resource_mcp_bounded")
	var source := CREWResourceSource.new(bounded_root)
	for identity in [&"first", &"second"]:
		var locator := bounded_root.path_join("%s.tres" % identity)
		assert_bool(source.create(
			Definition,
			locator,
			{&"id": identity, &"display_name": identity},
		).is_successful()).is_true()
	var service := CREWResourceMcpService.new(
		source,
		CREWResourceProjectionService.new(),
		CREWResourceAuthoringService.new(source),
	)

	var listed := service.list_definitions_page(0, 1)
	var list_page := listed.get_value() as Dictionary
	assert_bool(listed.is_successful()).is_true()
	assert_int(list_page["total_count"]).is_equal(2)
	assert_bool(list_page["has_more"]).is_true()
	assert_int((list_page["definitions"] as Array).size()).is_equal(1)

	var queried := service.query_page(Definition, 0, 1, [&"id"])
	var query_page := queried.get_value() as Dictionary
	assert_bool(queried.is_successful()).is_true()
	assert_int(query_page["total_count"]).is_equal(2)
	assert_int((query_page["rows"] as Array).size()).is_equal(1)
	assert_bool((query_page["rows"][0] as Dictionary).has("source_locator")).is_true()
	assert_str(String((query_page["rows"][0] as Dictionary)["values"]["id"])).is_not_empty()
