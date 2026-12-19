class_name CREWResourceCollectionColumn
extends RefCounted
## Fluent predicate entry point for one Resource collection property.
##
## The helper keeps query construction on the collection, so a comparison can
## be followed directly by paging, projection, or execution methods.

var _collection: CREWResourceCollection
var _expression: CREWQueryExpression


func _init(
		collection: CREWResourceCollection,
		expression: CREWQueryExpression,
) -> void:
	_collection = collection
	_expression = expression


func equals(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.equals(value))


func not_equals(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.not_equals(value))


func greater_than(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.greater_than(value))


func less_than(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.less_than(value))


func greater_than_or_equal(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.greater_than_or_equal(value))


func less_than_or_equal(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.less_than_or_equal(value))


func contains(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.contains(value))


func starts_with(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.starts_with(value))


func ends_with(value: Variant) -> CREWResourceCollection:
	return _collection.where(_expression.ends_with(value))


func is_null() -> CREWResourceCollection:
	return _collection.where(_expression.is_null())


func is_not_null() -> CREWResourceCollection:
	return _collection.where(_expression.is_not_null())
