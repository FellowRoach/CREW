@tool
class_name CREWResourceDefinitionFixture
extends Resource

@export var id: StringName = &""
@export var display_name: StringName = &""
@export var cost: float = 0.0
@export var tags: Array[StringName] = []


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().required().unique(),
		&"display_name": CREWPropertyMetadata.new().localized().required(),
		&"tags": CREWPropertyMetadata.new().collection_item_key(&"tag"),
	})
