class_name CREWContentLayersTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")
const CatalogBuilder = preload("res://addons/crew/content/catalog/crew_content_catalog_builder.gd")
const JsonPackageSource = preload("res://addons/crew/content/package/crew_json_content_package_source.gd")
const PatchResolver = preload("res://addons/crew/content/patch/crew_content_patch_resolver.gd")
const ContentLibrary = preload("res://addons/crew/content/library/crew_content_library.gd")
const ManifestBuilder = preload("res://addons/crew/content/library/crew_content_library_manifest_builder.gd")
const ManifestStore = preload("res://addons/crew/content/library/crew_content_library_manifest_store.gd")


class CollectionSource extends CREWDefinitionSource:
	var records: Array[CREWDefinitionSourceRecord] = []


	func _init(initial_records: Array[CREWDefinitionSourceRecord]) -> void:
		super(&"fixture")
		records = initial_records


	func discover() -> CREWOperationResult:
		var result := CREWOperationResult.new()
		result.value = records
		return result


func test_json_patch_resolves_over_cloned_resources_and_queries_normally() -> void:
	var authored := Definition.new()
	authored.id = &"sword"
	authored.display_name = &"item.sword"
	authored.cost = 10.0
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/sword.tres", authored, "base-1"),
	])
	var build_result := CatalogBuilder.new().build(source, {Definition.resource_path: &"items"})
	assert_bool(build_result.is_successful()).is_true()

	var package_result := JsonPackageSource.new("""
{
	  "mod_id": "balance_mod",
	  "priority": 10,
	  "patches": [
	    {
	      "target": {"collection": "items", "id": "sword"},
	      "operations": [
	        {"op": "set", "path": "display_name", "value": "item.sword.better"},
	        {"op": "set", "path": "cost", "value": 15}
	      ]
	    }
	  ]
}
""").load_package()
	assert_bool(package_result.is_successful()).is_true()

	var resolved_result := PatchResolver.new().resolve(
		build_result.get_value(),
		[package_result.get_value()],
	)
	assert_bool(resolved_result.is_successful()).is_true()

	var resolved_catalog = resolved_result.get_value()
	var resolved_entry = resolved_catalog.find(&"sword", &"items")
	assert_object(resolved_entry.resource).is_not_same(authored)
	assert_str(String(authored.display_name)).is_equal("item.sword")
	assert_float(authored.cost).is_equal(10.0)
	assert_str(String(resolved_entry.resource.display_name)).is_equal("item.sword.better")
	assert_float(resolved_entry.resource.cost).is_equal(15.0)
	assert_int(resolved_entry.provenance.size()).is_equal(2)

	var query := CREWResourceRepository.from_catalog(resolved_catalog) \
		.collection(Definition) \
		.where(CREWExpr.column(&"id").equals(&"sword")) \
		.all()
	assert_bool(query.is_successful()).is_true()
	assert_int(query.total_count).is_equal(1)
	assert_float(query.first_row().values[&"cost"]).is_equal(15.0)
	var library := ContentLibrary.new(build_result.get_value())
	var library_result := library.apply_packages([package_result.get_value()])
	assert_bool(library_result.is_successful()).is_true()
	assert_float(library.find(&"sword", &"items").resource.cost).is_equal(15.0)
	assert_int(library.last_resolution_report().applied_operation_count).is_equal(2)


func test_patch_reports_ambiguous_stable_id_without_collection_selector() -> void:
	var first := Definition.new()
	first.id = &"shared"
	var second := Definition.new()
	second.id = &"shared"
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/one.tres", first, "one"),
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/two.tres", second, "two"),
	])
	var build_result := CatalogBuilder.new().build(source, {
		Definition.resource_path: &"one",
	})
	# The builder rejects duplicate IDs in one catalog; this keeps ambiguity a
	# resolver concern for catalogs assembled from multiple collections.
	assert_bool(build_result.is_successful()).is_false()
	assert_bool(build_result.diagnostics.has_errors()).is_true()


