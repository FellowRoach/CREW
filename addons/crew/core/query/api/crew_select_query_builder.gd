class_name CREWSelectQueryBuilder
extends RefCounted

var _built: bool = false
var _database_name: StringName
var _source: CREWQuerySource
var _projections: Array[CREWSelectProjection] = []
var _joins: Array[CREWJoinSpec] = []
var _predicate: CREWQueryExpression
var _grouping: Array[CREWQueryExpression] = []
var _having: CREWQueryExpression
var _ordering: Array[CREWOrderClause] = []
var _limit: int = -1
var _offset: int = 0
var _distinct: bool = false


func _init(
		database_name: StringName = &"",
		table_name: StringName = &"",
) -> void:
	_database_name = database_name
	if table_name != &"":
		_source = CREWTableReference.new(table_name, _database_name)


func from_table(table_name: StringName, alias: StringName = &"") -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_source = CREWTableReference.new(table_name, _database_name, alias)
	return self


func where(expression: CREWQueryExpression) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_predicate = expression
	return self


func columns(column_names: Array[StringName]) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_projections.clear()
	for column_name in column_names:
		_projections.append(
			CREWSelectProjection.new(CREWColumnExpression.new(column_name)),
		)
	return self


func column(
		column_name: StringName,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return project(CREWColumnExpression.new(column_name), alias)


func project(
		expression: CREWQueryExpression,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_projections.append(CREWSelectProjection.new(expression, alias))
	return self


func join(join_spec: CREWJoinSpec) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_joins.append(join_spec)
	return self


func join_table(
		table_name: StringName,
		condition: CREWQueryExpression,
		alias: StringName = &"",
		type: CREWJoinSpec.JoinType = CREWJoinSpec.JoinType.INNER,
) -> CREWSelectQueryBuilder:
	return join(
		CREWJoinSpec.new(
			type,
			CREWTableReference.new(table_name, _database_name, alias),
			condition,
		),
	)


func inner_join(
		table_name: StringName,
		condition: CREWQueryExpression,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return join_table(table_name, condition, alias, CREWJoinSpec.JoinType.INNER)


func left_join(
		table_name: StringName,
		condition: CREWQueryExpression,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return join_table(table_name, condition, alias, CREWJoinSpec.JoinType.LEFT)


func group_by(expression: CREWQueryExpression) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_grouping.append(expression)
	return self


func group_by_column(
		column_name: StringName,
		table_alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return group_by(CREWColumnExpression.new(column_name, table_alias))


func having(expression: CREWQueryExpression) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_having = expression
	return self


func aggregate(
		function_name: StringName,
		arguments: Array[CREWQueryExpression] = [],
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return project(CREWFunctionExpression.new(function_name, arguments, true), alias)


func count(
		expression: CREWQueryExpression = null,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	var arguments: Array[CREWQueryExpression] = []
	if expression != null:
		arguments.append(expression)
	return aggregate(&"count", arguments, alias)


func sum(
		expression: CREWQueryExpression,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return aggregate(&"sum", [expression], alias)


func average(
		expression: CREWQueryExpression,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return aggregate(&"avg", [expression], alias)


func minimum(
		expression: CREWQueryExpression,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return aggregate(&"min", [expression], alias)


func maximum(
		expression: CREWQueryExpression,
		alias: StringName = &"",
) -> CREWSelectQueryBuilder:
	return aggregate(&"max", [expression], alias)


func order_by(clause: CREWOrderClause) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_ordering.append(clause)
	return self


func order_by_column(
		column_name: StringName,
		direction: CREWOrderClause.SortDirection = CREWOrderClause.SortDirection.ASCENDING,
) -> CREWSelectQueryBuilder:
	return order_by(
		CREWOrderClause.new(CREWColumnExpression.new(column_name), direction),
	)


func distinct() -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_distinct = true
	return self


func limit(value: int) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_limit = value
	return self


func offset(value: int) -> CREWSelectQueryBuilder:
	_ensure_mutable()
	_offset = value
	return self


func build() -> CREWSelectQuerySpec:
	_ensure_mutable()
	_built = true
	var spec := CREWSelectQuerySpec.new()
	spec.source = _source
	spec.projections = _projections.duplicate()
	spec.joins = _joins.duplicate()
	spec.predicate = _predicate
	spec.grouping = _grouping.duplicate()
	spec.having = _having
	spec.ordering = _ordering.duplicate()
	spec.limit = _limit
	spec.offset = _offset
	spec.distinct = _distinct
	return spec


func _ensure_mutable() -> void:
	assert(not _built, "Select query builder cannot be modified after build().")
