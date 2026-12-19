class_name CREWDeleteQuerySpec
extends CREWQuerySpec

var target: CREWTableReference
var predicate: CREWQueryExpression


func _init() -> void:
	operation = Operation.DELETE


func accept(visitor: CREWQuerySpecVisitor) -> Variant:
	return visitor.visit_delete(self)
