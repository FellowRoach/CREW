class_name CREWResourceLoadingPolicy
extends RefCounted
## Selects how a Resource source materializes query results.
##
## The policy controls eager Resource discovery versus the in-memory,
## page-oriented source index. It never creates a persisted cache and does not
## change query semantics.

enum Mode {
	AUTO,
	EAGER,
	INDEXED,
}

const DEFAULT_INDEX_THRESHOLD := 128

var mode: int = Mode.AUTO
var index_threshold: int = DEFAULT_INDEX_THRESHOLD


func _init(
		_loading_mode: int = Mode.AUTO,
		_index_threshold: int = DEFAULT_INDEX_THRESHOLD,
) -> void:
	mode = _normalize_mode(_loading_mode)
	index_threshold = maxi(_index_threshold, 1)


static func auto(threshold: int = DEFAULT_INDEX_THRESHOLD) -> CREWResourceLoadingPolicy:
	return CREWResourceLoadingPolicy.new(Mode.AUTO, threshold)


static func eager() -> CREWResourceLoadingPolicy:
	return CREWResourceLoadingPolicy.new(Mode.EAGER)


static func indexed() -> CREWResourceLoadingPolicy:
	return CREWResourceLoadingPolicy.new(Mode.INDEXED)


func should_use_index(entry_count: int) -> bool:
	match mode:
		Mode.EAGER:
			return false
		Mode.INDEXED:
			return true
		Mode.AUTO:
			return entry_count >= index_threshold
	return false


func is_eager() -> bool:
	return mode == Mode.EAGER


func is_indexed() -> bool:
	return mode == Mode.INDEXED


func _normalize_mode(value: int) -> int:
	return value if value in [Mode.AUTO, Mode.EAGER, Mode.INDEXED] else Mode.AUTO
