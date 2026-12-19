@tool
class_name CREWExampleCanvasIconPatchHandler
extends CREWContentPatchHandler


func can_handle(
		entry: CREWContentCatalogEntry,
		operation: CREWContentPatchOperation,
) -> bool:
	return (
			entry != null
			and entry.resource is CREWExampleCanvasCard
			and operation != null
			and operation.custom_kind == &"replace_icon_region"
	)


func apply(
		entry: CREWContentCatalogEntry,
		operation: CREWContentPatchOperation,
		context: CREWContentPatchContext,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	if not operation.value is Dictionary:
		result.diagnostics.add_error(
			&"CREW_EXAMPLE_PATCH_PAYLOAD_REQUIRED",
			"replace_icon_region requires a dictionary payload.",
		)
		return result
	var payload := operation.value as Dictionary
	var texture_result := context.resolve_resource(
		String(payload.get("texture", "")),
		"Texture2D",
	)
	result.diagnostics.merge(texture_result.diagnostics)
	if not texture_result.is_successful():
		return result
	var raw_region: Variant = payload.get("region", [])
	if not raw_region is Array or (raw_region as Array).size() != 4:
		result.diagnostics.add_error(
			&"CREW_EXAMPLE_PATCH_REGION_REQUIRED",
			"replace_icon_region requires [x, y, width, height].",
		)
		return result
	var atlas := AtlasTexture.new()
	atlas.atlas = texture_result.get_value() as Texture2D
	atlas.region = Rect2(
			float(raw_region[0]),
			float(raw_region[1]),
			float(raw_region[2]),
			float(raw_region[3]),
	)
	var canvas := (entry.resource.icon as CanvasTexture) if entry.resource.icon != null else CanvasTexture.new()
	canvas.diffuse_texture = atlas
	entry.resource.icon = canvas
	result.value = true
	return result
