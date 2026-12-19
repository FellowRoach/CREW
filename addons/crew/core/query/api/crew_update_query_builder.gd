class_name CREWUpdateQueryBuilder
extends RefCounted

var _built: bool = false
var _database_name: StringName
var _table_name: StringName
var _assignments: Array[CREWColumnAssignment] = []
var _predicate: CREWQueryExpression


func _init(
		database_name: StringName = &"",
		table_name: StringName = &"",
) -> void:
	_database_name = database_name
	_table_name = table_name


func table(table_name: StringName) -> CREWUpdateQueryBuilder:
	_ensure_mutable()
	_table_name = table_name
	return self


func set_value(column_name: StringName, value: Variant) -> CREWUpdateQueryBuilder:
	return set_expression(column_name, CREWLiteralExpression.new(value))


func set_expression(
		column_name: StringName,
		expression: CREWQueryExpression,
) -> CREWUpdateQueryBuilder:
	_ensure_mutable()
	_assignments.append(CREWColumnAssignment.new(column_name, expression))
	return self


func where(expression: CREWQueryExpression) -> CREWUpdateQueryBuilder:
	_ensure_mutable()
	_predicate = expression
	return self


func build() -> CREWUpdateQuerySpec:
	_ensure_mutable()
	_built = true
	var spec := CREWUpdateQuerySpec.new()
	spec.target = CREWTableReference.new(_table_name, _database_name)
	spec.assignments = _assignments.duplicate()
	spec.predicate = _predicate
	return spec


func _ensure_mutable() -> void:
	assert(not _built, "Update query builder cannot be modified after build().")
