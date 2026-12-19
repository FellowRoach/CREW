class_name CREWResourceWorkbenchScenesTest
extends GdUnitTestSuite

const Definition := preload("res://tests/fixtures/crew_resource_definition.gd")
const ExampleQuest := preload("res://examples_CREW/01-workbench/definitions/crew_example_quest.gd")
const ExampleUpgrade := preload("res://examples_CREW/01-workbench/definitions/crew_example_upgrade.gd")


func test_workbench_scene_exposes_editable_component_boundaries() -> void:
	var scene := load(
		"res://addons/crew/editor/pages/resources/crew_resource_workbench.tscn"
	) as PackedScene
	assert_object(scene).is_not_null()
	var workbench := scene.instantiate()

	assert_bool(workbench.has_node("Layout/Toolbar")).is_false()
	assert_bool(workbench.has_node("Layout/Status")).is_false()
	assert_object(workbench.get_node("Layout/SourceSetup")).is_not_null()
	assert_object(workbench.get_node("Layout/MainSplit/MarginContainer/TypeList")).is_not_null()
	assert_object(workbench.get_node("Layout/MainSplit/MarginContainer/TypeList/Header/Collapse")).is_not_null()
	assert_object(workbench.get_node("Layout/MainSplit/MarginContainer/TypeList/Header/Reload")).is_not_null()
	assert_object(workbench.get_node("Layout/MainSplit/MarginContainer/TypeList/HSeparator")).is_not_null()
	assert_object(workbench.get_node("Layout/MainSplit/Definitions")).is_not_null()
	assert_bool(workbench.has_node("Layout/MainSplit/Inspector")).is_false()
	assert_object(workbench.get_node("Layout/MainSplit/Definitions/MarginContainer2/VBoxContainer/Filter")).is_not_null()
	assert_object(workbench.get_node("Layout/MainSplit/Definitions/ColumnFilter")).is_not_null()
	assert_object(
		workbench.get_node(
			"Layout/MainSplit/Definitions/MarginContainer/HBoxContainer/Pagination"
		)
	).is_not_null()
	assert_bool(workbench.has_node("Layout/MainSplit/Definitions/ColumnFilterPopup")).is_false()
	assert_bool(workbench.has_node("CommandLauncher")).is_false()
	assert_object(workbench.get_node("ResourcePathDialog")).is_not_null()
	assert_object(
		workbench.get_node(
			"Layout/MainSplit/Definitions/MarginContainer/HBoxContainer/ActionBar/NewResource"
		)
	).is_not_null()
	assert_object(
		workbench.get_node(
			"Layout/MainSplit/Definitions/MarginContainer/HBoxContainer/ActionBar/DuplicateResource"
		)
	).is_not_null()
	assert_int(workbench.get_node("FolderDialog").access).is_equal(FileDialog.ACCESS_RESOURCES)
	assert_int(workbench.get_node("ResourcePathDialog").access).is_equal(FileDialog.ACCESS_RESOURCES)
	assert_int(workbench.get_node("ResourcePathDialog").file_mode).is_equal(FileDialog.FILE_MODE_SAVE_FILE)
	workbench.free()


func test_enter_prioritizes_relationship_cells_over_generic_inspector_focus() -> void:
	var quest := ExampleQuest.new()
	quest.id = &"relationship_enter_test"
	quest.title = &"Relationship Enter Test"
	var upgrade := ExampleUpgrade.new()
	upgrade.id = &"target_upgrade"
	quest.featured_upgrade = upgrade
	var record := CREWDefinitionSourceRecord.new(
		&"test",
		"res://tests/fixtures/relationship_enter_test.tres",
		quest,
		"revision",
	)
	var reflected := CREWResourceReflector.new().reflect(ExampleQuest)
	var projection := CREWTabularProjection.new(
		&"CREWExampleQuest",
		&"test",
		reflected.get_value() as CREWDefinitionDescriptor,
	)
	var row := projection.add_record(record)

	var scene := load(
		"res://addons/crew/editor/pages/resources/crew_resource_workbench.tscn"
	) as PackedScene
	var workbench := scene.instantiate() as CREWResourceWorkbench
	add_child(workbench)
	workbench._selected_projection = projection
	workbench._selected_row = row
	workbench._selected_resource = quest
	workbench._definitions.set_projection(projection, [row], &"__all", &"contains", "", 0, 25, 1)
	workbench._definitions.focus_table()
	var tree := workbench.get_node("Layout/MainSplit/Definitions/Grid") as Tree
	var item := tree.get_root().get_first_child()
	tree.set_selected(item, workbench._definitions.column_index_for_property(&"featured_upgrade"))
	tree.grab_focus()

	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	assert_bool(workbench.handle_navigation_input(enter)).is_true()
	workbench.free()


