class_name CREWUpdateQuerySpec
extends CREWQuerySpec

var target: CREWTableReference
var assignments: Array[CREWColumnAssignment] = []
var predicate: CREWQueryExpression


func _init() -> void:
	operation = Operation.UPDATE


func accept(visitor: CREWQuerySpecVisitor) -> Variant:
	return visitor.visit_update(self)
