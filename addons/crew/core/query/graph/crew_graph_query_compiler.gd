class_name CREWGraphQueryCompiler
extends RefCounted

func compile(graph: CREWQueryGraph) -> CREWQueryCompilationResult:
	var result := CREWQueryCompilationResult.new()
	if graph == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_QUERY_GRAPH_REQUIRED",
				"A query graph is required for compilation.",
			),
		)
		return result
	var validation := graph.validate_structure()
	result.diagnostics.merge(validation.diagnostics)
	if not validation.is_successful():
		return result
	var node: Variant = graph.nodes[0]
	if node is CREWQueryGraphSelectNode:
		result.query = _compile_select(node as CREWQueryGraphSelectNode)
	elif node is CREWQueryGraphInsertNode:
		result.query = _compile_insert(node as CREWQueryGraphInsertNode)
	elif node is CREWQueryGraphUpdateNode:
		result.query = _compile_update(node as CREWQueryGraphUpdateNode)
	elif node is CREWQueryGraphDeleteNode:
		result.query = _compile_delete(node as CREWQueryGraphDeleteNode)
	result.value = result.query
	return result


func _compile_select(select_node: CREWQueryGraphSelectNode) -> CREWSelectQuerySpec:
	var builder := CREWSelectQueryBuilder.new(
		select_node.database_name,
		select_node.table_name,
	)
	if not select_node.include_all_columns:
		builder.columns(select_node.projections)
	if select_node.predicate != null:
		builder.where(select_node.predicate)
	return builder.build()


func _compile_insert(insert_node: CREWQueryGraphInsertNode) -> CREWInsertQuerySpec:
	var row: Dictionary = { }
	for index in range(insert_node.columns.size()):
		row[insert_node.columns[index]] = insert_node.values[index]
	return CREWInsertQueryBuilder.new(
		insert_node.database_name,
		insert_node.table_name,
	).values(row).build()


func _compile_update(update_node: CREWQueryGraphUpdateNode) -> CREWUpdateQuerySpec:
	var builder := CREWUpdateQueryBuilder.new(
		update_node.database_name,
		update_node.table_name,
	)
	for assignment in update_node.assignments:
		builder.set_expression(assignment.column, assignment.expression)
	if update_node.predicate != null:
		builder.where(update_node.predicate)
	return builder.build()


func _compile_delete(delete_node: CREWQueryGraphDeleteNode) -> CREWDeleteQuerySpec:
	var builder := CREWDeleteQueryBuilder.new(
		delete_node.database_name,
		delete_node.table_name,
	)
	if delete_node.predicate != null:
		builder.where(delete_node.predicate)
	return builder.build()
