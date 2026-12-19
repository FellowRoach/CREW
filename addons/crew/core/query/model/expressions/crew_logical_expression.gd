class_name CREWLogicalExpression
extends CREWQueryExpression

enum LogicalOperator { AND, OR, NOT }

var left: CREWQueryExpression
var operator: LogicalOperator
var right: CREWQueryExpression


func _init(
		_left: CREWQueryExpression = null,
		_operator: LogicalOperator = LogicalOperator.AND,
		_right: CREWQueryExpression = null,
) -> void:
	left = _left
	operator = _operator
	right = _right


func accept(visitor: CREWExpressionVisitor) -> Variant:
	return visitor.visit_logical(self)
