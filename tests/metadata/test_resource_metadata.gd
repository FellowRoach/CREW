class_name CREWResourceMetadataTest
extends GdUnitTestSuite

const Definition = preload("res://tests/fixtures/crew_resource_definition.gd")


func test_reflection_uses_declared_properties_and_typed_metadata() -> void:
	var result := CREWResourceReflector.new().reflect(Definition)

	assert_bool(result.is_successful()).is_true()
	var descriptor := result.get_value() as CREWDefinitionDescriptor
	assert_object(descriptor).is_not_null()
	assert_str(String(descriptor.type_name)).is_equal("CREWResourceDefinitionFixture")
	assert_str(String(descriptor.identity_property_name)).is_equal("id")
	assert_int(descriptor.property(&"cost").value_type).is_equal(TYPE_FLOAT)
	assert_bool(descriptor.property(&"id").metadata.is_required).is_true()
	assert_bool(descriptor.property(&"display_name").metadata.is_localized).is_true()
	assert_str(String(descriptor.property(&"tags").metadata.collection_item_property)).is_equal("tag")


func test_metadata_rejects_unknown_properties_and_multiple_identities() -> void:
	var metadata := CREWDefinitionMetadata.create({
		&"missing": CREWPropertyMetadata.new().required(),
		&"id": CREWPropertyMetadata.new().identity(),
		&"cost": CREWPropertyMetadata.new().identity(),
	})
	var result := metadata.validate([
		CREWPropertyDescriptor.new(&"id", TYPE_STRING_NAME),
		CREWPropertyDescriptor.new(&"cost", TYPE_FLOAT),
	], true)

	assert_bool(result.is_successful()).is_false()
	assert_bool(result.diagnostics.entries.any(
		func(entry: CREWQueryDiagnostic) -> bool:
			return entry.code == &"CREW_METADATA_UNKNOWN_PROPERTY"
	)).is_true()
	assert_bool(result.diagnostics.entries.any(
		func(entry: CREWQueryDiagnostic) -> bool:
			return entry.code == &"CREW_METADATA_MULTIPLE_IDENTITIES"
	)).is_true()


func test_descriptor_fields_are_reserved_name_safe() -> void:
	var metadata := CREWPropertyMetadata.new().required()
	var descriptor := CREWPropertyDescriptor.new(
		&"default",
		TYPE_STRING,
		&"String",
		null,
		"fallback",
		PROPERTY_HINT_NONE,
		"",
		PROPERTY_USAGE_STORAGE,
		metadata,
	)

	assert_str(String(descriptor.property_name)).is_equal("default")
	assert_str(descriptor.display_name()).is_equal("Default")
	assert_bool(descriptor.accepts_value("value")).is_true()
	assert_bool(descriptor.accepts_value(null)).is_false()


func test_identity_is_required_without_implying_uniqueness() -> void:
	var metadata := CREWPropertyMetadata.new().identity()

	assert_bool(metadata.is_identity).is_true()
	assert_bool(metadata.is_required).is_true()
	assert_bool(metadata.is_unique).is_false()


func test_unique_metadata_requires_an_indexed_identity_property() -> void:
	var metadata := CREWDefinitionMetadata.create({
		&"label": CREWPropertyMetadata.new().unique(),
	})
	var result := metadata.validate([
		CREWPropertyDescriptor.new(&"label", TYPE_STRING),
	])

	assert_bool(result.is_successful()).is_false()
	assert_bool(result.diagnostics.entries.any(
		func(entry: CREWQueryDiagnostic) -> bool:
			return entry.code == &"CREW_METADATA_UNIQUE_REQUIRES_IDENTITY"
	)).is_true()


func test_resource_policy_validator_reports_required_and_duplicate_identity_values() -> void:
	var descriptor := CREWDefinitionDescriptor.new(
		null,
		&"PolicyFixture",
		[
			CREWPropertyDescriptor.new(
				&"id",
				TYPE_STRING_NAME,
				&"StringName",
				null,
				null,
				PROPERTY_HINT_NONE,
				"",
				PROPERTY_USAGE_STORAGE,
				CREWPropertyMetadata.new().identity().unique(),
			),
		],
	)
	var projection := CREWTabularProjection.new(&"PolicyFixture", &"test", descriptor)
	projection.rows.append(CREWTabularRow.new(
		"res://one.tres",
		null,
		{&"id": &"same"},
	))
	projection.rows.append(CREWTabularRow.new(
		"res://two.tres",
		null,
		{&"id": null},
	))
	projection.rows.append(CREWTabularRow.new(
		"res://three.tres",
		null,
		{&"id": &"same"},
	))

	var validation := CREWResourcePolicyValidator.new().validate_projection(projection)
	assert_int(validation.issues.size()).is_equal(3)
	assert_bool(validation.issues.any(
		func(issue: CREWResourcePolicyIssue) -> bool:
			return issue.code == &"CREW_RESOURCE_REQUIRED_VALUE_MISSING"
	)).is_true()
	assert_int(validation.issues_for("res://one.tres", &"id").size()).is_equal(1)
	assert_int(validation.issues_for("res://three.tres", &"id").size()).is_equal(1)


func test_descriptor_finds_identity_after_other_properties() -> void:
	var descriptor := CREWDefinitionDescriptor.new(
		null,
		&"Example",
		[
			CREWPropertyDescriptor.new(&"label", TYPE_STRING),
			CREWPropertyDescriptor.new(
				&"id",
				TYPE_STRING_NAME,
				&"StringName",
				null,
				null,
				PROPERTY_HINT_NONE,
				"",
				PROPERTY_USAGE_STORAGE,
				CREWPropertyMetadata.new().identity(),
			),
		],
	)

	assert_str(String(descriptor.identity_property_name)).is_equal("id")
