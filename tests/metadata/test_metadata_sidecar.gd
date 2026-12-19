class_name CREWMetadataSidecarTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")


func test_sidecar_metadata_uses_the_same_typed_definition_metadata() -> void:
	var sidecar := CREWMetadataSidecar.new()
	sidecar.definition_script_path = Definition.resource_path
	sidecar.entries = [
		CREWMetadataSidecarEntry.new(
			&"id",
			CREWPropertyMetadata.new().identity().required(),
		),
	]
	var metadata := sidecar.to_metadata()
	var reflected := CREWResourceReflector.new().reflect(Definition, metadata)

	assert_bool(reflected.is_successful()).is_true()
	assert_bool(
		(reflected.get_value() as CREWDefinitionDescriptor).property(&"id").metadata.is_identity,
	).is_true()

