class_name CREWOperationResult
extends RefCounted

var value: Variant
var diagnostics := CREWDiagnostics.new()


func is_successful() -> bool:
	return diagnostics.is_successful()


func get_value() -> Variant:
	return value


func add_diagnostic(diagnostic: CREWQueryDiagnostic) -> void:
	diagnostics.add(diagnostic)


func add_diagnostics(other: CREWDiagnostics) -> CREWOperationResult:
	diagnostics.merge(other)
	return self
