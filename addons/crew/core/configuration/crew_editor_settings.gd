@tool
class_name CREWEditorSettings
extends RefCounted
## Editor-local CREW preferences and keyboard shortcut bindings.
##
## These settings belong to the developer's editor installation. Project-wide
## content discovery is intentionally kept in ProjectSettings instead.

const KEYBOARD_NAVIGATION_ENABLED := "crew/navigation/enabled"
const SHORTCUT_PREVIOUS_RESOURCE_TYPE := "crew/navigation/previous_resource_type"
const SHORTCUT_NEXT_RESOURCE_TYPE := "crew/navigation/next_resource_type"
const SHORTCUT_FOCUS_TABLE := "crew/navigation/focus_table"
const SHORTCUT_SELECT_SOURCE := "crew/navigation/select_source"
const SHORTCUT_PROPERTY_ACCESS := "crew/navigation/property_access"
const SHORTCUT_RETURN_TO_TABLE := "crew/navigation/return_to_table"

const LEGACY_KEYBOARD_NAVIGATION_ENABLED := "crew/keyboard_navigation/enabled"
const LEGACY_SHORTCUT_PREVIOUS_RESOURCE_TYPE := "crew/shortcuts/previous_resource_type"
const LEGACY_SHORTCUT_NEXT_RESOURCE_TYPE := "crew/shortcuts/next_resource_type"
const LEGACY_SHORTCUT_FOCUS_TABLE := "crew/shortcuts/focus_table"
const LEGACY_SHORTCUT_SELECT_SOURCE := "crew/shortcuts/select_source"
const LEGACY_NATIVE_ENTER := "crew/navigation/enter"
const OBSOLETE_NATIVE_DOUBLE_CLICK := "crew/navigation/double_click"
const OBSOLETE_NATIVE_ESCAPE := "crew/navigation/escape"

const DEFAULT_SHORTCUT_SPECS := {
	SHORTCUT_PREVIOUS_RESOURCE_TYPE: "Ctrl+Shift+Up",
	SHORTCUT_NEXT_RESOURCE_TYPE: "Ctrl+Shift+Down",
	SHORTCUT_FOCUS_TABLE: "Alt",
	SHORTCUT_SELECT_SOURCE: "F2",
	SHORTCUT_PROPERTY_ACCESS: "Enter",
	SHORTCUT_RETURN_TO_TABLE: "Escape",
}

const LEGACY_SETTINGS := {
	LEGACY_KEYBOARD_NAVIGATION_ENABLED: KEYBOARD_NAVIGATION_ENABLED,
	LEGACY_SHORTCUT_PREVIOUS_RESOURCE_TYPE: SHORTCUT_PREVIOUS_RESOURCE_TYPE,
	LEGACY_SHORTCUT_NEXT_RESOURCE_TYPE: SHORTCUT_NEXT_RESOURCE_TYPE,
	LEGACY_SHORTCUT_FOCUS_TABLE: SHORTCUT_FOCUS_TABLE,
	LEGACY_SHORTCUT_SELECT_SOURCE: SHORTCUT_SELECT_SOURCE,
	LEGACY_NATIVE_ENTER: SHORTCUT_PROPERTY_ACCESS,
}


static func register() -> void:
	if not Engine.is_editor_hint():
		return
	var settings = EditorInterface.get_editor_settings()
	if settings == null:
		return
	_migrate_legacy_settings(settings)
	if not settings.has_setting(KEYBOARD_NAVIGATION_ENABLED):
		settings.set_setting(KEYBOARD_NAVIGATION_ENABLED, true)
	_add_property(settings, KEYBOARD_NAVIGATION_ENABLED, TYPE_BOOL)
	for setting_key in DEFAULT_SHORTCUT_SPECS:
		if not settings.has_setting(setting_key):
			settings.set_setting(setting_key, _default_shortcut(setting_key))
		else:
			var configured: Variant = settings.get_setting(setting_key)
			if configured is String:
				# Migrate the first implementation, which stored shortcut text instead
				# of the native Shortcut Resource used by Godot's own settings.
				var migrated := _shortcut_from_spec(String(configured))
				if migrated != null and setting_key == SHORTCUT_FOCUS_TABLE:
					_ensure_escape_focus_event(migrated)
				settings.set_setting(
					setting_key,
					migrated if migrated != null else _default_shortcut(setting_key),
				)
			elif not configured is Shortcut:
				settings.set_setting(setting_key, _default_shortcut(setting_key))
			elif setting_key == SHORTCUT_FOCUS_TABLE:
				_ensure_escape_focus_event(configured as Shortcut)
		_add_property(settings, setting_key, TYPE_OBJECT, PROPERTY_HINT_RESOURCE_TYPE, "Shortcut")
	settings.erase(OBSOLETE_NATIVE_DOUBLE_CLICK)
	settings.erase(OBSOLETE_NATIVE_ESCAPE)


static func keyboard_navigation_enabled() -> bool:
	if not Engine.is_editor_hint():
		return true
	var settings = EditorInterface.get_editor_settings()
	if settings == null:
		return true
	if not settings.has_setting(KEYBOARD_NAVIGATION_ENABLED):
		return true
	return bool(settings.get_setting(KEYBOARD_NAVIGATION_ENABLED))


