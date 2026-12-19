class_name CREWFeatureRegistry
extends RefCounted
## Stable feature IDs used by the composition root.

const CORE_WORKBENCH := &"core.workbench"
const CORE_QUERY := &"core.query"
const SOURCE_RESOURCE := &"source.resource"
const RUNTIME_CATALOG := &"runtime.catalog"
const CONTENT_PATCHING := &"content.patching"
const CONTENT_PACKAGES := &"content.packages"
const INTEGRATION_MCP := &"integration.mcp"


static func definitions() -> Array[CREWFeatureDefinition]:
	return [
		CREWFeatureDefinition.new(CORE_WORKBENCH),
		CREWFeatureDefinition.new(CORE_QUERY),
		CREWFeatureDefinition.new(SOURCE_RESOURCE, [CORE_WORKBENCH]),
		CREWFeatureDefinition.new(RUNTIME_CATALOG, [CORE_QUERY], true),
		CREWFeatureDefinition.new(CONTENT_PATCHING, [CORE_WORKBENCH], true),
		CREWFeatureDefinition.new(CONTENT_PACKAGES, [CONTENT_PATCHING], true),
		CREWFeatureDefinition.new(INTEGRATION_MCP, [SOURCE_RESOURCE], true),
	]


static func by_id() -> Dictionary[StringName, CREWFeatureDefinition]:
	var result: Dictionary[StringName, CREWFeatureDefinition] = {}
	for definition in definitions():
		result[definition.feature_id] = definition
	return result
