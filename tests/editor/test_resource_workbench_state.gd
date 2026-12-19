class_name CREWResourceWorkbenchStateTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")


func test_state_tracks_scan_selection_and_query_view_preferences_without_controls() -> void:
	var resource := Definition.new()
	resource.id = &"state-item"
	resource.display_name = &"State item"
	var record := CREWDefinitionSourceRecord.new(
		&"resource",
		"res://data/state-item.tres",
		resource,
		"revision-1",
	)
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var projected := CREWResourceProjectionService.new().project(
		[record],
		reflected.get_value() as CREWDefinitionDescriptor,
	)
	var projection := projected.get_value() as CREWTabularProjection
	var state := CREWResourceWorkbenchState.new()
	var source := CREWResourceSource.new("res://data")

	state.configure_source(source)
	state.begin_scan("res://data")
	state.apply_scan(
		[record],
		[projection],
		CREWDiagnostics.new(),
	)
	state.select_row(projection.rows[0])
	state.select_row(projection.rows[0], &"display_name")
	state.set_filter("state")
	state.set_filter_condition(&"display_name", &"equals", "State item")
	state.set_sort(&"display_name", true)
	state.set_page_size(50)
	state.set_page(1)

	assert_bool(state.is_scanning).is_false()
	assert_str(String(state.source_id)).is_equal("resource")
	assert_int(state.projections.size()).is_equal(1)
	assert_str(state.selected_row_key).is_equal("res://data/state-item.tres")
	assert_str(String(state.selected_column_property)).is_equal("display_name")
	assert_str(state.filter_text).is_equal("State item")
	assert_str(String(state.filter_property)).is_equal("display_name")
	assert_str(String(state.filter_operator)).is_equal("equals")
	assert_str(String(state.sort_property)).is_equal("display_name")
	assert_bool(state.sort_descending).is_true()
	assert_int(state.page_size).is_equal(50)
	assert_int(state.page_index).is_equal(1)


func test_state_exposes_pending_and_stale_mutation_states() -> void:
	var state := CREWResourceWorkbenchState.new()
	var preview := CREWResourceMutationPreview.new()
	preview.ticket = CREWResourceMutationTicket.new()

	state.set_pending_preview(preview)
	assert_bool(state.has_pending_preview()).is_true()
	state.mark_stale("res://data/state-item.tres")
	assert_str(state.stale_locator).is_equal("res://data/state-item.tres")
	assert_str(state.status_message).contains("rescan")
	state.clear_pending_preview()

	assert_bool(state.has_pending_preview()).is_false()
	assert_str(state.stale_locator).is_empty()


func test_scan_refresh_preserves_page_for_the_same_type_and_clears_renamed_row() -> void:
	var first_resource := Definition.new()
	first_resource.id = &"first"
	var first_record := CREWDefinitionSourceRecord.new(
		&"resource",
		"res://data/first.tres",
		first_resource,
		"revision-1",
	)
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var first_projection := CREWResourceProjectionService.new().project(
		[first_record],
		reflected.get_value() as CREWDefinitionDescriptor,
	).get_value() as CREWTabularProjection
	var state := CREWResourceWorkbenchState.new()
	state.apply_scan([first_record], [first_projection], CREWDiagnostics.new())
	state.select_row(first_projection.rows[0])
	state.select_row(first_projection.rows[0], &"display_name")
	state.set_filter_condition(&"display_name", &"contains", "first")
	state.set_sort(&"display_name", true)
	state.set_page(2)

	var renamed_resource := Definition.new()
	renamed_resource.id = &"first"
	var renamed_record := CREWDefinitionSourceRecord.new(
		&"resource",
		"res://data/renamed.tres",
		renamed_resource,
		"revision-2",
	)
	var renamed_projection := CREWResourceProjectionService.new().project(
		[renamed_record],
		reflected.get_value() as CREWDefinitionDescriptor,
	).get_value() as CREWTabularProjection
	state.apply_scan([renamed_record], [renamed_projection], CREWDiagnostics.new())

	assert_int(state.page_index).is_equal(2)
	assert_str(state.filter_text).is_equal("first")
	assert_str(String(state.filter_property)).is_equal("display_name")
	assert_bool(state.sort_descending).is_true()
	assert_str(state.selected_row_key).is_empty()
	assert_str(String(state.selected_column_property)).is_empty()
