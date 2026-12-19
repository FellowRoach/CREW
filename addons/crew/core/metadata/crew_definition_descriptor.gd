class_name CREWDefinitionDescriptor
extends RefCounted
## Reflected description of one custom Resource type.

var declared_script: Script
var type_name: StringName = &""
var properties: Array[CREWPropertyDescriptor] = []
var metadata: CREWDefinitionMetadata
var identity_property_name: StringName = &""


func _init(
		_script: Script = null,
		_type_name: StringName = &"",
		_property_descriptors: Array[CREWPropertyDescriptor] = [],
		_definition_metadata: CREWDefinitionMetadata = null,
) -> void:
	declared_script = _script
	type_name = _type_name
	properties = _property_descriptors.duplicate()
	metadata = _definition_metadata if _definition_metadata != null else CREWDefinitionMetadata.new()
	for descriptor in properties:
		if descriptor.metadata.is_identity:
			identity_property_name = descriptor.property_name
			break


## Returns the reflected property descriptor with this name, or null.
func property(property_name: StringName) -> CREWPropertyDescriptor:
	for descriptor in properties:
		if descriptor.property_name == property_name:
			return descriptor
	return null


## Returns the declared property names in reflection order.
func property_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for descriptor in properties:
		names.append(descriptor.property_name)
	return names


## Returns whether this definition declares an explicit semantic identity.
func has_explicit_identity() -> bool:
	return identity_property_name != &""
