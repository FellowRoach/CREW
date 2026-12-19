class_name CREWExpressionVisitor
extends RefCounted

func visit_column(expression: CREWColumnExpression) -> Variant:
	return null


func visit_literal(expression: CREWLiteralExpression) -> Variant:
	return null


func visit_comparison(expression: CREWComparisonExpression) -> Variant:
	return null


func visit_logical(expression: CREWLogicalExpression) -> Variant:
	return null


func visit_arithmetic(expression: CREWArithmeticExpression) -> Variant:
	return null


func visit_null_check(expression: CREWNullCheckExpression) -> Variant:
	return null


func visit_function(expression: CREWFunctionExpression) -> Variant:
	return null
