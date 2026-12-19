class_name CREWWhereExpressionCodeGenerator
extends CREWExpressionVisitor
## Generates a GDScript expression for a canonical WHERE expression.
##
## The output is intended as an editor convenience for copying a condition
## into code. It does not execute or parse code and does not replace the
## canonical expression model.


func generate(expression: CREWQueryExpression) -> String:
	if expression == null:
		return ""
	var generated: Variant = expression.accept(self)
	return String(generated) if generated is String else ""


func visit_column(expression: CREWColumnExpression) -> Variant:
	var code := "CREWExpr.column(%s" % var_to_str(expression.column_name)
	if expression.table_alias != &"":
		code += ", %s" % var_to_str(expression.table_alias)
	return code + ")"


func visit_literal(expression: CREWLiteralExpression) -> Variant:
	return var_to_str(expression.value)


func visit_comparison(expression: CREWComparisonExpression) -> Variant:
	var methods := {
		CREWComparisonExpression.ComparisonOperator.EQUAL: "equals",
		CREWComparisonExpression.ComparisonOperator.NOT_EQUAL: "not_equals",
		CREWComparisonExpression.ComparisonOperator.GREATER_THAN: "greater_than",
		CREWComparisonExpression.ComparisonOperator.LESS_THAN: "less_than",
		CREWComparisonExpression.ComparisonOperator.GREATER_THAN_OR_EQUAL:
			"greater_than_or_equal",
		CREWComparisonExpression.ComparisonOperator.LESS_THAN_OR_EQUAL:
			"less_than_or_equal",
	}
	return _binary_method(
		_generate(expression.left),
		String(methods.get(expression.operator, "equals")),
		_generate(expression.right),
	)


func visit_logical(expression: CREWLogicalExpression) -> Variant:
	if expression.operator == CREWLogicalExpression.LogicalOperator.NOT:
		return "%s.not_()" % _parenthesize(_generate(expression.left))
	var method := (
		"and_"
		if expression.operator == CREWLogicalExpression.LogicalOperator.AND
		else "or_"
	)
	return _binary_method(
		_generate(expression.left),
		method,
		_generate(expression.right),
	)


func visit_arithmetic(expression: CREWArithmeticExpression) -> Variant:
	var methods := {
		CREWArithmeticExpression.ArithmeticOperator.ADD: "add",
		CREWArithmeticExpression.ArithmeticOperator.SUBTRACT: "subtract",
		CREWArithmeticExpression.ArithmeticOperator.MULTIPLY: "multiply",
		CREWArithmeticExpression.ArithmeticOperator.DIVIDE: "divide",
		CREWArithmeticExpression.ArithmeticOperator.MODULO: "modulo",
	}
	return _binary_method(
		_generate(expression.left),
		String(methods.get(expression.operator, "add")),
		_generate(expression.right),
	)


func visit_null_check(expression: CREWNullCheckExpression) -> Variant:
	var method := (
		"is_null"
		if expression.operator == CREWNullCheckExpression.NullCheckOperator.IS_NULL
		else "is_not_null"
	)
	return "%s.%s()" % [_parenthesize(_generate(expression.operand)), method]


func visit_function(expression: CREWFunctionExpression) -> Variant:
	var arguments: Array[String] = []
	for argument in expression.arguments:
		arguments.append(_generate(argument))
	if expression.name in [&"contains", &"starts_with", &"ends_with"] \
			and arguments.size() == 2:
		return _binary_method(arguments[0], String(expression.name), arguments[1])
	if expression.name == &"resource_property" and expression.arguments.size() == 2:
		var column := expression.arguments[0] as CREWColumnExpression
		var path := expression.arguments[1] as CREWLiteralExpression
		if column != null and path != null:
			var path_parts: Array[String] = []
			for part in String(path.value).split(":"):
				path_parts.append(var_to_str(StringName(part)))
			var call := "CREWExpr.resource_property(%s, [%s])" % [
				var_to_str(column.column_name),
				", ".join(path_parts),
			]
			if column.table_alias != &"":
				call = "CREWExpr.resource_property(%s, [%s], %s)" % [
					var_to_str(column.column_name),
					", ".join(path_parts),
					var_to_str(column.table_alias),
				]
			return call
	var factory := "CREWExpr.aggregate" if expression.aggregate else "CREWExpr.scalar"
	return "%s(%s, [%s])" % [
		factory,
		var_to_str(expression.name),
		", ".join(arguments),
	]


func _generate(expression: CREWQueryExpression) -> String:
	return generate(expression)


func _binary_method(left: String, method: String, right: String) -> String:
	return "%s.%s(%s)" % [_parenthesize(left), method, right]


func _parenthesize(expression: String) -> String:
	if expression.begins_with("CREWExpr.") or expression.begins_with("&"):
		return expression
	return "(%s)" % expression
