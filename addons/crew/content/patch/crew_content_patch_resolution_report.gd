class_name CREWContentPatchResolutionReport
extends RefCounted
## Non-diagnostic summary of one package resolution attempt.

var ordered_package_ids: PackedStringArray = PackedStringArray()
var applied_operation_count: int = 0
var conflicts: Array[CREWContentPatchConflict] = []


func add_conflict(conflict: CREWContentPatchConflict) -> void:
	if conflict != null:
		conflicts.append(conflict)


func has_conflicts() -> bool:
	return not conflicts.is_empty()
