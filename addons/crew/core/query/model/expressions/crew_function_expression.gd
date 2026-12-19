class_name CREWFunctionExpression
extends CREWQueryExpression

var name: StringName
var arguments: Array[CREWQueryExpression] = []
var aggregate: bool = false
var resolved_return_type: Variant.Type = TYPE_NIL


func _init(
		_name: StringName = &"",
		_arguments: Array[CREWQueryExpression] = [],
		_aggregate: bool = false,
		_return_type: Variant.Type = TYPE_NIL,
) -> void:
	name = _name
	for argument in _arguments:
		assert(argument is CREWQueryExpression, "Function arguments must be query expressions.")
		arguments.append(argument)
	aggregate = _aggregate
	resolved_return_type = _return_type


func accept(visitor: CREWExpressionVisitor) -> Variant:
	return visitor.visit_function(self)
