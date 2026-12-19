class_name CREWOrderClause
extends RefCounted

enum SortDirection { ASCENDING, DESCENDING }

var expression: CREWQueryExpression
var direction: SortDirection = SortDirection.ASCENDING


func _init(
		_expression: CREWQueryExpression = null,
		_direction: SortDirection = SortDirection.ASCENDING,
) -> void:
	expression = _expression
	direction = _direction
