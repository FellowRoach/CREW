class_name CREWLiteralExpression
extends CREWQueryExpression

var value: Variant


func _init(_value: Variant = null) -> void:
	value = _value


func accept(visitor: CREWExpressionVisitor) -> Variant:
	return visitor.visit_literal(self)
