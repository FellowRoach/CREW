class_name CREWJsonContentPackageSource
extends CREWContentPackageSource
## JSON adapter for mod/package input. It never loads scripts or executable code.

var _text: String = ""
var _path: String = ""


func _init(json_text: String = "", json_path: String = "") -> void:
	_text = json_text
	_path = json_path


func load_package() -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var text := _text
	var label := "memory://content-package"
	if text.is_empty() and not _path.is_empty():
		label = _path
		if not FileAccess.file_exists(_path):
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_FILE_NOT_FOUND",
				"Content package file '%s' was not found." % _path,
			)
			return result
		var file := FileAccess.open(_path, FileAccess.READ)
		if file == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_FILE_OPEN_FAILED",
				"Content package file '%s' could not be opened." % _path,
			)
			return result
		text = file.get_as_text()
	if text.strip_edges().is_empty():
		result.diagnostics.add_error(
			&"CREW_CONTENT_PACKAGE_JSON_EMPTY",
			"Content package JSON cannot be empty.",
		)
		return result
	var parser := JSON.new()
	var parse_error := parser.parse(text)
	if parse_error != OK:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PACKAGE_JSON_INVALID",
			"Content package JSON is invalid at line %d: %s." % [parser.get_error_line(), parser.get_error_message()],
		)
		return result
	if not parser.data is Dictionary:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PACKAGE_JSON_OBJECT_REQUIRED",
			"A content package JSON document must contain an object.",
		)
		return result
	var package_result := CREWContentPackage.from_dictionary(parser.data, label)
	result.diagnostics.merge(package_result.diagnostics)
	result.value = package_result.get_value()
	return result
