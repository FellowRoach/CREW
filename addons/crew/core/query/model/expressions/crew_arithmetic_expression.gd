class_name CREWArithmeticExpression
extends CREWQueryExpression

enum ArithmeticOperator {
	ADD,
	SUBTRACT,
	MULTIPLY,
	DIVIDE,
	MODULO,
}

var left: CREWQueryExpression
var operator: ArithmeticOperator
var right: CREWQueryExpression


func _init(
		_left: CREWQueryExpression = null,
		_operator: ArithmeticOperator = ArithmeticOperator.ADD,
		_right: CREWQueryExpression = null,
) -> void:
	left = _left
	operator = _operator
	right = _right


func accept(visitor: CREWExpressionVisitor) -> Variant:
	return visitor.visit_arithmetic(self)
