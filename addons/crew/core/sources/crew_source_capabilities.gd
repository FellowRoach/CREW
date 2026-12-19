class_name CREWSourceCapabilities
extends RefCounted
## Explicit operations supported by a definition source.

var can_discover: bool = false
var can_read: bool = false
var can_create: bool = false
var can_duplicate: bool = false
var can_update: bool = false
var can_move: bool = false
var can_delete: bool = false
var can_watch: bool = false
var supports_human_readable_output: bool = false
var supports_external_assets: bool = false
var supports_subresources: bool = false


static func resource_source() -> CREWSourceCapabilities:
	var capabilities := CREWSourceCapabilities.new()
	capabilities.can_discover = true
	capabilities.can_read = true
	capabilities.can_create = true
	capabilities.can_duplicate = true
	capabilities.can_update = true
	capabilities.can_move = true
	capabilities.can_delete = true
	# The editor watcher is planned but has no source watch contract yet.
	# Keep this false until filesystem events can be scoped and delivered.
	capabilities.can_watch = false
	capabilities.supports_human_readable_output = true
	capabilities.supports_external_assets = true
	capabilities.supports_subresources = true
	return capabilities


static func memory_source() -> CREWSourceCapabilities:
	var capabilities := CREWSourceCapabilities.new()
	capabilities.can_discover = true
	capabilities.can_read = true
	capabilities.supports_human_readable_output = true
	capabilities.supports_external_assets = true
	capabilities.supports_subresources = true
	return capabilities
