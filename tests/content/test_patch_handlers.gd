class_name CREWContentPatchHandlersTest
extends GdUnitTestSuite

const Definition := preload("res://tests/fixtures/crew_resource_definition.gd")
const CatalogBuilder := preload("res://addons/crew/content/catalog/crew_content_catalog_builder.gd")
const JsonPackageSource := preload("res://addons/crew/content/package/crew_json_content_package_source.gd")
const ContentLibrary := preload("res://addons/crew/content/library/crew_content_library.gd")
const PatchResolver := preload("res://addons/crew/content/patch/crew_content_patch_resolver.gd")
const PatchHandler := preload("res://addons/crew/content/patch/crew_content_patch_handler.gd")
const PatchContext := preload("res://addons/crew/content/patch/crew_content_patch_context.gd")
const PatchHandlerRegistry := preload("res://addons/crew/content/patch/crew_content_patch_handler_registry.gd")


class CollectionSource extends CREWDefinitionSource:
	var records: Array[CREWDefinitionSourceRecord] = []


	func _init(initial_records: Array[CREWDefinitionSourceRecord]) -> void:
		super(&"fixture")
		records = initial_records


	func discover() -> CREWOperationResult:
		var result := CREWOperationResult.new()
		result.value = records
		return result


class DisplayNameHandler extends CREWContentPatchHandler:
	func can_handle(
			_entry: CREWContentCatalogEntry,
			operation: CREWContentPatchOperation,
	) -> bool:
		return operation != null and operation.custom_kind == &"replace_display_name"


	func apply(
			entry: CREWContentCatalogEntry,
			operation: CREWContentPatchOperation,
			_context: CREWContentPatchContext,
	) -> CREWOperationResult:
		var result := CREWOperationResult.new()
		if not operation.value is Dictionary:
			result.diagnostics.add_error(&"TEST_PATCH_PAYLOAD_REQUIRED", "A dictionary payload is required.")
			return result
		var payload := operation.value as Dictionary
		entry.resource.display_name = StringName(String(payload.get("display_name", "")))
		result.value = true
		return result


func test_custom_operation_is_explicitly_dispatched_to_game_handler() -> void:
	var authored := Definition.new()
	authored.id = &"sword"
	authored.display_name = &"Original"
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/sword.tres", authored, "base"),
	])
	var catalog_result := CatalogBuilder.new().build(source, {Definition.resource_path: &"items"})
	assert_bool(catalog_result.is_successful()).is_true()

	var package_result := JsonPackageSource.new("""
{
  "mod_id": "presentation_mod",
  "patches": [
    {
      "target": {"collection": "items", "id": "sword"},
      "operations": [
        {
          "op": "custom",
          "kind": "replace_display_name",
          "path": "display_name",
          "value": {"display_name": "Modded sword"}
        }
      ]
    }
  ]
}
""").load_package()
	assert_bool(package_result.is_successful()).is_true()

	var handlers := PatchHandlerRegistry.new()
	handlers.register(DisplayNameHandler.new())
	var resolved := PatchResolver.new().resolve(
		catalog_result.get_value(),
		[package_result.get_value()],
		handlers,
		PatchContext.new("res://mods/presentation_mod"),
	)
	assert_bool(resolved.is_successful()).is_true()
	assert_str(String(resolved.get_value().find(&"sword", &"items").resource.display_name)).is_equal("Modded sword")

	var library := ContentLibrary.new(catalog_result.get_value())
	var library_result := library.apply_packages(
		[package_result.get_value()],
		handlers,
		PatchContext.new("res://mods/presentation_mod"),
	)
	assert_bool(library_result.is_successful()).is_true()
	assert_str(String(library.find(&"sword", &"items").resource.display_name)).is_equal("Modded sword")


func test_custom_operation_without_handler_reports_a_diagnostic() -> void:
	var package_result := CREWContentPackage.from_dictionary({
		"mod_id": "unhandled_mod",
		"patches": [{
			"target": {"id": "sword"},
			"operations": [{
				"op": "custom",
				"kind": "replace_icon",
				"path": "icon",
				"value": {"resource": "icon.png"},
			}],
		}],
	})
	assert_bool(package_result.is_successful()).is_true()

	var authored := Definition.new()
	authored.id = &"sword"
	var source := CollectionSource.new([
		CREWDefinitionSourceRecord.new(&"fixture", "res://content/sword.tres", authored, "base"),
	])
	var catalog_result := CatalogBuilder.new().build(source, {Definition.resource_path: &"items"})
	var resolved := PatchResolver.new().resolve(catalog_result.get_value(), [package_result.get_value()])
	assert_bool(resolved.is_successful()).is_false()
	assert_str(String(resolved.diagnostics.first_error().code)).is_equal("CREW_CONTENT_PATCH_HANDLER_REQUIRED")


func test_patch_context_rejects_relative_paths_outside_mod_root() -> void:
	var context := PatchContext.new(
		"res://examples_CREW/03-custom-patch-handlers/mods/texture_mod"
	)
	var resolved := context.resolve_path("../../outside.tres")
	assert_bool(resolved.is_successful()).is_false()
	assert_str(String(resolved.diagnostics.first_error().code)).is_equal("CREW_CONTENT_PATCH_RESOURCE_PATH_OUTSIDE_ROOT")
