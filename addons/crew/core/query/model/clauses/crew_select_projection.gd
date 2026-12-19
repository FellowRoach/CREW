class_name CREWSelectProjection
extends RefCounted

var expression: CREWQueryExpression
var alias: StringName


func _init(
		_expression: CREWQueryExpression = null,
		_alias: StringName = &"",
) -> void:
	expression = _expression
	alias = _alias
