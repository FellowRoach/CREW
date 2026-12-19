class_name CREWResourceMutationPreview
extends RefCounted
## Structured preview returned before a Resource write.

var ticket: CREWResourceMutationTicket
var summary: String = ""
var destructive: bool = false
var diagnostics: CREWDiagnostics = CREWDiagnostics.new()


func is_successful() -> bool:
	return ticket != null and not diagnostics.has_errors()