func test_workspace_mounts_the_bounded_logs_panel() -> void:
	var scene := load("res://addons/crew/editor/shell/crew_workspace.tscn") as PackedScene
	assert_object(scene).is_not_null()
	var workspace := scene.instantiate()
	assert_bool(workspace.get_node("Layout/Logs") is CREWLogsPanel).is_true()
	assert_bool(workspace.has_node("Layout/MenuPanel")).is_false()
	assert_object(workspace.get_node("Layout/Docs")).is_not_null()
	assert_int(workspace.get_node("Layout/DocumentTabs").tab_count).is_equal(3)
	workspace.free()


func test_logs_panel_prepends_latest_activity() -> void:
	var scene := load("res://addons/crew/editor/pages/logs/crew_logs_panel.tscn") as PackedScene
	var logs := scene.instantiate() as CREWLogsPanel
	add_child(logs)
	logs.append_message("Info", "First", "older")
	await get_tree().process_frame
	logs.append_message("Info", "Second", "newer")
	await get_tree().process_frame
	var entries := logs.get_node("Scroll/Entries")
	assert_int(entries.get_child_count()).is_equal(2)
	assert_str((entries.get_child(0) as CREWLogEntry).message_text).is_equal("newer")
	assert_str((entries.get_child(1) as CREWLogEntry).message_text).is_equal("older")
	logs.free()


func test_public_content_examples_are_runnable_scenes() -> void:
	var scene_paths := [
		"res://examples_CREW/02-content-layers/demo/content_layers_demo.tscn",
		"res://examples_CREW/03-custom-patch-handlers/demo/custom_patch_handlers_demo.tscn",
	]
	for scene_path in scene_paths:
		var scene := load(scene_path) as PackedScene
		assert_object(scene).is_not_null()
		var demo := scene.instantiate() as Control
		add_child(demo)
		await get_tree().process_frame
		var status := (demo.get_node("Margin/Content/Status") as Label).text
		assert_bool(status.begins_with("Example failed")).is_false()
		demo.free()


func test_resource_type_drawer_restores_selection_after_collapse() -> void:
	var scene := load(
			"res://addons/crew/editor/pages/resources/resource_types/crew_resource_type_list.tscn"
	) as PackedScene
	var type_list := scene.instantiate() as CREWResourceTypeList
	add_child(type_list)
	var reflected := CREWResourceReflector.new().reflect(Definition)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	var first := CREWTabularProjection.new(&"FirstDefinition", &"resource", descriptor)
	var second := CREWTabularProjection.new(&"SecondDefinition", &"resource", descriptor)
	type_list.set_projections([first, second], 1)
	assert_bool(type_list.has_selection()).is_true()
	assert_str(type_list._short_type_name(&"CREWExampleQuest")).is_equal("Quest")
	type_list.set_collapsed(true)
	type_list.set_collapsed(false)
	assert_bool(type_list.has_selection()).is_true()
	assert_bool(type_list.move_selection(-1)).is_true()
	type_list.free()


