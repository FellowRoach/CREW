class_name CREWResourcePolicyIssue
extends RefCounted
## A row/property policy problem presented by a Resource projection.

var row_key: String = ""
var property_name: StringName = &""
var code: StringName = &""
var message: String = ""
var severity: CREWQueryDiagnostic.Severity = CREWQueryDiagnostic.Severity.WARNING


func _init(
		_row_key: String = "",
		_property_name: StringName = &"",
		_code: StringName = &"",
		_message: String = "",
		_severity: CREWQueryDiagnostic.Severity = CREWQueryDiagnostic.Severity.WARNING,
) -> void:
	row_key = _row_key
	property_name = _property_name
	code = _code
	message = _message
	severity = _severity
