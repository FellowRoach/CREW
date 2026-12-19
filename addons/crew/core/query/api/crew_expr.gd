class_name CREWExpr
extends RefCounted
## Code-facing factory for canonical query expressions.
##
## This surface only builds descriptive expression nodes. It does not know
## about Resources, files, storage, or editor controls.

static func column(
		column_name: StringName,
		table_alias: StringName = &"",
) -> CREWColumnExpression:
	return CREWColumnExpression.new(column_name, table_alias)


static func resource_property(
		column_name: StringName,
		property_path: Array[StringName],
		table_alias: StringName = &"",
) -> CREWFunctionExpression:
	var parts := PackedStringArray()
	for part in property_path:
		parts.append(String(part))
	return CREWFunctionExpression.new(
		&"resource_property",
		[
			CREWColumnExpression.new(column_name, table_alias),
			CREWLiteralExpression.new(":".join(parts)),
		],
	)


static func literal(value: Variant) -> CREWLiteralExpression:
	return CREWLiteralExpression.new(value)


## Applies a project-registered translation/localization function.
##
## CREW does not call TranslationServer here. The caller chooses the function
## name and registers its resolver in CREWQueryFunctionRegistry.
static func translated(
	value: Variant,
	function_name: StringName = &"crew_translate",
) -> CREWFunctionExpression:
	return scalar(function_name, [_to_expression(value)])


static func and_(left: Variant, right: Variant) -> CREWLogicalExpression:
	return CREWLogicalExpression.new(
		_to_expression(left),
		CREWLogicalExpression.LogicalOperator.AND,
		_to_expression(right),
	)


static func or_(left: Variant, right: Variant) -> CREWLogicalExpression:
	return CREWLogicalExpression.new(
		_to_expression(left),
		CREWLogicalExpression.LogicalOperator.OR,
		_to_expression(right),
	)


static func not_(expression: Variant) -> CREWLogicalExpression:
	return CREWLogicalExpression.new(
		_to_expression(expression),
		CREWLogicalExpression.LogicalOperator.NOT,
	)


static func scalar(function_name: StringName, arguments: Array = []) -> CREWFunctionExpression:
	return CREWFunctionExpression.new(function_name, _to_expression_array(arguments))


static func aggregate(function_name: StringName, arguments: Array = []) -> CREWFunctionExpression:
	return CREWFunctionExpression.new(
		function_name,
		_to_expression_array(arguments),
		true,
	)


static func _to_expression(value: Variant) -> CREWQueryExpression:
	if value is CREWQueryExpression:
		return value
	return literal(value)


static func _to_expression_array(values: Array) -> Array[CREWQueryExpression]:
	var expressions: Array[CREWQueryExpression] = []
	for value in values:
		expressions.append(_to_expression(value))
	return expressions
