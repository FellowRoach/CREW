class_name CREWConfigurationValidationResult
extends RefCounted
## Actionable feature configuration diagnostics.

var diagnostics: CREWDiagnostics = CREWDiagnostics.new()
var ordered_features: Array[StringName] = []


func is_successful() -> bool:
	return not diagnostics.has_errors()

