class_name CREWColumnAssignment
extends RefCounted

var column: StringName
var expression: CREWQueryExpression


func _init(
		_column: StringName = &"",
		_expression: CREWQueryExpression = null,
) -> void:
	column = _column
	expression = _expression
