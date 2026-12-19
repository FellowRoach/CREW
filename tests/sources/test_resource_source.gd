class_name CREWResourceSourceTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")
const NestedDefinition = preload("res://tests/fixtures/crew_nested_definition.gd")
const NestedResource = preload("res://tests/fixtures/crew_nested_resource_definition.gd")

var _root: String
var _test_index := 0


func before_test() -> void:
	_test_index += 1
	_root = create_temp_dir("crew_resource_source_%d" % _test_index)


func test_create_discover_read_and_update_resources_with_revision_protection() -> void:
	var source := CREWResourceSource.new(_root)
	var locator := _root.path_join("upgrade.tres")
	var created := source.create(Definition, locator, {
		&"id": &"upgrade_a",
		&"display_name": &"Upgrade A",
		&"cost": 12.5,
	})

	assert_bool(created.is_successful()).is_true()
	var record := created.get_value() as CREWDefinitionSourceRecord
	assert_str(record.row_key).is_equal(locator)
	assert_bool(record.revision.is_empty()).is_false()
	var discovered := source.discover()
	assert_bool(discovered.is_successful()).is_true()
	assert_int((discovered.get_value() as Array).size()).is_equal(1)
	var read := source.read(locator, record.revision)
	assert_bool(read.is_successful()).is_true()
	assert_str(String((read.get_value() as CREWDefinitionSourceRecord).resource.get("display_name"))).is_equal(
		"Upgrade A",
	)

	var changed := (record.resource.duplicate(true) as Resource)
	changed.set("cost", 18.0)
	var updated := source.update(locator, changed, record.revision)
	assert_bool(updated.is_successful()).is_true()
	assert_str((updated.get_value() as CREWDefinitionSourceRecord).revision).is_not_equal(record.revision)
	var stale := source.update(locator, changed, record.revision)
	assert_bool(stale.is_successful()).is_false()
	assert_str(String(stale.diagnostics.entries[0].code)).is_equal("CREW_RESOURCE_SOURCE_STALE")


func test_resource_source_rejects_paths_outside_root_and_requires_resource_extension() -> void:
	var source := CREWResourceSource.new(_root)
	var outside := source.create(Definition, "user://outside.tres")
	var wrong_extension := source.create(Definition, _root.path_join("upgrade.cfg"))

	assert_bool(outside.is_successful()).is_false()
	assert_bool(wrong_extension.is_successful()).is_false()
	assert_str(String(outside.diagnostics.entries[0].code)).is_equal(
		"CREW_RESOURCE_SOURCE_PATH_OUTSIDE_ROOT",
	)
	assert_str(String(wrong_extension.diagnostics.entries[0].code)).is_equal(
		"CREW_RESOURCE_SOURCE_EXTENSION",
	)


func test_resource_source_supports_res_and_preserves_nested_values() -> void:
	var source := CREWResourceSource.new(_root)
	var nested := NestedResource.new()
	nested.label = &"Nested"
	nested.weights = [0.25, 0.75]
	var locator := _root.path_join("nested.res")
	var created := source.create(NestedDefinition, locator, {
		&"id": &"nested_a",
		&"nested": nested,
		&"attributes": {&"rarity": &"rare"},
		&"tags": [&"upgrade", &"defense"],
	})

	assert_bool(created.is_successful()).is_true()
	var read := source.read(locator)
	assert_bool(read.is_successful()).is_true()
	var resource := (read.get_value() as CREWDefinitionSourceRecord).resource
	assert_object(resource.get("nested")).is_not_null()
	assert_str(String((resource.get("nested") as Resource).get("label"))).is_equal("Nested")
	assert_int(((resource.get("nested") as Resource).get("weights") as Array).size()).is_equal(2)
	assert_int((resource.get("tags") as Array).size()).is_equal(2)
	assert_str(String((resource.get("attributes") as Dictionary)[&"rarity"])).is_equal("rare")


