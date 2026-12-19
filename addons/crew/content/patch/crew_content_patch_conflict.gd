class_name CREWContentPatchConflict
extends RefCounted
## Structured explanation for one skipped or rejected package operation.

var package_id: StringName = &""
var patch_index: int = -1
var operation_index: int = -1
var target: CREWContentPatchTarget
var path: String = ""
var code: StringName = &""
var message: String = ""


func _init(
		_package_id: StringName = &"",
		_patch_index: int = -1,
		_operation_index: int = -1,
		_target: CREWContentPatchTarget = null,
		_path: String = "",
		_code: StringName = &"",
		_message: String = "",
) -> void:
	package_id = _package_id
	patch_index = _patch_index
	operation_index = _operation_index
	target = _target
	path = _path
	code = _code
	message = _message
