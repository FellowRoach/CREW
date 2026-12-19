@tool
class_name CREWNestedResourceFixture
extends Resource

@export var label: StringName = &""
@export var weights: Array = []


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"label": CREWPropertyMetadata.new().identity(),
	})
