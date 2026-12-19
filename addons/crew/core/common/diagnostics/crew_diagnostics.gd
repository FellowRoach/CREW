class_name CREWDiagnostics
extends RefCounted

var entries: Array[CREWQueryDiagnostic] = []


func add(diagnostic: CREWQueryDiagnostic) -> CREWDiagnostics:
	if diagnostic != null:
		entries.append(diagnostic)
	return self


func merge(other: CREWDiagnostics) -> CREWDiagnostics:
	if other != null:
		entries.append_array(other.entries)
	return self


func add_error(
		code: StringName,
		message: String,
		related_object: Variant = null,
) -> CREWDiagnostics:
	return add(CREWQueryDiagnostic.new(
		code,
		message,
		CREWQueryDiagnostic.Severity.ERROR,
		null,
		related_object,
	))


func add_warning(
		code: StringName,
		message: String,
		related_object: Variant = null,
) -> CREWDiagnostics:
	return add(CREWQueryDiagnostic.new(
		code,
		message,
		CREWQueryDiagnostic.Severity.WARNING,
		null,
		related_object,
	))


func add_info(
		code: StringName,
		message: String,
		related_object: Variant = null,
) -> CREWDiagnostics:
	return add(CREWQueryDiagnostic.new(
		code,
		message,
		CREWQueryDiagnostic.Severity.INFO,
		null,
		related_object,
	))


func has_errors() -> bool:
	for diagnostic in entries:
		if diagnostic.severity == CREWQueryDiagnostic.Severity.ERROR:
			return true
	return false


func has_warnings() -> bool:
	for diagnostic in entries:
		if diagnostic.severity == CREWQueryDiagnostic.Severity.WARNING:
			return true
	return false


func error_count() -> int:
	return _count_severity(CREWQueryDiagnostic.Severity.ERROR)


func warning_count() -> int:
	return _count_severity(CREWQueryDiagnostic.Severity.WARNING)


func first_error() -> CREWQueryDiagnostic:
	return first(CREWQueryDiagnostic.Severity.ERROR)


func first(severity: CREWQueryDiagnostic.Severity) -> CREWQueryDiagnostic:
	for diagnostic in entries:
		if diagnostic.severity == severity:
			return diagnostic
	return null


func is_successful() -> bool:
	return not has_errors()


func is_empty() -> bool:
	return entries.is_empty()


func size() -> int:
	return entries.size()


func duplicate() -> CREWDiagnostics:
	var copy := CREWDiagnostics.new()
	copy.entries = entries.duplicate()
	return copy


func print_to_debug(
		minimum_severity: CREWQueryDiagnostic.Severity = CREWQueryDiagnostic.Severity.ERROR,
) -> void:
	for diagnostic in entries:
		if diagnostic.severity >= minimum_severity:
			print_debug("[%s] %s" % [diagnostic.code, diagnostic.message])


func _count_severity(severity: CREWQueryDiagnostic.Severity) -> int:
	var count := 0
	for diagnostic in entries:
		if diagnostic.severity == severity:
			count += 1
	return count
