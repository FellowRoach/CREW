class_name CREWResourceCollection
extends RefCounted
## Fluent read facade over a type-bound Resource source.
##
## The collection owns query intent only. Discovery, reflection, projection,
## and execution remain injected services, so the same facade can be used by a
## game, the editor, or another source adapter without a database or autoload.

var _source: CREWDefinitionSource
var _resource_script: Script
var _reflector: CREWResourceReflector
var _projection_service: CREWResourceProjectionService
var _query_service: CREWProjectionQueryService
var _function_registry: CREWQueryFunctionRegistry
var _expression_evaluator: CREWExpressionEvaluator
var _predicate: CREWQueryExpression
var _selected_columns: Array[StringName] = []
var _order_property: StringName = &""
var _descending := false
var _limit := -1
var _offset := 0
var _pending_diagnostics := CREWDiagnostics.new()
var _loading_policy: CREWResourceLoadingPolicy


func _init(
		resource_source: CREWDefinitionSource,
		resource_script: Script,
		resource_reflector: CREWResourceReflector = null,
		resource_projection_service: CREWResourceProjectionService = null,
		projection_query_service: CREWProjectionQueryService = null,
		function_registry: CREWQueryFunctionRegistry = null,
		loading_policy: CREWResourceLoadingPolicy = null,
) -> void:
	_source = resource_source
	_resource_script = resource_script
	_reflector = resource_reflector if resource_reflector != null else CREWResourceReflector.new()
	_projection_service = (
		resource_projection_service
		if resource_projection_service != null
		else CREWResourceProjectionService.new(_reflector)
	)
	_query_service = (
		projection_query_service
		if projection_query_service != null
		else CREWProjectionQueryService.new()
	)
	_function_registry = function_registry if function_registry != null else CREWQueryFunctionRegistry.new()
	_expression_evaluator = CREWExpressionEvaluator.new(_function_registry)
	_loading_policy = (
		loading_policy
		if loading_policy != null
		else CREWResourceLoadingPolicy.auto()
	)


func where(expression: CREWQueryExpression) -> CREWResourceCollection:
	var next := _copy()
	if expression == null:
		return next
	next._predicate = (
		expression
		if _predicate == null
		else _predicate.and_(expression)
	)
	return next


func where_column(property_name: StringName) -> CREWResourceCollectionColumn:
	## Starts a fluent predicate for one top-level Resource property.
	return CREWResourceCollectionColumn.new(self, CREWExpr.column(property_name))


func where_property(
		property_name: StringName,
		property_path: Array[StringName],
) -> CREWResourceCollectionColumn:
	## Starts a fluent predicate for a nested Resource property.
	return CREWResourceCollectionColumn.new(
		self,
		CREWExpr.resource_property(property_name, property_path),
	)


func where_localized(
		property_name: StringName,
		text: String,
		translator_function: StringName = &"crew_translate",
) -> CREWResourceCollection:
	var next := _copy()
	if not _function_registry.contains(translator_function):
		next._pending_diagnostics.add_error(
			&"CREW_RESOURCE_COLLECTION_TRANSLATOR_REQUIRED",
			"Localized filtering requires a registered '%s' function." % translator_function,
		)
		return next
	return next.where(
		CREWExpr.translated(
			CREWExpr.column(property_name),
			translator_function,
		).contains(text)
	)


func project(columns: Array[StringName]) -> CREWResourceCollection:
	var next := _copy()
	next._selected_columns = columns.duplicate()
	return next


func order_by(property_name: StringName, descending: bool = false) -> CREWResourceCollection:
	var next := _copy()
	next._order_property = property_name
	next._descending = descending
	return next


func page(page_index: int, page_size: int = 25) -> CREWResourceCollection:
	var next := _copy()
	next._limit = maxi(page_size, 1)
	next._offset = maxi(page_index, 0) * next._limit
	return next


func limit(row_limit: int) -> CREWResourceCollection:
	var next := _copy()
	next._limit = row_limit
	return next


func offset(row_offset: int) -> CREWResourceCollection:
	var next := _copy()
	next._offset = maxi(row_offset, 0)
	return next


func with_loading_policy(policy: CREWResourceLoadingPolicy) -> CREWResourceCollection:
	## Overrides source loading for this collection without changing the query.
	var next := _copy()
	next._loading_policy = (
		policy
		if policy != null
		else CREWResourceLoadingPolicy.auto()
	)
	return next


func all() -> CREWProjectionQueryResult:
	return execute()


func first() -> CREWProjectionQueryResult:
	return limit(1).execute()


