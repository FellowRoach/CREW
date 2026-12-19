class_name CREWNullCheckExpression
extends CREWQueryExpression

enum NullCheckOperator {
	IS_NULL,
	IS_NOT_NULL,
}

var operand: CREWQueryExpression
var operator: NullCheckOperator


func _init(
		_operand: CREWQueryExpression = null,
		_operator: NullCheckOperator = NullCheckOperator.IS_NULL,
) -> void:
	operand = _operand
	operator = _operator


func accept(visitor: CREWExpressionVisitor) -> Variant:
	return visitor.visit_null_check(self)