func test_resource_source_builds_a_lazy_index_and_materializes_only_a_page() -> void:
	var source := CREWResourceSource.new(_root)
	var first_locator := _root.path_join("first.tres")
	var second_locator := _root.path_join("second.tres")
	assert_bool(source.create(Definition, first_locator, {&"id": &"first"}).is_successful()).is_true()
	assert_bool(source.create(Definition, second_locator, {&"id": &"second"}).is_successful()).is_true()

	var indexed := source.discover_index()
	assert_bool(indexed.is_successful()).is_true()
	var index := indexed.get_value() as CREWResourceSourceIndex
	assert_int(index.size()).is_equal(2)
	var first_entry := index.entry_at(0)
	assert_str(first_entry.locator).is_equal(first_locator)
	assert_str(first_entry.script_path).is_equal(Definition.resource_path)
	assert_str(String(first_entry.script_class_name)).is_equal("CREWResourceDefinitionFixture")
	assert_str(first_entry.index_revision).is_not_empty()
	assert_str(first_entry.revision).is_empty()

	var page := index.read_page(source, 1, 1)
	assert_bool(page.is_successful()).is_true()
	var records := page.get_value() as Array
	assert_int(records.size()).is_equal(1)
	assert_str((records[0] as CREWDefinitionSourceRecord).locator).is_equal(second_locator)
	assert_str((records[0] as CREWDefinitionSourceRecord).revision).is_not_empty()

	var second_record := source.read(second_locator).get_value() as CREWDefinitionSourceRecord
	var changed := second_record.resource.duplicate(true) as Resource
	changed.set(&"cost", 99.0)
	assert_bool(source.update(second_locator, changed, second_record.revision).is_successful()).is_true()
	var stale_page := index.read_page(source, 1, 1)
	assert_bool(stale_page.is_successful()).is_false()
	assert_str(String(stale_page.diagnostics.entries[0].code)).is_equal(
		"CREW_RESOURCE_SOURCE_STALE",
	)


func test_resource_source_reuses_index_and_refreshes_after_external_change() -> void:
	var source := CREWResourceSource.new(_root)
	var locator := _root.path_join("cached.tres")
	assert_bool(source.create(Definition, locator, {&"id": &"cached"}).is_successful()).is_true()

	var first_result := source.discover_index()
	var first_index := first_result.get_value() as CREWResourceSourceIndex
	var reused_result := source.discover_index()
	assert_bool(reused_result.is_successful()).is_true()
	assert_object(reused_result.get_value()).is_same(first_index)

	var resource := (source.read(locator).get_value() as CREWDefinitionSourceRecord).resource.duplicate(true)
	resource.set(&"id", &"changed_externally")
	assert_int(ResourceSaver.save(resource, locator)).is_equal(OK)
	assert_bool(first_index.is_current()).is_false()

	var refreshed_result := source.discover_index()
	assert_bool(refreshed_result.is_successful()).is_true()
	assert_object(refreshed_result.get_value()).is_not_same(first_index)


func test_resource_source_finds_all_matching_identity_records() -> void:
	var source := CREWResourceSource.new(_root)
	assert_bool(source.create(Definition, _root.path_join("first.tres"), {
		&"id": &"shared",
	}).is_successful()).is_true()
	assert_bool(source.create(Definition, _root.path_join("second.tres"), {
		&"id": &"shared",
	}).is_successful()).is_true()

	var found := source.find_by_identity(Definition, &"id", &"shared")
	assert_bool(found.is_successful()).is_true()
	var records := found.get_value() as Array
	assert_int(records.size()).is_equal(2)
	assert_str(String((records[0] as CREWDefinitionSourceRecord).resource.get("id"))).is_equal("shared")

	var missing := source.find_by_identity(Definition, &"id", &"not_shared")
	assert_bool(missing.is_successful()).is_true()
	assert_int((missing.get_value() as Array).size()).is_equal(0)

	var found_again := source.find_by_identity(Definition, &"id", &"shared")
	assert_bool(found_again.is_successful()).is_true()
	assert_int((found_again.get_value() as Array).size()).is_equal(2)


func test_resource_source_identity_lookup_refreshes_after_external_identity_edit() -> void:
	var source := CREWResourceSource.new(_root)
	var locator := _root.path_join("identity_edit.tres")
	assert_bool(source.create(Definition, locator, {&"id": &"before"}).is_successful()).is_true()
	var before := source.find_by_identity(Definition, &"id", &"before")
	assert_int((before.get_value() as Array).size()).is_equal(1)

	var resource := (source.read(locator).get_value() as CREWDefinitionSourceRecord).resource.duplicate(true)
	resource.set(&"id", &"after")
	assert_int(ResourceSaver.save(resource, locator)).is_equal(OK)
	source.invalidate_index()

	var old_value := source.find_by_identity(Definition, &"id", &"before")
	assert_bool(old_value.is_successful()).is_true()
	assert_int((old_value.get_value() as Array).size()).is_equal(0)
	var new_value := source.find_by_identity(Definition, &"id", &"after")
	assert_bool(new_value.is_successful()).is_true()
	assert_int((new_value.get_value() as Array).size()).is_equal(1)
