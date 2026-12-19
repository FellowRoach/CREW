@tool
class_name CREWNestedDefinitionFixture
extends Resource

@export var id: StringName = &""
@export var nested: CREWNestedResourceFixture
@export var attributes: Dictionary = {}
@export var tags: Array = []


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().required().unique(),
	})
