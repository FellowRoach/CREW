class_name CREWEditorWhereFieldCatalog
extends RefCounted
## Builds the bounded field list presented by the shared typed WHERE editor.

var _resource_properties: CREWResourcePropertyCatalog


func _init(resource_properties: CREWResourcePropertyCatalog = null) -> void:
	_resource_properties = (
			resource_properties
			if resource_properties != null
			else CREWResourcePropertyCatalog.new()
	)


func build(columns: Array[CREWColumnDefinition]) -> Array[CREWEditorWhereField]:
	var fields: Array[CREWEditorWhereField] = []
	for column in columns:
		if column == null or column.name == &"":
			continue
		if column.data_type != TYPE_OBJECT:
			var label := (
					"Source locator"
					if column.name == &"__source_locator"
					else "Source UID"
					if column.name == &"__source_uid"
					else String(column.name).capitalize()
			)
			fields.append(
				CREWEditorWhereField.new(
					column.name,
					[],
					column.data_type,
					column.nullable,
					label,
					false,
				),
			)
			continue
		for property in _resource_properties.list_filterable_leaves(column.resource_type):
			fields.append(
				CREWEditorWhereField.new(
					column.name,
					property.path,
					property.data_type,
					true,
					"%s → %s" % [String(column.name).capitalize(), property.display_path()],
				),
			)
	return fields