func test_large_resource_folder_uses_indexed_pages_without_loading_every_row() -> void:
	var root := create_temp_dir("crew_workbench_lazy")
	var source := CREWResourceSource.new(root)
	for index in 128:
		var created := source.create(
			Definition,
			root.path_join("item_%03d.tres" % index),
			{&"id": StringName("item_%03d" % index)},
		)
		assert_bool(created.is_successful()).is_true()

	var scene := load(
		"res://addons/crew/editor/pages/resources/crew_resource_workbench.tscn"
	) as PackedScene
	var workbench := scene.instantiate() as CREWResourceWorkbench
	add_child(workbench)
	var configuration := CREWProjectConfiguration.new()
	configuration.resource_source_root = root
	workbench.configure(
		source,
		CREWResourceProjectionService.new(),
		CREWProjectionQueryService.new(),
		CREWResourceAuthoringService.new(source),
		configuration,
		"",
	)
	workbench.rescan()
	for _frame in 12:
		if workbench._index_build == null:
			break
		await get_tree().process_frame

	assert_bool(workbench._lazy_index_active).is_true()
	assert_int(workbench._projections.size()).is_equal(1)
	assert_int(workbench._selected_projection.total_count).is_equal(128)
	assert_int(workbench._selected_projection.rows.size()).is_equal(25)
	assert_int(workbench._records.size()).is_equal(25)

	# A rebuild is incremental: the existing page remains usable until the
	# candidate index is complete, while the visible status reports progress.
	var previous_projection := workbench._selected_projection
	workbench.rescan()
	assert_object(workbench._selected_projection).is_not_null()
	assert_int(workbench._selected_projection.total_count).is_equal(128)
	assert_int(workbench._records.size()).is_equal(25)
	assert_bool(workbench._index_build != null).is_true()
	assert_bool(workbench._index_status.visible).is_true()
	assert_object(workbench._selected_projection).is_same(previous_projection)
	for _frame in 12:
		if workbench._index_build == null:
			break
		await get_tree().process_frame

	workbench._on_page_changed(1)
	assert_int(workbench._selected_projection.rows.size()).is_equal(25)
	assert_int(workbench._records.size()).is_equal(50)

	configuration.resource_loading_mode = CREWResourceLoadingPolicy.Mode.EAGER
	workbench.configure(
		source,
		CREWResourceProjectionService.new(),
		CREWProjectionQueryService.new(),
		CREWResourceAuthoringService.new(source),
		configuration,
		"",
	)
	workbench.rescan()
	for _frame in 12:
		if workbench._index_build == null:
			break
		await get_tree().process_frame
	assert_bool(workbench._lazy_index_active).is_false()
	assert_int(workbench._records.size()).is_equal(128)
	workbench.free()


func test_small_indexed_unique_collection_materializes_for_policy_feedback() -> void:
	var root := create_temp_dir("crew_workbench_small_unique")
	var source := CREWResourceSource.new(root)
	for index in 2:
		var created := source.create(
			Definition,
			root.path_join("duplicate_%d.tres" % index),
			{
				&"id": &"same_id",
				&"display_name": StringName("Duplicate %d" % index),
			},
		)
		assert_bool(created.is_successful()).is_true()

	var scene := load(
		"res://addons/crew/editor/pages/resources/crew_resource_workbench.tscn"
	) as PackedScene
	var workbench := scene.instantiate() as CREWResourceWorkbench
	add_child(workbench)
	var configuration := CREWProjectConfiguration.new()
	configuration.resource_source_root = root
	configuration.resource_loading_mode = CREWResourceLoadingPolicy.Mode.INDEXED
	workbench.configure(
		source,
		CREWResourceProjectionService.new(),
		CREWProjectionQueryService.new(),
		CREWResourceAuthoringService.new(source),
		configuration,
		"",
	)
	workbench.rescan()
	for _frame in 24:
		if workbench._index_build == null:
			break
		await get_tree().process_frame

	assert_bool(workbench._lazy_index_active).is_true()
	assert_int(workbench._selected_projection.rows.size()).is_equal(2)
	assert_int(workbench._records.size()).is_equal(2)
	var tree := workbench.get_node("Layout/MainSplit/Definitions/Grid") as Tree
	var first_item := tree.get_root().get_first_child()
	assert_str(first_item.get_tooltip_text(1)).contains("duplicated")
	workbench.free()
