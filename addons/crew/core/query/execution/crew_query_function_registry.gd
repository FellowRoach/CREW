class_name CREWQueryFunctionRegistry
extends RefCounted

const FunctionCatalog = preload("res://addons/crew/core/query/model/crew_query_function_catalog.gd")
const FunctionDefinition = preload("res://addons/crew/core/query/model/crew_query_function_definition.gd")

var catalog: FunctionCatalog
var _functions: Dictionary = { }
var _aggregate_functions: Dictionary = { }


func _init(_catalog: FunctionCatalog = null) -> void:
	catalog = _catalog if _catalog != null else FunctionCatalog.new()
	register_function(&"lower", _lower, 1, 1, TYPE_STRING)
	register_function(&"upper", _upper, 1, 1, TYPE_STRING)
	register_function(&"contains", _contains, 2, 2, TYPE_BOOL)
	register_function(&"starts_with", _starts_with, 2, 2, TYPE_BOOL)
	register_function(&"ends_with", _ends_with, 2, 2, TYPE_BOOL)
	register_function(&"length", _length, 1, 1, TYPE_INT)
	register_function(&"abs", _absolute, 1, 1, TYPE_NIL)
	register_function(&"coalesce", _coalesce, 1, -1, TYPE_NIL)
	register_function(&"resource_property", _resource_property, 2, 2, TYPE_NIL)
	register_aggregate_function(&"count", _count, 0, 1, TYPE_INT)
	register_aggregate_function(&"sum", _sum, 1, 1, TYPE_FLOAT)
	register_aggregate_function(&"avg", _average, 1, 1, TYPE_FLOAT)
	register_aggregate_function(&"min", _minimum, 1, 1, TYPE_NIL)
	register_aggregate_function(&"max", _maximum, 1, 1, TYPE_NIL)


func register_function(
		name: StringName,
		function: Callable,
		minimum_arguments: int = 0,
		maximum_arguments: int = -1,
		return_type: Variant.Type = TYPE_NIL,
		aggregate: bool = false,
) -> void:
	var normalized := _normalize(name)
	_functions[normalized] = function
	catalog.register_function(
		FunctionDefinition.new(
			normalized,
			minimum_arguments,
			maximum_arguments,
			return_type,
			aggregate,
		),
	)


func resolve(name: StringName) -> Callable:
	return _functions.get(_normalize(name), Callable())


func register_aggregate_function(
		name: StringName,
		function: Callable,
		minimum_arguments: int,
		maximum_arguments: int,
		return_type: Variant.Type = TYPE_NIL,
) -> void:
	var normalized := _normalize(name)
	_aggregate_functions[normalized] = function
	catalog.register_function(
		FunctionDefinition.new(
			normalized,
			minimum_arguments,
			maximum_arguments,
			return_type,
			true,
		),
	)


func resolve_aggregate(name: StringName) -> Callable:
	return _aggregate_functions.get(_normalize(name), Callable())


func contains(name: StringName) -> bool:
	var normalized := _normalize(name)
	return _functions.has(normalized) or _aggregate_functions.has(normalized)


func _normalize(name: StringName) -> StringName:
	return StringName(String(name).to_lower())


func _lower(arguments: Array) -> Variant:
	var value: Variant = arguments[0]
	return null if value == null else String(value).to_lower()


func _upper(arguments: Array) -> Variant:
	var value: Variant = arguments[0]
	return null if value == null else String(value).to_upper()


func _contains(arguments: Array) -> Variant:
	var value: Variant = arguments[0]
	var needle: Variant = arguments[1]
	if value == null or needle == null:
		return null
	if value is Array:
		for candidate in value as Array:
			if _values_equal(candidate, needle):
				return true
		return false
	if value is Dictionary:
		var dictionary := value as Dictionary
		if dictionary.has(needle):
			return true
		if needle is String or needle is StringName:
			var key_text := String(needle).to_lower()
			for key in dictionary.keys():
				if String(key).to_lower() == key_text:
					return true
		return false
	return String(value).to_lower().contains(String(needle).to_lower())


func _starts_with(arguments: Array) -> Variant:
	var value: Variant = arguments[0]
	var prefix: Variant = arguments[1]
	return null if value == null or prefix == null else String(value).to_lower().begins_with(String(prefix).to_lower())


func _ends_with(arguments: Array) -> Variant:
	var value: Variant = arguments[0]
	var suffix: Variant = arguments[1]
	return null if value == null or suffix == null else String(value).to_lower().ends_with(String(suffix).to_lower())


func _length(arguments: Array) -> Variant:
	var value: Variant = arguments[0]
	if value == null:
		return null
	if value is Array:
		return (value as Array).size()
	if value is Dictionary:
		return (value as Dictionary).size()
	return String(value).length()


func _absolute(arguments: Array) -> Variant:
	var value: Variant = arguments[0]
	return null if value == null else abs(value)


func _coalesce(arguments: Array) -> Variant:
	for value in arguments:
		if value != null:
			return value
	return null


func _resource_property(arguments: Array) -> Variant:
	var current: Variant = arguments[0]
	var serialized_path := String(arguments[1])
	if current == null or serialized_path.is_empty():
		return null
	for segment in serialized_path.split(":"):
		current = _read_segment(current, segment)
		if current == null:
			return null
	return current


func _read_segment(value: Variant, segment: String) -> Variant:
	if value is Dictionary:
		var dictionary := value as Dictionary
		if dictionary.has(segment):
			return dictionary[segment]
		var name := StringName(segment)
		return dictionary.get(name)
	if value is Array:
		if not segment.is_valid_int():
			return null
		var index := int(segment)
		var array := value as Array
		return array[index] if index >= 0 and index < array.size() else null
	if value is Object:
		return (value as Object).get(segment)
	return null


func _values_equal(left: Variant, right: Variant) -> bool:
	if left == right:
		return true
	if (left is String or left is StringName) and (right is String or right is StringName):
		return String(left).to_lower() == String(right).to_lower()
	return false


func _count(values: Array, row_count: int) -> int:
	if values.is_empty():
		return row_count
	var count := 0
	for value in values:
		if value != null:
			count += 1
	return count


func _sum(values: Array, _row_count: int) -> Variant:
	var total: Variant = 0
	var has_value := false
	for value in values:
		if value == null:
			continue
		total += value
		has_value = true
	return total if has_value else null


func _average(values: Array, _row_count: int) -> Variant:
	var total: Variant = 0
	var count := 0
	for value in values:
		if value == null:
			continue
		total += value
		count += 1
	return null if count == 0 else float(total) / float(count)


func _minimum(values: Array, _row_count: int) -> Variant:
	return _extreme(values, true)


func _maximum(values: Array, _row_count: int) -> Variant:
	return _extreme(values, false)


func _extreme(values: Array, minimum: bool) -> Variant:
	var selected: Variant = null
	var has_value := false
	for value in values:
		if value == null:
			continue
		if not has_value:
			selected = value
			has_value = true
		elif (minimum and value < selected) or (not minimum and value > selected):
			selected = value
	return selected
