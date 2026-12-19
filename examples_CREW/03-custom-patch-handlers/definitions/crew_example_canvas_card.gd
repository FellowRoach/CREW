@tool
class_name CREWExampleCanvasCard
extends Resource

@export var id: StringName = &""
@export var icon: CanvasTexture
@export_multiline var description: String = ""


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().unique(),
		&"icon": CREWPropertyMetadata.new().patchable().shown_as("Icon"),
		&"description": CREWPropertyMetadata.new().patchable(),
	}).default_collection(&"cards")
