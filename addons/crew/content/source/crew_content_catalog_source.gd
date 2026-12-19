class_name CREWContentCatalogSource
extends CREWDefinitionSource
## Read-only source adapter exposing a catalog to the normal query pipeline.

var _catalog: CREWContentCatalog


func _init(catalog: CREWContentCatalog = null) -> void:
	var source_capabilities := CREWSourceCapabilities.new()
	source_capabilities.can_discover = true
	source_capabilities.can_read = true
	source_capabilities.supports_human_readable_output = true
	source_capabilities.supports_external_assets = true
	source_capabilities.supports_subresources = true
	super(&"content.catalog", source_capabilities)
	_catalog = catalog if catalog != null else CREWContentCatalog.new()


func discover() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var records: Array[CREWDefinitionSourceRecord] = []
	for entry in _catalog.entries:
		if entry == null or entry.resource == null:
			continue
		var record := CREWDefinitionSourceRecord.new(source_id, entry.locator, entry.resource, entry.revision)
		record.declared_script = entry.declared_script
		record.row_key = "%s:%s" % [entry.collection_key, entry.content_id]
		records.append(record)
	result.value = records
	return result


func read(locator: String, expected_revision: String = "") -> CREWOperationResult:
	var result := CREWOperationResult.new()
	for entry in _catalog.entries:
		if entry == null or entry.locator != locator:
			continue
		if not expected_revision.is_empty() and entry.revision != expected_revision:
			result.diagnostics.add_error(
				&"CREW_CONTENT_CATALOG_STALE_REVISION",
				"Catalog entry '%s' has revision '%s', expected '%s'." % [locator, entry.revision, expected_revision],
			)
			return result
		var record := CREWDefinitionSourceRecord.new(source_id, entry.locator, entry.resource, entry.revision)
		record.declared_script = entry.declared_script
		record.row_key = "%s:%s" % [entry.collection_key, entry.content_id]
		result.value = record
		return result
	result.diagnostics.add_error(
		&"CREW_CONTENT_CATALOG_NOT_FOUND",
		"Catalog entry '%s' was not found." % locator,
	)
	return result
