class_name CREWContentLibraryManifestEntry
extends Resource
## One persisted row in a derived content-library manifest.
##
## The referenced Resource remains the authored or already-resolved Godot
## object. The manifest is an index/export artifact; it is not a replacement
## for the Resource declaration or its source file.

@export var content_id: StringName = &""
@export var collection_key: StringName = &""
@export var declared_script: Script
@export var locator: String = ""
@export var revision: String = ""
@export var resource: Resource
@export var provenance: PackedStringArray = PackedStringArray()


func script_path() -> String:
	return String(declared_script.resource_path) if declared_script != null else ""
