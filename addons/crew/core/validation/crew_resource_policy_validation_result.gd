class_name CREWResourcePolicyValidationResult
extends RefCounted
## Structured row-policy feedback for a projected Resource collection.

var issues: Array[CREWResourcePolicyIssue] = []
var notes: PackedStringArray = []
var checked_row_count: int = 0
var is_complete := true


func add_issue(issue: CREWResourcePolicyIssue) -> void:
	if issue != null:
		issues.append(issue)


func add_note(note: String) -> void:
	if not note.is_empty() and not notes.has(note):
		notes.append(note)


func issues_for(row_key: String, property_name: StringName) -> Array[CREWResourcePolicyIssue]:
	var result: Array[CREWResourcePolicyIssue] = []
	for issue in issues:
		if issue.row_key == row_key and issue.property_name == property_name:
			result.append(issue)
	return result


func issues_for_property(property_name: StringName) -> Array[CREWResourcePolicyIssue]:
	var result: Array[CREWResourcePolicyIssue] = []
	for issue in issues:
		if issue.property_name == property_name:
			result.append(issue)
	return result
