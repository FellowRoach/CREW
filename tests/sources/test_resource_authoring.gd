class_name CREWResourceAuthoringTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")

var _root: String
var _test_index := 0


func before_test() -> void:
	_test_index += 1
	_root = create_temp_dir("crew_resource_authoring_%d" % _test_index)


func test_update_requires_preview_commit_and_rejects_reused_ticket() -> void:
	var source := CREWResourceSource.new(_root)
	var locator := _root.path_join("item.tres")
	var created := source.create(Definition, locator, { &"id": &"item", &"cost": 2.0 })
	var record := created.get_value() as CREWDefinitionSourceRecord
	var authoring := CREWResourceAuthoringService.new(source)
	var preview_result := authoring.preview_update_property(record, &"cost", 7.0)
	var preview := preview_result.get_value() as CREWResourceMutationPreview
	var committed := authoring.commit(preview)
	var reused := authoring.commit(preview)

	assert_bool(preview_result.is_successful()).is_true()
	assert_bool(committed.is_successful()).is_true()
	assert_bool(reused.is_successful()).is_false()
	assert_str(String(reused.diagnostics.entries[0].code)).is_equal("CREW_AUTHORING_TICKET_CONSUMED")


func test_duplicate_requires_preview_commit_and_preserves_values() -> void:
	var source := CREWResourceSource.new(_root)
	var original_locator := _root.path_join("original.tres")
	var tags: Array[StringName] = [&"weapon", &"fire"]
	var created := source.create(Definition, original_locator, {
		&"id": &"original",
		&"display_name": &"Original",
		&"cost": 12.0,
		&"tags": tags,
	})
	var record := created.get_value() as CREWDefinitionSourceRecord
	assert_int((record.resource.get("tags") as Array).size()).is_equal(2)
	var authoring := CREWResourceAuthoringService.new(source)
	var target_locator := _root.path_join("copy.tres")
	var preview_result := authoring.preview_duplicate(record, target_locator)
	var committed := authoring.commit(preview_result.get_value() as CREWResourceMutationPreview)
	var copy := committed.get_value() as CREWDefinitionSourceRecord

	assert_bool(preview_result.is_successful()).is_true()
	assert_bool(committed.is_successful()).is_true()
	assert_str(String(copy.resource.get("id"))).is_equal("original")
	assert_str(String(copy.resource.get("display_name"))).is_equal("Original")
	assert_float(float(copy.resource.get("cost"))).is_equal(12.0)
	assert_int((copy.resource.get("tags") as Array).size()).is_equal(2)
	assert_bool(FileAccess.file_exists(target_locator)).is_true()


func test_create_move_and_delete_are_explicit_preview_commit_operations() -> void:
	var source := CREWResourceSource.new(_root)
	var authoring := CREWResourceAuthoringService.new(source)
	var locator := _root.path_join("created.tres")
	var create_preview_result := authoring.preview_create(Definition, locator, {&"id": &"created"})
	var create_preview := create_preview_result.get_value() as CREWResourceMutationPreview
	var created := authoring.commit(create_preview)
	var record := created.get_value() as CREWDefinitionSourceRecord

	assert_bool(create_preview_result.is_successful()).is_true()
	assert_bool(created.is_successful()).is_true()

	var moved_locator := _root.path_join("moved.tres")
	var move_preview_result := authoring.preview_move(record, moved_locator)
	assert_bool(move_preview_result.is_successful()).is_true()
	var moved := authoring.commit(move_preview_result.get_value() as CREWResourceMutationPreview)
	assert_bool(moved.is_successful()).is_true()
	assert_bool(FileAccess.file_exists(locator)).is_false()
	assert_bool(FileAccess.file_exists(moved_locator)).is_true()

	var moved_record := source.read(moved_locator).get_value() as CREWDefinitionSourceRecord
	var delete_preview := authoring.preview_delete(moved_record).get_value() as CREWResourceMutationPreview
	assert_bool(delete_preview.destructive).is_true()
	var deleted := authoring.commit(delete_preview)
	assert_bool(deleted.is_successful()).is_true()
	assert_bool(FileAccess.file_exists(moved_locator)).is_false()