func find_by_id(identity_value: Variant) -> CREWProjectionQueryResult:
	## Finds rows by the explicit identity metadata of this Resource type.
	##
	## Resource sources use their cached identity lookup; other sources retain
	## the normal expression path. Identity is not implicitly unique, so a
	## non-unique declaration may return more than one row.
	var result := CREWProjectionQueryResult.new()
	result.diagnostics.merge(_pending_diagnostics)
	if _resource_script == null:
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_COLLECTION_SCRIPT_REQUIRED",
				"A Resource collection requires a Resource script.",
			)
		)
		return result
	var reflected := _reflector.reflect(_resource_script)
	result.diagnostics.merge(reflected.diagnostics)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if descriptor == null or not descriptor.has_explicit_identity():
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_COLLECTION_IDENTITY_REQUIRED",
				"find_by_id() requires explicit identity metadata on the Resource type.",
			)
		)
		return result
	if _source is CREWResourceSource:
		var found := (_source as CREWResourceSource).find_by_identity(
			_resource_script,
			descriptor.identity_property_name,
			identity_value,
		)
		result.diagnostics.merge(found.diagnostics)
		var records: Array[CREWDefinitionSourceRecord] = []
		var found_records := found.get_value() as Array
		if found_records != null:
			for raw_record in found_records:
				if raw_record is CREWDefinitionSourceRecord:
					records.append(raw_record as CREWDefinitionSourceRecord)
		if result.diagnostics.has_errors():
			return result
		var projected := _projection_service.project(records, descriptor)
		result.diagnostics.merge(projected.diagnostics)
		var projection := projected.get_value() as CREWTabularProjection
		if projection == null or result.diagnostics.has_errors():
			return result
		var predicate := Callable()
		if _predicate != null:
			predicate = Callable(self, "_evaluate_predicate")
		var selected := _query_service.select(
			projection,
			_selected_columns,
			predicate,
			_order_property,
			_descending,
			_limit,
			_offset,
		)
		selected.diagnostics.merge(result.diagnostics)
		return selected
	return where(CREWExpr.column(descriptor.identity_property_name).equals(identity_value)).execute()


func count() -> int:
	return execute().total_count


func count_result() -> CREWProjectionQueryResult:
	var result := execute()
	result.rows.clear()
	return result


func execute() -> CREWProjectionQueryResult:
	var result := CREWProjectionQueryResult.new()
	result.diagnostics.merge(_pending_diagnostics)
	if result.diagnostics.has_errors():
		return result
	if _source == null:
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_COLLECTION_SOURCE_REQUIRED",
				"A Resource collection requires an injected definition source.",
			)
		)
		return result
	if _resource_script == null:
		result.diagnostics.add(
			CREWQueryDiagnostic.new(
				&"CREW_RESOURCE_COLLECTION_SCRIPT_REQUIRED",
				"A Resource collection requires a Resource script.",
			)
		)
		return result
	var identity_result := _try_execute_identity_lookup(result)
	if identity_result != null:
		return identity_result
	var indexed_result := _try_execute_indexed_page(result)
	if indexed_result != null:
		return indexed_result

	var discovered := _source.discover()
	result.diagnostics.merge(discovered.diagnostics)
	if discovered.get_value() == null:
		return result
	var records: Array[CREWDefinitionSourceRecord] = []
	for candidate in discovered.get_value() as Array:
		if candidate is CREWDefinitionSourceRecord \
				and candidate.declared_script == _resource_script:
			records.append(candidate as CREWDefinitionSourceRecord)

	var reflected := _reflector.reflect(_resource_script)
	result.diagnostics.merge(reflected.diagnostics)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if descriptor == null or result.diagnostics.has_errors():
		return result
	var projected := _projection_service.project(records, descriptor)
	result.diagnostics.merge(projected.diagnostics)
	var projection := projected.get_value() as CREWTabularProjection
	if projection == null or result.diagnostics.has_errors():
		return result

	var predicate := Callable()
	if _predicate != null:
		predicate = Callable(self, "_evaluate_predicate")
	var selected := _query_service.select(
		projection,
		_selected_columns,
		predicate,
		_order_property,
		_descending,
		_limit,
		_offset,
	)
	selected.diagnostics.merge(result.diagnostics)
	return selected


func _try_execute_identity_lookup(
		base_result: CREWProjectionQueryResult,
) -> CREWProjectionQueryResult:
	## Uses the Resource source identity map for one canonical equality predicate.
	##
	## Complex expressions deliberately remain on the normal projection path. The
	## narrow shape keeps the optimization semantics-preserving and predictable:
	## `where_column(identity).equals(value)` only.
	if not _source is CREWResourceSource or _predicate == null:
		return null
	var reflected := _reflector.reflect(_resource_script)
	base_result.diagnostics.merge(reflected.diagnostics)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if descriptor == null or base_result.diagnostics.has_errors():
		return base_result
	var lookup := _identity_equality_value(descriptor.identity_property_name)
	if lookup.is_empty():
		return null
	var found := (_source as CREWResourceSource).find_by_identity(
		_resource_script,
		descriptor.identity_property_name,
		lookup["value"],
	)
	base_result.diagnostics.merge(found.diagnostics)
	if not found.is_successful():
		return base_result
	var records: Array[CREWDefinitionSourceRecord] = []
	for raw_record in found.get_value() as Array:
		if raw_record is CREWDefinitionSourceRecord:
			records.append(raw_record as CREWDefinitionSourceRecord)
	var projected := _projection_service.project(records, descriptor)
	base_result.diagnostics.merge(projected.diagnostics)
	var projection := projected.get_value() as CREWTabularProjection
	if projection == null or base_result.diagnostics.has_errors():
		return base_result
	var selected := _query_service.select(
		projection,
		_selected_columns,
		Callable(),
		_order_property,
		_descending,
		_limit,
		_offset,
	)
	selected.diagnostics.merge(base_result.diagnostics)
	return selected


