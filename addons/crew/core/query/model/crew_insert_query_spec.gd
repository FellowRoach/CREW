class_name CREWInsertQuerySpec
extends CREWQuerySpec

var target: CREWTableReference
var columns: Array[StringName] = []
var rows: Array[CREWInsertRow] = []


func _init() -> void:
	operation = Operation.INSERT


func accept(visitor: CREWQuerySpecVisitor) -> Variant:
	return visitor.visit_insert(self)
