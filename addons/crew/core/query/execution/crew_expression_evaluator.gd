class_name CREWExpressionEvaluator
extends RefCounted

var function_registry: CREWQueryFunctionRegistry


func _init(_function_registry: CREWQueryFunctionRegistry = null) -> void:
	function_registry = _function_registry


func evaluate(expression: CREWQueryExpression, row_context: CREWRowRecord) -> Variant:
	if expression == null:
		return null
	if expression is CREWLiteralExpression:
		return (expression as CREWLiteralExpression).value
	if expression is CREWColumnExpression:
		if row_context == null:
			return null
		return row_context.get_value((expression as CREWColumnExpression).column_name)
	if expression is CREWComparisonExpression:
		return _evaluate_comparison(expression as CREWComparisonExpression, row_context)
	if expression is CREWLogicalExpression:
		return _evaluate_logical(expression as CREWLogicalExpression, row_context)
	if expression is CREWArithmeticExpression:
		return _evaluate_arithmetic(expression as CREWArithmeticExpression, row_context)
	if expression is CREWNullCheckExpression:
		return _evaluate_null_check(expression as CREWNullCheckExpression, row_context)
	if expression is CREWFunctionExpression:
		return _evaluate_function(expression as CREWFunctionExpression, row_context)
	return null


func _evaluate_comparison(expression: CREWComparisonExpression, row: CREWRowRecord) -> Variant:
	var left: Variant = evaluate(expression.left, row)
	var right: Variant = evaluate(expression.right, row)
	if left == null or right == null:
		return null
	match expression.operator:
		CREWComparisonExpression.ComparisonOperator.EQUAL:
			return left == right
		CREWComparisonExpression.ComparisonOperator.NOT_EQUAL:
			return left != right
		CREWComparisonExpression.ComparisonOperator.GREATER_THAN:
			return left > right
		CREWComparisonExpression.ComparisonOperator.LESS_THAN:
			return left < right
		CREWComparisonExpression.ComparisonOperator.GREATER_THAN_OR_EQUAL:
			return left >= right
		CREWComparisonExpression.ComparisonOperator.LESS_THAN_OR_EQUAL:
			return left <= right
	return false


func _evaluate_logical(expression: CREWLogicalExpression, row: CREWRowRecord) -> Variant:
	var left: Variant = evaluate(expression.left, row)
	match expression.operator:
		CREWLogicalExpression.LogicalOperator.AND:
			var right: Variant = evaluate(expression.right, row)
			if left == false or right == false:
				return false
			if left == null or right == null:
				return null
			return true
		CREWLogicalExpression.LogicalOperator.OR:
			var right: Variant = evaluate(expression.right, row)
			if left == true or right == true:
				return true
			if left == null or right == null:
				return null
			return false
		CREWLogicalExpression.LogicalOperator.NOT:
			return null if left == null else not bool(left)
	return false


func _evaluate_arithmetic(expression: CREWArithmeticExpression, row: CREWRowRecord) -> Variant:
	var left: Variant = evaluate(expression.left, row)
	var right: Variant = evaluate(expression.right, row)
	if left == null or right == null:
		return null
	match expression.operator:
		CREWArithmeticExpression.ArithmeticOperator.ADD:
			return left + right
		CREWArithmeticExpression.ArithmeticOperator.SUBTRACT:
			return left - right
		CREWArithmeticExpression.ArithmeticOperator.MULTIPLY:
			return left * right
		CREWArithmeticExpression.ArithmeticOperator.DIVIDE:
			return null if right == 0 else float(left) / float(right)
		CREWArithmeticExpression.ArithmeticOperator.MODULO:
			return null if right == 0 else left % right
	return null


func _evaluate_null_check(expression: CREWNullCheckExpression, row: CREWRowRecord) -> bool:
	var is_null := evaluate(expression.operand, row) == null
	if expression.operator == CREWNullCheckExpression.NullCheckOperator.IS_NOT_NULL:
		return not is_null
	return is_null


func _evaluate_function(expression: CREWFunctionExpression, row: CREWRowRecord) -> Variant:
	if expression.aggregate:
		return null if row == null else row.get_aggregate_value(expression)
	if function_registry == null:
		return null
	var function := function_registry.resolve(expression.name)
	if not function.is_valid():
		return null
	var values: Array = []
	for argument in expression.arguments:
		values.append(evaluate(argument, row))
	return function.call(values)
