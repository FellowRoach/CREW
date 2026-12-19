class_name CREWColumnExpression
extends CREWQueryExpression

var table_alias: StringName
var column_name: StringName


func _init(_column: StringName = &"", _alias: StringName = &"") -> void:
	column_name = _column
	table_alias = _alias


func accept(visitor: CREWExpressionVisitor) -> Variant:
	return visitor.visit_column(self)
