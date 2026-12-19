class_name CREWProjectionQueryService
extends RefCounted
## Lightweight SELECT ergonomics over any generated tabular projection.

func select(
		projection: CREWTabularProjection,
		selected_columns: Array[StringName] = [],
		predicate: Callable = Callable(),
		order_by: StringName = &"",
		descending: bool = false,
		limit: int = -1,
		offset: int = 0,
) -> CREWProjectionQueryResult:
	var result := CREWProjectionQueryResult.new()
	if projection == null:
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_PROJECTION_REQUIRED",
				"A tabular projection is required for SELECT.",
			)
		)
		return result
	if selected_columns.is_empty():
		result.columns = projection.columns.duplicate()
	else:
		for property_name in selected_columns:
			var column := projection.column(property_name)
			if column == null:
				result.diagnostics.add(
					CREWQueryDiagnostic.new(
						&"CREW_PROJECTION_UNKNOWN_COLUMN",
						"Projection '%s' has no column '%s'." % [projection.projection_id, property_name],
					)
				)
			else:
				result.columns.append(column)
	if result.diagnostics.has_errors():
		return result

	var filtered: Array[CREWTabularRow] = []
	for row in projection.rows:
		if predicate.is_valid() and not bool(predicate.call(row)):
			continue
		filtered.append(row)
	result.total_count = filtered.size()
	if order_by != &"":
		var order_column := projection.column(order_by)
		if order_column == null:
			result.diagnostics.add(
				CREWQueryDiagnostic.new(
					&"CREW_PROJECTION_UNKNOWN_ORDER_COLUMN",
					"Projection '%s' has no order column '%s'." % [projection.projection_id, order_by],
				)
			)
			return result
		filtered.sort_custom(
			func(a: CREWTabularRow, b: CREWTabularRow) -> bool:
				var left: Variant = a.get_value(order_by)
				var right: Variant = b.get_value(order_by)
				var before := _less_than(left, right)
				return not before if descending else before
		)
	var start := maxi(offset, 0)
	var end := filtered.size() if limit < 0 else mini(start + limit, filtered.size())
	for index in range(start, end):
		result.rows.append(filtered[index])
	return result


func _less_than(left: Variant, right: Variant) -> bool:
	if left == right:
		return false
	if left == null:
		return true
	if right == null:
		return false
	return str(left) < str(right) if typeof(left) != typeof(right) else left < right
