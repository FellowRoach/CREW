extends Control
## Runnable demonstration of an in-memory data-only content layer.
##
## The composition steps are intentionally visible. In a game, the mod
## manager would supply the package path and a game-owned service would decide
## when the resolved catalog becomes available to gameplay code.

# A Resource script describes the schema/type; it is not the content instance.
const ITEM_SCRIPT := preload("res://examples_CREW/02-content-layers/definitions/crew_example_mod_item.gd")

# These paths make the fixture self-contained and runnable with F6. A real
# project should discover CONTENT_ROOT from its content configuration and get
# a package path from its mod manager (for example, a Steam Workshop install).
const SCENARIO_ROOT := "res://examples_CREW/02-content-layers"
const CONTENT_ROOT := SCENARIO_ROOT + "/content"
const PACKAGE_PATH := SCENARIO_ROOT + "/mods/balance_mod/mod_content.json"

@onready var _status: Label = %Status
@onready var _authored: Label = %Authored
@onready var _resolved: Label = %Resolved
@onready var _package: Label = %Package


func _ready() -> void:
	_run_demo()


func _run_demo() -> void:
		# 1. Discover ordinary authored Resources from the game's content folder.
		#    CREW reads the existing files; it does not require a database.
	var source := CREWResourceSource.new(CONTENT_ROOT)
	# 2. Build a stable-ID catalog and place this definition in "items". The
	#    collection key is logical, so a game may map it to a different folder.
	var catalog_result := CREWContentCatalogBuilder.new().build(
		source,
		{ITEM_SCRIPT.resource_path: &"items"},
	)
	if not catalog_result.is_successful():
		_show_failure(catalog_result)
		return

	# 3. Load only data from the package. The fixed path is a demo fixture; in a
	#    shipped game, use a path returned by the game's validated mod resolver.
	var package_result := CREWJsonContentPackageSource.new("", PACKAGE_PATH).load_package()
	if not package_result.is_successful():
		_show_failure(package_result)
		return

	# 4. Keep the authored catalog and create a separate resolved view. Applying
	#    a package duplicates the targeted Resource in memory and leaves the
	#    original .tres file untouched.
	var library := CREWContentLibrary.new(catalog_result.get_value())
	var resolve_result := library.apply_packages([package_result.get_value()])
	if not resolve_result.is_successful():
		_show_failure(resolve_result)
		return

	# 5. Read both views so the difference is explicit in the demo. Gameplay can
	#    expose library.catalog() through its own service or dependency injection.
	var authored := library.authored_catalog().find(&"sword", &"items")
	var resolved := library.catalog().find(&"sword", &"items")
	if authored == null or resolved == null:
		_status.text = "The example item could not be found in the catalog."
		return

	_authored.text = "ID: %s\nDisplay name: %s\nPrice: %d\nTags: %s" % [
		String(authored.resource.id),
		String(authored.resource.display_name),
		authored.resource.price,
		", ".join(authored.resource.tags.map(func(tag: StringName) -> String: return String(tag))),
	]
	_resolved.text = "ID: %s\nDisplay name: %s\nPrice: %d\nTags: %s" % [
		String(resolved.resource.id),
		String(resolved.resource.display_name),
		resolved.resource.price,
		", ".join(resolved.resource.tags.map(func(tag: StringName) -> String: return String(tag))),
	]
	_package.text = "mods/balance_mod/mod_content.json\npriority: %d\noperations applied: %d" % [
		package_result.get_value().priority,
		library.last_resolution_report().applied_operation_count,
	]
	_status.text = "Resolved in memory. The authored content/items/iron_sword.tres was not modified."


func _show_failure(result: CREWOperationResult) -> void:
	var diagnostic := result.diagnostics.first_error()
	_status.text = "Example failed: %s" % (
		diagnostic.message if diagnostic != null else "unknown CREW diagnostic"
	)
