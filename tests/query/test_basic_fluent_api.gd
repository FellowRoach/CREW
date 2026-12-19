class_name CREWBasicFluentApiTest
extends GdUnitTestSuite


func test_fluent_expression_builds_canonical_nodes() -> void:
	var expression := CREWExpr.column(&"level").add(1).greater_than(3)

	assert_object(expression).is_instanceof(CREWComparisonExpression)
	assert_object(expression.left).is_instanceof(CREWArithmeticExpression)
	assert_object(expression.left.left).is_instanceof(CREWColumnExpression)
	assert_str(String(expression.left.left.column_name)).is_equal("level")
	assert_int(expression.left.right.value).is_equal(1)
	assert_int(expression.right.value).is_equal(3)


func test_expression_factory_coerces_literals_and_resource_paths() -> void:
	var condition := CREWExpr.and_(
		CREWExpr.column(&"name").equals("Mage"),
		CREWExpr.column(&"active").equals(true),
	)
	var resource_property := CREWExpr.resource_property(&"mesh", [&"size", &"x"])

	assert_object(condition).is_instanceof(CREWLogicalExpression)
	assert_object(condition.left).is_instanceof(CREWComparisonExpression)
	assert_object(condition.left.right).is_instanceof(CREWLiteralExpression)
	assert_str(String(resource_property.name)).is_equal("resource_property")
	assert_str(String(resource_property.arguments[1].value)).is_equal("size:x")


func test_fluent_query_builder_produces_descriptive_spec_without_execution_state() -> void:
	var spec := CREWSelectQueryBuilder.new(&"content", &"items") \
		.column(&"display_name") \
		.where(CREWExpr.column(&"cost").greater_than(0.0)) \
		.limit(20) \
		.build()

	assert_int(spec.operation).is_equal(CREWQuerySpec.Operation.SELECT)
	assert_object(spec.source).is_instanceof(CREWTableReference)
	assert_str(String((spec.source as CREWTableReference).table_name)).is_equal("items")
	assert_int(spec.projections.size()).is_equal(1)
	assert_int(spec.limit).is_equal(20)
