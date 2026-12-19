@tool
class_name CREWExampleModItem
extends Resource

@export var id: StringName = &""
@export var display_name: StringName = &""
@export var price: int = 0
@export var tags: Array[StringName] = []


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().unique(),
		&"display_name": CREWPropertyMetadata.new().required().localized(),
		&"price": CREWPropertyMetadata.new().patchable(),
		&"tags": CREWPropertyMetadata.new().collection_item_key(&"tag"),
	}).default_collection(&"items")
