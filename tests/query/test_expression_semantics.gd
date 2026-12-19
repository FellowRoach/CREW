class_name CREWExpressionSemanticsTest
extends GdUnitTestSuite


func test_null_checks_and_logical_expressions_keep_three_valued_semantics() -> void:
	var evaluator := CREWExpressionEvaluator.new(CREWQueryFunctionRegistry.new())
	var row := CREWRowRecord.new({&"nickname": null, &"active": true})
	var comparison := CREWExpr.column(&"nickname").equals("Mage")

	assert_object(evaluator.evaluate(comparison, row)).is_null()
	assert_bool(evaluator.evaluate(CREWExpr.column(&"nickname").is_null(), row)).is_true()
	assert_object(
		evaluator.evaluate(
			CREWExpr.column(&"active").equals(true).and_(comparison),
			row,
		)
	).is_null()


func test_expression_evaluator_supports_arithmetic_and_scalar_functions() -> void:
	var evaluator := CREWExpressionEvaluator.new(CREWQueryFunctionRegistry.new())
	var row := CREWRowRecord.new({&"level": 3, &"name": "mage"})

	assert_int(
		evaluator.evaluate(CREWExpr.column(&"level").multiply(2), row)
	).is_equal(6)
	assert_str(
		String(evaluator.evaluate(CREWExpr.scalar(&"upper", [CREWExpr.column(&"name")]), row))
	).is_equal("MAGE")


func test_expression_evaluator_supports_string_and_collection_contains() -> void:
	var evaluator := CREWExpressionEvaluator.new(CREWQueryFunctionRegistry.new())
	var row := CREWRowRecord.new({&"name": "Fire Mage", &"tags": ["fire", "rare"]})

	assert_bool(
		evaluator.evaluate(
			CREWExpr.scalar(&"contains", [CREWExpr.column(&"name"), "mage"]),
			row,
		)
	).is_true()


func test_resource_property_reads_nested_resources_arrays_and_dictionaries() -> void:
	var evaluator := CREWExpressionEvaluator.new(CREWQueryFunctionRegistry.new())
	var nested := CREWNestedResourceFixture.new()
	nested.label = &"Forged"
	var resource := CREWNestedDefinitionFixture.new()
	resource.nested = nested
	resource.attributes = {&"rarity": &"rare"}
	resource.tags = [&"fire", &"rare"]
	var row := CREWRowRecord.new({
		&"nested": resource.nested,
		&"attributes": resource.attributes,
		&"tags": resource.tags,
	})

	assert_str(String(evaluator.evaluate(
		CREWExpr.resource_property(&"nested", [&"label"]),
		row,
	))).is_equal("Forged")
	assert_bool(evaluator.evaluate(
		CREWExpr.resource_property(&"tags", [&"0"]).equals(&"fire"),
		row,
	)).is_true()
	assert_bool(evaluator.evaluate(
		CREWExpr.column(&"tags").contains("RARE"),
		row,
	)).is_true()
	assert_str(String(evaluator.evaluate(
		CREWExpr.resource_property(&"attributes", [&"rarity"]),
		row,
	))).is_equal("rare")
	assert_bool(
		evaluator.evaluate(
			CREWExpr.scalar(&"contains", [CREWExpr.column(&"tags"), "fire"]),
			row,
		)
	).is_true()
