class_name CREWContentPatchHandlerRegistry
extends RefCounted
## Explicit registry of game-owned handlers for custom content operations.

var _handlers: Array[CREWContentPatchHandler] = []


## Adds an explicit game-owned handler to this resolver allow-list.
func register(handler: CREWContentPatchHandler) -> CREWContentPatchHandlerRegistry:
	if handler != null and not _handlers.has(handler):
		_handlers.append(handler)
	return self


## Returns the first registered handler that accepts the operation.
func handler_for(
		entry: CREWContentCatalogEntry,
		operation: CREWContentPatchOperation,
) -> CREWContentPatchHandler:
	for handler in _handlers:
		if handler != null and handler.can_handle(entry, operation):
			return handler
	return null


func is_empty() -> bool:
	return _handlers.is_empty()
