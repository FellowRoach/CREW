class_name CREWDefinitionMetadata
extends Resource
## Optional metadata returned by a Resource script or a sidecar source.

## Logical library key used by an explicitly configured repository.
##
## This is deliberately not a physical res:// path. A definition script may be
## reused by several projects, while each project decides where its instances
## live. An empty key means that the caller's default source is used.
@export var default_collection_key: StringName = &""
var properties: Dictionary[StringName, CREWPropertyMetadata] = {}


## Creates definition metadata from a property-name to metadata mapping.
static func create(values: Dictionary = {}) -> CREWDefinitionMetadata:
	var metadata := CREWDefinitionMetadata.new()
	for property_name in values:
		metadata.set_property(StringName(property_name), values[property_name])
	return metadata


## Adds or replaces metadata for one declared Resource property.
func set_property(
		property_name: StringName,
		metadata: CREWPropertyMetadata,
) -> CREWDefinitionMetadata:
	if metadata == null:
		properties.erase(property_name)
	else:
		properties[property_name] = metadata
	return self


## Returns metadata for a declared property, or null when it is absent.
func property(property_name: StringName) -> CREWPropertyMetadata:
	return properties.get(property_name) as CREWPropertyMetadata


## Returns whether metadata is declared for this property.
func has_property(property_name: StringName) -> bool:
	return properties.has(property_name)


## Sets the logical collection key used when no explicit collection is supplied.
func default_collection(collection_key: StringName) -> CREWDefinitionMetadata:
	default_collection_key = collection_key
	return self


## Returns the property names carrying metadata.
func property_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for property_name in properties.keys():
		names.append(StringName(property_name))
	return names


## Validates metadata against reflected declarations and identity requirements.
func validate(
		declared_properties: Array = [],
		require_identity: bool = false,
) -> CREWMetadataValidationResult:
	var result := CREWMetadataValidationResult.new()
	var declared_names: Dictionary[StringName, Variant] = {}
	var declared_types: Dictionary[StringName, Variant.Type] = {}
	for declared in declared_properties:
		if declared is CREWPropertyDescriptor:
			declared_names[declared.property_name] = true
			declared_types[declared.property_name] = declared.value_type
		elif declared is Dictionary:
			var dictionary_name := StringName(declared.get("name", declared.get("property_name", &"")))
			if dictionary_name != &"":
				declared_names[dictionary_name] = true
				declared_types[dictionary_name] = declared.get("type", TYPE_NIL)
		else:
			declared_names[StringName(declared)] = true

	var identity_count := 0
	for property_name in properties:
		var name := StringName(property_name)
		var metadata := properties[property_name] as CREWPropertyMetadata
		if metadata == null:
			result.add_error(
				&"CREW_METADATA_TYPE",
				"Metadata for '%s' must be CREWPropertyMetadata." % name,
			)
			continue
		if not declared_names.is_empty() and not declared_names.has(name):
			result.add_error(
				&"CREW_METADATA_UNKNOWN_PROPERTY",
				"Metadata refers to undeclared Resource property '%s'." % name,
				metadata,
			)
			continue
		if metadata.is_identity:
			identity_count += 1
		if metadata.is_unique and not metadata.is_identity:
			result.add_error(
				&"CREW_METADATA_UNIQUE_REQUIRES_IDENTITY",
				"Property '%s' cannot use unique validation without identity index metadata." % name,
				metadata,
			)
		if metadata.is_identity and metadata.is_localized:
			result.add_error(
				&"CREW_METADATA_INCOMPATIBLE",
				"Property '%s' cannot be both an identity and localized value." % name,
				metadata,
			)
		var declared_type: Variant.Type = declared_types.get(name, TYPE_NIL)
		if metadata.collection_item_property != &"" \
				and declared_type != TYPE_ARRAY \
				and declared_type != TYPE_DICTIONARY:
			result.add_error(
				&"CREW_METADATA_COLLECTION_TYPE",
				"Collection item key for '%s' requires an Array or Dictionary property." % name,
				metadata,
			)

	if identity_count > 1:
		result.add_error(
			&"CREW_METADATA_MULTIPLE_IDENTITIES",
			"A definition may declare at most one identity property; found %d." % identity_count,
		)
	if require_identity and identity_count != 1:
		result.add_error(
			&"CREW_METADATA_IDENTITY_REQUIRED",
			"This feature requires exactly one explicit identity property; found %d." % identity_count,
		)
	for property_name in properties:
		var metadata := properties[property_name] as CREWPropertyMetadata
		if metadata != null and metadata.is_identity:
			result.identity_property_name = StringName(property_name)
			break
	return result