func _identity_equality_value(identity_property: StringName) -> Dictionary:
	if identity_property == &"" or not _predicate is CREWComparisonExpression:
		return {}
	var comparison := _predicate as CREWComparisonExpression
	if comparison.operator != CREWComparisonExpression.ComparisonOperator.EQUAL:
		return {}
	var column := comparison.left as CREWColumnExpression
	var literal := comparison.right as CREWLiteralExpression
	if column == null or literal == null:
		return {}
	if column.table_alias != &"" or column.column_name != identity_property:
		return {}
	return {"value": literal.value}


func _try_execute_indexed_page(
		base_result: CREWProjectionQueryResult,
) -> CREWProjectionQueryResult:
	if not _can_use_indexed_page():
		return null
	var resource_source := _source as CREWResourceSource
	var reflected := _reflector.reflect(_resource_script)
	base_result.diagnostics.merge(reflected.diagnostics)
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if descriptor == null or base_result.diagnostics.has_errors():
		return base_result
	var indexed := resource_source.discover_index()
	base_result.diagnostics.merge(indexed.diagnostics)
	if not indexed.is_successful():
		return base_result
	var index := indexed.get_value() as CREWResourceSourceIndex
	var selected_entries: Variant = _indexed_entries_for_script(index)
	if selected_entries == null:
		# An unknown script entry means the index cannot prove a complete result
		# for this type. Fall back to authoritative eager discovery.
		return null
	if not _loading_policy.should_use_index((selected_entries as Array).size()):
		return null
	var page_result := index.read_page_from_entries(
		resource_source,
		selected_entries as Array,
		_offset,
		_limit,
	)
	base_result.diagnostics.merge(page_result.diagnostics)
	if not page_result.is_successful():
		return base_result
	var projection := CREWTabularProjection.new(
		descriptor.type_name,
		resource_source.source_id,
		descriptor,
	)
	projection.total_count = (selected_entries as Array).size()
	for raw_record in page_result.get_value() as Array:
		var record := raw_record as CREWDefinitionSourceRecord
		if record != null:
			projection.add_record(record)
	var selected := _query_service.select(
		projection,
		_selected_columns,
		Callable(),
		&"",
		false,
		-1,
		0,
	)
	selected.total_count = projection.total_count
	selected.diagnostics.merge(base_result.diagnostics)
	return selected


func _can_use_indexed_page() -> bool:
	return _source is CREWResourceSource \
			and not _loading_policy.is_eager() \
			and _predicate == null \
			and _order_property == &"" \
			and _limit >= 0


func _indexed_entries_for_script(index: CREWResourceSourceIndex) -> Variant:
	if index == null:
		return null
	var script_path := _resource_script.resource_path
	var global_name := StringName(_resource_script.get_global_name())
	var selected: Array = []
	for entry in index.entries:
		if not entry.has_script():
			return null
		if entry.script_path == script_path \
				or (
					entry.script_path.is_empty()
					and global_name != &""
					and entry.script_class_name == global_name
				):
			selected.append(entry)
	return selected


func _evaluate_predicate(row: CREWTabularRow) -> bool:
	if row == null or _predicate == null:
		return false
	var values := row.values.duplicate(true)
	values[&"__source_locator"] = row.row_key
	var record := CREWRowRecord.new(values)
	var evaluated: Variant = _expression_evaluator.evaluate(_predicate, record)
	return evaluated is bool and evaluated


func _copy() -> CREWResourceCollection:
	var next := CREWResourceCollection.new(
		_source,
		_resource_script,
		_reflector,
		_projection_service,
		_query_service,
		_function_registry,
		_loading_policy,
	)
	next._predicate = _predicate
	next._selected_columns = _selected_columns.duplicate()
	next._order_property = _order_property
	next._descending = _descending
	next._limit = _limit
	next._offset = _offset
	next._pending_diagnostics.merge(_pending_diagnostics)
	return next


func add_diagnostic(diagnostic: CREWQueryDiagnostic) -> CREWResourceCollection:
	_pending_diagnostics.add(diagnostic)
	return self


func add_diagnostics(diagnostics: CREWDiagnostics) -> CREWResourceCollection:
	_pending_diagnostics.merge(diagnostics)
	return self
