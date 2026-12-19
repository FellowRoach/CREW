extends Control
## Runnable demonstration of an explicit game-owned patch handler.
##
## Generic property assignment cannot safely rebuild every composed asset. The
## game therefore owns the handler and decides which custom operations it will
## accept from a data-only package.

# The schema script identifies the authored Resource type. It is not loaded
# from the package and remains owned by the game.
const CARD_SCRIPT := preload("res://examples_CREW/03-custom-patch-handlers/definitions/crew_example_canvas_card.gd")
# These fixture paths make the scene runnable with F6. A real mod manager would
# discover the content root and manifest under a validated installed mod folder.
const HANDLER_SCRIPT := preload("res://examples_CREW/03-custom-patch-handlers/handlers/crew_example_canvas_icon_patch_handler.gd")
const SCENARIO_ROOT := "res://examples_CREW/03-custom-patch-handlers"
const CONTENT_ROOT := SCENARIO_ROOT + "/content"
const PACKAGE_PATH := SCENARIO_ROOT + "/mods/texture_mod/mod_content.json"

@onready var _status: Label = %Status
@onready var _authored: Label = %Authored
@onready var _resolved: Label = %Resolved
@onready var _authored_preview: TextureRect = %AuthoredPreview
@onready var _resolved_preview: TextureRect = %ResolvedPreview


func _ready() -> void:
	_run_demo()


func _run_demo() -> void:
	# 1. Build the authored catalog from ordinary Resources. The catalog keeps
	#    the original card and its composed CanvasTexture as the source view.
	var source := CREWResourceSource.new(CONTENT_ROOT)
	var catalog_result := CREWContentCatalogBuilder.new().build(
		source,
		{CARD_SCRIPT.resource_path: &"cards"},
	)
	if not catalog_result.is_successful():
		_show_failure(catalog_result)
		return

	# 2. Parse the data-only package. The package can describe the operation but
	#    cannot provide executable handler code or decide the game's load order.
	var package_result := CREWJsonContentPackageSource.new("", PACKAGE_PATH).load_package()
	if not package_result.is_successful():
		_show_failure(package_result)
		return

	# 3. Register an allow-list of game-owned handlers. This handler understands
	#    how to rebuild a CanvasTexture from an AtlasTexture region; CREW does
	#    not guess those semantics from JSON.
	var handlers := CREWContentPatchHandlerRegistry.new()
	handlers.register(HANDLER_SCRIPT.new())
	# The fixture uses a local mod root. For Steam/Workshop content, pass the
	# validated installed mod directory instead, optionally with an injected
	# loader when assets live behind a PCK or a game-owned virtual filesystem.
	var context := CREWContentPatchContext.new(PACKAGE_PATH.get_base_dir())
	var library := CREWContentLibrary.new(catalog_result.get_value())
	# 4. Resolve into a separate in-memory view. The handler changes only the
	#    duplicate, so the authored card and its source file remain unchanged.
	var resolve_result := library.apply_packages(
		[package_result.get_value()],
		handlers,
		context,
	)
	if not resolve_result.is_successful():
		_show_failure(resolve_result)
		return

	var authored := library.authored_catalog().find(&"canvas_icon", &"cards")
	var resolved := library.catalog().find(&"canvas_icon", &"cards")
	if authored == null or resolved == null:
		_status.text = "The example card could not be found in the catalog."
		return

	_authored.text = "ID: %s\nType: %s\nAsset: CanvasTexture" % [
		String(authored.resource.id),
		authored.resource.get_class(),
	]
	_resolved.text = "ID: %s\nType: %s\nHandler: replace_icon_region" % [
		String(resolved.resource.id),
		resolved.resource.get_class(),
	]
	_authored_preview.texture = _diffuse_texture(authored.resource as CREWExampleCanvasCard)
	_resolved_preview.texture = _diffuse_texture(resolved.resource as CREWExampleCanvasCard)
	_status.text = "The handler changed only the duplicated resolved Resource; the authored card is untouched."


func _diffuse_texture(card: CREWExampleCanvasCard) -> Texture2D:
	if card == null or card.icon == null:
		return null
	return card.icon.diffuse_texture


func _show_failure(result: CREWOperationResult) -> void:
	var diagnostic := result.diagnostics.first_error()
	_status.text = "Example failed: %s" % (
		diagnostic.message if diagnostic != null else "unknown CREW diagnostic"
	)