static func shortcut_matches(event: InputEventKey, setting_key: StringName) -> bool:
	var default_spec := String(DEFAULT_SHORTCUT_SPECS.get(setting_key, ""))
	var shortcut: Shortcut = _shortcut_from_spec(default_spec)
	if Engine.is_editor_hint():
		var settings = EditorInterface.get_editor_settings()
		if settings != null:
			if settings.has_setting(setting_key):
				var configured: Variant = settings.get_setting(setting_key)
				if configured is Shortcut:
					shortcut = configured as Shortcut
				elif configured is String:
					shortcut = _shortcut_from_spec(String(configured))
	if shortcut == null:
		return false
	if shortcut.matches_event(event):
		return true
	# Treat the main Enter and keypad Enter as equivalent while keeping the
	# setting itself as one native Shortcut Resource.
	if event.keycode == KEY_KP_ENTER:
		var main_enter := event.duplicate() as InputEventKey
		main_enter.keycode = KEY_ENTER
		return shortcut.matches_event(main_enter)
	return false


static func _default_shortcut(setting_key: StringName) -> Shortcut:
	var specs: Array[String] = [String(DEFAULT_SHORTCUT_SPECS[setting_key])]
	if setting_key == SHORTCUT_FOCUS_TABLE:
		# Alt and Escape both focus the spreadsheet, but they remain one logical
		# action in Editor Settings.
		specs.append("Escape")
	return _shortcut_from_specs(specs)


static func _ensure_escape_focus_event(shortcut: Shortcut) -> void:
	if shortcut == null:
		return
	var escape := _shortcut_from_spec("Escape")
	if escape == null or escape.events.is_empty():
		return
	for configured_event in shortcut.events:
		if escape.matches_event(configured_event):
			return
	var events := shortcut.events.duplicate()
	events.append(escape.events[0])
	shortcut.events = events


static func _shortcut_from_specs(specifications: Array[String]) -> Shortcut:
	var shortcut := Shortcut.new()
	var events: Array[InputEvent] = []
	for specification in specifications:
		var parsed := _shortcut_from_spec(specification)
		if parsed == null:
			return null
		for event in parsed.events:
			events.append(event)
	shortcut.events = events
	return shortcut


static func event_matches_spec(event: InputEventKey, specification: String) -> bool:
	var shortcut := _shortcut_from_spec(specification)
	return shortcut != null and shortcut.matches_event(event)


static func _shortcut_from_spec(specification: String) -> Shortcut:
	var tokens := specification.strip_edges().replace(" ", "").split("+")
	if tokens.is_empty() or String(tokens[0]).is_empty():
		return null
	var key_name := String(tokens[tokens.size() - 1]).to_upper()
	var event := InputEventKey.new()
	for index in range(tokens.size() - 1):
		match String(tokens[index]).to_upper():
			"CTRL", "CONTROL":
				event.ctrl_pressed = true
			"SHIFT":
				event.shift_pressed = true
			"ALT":
				event.alt_pressed = true
			"META", "CMD", "COMMAND":
				event.meta_pressed = true
			_:
				return null
	event.keycode = _key_code(key_name)
	if event.keycode == KEY_NONE:
		return null
	var shortcut := Shortcut.new()
	shortcut.events = [event]
	return shortcut


static func _add_property(
		settings,
		setting_key: StringName,
		value_type: int,
		hint: int = PROPERTY_HINT_NONE,
		hint_string: String = "",
	) -> void:
	var property_info := {
		"name": setting_key,
		"type": value_type,
	}
	if hint != PROPERTY_HINT_NONE:
		property_info["hint"] = hint
		property_info["hint_string"] = hint_string
	settings.add_property_info(property_info)


static func _migrate_legacy_settings(settings) -> void:
	for legacy_key in LEGACY_SETTINGS:
		if not settings.has_setting(legacy_key):
			continue
		var current_key: StringName = LEGACY_SETTINGS[legacy_key]
		if not settings.has_setting(current_key):
			settings.set_setting(current_key, settings.get_setting(legacy_key))
		# Remove the old namespace so Editor Settings does not keep presenting
		# two competing CREW navigation sections after an upgrade.
		settings.erase(legacy_key)


static func _key_code(key_name: String) -> Key:
	match key_name:
		"UP":
			return KEY_UP
		"DOWN":
			return KEY_DOWN
		"LEFT":
			return KEY_LEFT
		"RIGHT":
			return KEY_RIGHT
		"ENTER", "RETURN":
			return KEY_ENTER
		"ESC", "ESCAPE":
			return KEY_ESCAPE
		"TAB":
			return KEY_TAB
		"SPACE":
			return KEY_SPACE
		"BACKSPACE":
			return KEY_BACKSPACE
		"CTRL", "CONTROL":
			return KEY_CTRL
		"SHIFT":
			return KEY_SHIFT
		"ALT":
			return KEY_ALT
		"META", "CMD", "COMMAND":
			return KEY_META
		"DELETE":
			return KEY_DELETE
		"F1":
			return KEY_F1
		"F2":
			return KEY_F2
		"F3":
			return KEY_F3
		"F4":
			return KEY_F4
		"F5":
			return KEY_F5
		"F6":
			return KEY_F6
		"F7":
			return KEY_F7
		"F8":
			return KEY_F8
		"F9":
			return KEY_F9
		"F10":
			return KEY_F10
		"F11":
			return KEY_F11
		"F12":
			return KEY_F12
		_:
			if key_name.length() == 1:
				return key_name.unicode_at(0)
	return KEY_NONE
