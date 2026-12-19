@tool
class_name CREWExampleModifier
extends Resource
## Small nested Resource used by the public CREW workbench examples.

@export var kind: StringName = &""
@export var amount: float = 0.0
@export var target: StringName = &""


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create(
		{
			&"kind": CREWPropertyMetadata.new().identity().shown_as("Effect"),
			&"amount": CREWPropertyMetadata.new().required(),
			&"target": CREWPropertyMetadata.new().shown_as("Target"),
		}
	)
