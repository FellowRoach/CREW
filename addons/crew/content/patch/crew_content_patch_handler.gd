class_name CREWContentPatchHandler
extends RefCounted
## Optional game-owned handler for semantic or complex Resource operations.
##
## Handlers are explicit capabilities. A handler must opt into an operation and
## is never discovered globally or loaded from mod data.

## Returns whether this handler accepts the operation for the catalog entry.
func can_handle(
		_entry: CREWContentCatalogEntry,
		_operation: CREWContentPatchOperation,
) -> bool:
	return false


## Applies an accepted operation to a duplicated catalog entry.
func apply(
		_entry: CREWContentCatalogEntry,
		_operation: CREWContentPatchOperation,
		_context: CREWContentPatchContext,
) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	result.diagnostics.add_error(
		&"CREW_CONTENT_PATCH_HANDLER_NOT_IMPLEMENTED",
		"The registered content patch handler did not implement apply().",
	)
	return result
