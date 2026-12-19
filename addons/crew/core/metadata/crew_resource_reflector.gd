class_name CREWResourceReflector
extends RefCounted
## Reads declared Resource properties and optional typed metadata.

var _descriptor_cache: Dictionary[String, CREWDefinitionDescriptor] = {}


## Reflects a Resource script into a typed declaration descriptor.
func reflect(
		script: Script,
		external_metadata: CREWDefinitionMetadata = null,
	) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if script == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_REFLECTION_SCRIPT_REQUIRED",
				"A Resource script is required for reflection.",
			),
		)
		return result
	if not script.can_instantiate():
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_REFLECTION_NOT_INSTANTIABLE",
				"Resource script '%s' cannot be instantiated for default-value reflection." \
						% script.resource_path,
			),
		)
		return result

	var cache_key := script.resource_path
	if external_metadata == null and cache_key != "" and _descriptor_cache.has(cache_key):
		result.value = _descriptor_cache[cache_key]
		return result

	var instance := script.new() as Object
	if instance == null:
		result.add_diagnostic(
			CREWQueryDiagnostic.new(
				&"CREW_REFLECTION_INSTANTIATION_FAILED",
				"Could not instantiate Resource script '%s'." % script.resource_path,
			),
		)
		return result

	var raw_properties: Array = []
	if script.has_method("get_script_property_list"):
		raw_properties = script.get_script_property_list()
	if raw_properties.is_empty():
		raw_properties = instance.get_property_list()

	var metadata := (
		external_metadata
		if external_metadata != null
		else _read_metadata(instance, result)
	)
	var descriptors: Array[CREWPropertyDescriptor] = []
	for property_info in raw_properties:
		if not property_info is Dictionary:
			continue
		var property_name := StringName(property_info.get("name", &""))
		if property_name == &"" or not _is_exported(property_info):
			continue
		var declared_script: Script = property_info.get("script") as Script
		var native_type_name := StringName(property_info.get("class_name", &""))
		if native_type_name == &"" and int(property_info.get("type", TYPE_NIL)) == TYPE_OBJECT:
			var default_object := instance.get(String(property_name)) as Object
			if default_object != null and default_object.get_script() != null:
				declared_script = default_object.get_script()
				native_type_name = _script_type_name(declared_script)
		var descriptor := CREWPropertyDescriptor.new(
			property_name,
			property_info.get("type", TYPE_NIL),
			native_type_name,
			declared_script,
			instance.get(String(property_name)),
			property_info.get("hint", PROPERTY_HINT_NONE),
			property_info.get("hint_string", ""),
			property_info.get("usage", 0),
			metadata.property(property_name),
		)
		descriptors.append(descriptor)

	var validation := metadata.validate(descriptors)
	result.diagnostics.merge(validation.diagnostics)
	var descriptor := CREWDefinitionDescriptor.new(
			script,
			_script_type_name(script),
			descriptors,
			metadata,
		)
	if external_metadata == null and cache_key != "" and not result.diagnostics.has_errors():
		_descriptor_cache[cache_key] = descriptor
	result.value = descriptor
	return result


## Invalidates cached reflection for one script, or all scripts when omitted.
func invalidate(script: Script = null) -> void:
	if script == null:
		_descriptor_cache.clear()
		return
	_descriptor_cache.erase(script.resource_path)


func _read_metadata(instance: Object, result: CREWOperationResult) -> CREWDefinitionMetadata:
	if instance == null or not instance.has_method("crew_metadata"):
		return CREWDefinitionMetadata.new()
	var candidate: Variant = instance.call("crew_metadata")
	if candidate == null:
		return CREWDefinitionMetadata.new()
	if candidate is CREWDefinitionMetadata:
		return candidate
	result.add_diagnostic(
		CREWQueryDiagnostic.new(
			&"CREW_METADATA_RETURN_TYPE",
			"crew_metadata() must return CREWDefinitionMetadata.",
			CREWQueryDiagnostic.Severity.ERROR,
			null,
			candidate,
		),
	)
	return CREWDefinitionMetadata.new()


func _is_exported(property_info: Dictionary) -> bool:
	var usage := int(property_info.get("usage", 0))
	return (usage & PROPERTY_USAGE_EDITOR) != 0 or (usage & PROPERTY_USAGE_STORAGE) != 0


func _script_type_name(script: Script) -> StringName:
	if script == null:
		return &""
	if script.has_method("get_global_name"):
		var global_name := StringName(script.get_global_name())
		if global_name != &"":
			return global_name
	return StringName(script.resource_path.get_file().get_basename())
