extends Node
## Verifies that the metadata core can ship without the editor subtree.

const Definition = preload("res://definition.gd")


func _ready() -> void:
	if DirAccess.open("res://addons/crew/editor") != null:
		_fail("editor subtree exclusion")
		return
	var definition := load("res://definition.tres") as Resource
	if definition == null or not definition is Definition:
		_fail("definition loading")
		return
	var metadata := Definition.crew_metadata()
	if metadata == null or not metadata.has_property(&"id"):
		_fail("metadata loading")
		return
	var reflected := CREWResourceReflector.new().reflect(Definition)
	if not reflected.is_successful():
		_fail("metadata reflection")
		return
	var descriptor := reflected.get_value() as CREWDefinitionDescriptor
	if descriptor == null or descriptor.property(&"id") == null:
		_fail("descriptor construction")
		return
	print("CREW_EXPORT_SMOKE_OK")
	get_tree().quit(0)


func _fail(stage: String) -> void:
	push_error("CREW exported runtime smoke failed during %s." % stage)
	get_tree().quit(1)
