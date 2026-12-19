class_name CREWComparisonExpression
extends CREWQueryExpression

enum ComparisonOperator {
	EQUAL,
	NOT_EQUAL,
	GREATER_THAN,
	LESS_THAN,
	GREATER_THAN_OR_EQUAL,
	LESS_THAN_OR_EQUAL,
}

var left: CREWQueryExpression
var operator: ComparisonOperator
var right: CREWQueryExpression


func _init(
		_left: CREWQueryExpression = null,
		_operator: ComparisonOperator = ComparisonOperator.EQUAL,
		_right: CREWQueryExpression = null,
) -> void:
	left = _left
	operator = _operator
	right = _right


func accept(visitor: CREWExpressionVisitor) -> Variant:
	return visitor.visit_comparison(self)
