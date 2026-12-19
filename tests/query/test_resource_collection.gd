class_name CREWResourceCollectionTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")
const ResourceRepository = preload("res://addons/crew/core/query/api/crew_resource_repository.gd")


class CollectionSource extends CREWDefinitionSource:
	var records: Array[CREWDefinitionSourceRecord] = []


	func _init(initial_records: Array[CREWDefinitionSourceRecord]) -> void:
		super(&"fixture")
		records = initial_records


	func discover() -> CREWOperationResult:
		var result := CREWOperationResult.new()
		result.value = records
		return result


func test_resource_collection_composes_filter_order_page_and_resource_results() -> void:
	var first := Definition.new()
	first.id = &"a"
	first.display_name = &"Alpha"
	first.cost = 30.0
	var second := Definition.new()
	second.id = &"b"
	second.display_name = &"Beta"
	second.cost = 10.0
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "user://a.tres", first, "a"),
		CREWDefinitionSourceRecord.new(&"fixture", "user://b.tres", second, "b"),
	])

	var repository: CREWResourceRepository = ResourceRepository.new(source)
	var result: CREWProjectionQueryResult = repository \
		.collection(Definition) \
		.where(CREWExpr.column(&"cost").greater_than(0.0)) \
		.order_by(&"cost") \
		.page(0, 1) \
		.all()

	assert_bool(result.is_successful()).is_true()
	assert_int(result.total_count).is_equal(2)
	assert_int(result.rows.size()).is_equal(1)
	assert_object(result.first_row().source_record.resource).is_same(second)


func test_resource_collection_uses_injected_localization_for_filtering() -> void:
	var definition := Definition.new()
	definition.id = &"sword"
	definition.display_name = &"item.sword"
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "user://sword.tres", definition, "sword"),
	])
	var functions := CREWQueryFunctionRegistry.new()
	functions.register_function(
		&"crew_translate",
		func(arguments: Array) -> Variant:
			return "Iron Sword" if String(arguments[0]) == "item.sword" else arguments[0],
		1,
		1,
		TYPE_STRING,
	)
	var repository: CREWResourceRepository = ResourceRepository.new(
		source,
		{},
		Callable(),
		null,
		null,
		null,
		functions,
	)

	var result: CREWProjectionQueryResult = repository.collection(Definition) \
		.where_localized(&"display_name", "sword") \
		.all()

	assert_bool(result.is_successful()).is_true()
	assert_int(result.total_count).is_equal(1)


func test_resource_collection_column_shortcuts_compose_predicates() -> void:
	var first := Definition.new()
	first.id = &"sword"
	first.display_name = &"Iron Sword"
	first.cost = 80.0
	var second := Definition.new()
	second.id = &"shield"
	second.display_name = &"Wooden Shield"
	second.cost = 120.0
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "user://sword.tres", first, "sword"),
		CREWDefinitionSourceRecord.new(&"fixture", "user://shield.tres", second, "shield"),
	])

	var repository: CREWResourceRepository = ResourceRepository.new(source)
	var result: CREWProjectionQueryResult = repository \
		.collection(Definition) \
		.where_column(&"cost").less_than(100.0) \
		.where_column(&"display_name").contains("sword") \
		.all()

	assert_bool(result.is_successful()).is_true()
	assert_int(result.total_count).is_equal(1)
	assert_object(result.first_row().source_record.resource).is_same(first)


func test_resource_collection_uses_index_for_simple_page_reads() -> void:
	var root := create_temp_dir("crew_collection_index")
	var source := CREWResourceSource.new(root)
	for index in 3:
		var created := source.create(
			Definition,
			root.path_join("item_%d.tres" % index),
			{&"id": StringName("item_%d" % index)},
		)
		assert_bool(created.is_successful()).is_true()

	var repository: CREWResourceRepository = ResourceRepository.new(source)
	var result: CREWProjectionQueryResult = repository \
		.collection(Definition) \
		.with_loading_policy(CREWResourceLoadingPolicy.indexed()) \
		.page(1, 1) \
		.all()

	assert_bool(result.is_successful()).is_true()
	assert_int(result.total_count).is_equal(3)
	assert_int(result.rows.size()).is_equal(1)
	assert_str(result.first_row().row_key).ends_with("item_1.tres")


func test_resource_collection_finds_by_explicit_identity() -> void:
	var root := create_temp_dir("crew_collection_identity")
	var source := CREWResourceSource.new(root)
	for identity in [&"first", &"second"]:
		var created := source.create(
			Definition,
			root.path_join("%s.tres" % identity),
			{&"id": identity, &"display_name": identity},
		)
		assert_bool(created.is_successful()).is_true()

	var repository: CREWResourceRepository = ResourceRepository.new(source)
	var result := repository.collection(Definition).find_by_id(&"second")

	assert_bool(result.is_successful()).is_true()
	assert_int(result.total_count).is_equal(1)
	assert_int(result.rows.size()).is_equal(1)
	assert_str(String(result.first_row().get_value(&"id"))).is_equal("second")


func test_resource_collection_routes_simple_identity_equality_to_lookup() -> void:
	var root := create_temp_dir("crew_collection_identity_predicate")
	var source := CREWResourceSource.new(root)
	for identity in [&"first", &"second"]:
		var created := source.create(
			Definition,
			root.path_join("%s.tres" % identity),
			{&"id": identity, &"display_name": identity},
		)
		assert_bool(created.is_successful()).is_true()

	var repository: CREWResourceRepository = ResourceRepository.new(source)
	var result := repository.collection(Definition) \
		.where_column(&"id").equals(&"second") \
		.all()

	assert_bool(result.is_successful()).is_true()
	assert_int(result.total_count).is_equal(1)
	assert_str(String(result.first_row().get_value(&"id"))).is_equal("second")
	assert_bool(source._identity_lookup_cache.has(Definition.resource_path + "|id")).is_true()


func test_repository_reuses_sources_by_folder_and_script_filter() -> void:
	var root := create_temp_dir("crew_repository_source_cache")
	var factory_calls := [0]
	var source_factory := func(path: String) -> CREWDefinitionSource:
		factory_calls[0] += 1
		return CREWResourceSource.new(path)
	var repository: CREWResourceRepository = ResourceRepository.new(
		CREWResourceSource.new(root),
		{},
		source_factory,
	)

	repository.collection(Definition, root)
	repository.collection(Definition, root.path_join("."))
	repository.collection(CREWNestedDefinitionFixture, root)

	assert_int(factory_calls[0]).is_equal(2)
	assert_int(repository.cached_source_count()).is_equal(2)
	repository.invalidate_sources(root, Definition)
	assert_int(repository.cached_source_count()).is_equal(1)
	repository.invalidate_sources(root)
	assert_int(repository.cached_source_count()).is_equal(0)
