class_name CREWRuntimeResourceSourcesTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")
const MemorySource = preload("res://addons/crew/core/sources/memory/crew_memory_resource_source.gd")
const AvailabilitySource = preload("res://addons/crew/core/sources/memory/crew_resource_availability_source.gd")


func test_availability_source_filters_memory_resources_without_persistence() -> void:
	var locked := Definition.new()
	locked.id = &"locked"
	var unlocked := Definition.new()
	unlocked.id = &"unlocked"
	var definitions := MemorySource.new([locked, unlocked])
	var available := AvailabilitySource.new(
		definitions,
		Callable(self, "_is_unlocked"),
		&"unlocked",
	)

	var result := CREWResourceRepository.new(available) \
		.collection(Definition) \
		.all()

	assert_bool(result.is_successful()).is_true()
	assert_int(result.total_count).is_equal(1)
	assert_object(result.first_row().source_record.resource).is_same(unlocked)


func _is_unlocked(resource: Resource, expected_id: Variant) -> bool:
	return resource.get("id") == expected_id
