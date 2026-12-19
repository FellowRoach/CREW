@tool
class_name CREWBenchmarkUpgrade
extends Resource

@export var id: StringName = &""
@export var display_name: StringName = &""
@export_multiline var description: String = ""
@export var cost: int = 0
@export var enabled: bool = true
@export var icon: Texture2D
@export var modifier: CREWBenchmarkModifier


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().required().unique(),
		&"modifier": CREWPropertyMetadata.new().patchable(),
	})
