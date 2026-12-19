class_name CREWResourceMutationTicket
extends RefCounted
## One-use, source-bound authoring operation.

enum Operation {
	CREATE,
	DUPLICATE,
	UPDATE,
	MOVE,
	DELETE,
}

var operation: Operation = Operation.UPDATE
var source_id: StringName = &""
var locator: String = ""
var target_locator: String = ""
var expected_revision: String = ""
var property_name: StringName = &""
var value: Variant
var definition_script: Script
var values: Dictionary = {}
var candidate_resource: Resource
var _consumed := false


func is_consumed() -> bool:
	return _consumed


func consume() -> bool:
	if _consumed:
		return false
	_consumed = true
	return true
