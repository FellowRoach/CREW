class_name CREWMetadataValidationResult
extends RefCounted
## Structured validation for typed metadata supplied by a Resource definition.

var diagnostics: CREWDiagnostics = CREWDiagnostics.new()
var identity_property_name: StringName = &""


## Adds an error diagnostic related to metadata validation.
func add_error(code: StringName, message: String, related_object: Variant = null) -> void:
	diagnostics.add(
		CREWQueryDiagnostic.new(
			code,
			message,
			CREWQueryDiagnostic.Severity.ERROR,
			null,
			related_object,
		),
	)


## Adds a warning diagnostic related to metadata validation.
func add_warning(code: StringName, message: String, related_object: Variant = null) -> void:
	diagnostics.add(
		CREWQueryDiagnostic.new(
			code,
			message,
			CREWQueryDiagnostic.Severity.WARNING,
			null,
			related_object,
		),
	)


## Returns whether validation produced no errors.
func is_successful() -> bool:
	return not diagnostics.has_errors()


## Returns whether validation produced at least one error.
func has_errors() -> bool:
	return diagnostics.has_errors()
