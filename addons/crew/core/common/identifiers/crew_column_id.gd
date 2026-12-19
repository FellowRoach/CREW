class_name CREWColumnId
extends RefCounted

var table_id: CREWTableId
var column_name: StringName


func _init(_table: CREWTableId = null, _column: StringName = &"") -> void:
	table_id = _table
	column_name = _column
