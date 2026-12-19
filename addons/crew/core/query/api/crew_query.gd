class_name CREWQuery
extends RefCounted

var _database_name: StringName
var _table_name: StringName


func _init(database_name: StringName = &"") -> void:
	_database_name = database_name


func table(table_name: StringName) -> CREWQuery:
	_table_name = table_name
	return self


func select() -> CREWSelectQueryBuilder:
	return CREWSelectQueryBuilder.new(_database_name, _table_name)


func insert() -> CREWInsertQueryBuilder:
	return CREWInsertQueryBuilder.new(_database_name, _table_name)


func update() -> CREWUpdateQueryBuilder:
	return CREWUpdateQueryBuilder.new(_database_name, _table_name)


func delete() -> CREWDeleteQueryBuilder:
	return CREWDeleteQueryBuilder.new(_database_name, _table_name)
