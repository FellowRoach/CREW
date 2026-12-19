class_name CREWExportSmokeDefinition
extends Resource

@export var id: StringName = &"export_smoke"
@export var label: StringName = &"Export smoke"


static func crew_metadata() -> CREWDefinitionMetadata:
	return CREWDefinitionMetadata.create({
		&"id": CREWPropertyMetadata.new().identity().required(),
		&"label": CREWPropertyMetadata.new().localized(),
	})
