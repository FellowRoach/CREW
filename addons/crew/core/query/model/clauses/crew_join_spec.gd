class_name CREWJoinSpec
extends RefCounted

enum JoinType { INNER, LEFT, RIGHT, FULL }

var type: JoinType
var source: CREWQuerySource
var condition: CREWQueryExpression


func _init(
		_type: JoinType = JoinType.INNER,
		_source: CREWQuerySource = null,
		_condition: CREWQueryExpression = null,
) -> void:
	type = _type
	source = _source
	condition = _condition
