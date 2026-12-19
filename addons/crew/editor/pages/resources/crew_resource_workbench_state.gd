class_name CREWResourceWorkbenchState
extends RefCounted
## Layout-independent presentation state for the Resource workbench.
##
## Scene controls bind to this state instead of owning source, projection, or
## mutation lifecycle decisions. It deliberately contains no Control nodes and
## no filesystem operations.

signal changed
signal selection_changed
signal mutation_changed

const SOURCE_LOCATOR_SORT := &"__row_key"
const FILTER_ALL := &"__all"
const FILTER_CONTAINS := &"contains"

var source_id: StringName = &""
var source_root_path: String = ""
var source_capabilities: CREWSourceCapabilities
var is_scanning: bool = false
var status_message: String = ""
var scan_diagnostics: CREWDiagnostics = CREWDiagnostics.new()
var records: Array[CREWDefinitionSourceRecord] = []
var projections: Array[CREWTabularProjection] = []
var selected_projection_index: int = -1
var selected_row_key: String = ""
var selected_column_property: StringName = &""
var filter_text: String = ""
var filter_property: StringName = FILTER_ALL
var filter_operator: StringName = FILTER_CONTAINS
var filter_expression: CREWQueryExpression
var filter_summary: String = ""
var sort_property: StringName = SOURCE_LOCATOR_SORT
var sort_descending: bool = false
var sort_is_explicit := false
var page_index: int = 0
var page_size: int = 25
var pending_preview: CREWResourceMutationPreview
var stale_locator: String = ""


func configure_source(source: CREWDefinitionSource) -> void:
	if source == null:
		return
	source_id = source.source_id
	source_capabilities = source.capabilities
	if source is CREWResourceSource:
		source_root_path = source.root_path
	changed.emit()


func begin_scan(root_path: String) -> void:
	source_root_path = root_path
	is_scanning = true
	status_message = "Scanning Resource definitions in %s…" % root_path
	scan_diagnostics = CREWDiagnostics.new()
	clear_pending_preview(false)
	changed.emit()


func apply_scan(
		new_records: Array[CREWDefinitionSourceRecord],
		new_projections: Array[CREWTabularProjection],
		diagnostics: CREWDiagnostics,
) -> void:
	var prior_projection_id := get_selected_projection().projection_id \
			if get_selected_projection() != null else &""
	var prior_row_key := selected_row_key
	var prior_column_property := selected_column_property
	records = new_records.duplicate()
	projections = new_projections.duplicate()
	scan_diagnostics = diagnostics if diagnostics != null else CREWDiagnostics.new()
	is_scanning = false
	selected_projection_index = _projection_index(prior_projection_id)
	var preserved_projection := selected_projection_index >= 0
	if selected_projection_index < 0 and not projections.is_empty():
		selected_projection_index = 0
	selected_row_key = prior_row_key if _row_exists(prior_row_key) else ""
	selected_column_property = prior_column_property if not selected_row_key.is_empty() else &""
	if projections.is_empty():
		selected_projection_index = -1
		selected_row_key = ""
		selected_column_property = &""
	if not preserved_projection or projections.is_empty():
		page_index = 0
	status_message = "Scan complete."
	selection_changed.emit()
	changed.emit()


func select_projection(index: int) -> bool:
	if index < 0 or index >= projections.size():
		return false
	if selected_projection_index == index:
		return true
	selected_projection_index = index
	selected_row_key = ""
	selected_column_property = &""
	page_index = 0
	selection_changed.emit()
	changed.emit()
	return true


func select_row(row: CREWTabularRow, column_property: StringName = &"") -> void:
	var next_key := row.row_key if row != null else ""
	var next_column := column_property if row != null else &""
	if selected_row_key == next_key and selected_column_property == next_column:
		return
	selected_row_key = next_key
	selected_column_property = next_column
	selection_changed.emit()
	changed.emit()


func get_selected_projection() -> CREWTabularProjection:
	if selected_projection_index < 0 or selected_projection_index >= projections.size():
		return null
	return projections[selected_projection_index]


func get_selected_row() -> CREWTabularRow:
	var projection := get_selected_projection()
	if projection == null or selected_row_key.is_empty():
		return null
	for row in projection.rows:
		if row.row_key == selected_row_key:
			return row
	return null


func set_filter(value: String) -> void:
	set_filter_condition(FILTER_ALL, FILTER_CONTAINS, value)


func set_filter_expression(expression: CREWQueryExpression, summary: String = "") -> void:
	if filter_expression == expression and filter_summary == summary and filter_text.is_empty():
		return
	filter_expression = expression
	filter_summary = summary
	filter_text = ""
	filter_property = FILTER_ALL
	filter_operator = FILTER_CONTAINS
	page_index = 0
	changed.emit()


func set_filter_condition(
		property_name: StringName,
		operator: StringName,
		value: String,
) -> void:
	var normalized := value.strip_edges()
	var next_property := property_name if property_name != &"" else FILTER_ALL
	var next_operator := operator if operator != &"" else FILTER_CONTAINS
	if filter_text == normalized \
			and filter_property == next_property \
			and filter_operator == next_operator:
		return
	filter_text = normalized
	filter_property = next_property
	filter_operator = next_operator
	filter_expression = null
	filter_summary = ""
	page_index = 0
	changed.emit()


func set_sort(property_name: StringName, descending: bool) -> void:
	if sort_property == property_name and sort_descending == descending:
		sort_is_explicit = true
		return
	sort_property = property_name if property_name != &"" else SOURCE_LOCATOR_SORT
	sort_descending = descending
	sort_is_explicit = true
	page_index = 0
	changed.emit()


func apply_default_sort(property_name: StringName) -> void:
	if sort_is_explicit:
		return
	sort_property = property_name if property_name != &"" else SOURCE_LOCATOR_SORT
	sort_descending = false


func reset_sort_to_default(property_name: StringName) -> void:
	sort_is_explicit = false
	sort_property = property_name if property_name != &"" else SOURCE_LOCATOR_SORT
	sort_descending = false


func set_page(index: int) -> void:
	var normalized := maxi(index, 0)
	if page_index == normalized:
		return
	page_index = normalized
	changed.emit()


func set_page_size(size: int) -> void:
	var normalized := maxi(size, 1)
	if page_size == normalized:
		return
	page_size = normalized
	page_index = 0
	changed.emit()


func set_pending_preview(preview: CREWResourceMutationPreview) -> void:
	pending_preview = preview
	stale_locator = ""
	mutation_changed.emit()
	changed.emit()


func clear_pending_preview(emit_change: bool = true) -> void:
	if pending_preview == null and stale_locator.is_empty():
		return
	pending_preview = null
	stale_locator = ""
	if emit_change:
		mutation_changed.emit()
		changed.emit()


func mark_stale(locator: String) -> void:
	stale_locator = locator
	status_message = "Resource changed on disk; rescan before retrying."
	mutation_changed.emit()
	changed.emit()


func has_pending_preview() -> bool:
	return pending_preview != null


func _projection_index(projection_id: StringName) -> int:
	if projection_id == &"":
		return -1
	for index in projections.size():
		if projections[index].projection_id == projection_id:
			return index
	return -1


func _row_exists(row_key: String) -> bool:
	if row_key.is_empty():
		return false
	var projection := get_selected_projection()
	if projection == null:
		return false
	for row in projection.rows:
		if row.row_key == row_key:
			return true
	return false
