@tool
class_name CREWExampleQuest
extends Resource
## Second example type for testing type navigation and paging.

@export var id: StringName = &""
@export var title: StringName = &""
@export_multiline var summary: String = ""
@export var recommended_level: int = 1
@export var repeatable: bool = false
@export var rewards: Array[StringName] = []
@export var featured_upgrade: CREWExampleUpgrade
@export var reward_upgrade_id: StringName = &""
@export var authoring_note: Resource


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create(
		{
			&"id": CREWPropertyMetadata.new().identity().required().unique(),
			&"title": CREWPropertyMetadata.new().localized().required(),
			&"summary": CREWPropertyMetadata.new().localized(),
			&"rewards": CREWPropertyMetadata.new().patchable(),
			&"featured_upgrade": CREWPropertyMetadata.new()
				.relationship(&"CREWExampleUpgrade")
				.shown_as("Featured upgrade"),
			&"reward_upgrade_id": CREWPropertyMetadata.new()
				.relationship(&"CREWExampleUpgrade")
				.shown_as("Reward upgrade ID"),
			&"authoring_note": CREWPropertyMetadata.new()
				.required()
				.shown_as("Required authoring note"),
		}
	)
