class_name CREWProjectionQueryResult
extends RefCounted
## Result of a source-independent projection SELECT.

var columns: Array[CREWPropertyDescriptor] = []
var rows: Array[CREWTabularRow] = []
var total_count: int = 0
var diagnostics: CREWDiagnostics = CREWDiagnostics.new()


func is_successful() -> bool:
	return not diagnostics.has_errors()


func first_row() -> CREWTabularRow:
	return rows[0] if not rows.is_empty() else null


func resources() -> Array[Resource]:
	var values: Array[Resource] = []
	for row in rows:
		if row != null and row.source_record != null and row.source_record.resource != null:
			values.append(row.source_record.resource)
	return values