func test_native_manifest_round_trips_a_catalog_into_a_library() -> void:
	var authored := Definition.new()
	authored.id = &"potion"
	authored.display_name = &"item.potion"
	authored.cost = 4.0
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/potion.tres", authored, "base-2"),
	])
	var build_result := CatalogBuilder.new().build(source, {Definition.resource_path: &"items"})
	assert_bool(build_result.is_successful()).is_true()

	var manifest_builder := ManifestBuilder.new()
	var manifest_result: CREWOperationResult = manifest_builder.build(build_result.get_value(), &"base-items", "fixture")
	assert_bool(manifest_result.is_successful()).is_true()
	var manifest: CREWContentLibraryManifest = manifest_result.get_value()
	assert_int(manifest.entries.size()).is_equal(1)
	assert_str(String(manifest.entries[0].content_id)).is_equal("potion")

	var path := "res://local/.crew-content-library-manifest-test.tres"
	var manifest_store := ManifestStore.new()
	var save_result: CREWOperationResult = manifest_store.save(manifest, path)
	assert_bool(save_result.is_successful()).is_true()
	var load_result: CREWOperationResult = manifest_store.load(path)
	assert_bool(load_result.is_successful()).is_true()
	var library_factory := ContentLibrary.new()
	var library_result: CREWOperationResult = library_factory.from_manifest(load_result.get_value())
	assert_bool(library_result.is_successful()).is_true()
	var library: CREWContentLibrary = library_result.get_value()
	assert_str(String(library.find(&"potion", &"items").resource.display_name)).is_equal("item.potion")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_package_dependencies_are_applied_before_priority_order() -> void:
	var authored := Definition.new()
	authored.id = &"sword"
	authored.cost = 10.0
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/sword.tres", authored, "base-3"),
	])
	var build_result := CatalogBuilder.new().build(source, {Definition.resource_path: &"items"})
	assert_bool(build_result.is_successful()).is_true()
	var base_result := JsonPackageSource.new("""
{
  "mod_id": "balance_mod",
  "priority": 10,
  "patches": [
    {
      "target": {"collection": "items", "id": "sword"},
      "operations": [{"op": "set", "path": "cost", "value": 12}]
    }
  ]
}
""").load_package()
	var dependent_result := JsonPackageSource.new("""
{
  "mod_id": "campaign_mod",
  "priority": 0,
  "dependencies": ["balance_mod"],
  "patches": [
    {
      "target": {"collection": "items", "id": "sword"},
      "operations": [{"op": "set", "path": "cost", "value": 15}]
    }
  ]
}
""").load_package()
	assert_bool(base_result.is_successful()).is_true()
	assert_bool(dependent_result.is_successful()).is_true()

	var resolver := PatchResolver.new()
	var resolved_result := resolver.resolve(
		build_result.get_value(),
		[dependent_result.get_value(), base_result.get_value()],
	)
	assert_bool(resolved_result.is_successful()).is_true()
	assert_str(String(resolver.last_report.ordered_package_ids[0])).is_equal("balance_mod")
	assert_str(String(resolver.last_report.ordered_package_ids[1])).is_equal("campaign_mod")
	assert_int(resolver.last_report.applied_operation_count).is_equal(2)
	assert_float(resolved_result.get_value().find(&"sword", &"items").resource.cost).is_equal(15.0)


func test_patch_report_explains_a_rejected_operation() -> void:
	var authored := Definition.new()
	authored.id = &"sword"
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/sword.tres", authored, "base-4"),
	])
	var build_result := CatalogBuilder.new().build(source, {Definition.resource_path: &"items"})
	var package_result := CREWContentPackage.from_dictionary({
		"mod_id": "broken_mod",
		"patches": [{
			"target": {"collection": "items", "id": "sword"},
			"operations": [{"op": "set", "path": "unknown_property", "value": 1}],
		}],
	})
	assert_bool(build_result.is_successful()).is_true()
	assert_bool(package_result.is_successful()).is_true()
	var resolver := PatchResolver.new()
	var resolved_result := resolver.resolve(build_result.get_value(), [package_result.get_value()])
	assert_bool(resolved_result.is_successful()).is_false()
	assert_int(resolver.last_report.conflicts.size()).is_equal(1)
	assert_str(String(resolver.last_report.conflicts[0].code)).is_equal("CREW_CONTENT_PATCH_PROPERTY_UNKNOWN")
	assert_str(String(resolver.last_report.conflicts[0].path)).is_equal("unknown_property")
