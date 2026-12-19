@tool
class_name CREWExampleUpgrade
extends Resource
## Example definition with scalar, localized, asset, collection, and nested values.

@export var id: StringName = &""
@export var display_name: StringName = &""
@export_multiline var description: String = ""
@export var cost: int = 0
@export var enabled: bool = true
@export var icon: Texture2D
@export var tags: Array[StringName] = []
@export var modifier: CREWExampleModifier


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().required().unique(),
		&"display_name": CREWPropertyMetadata.new().localized().required(),
		&"description": CREWPropertyMetadata.new().localized(),
		&"icon": CREWPropertyMetadata.new().shown_as("Icon"),
		&"modifier": CREWPropertyMetadata.new().patchable().shown_as("Effect"),
	})
