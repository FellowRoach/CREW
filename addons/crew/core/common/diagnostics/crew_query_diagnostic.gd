class_name CREWQueryDiagnostic
extends RefCounted

enum Severity { INFO, WARNING, ERROR }

var code: StringName
var severity: Severity = Severity.ERROR
var message: String = ""
var source_span: CREWSourceSpan
var related_object: Variant


func _init(
		_code: StringName = &"",
		_message: String = "",
		_severity: Severity = Severity.ERROR,
		_source_span: CREWSourceSpan = null,
		_related_object: Variant = null,
) -> void:
	code = _code
	message = _message
	severity = _severity
	source_span = _source_span
	related_object = _related_object
