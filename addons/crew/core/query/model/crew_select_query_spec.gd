class_name CREWSelectQuerySpec
extends CREWQuerySpec

var source: CREWQuerySource
var projections: Array[CREWSelectProjection] = []
var joins: Array[CREWJoinSpec] = []
var predicate: CREWQueryExpression
var grouping: Array[CREWQueryExpression] = []
var having: CREWQueryExpression
var ordering: Array[CREWOrderClause] = []
var limit: int = -1
var offset: int = 0
var distinct: bool = false


func _init() -> void:
	operation = Operation.SELECT


func accept(visitor: CREWQuerySpecVisitor) -> Variant:
	return visitor.visit_select(self)
