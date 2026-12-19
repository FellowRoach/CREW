extends SceneTree

const LIGHT_DEFINITION := preload("res://benchmark_definition.gd")
const HEAVY_DEFINITION := preload("res://benchmark_upgrade.gd")
const MODIFIER := preload("res://benchmark_modifier.gd")
const DEFAULT_COUNTS := [1000, 5000]
const PAGE_SIZE := 25


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var counts := _parse_counts(OS.get_environment("CREW_RESOURCE_BENCHMARK_COUNTS"))
	var report: Array[Dictionary] = []
	for count in counts:
		report.append(_run_dataset(LIGHT_DEFINITION, count, false))
		report.append(_run_dataset(HEAVY_DEFINITION, count, true))
	print(JSON.stringify({
		"format": "crew-resource-benchmark",
		"godot": Engine.get_version_info().string,
		"generated_at_utc": Time.get_datetime_string_from_system(true, true),
		"page_size": PAGE_SIZE,
		"datasets": report,
	}))
	quit()


func _run_dataset(script: Script, count: int, heavy: bool) -> Dictionary:
	var dataset_root := "res://benchmark_data/%s_%d" % [
		"heavy" if heavy else "light",
		count,
	]
	var absolute_root := ProjectSettings.globalize_path(dataset_root)
	DirAccess.make_dir_recursive_absolute(absolute_root)
	var source := CREWResourceSource.new(dataset_root)
	var seed_started := Time.get_ticks_usec()
	for index in count:
		var values: Dictionary = {
			&"id": StringName("%s_%06d" % ["heavy" if heavy else "light", index]),
			&"display_name": StringName("Definition %d" % index),
		}
		if heavy:
			var modifier := MODIFIER.new()
			modifier.kind = &"damage"
			modifier.amount = float(index % 100)
			modifier.target = &"single_target"
			values[&"description"] = "A benchmark resource with an external asset and nested Resource."
			values[&"cost"] = index
			values[&"icon"] = load("res://benchmark_asset.svg")
			values[&"modifier"] = modifier
		var created := source.create(
			script,
			dataset_root.path_join("entry_%06d.tres" % index),
			values,
		)
		if not created.is_successful():
			push_error("Could not seed benchmark entry %d for %s." % [index, dataset_root])
			quit(1)
			return {}
	var seed_usec := Time.get_ticks_usec() - seed_started

	source.invalidate_index()
	var index_started := Time.get_ticks_usec()
	var indexed := source.discover_index(true)
	var index_usec := Time.get_ticks_usec() - index_started
	if not indexed.is_successful():
		push_error("Could not build benchmark index for %s." % dataset_root)
		quit(1)
		return {}

	var reuse_started := Time.get_ticks_usec()
	var reused := source.discover_index()
	var reuse_usec := Time.get_ticks_usec() - reuse_started
	if not reused.is_successful():
		push_error("Could not reuse benchmark index for %s." % dataset_root)
		quit(1)
		return {}

	var eager_started := Time.get_ticks_usec()
	var eager := source.discover()
	var eager_usec := Time.get_ticks_usec() - eager_started
	if not eager.is_successful():
		push_error("Could not eagerly discover benchmark data for %s." % dataset_root)
		quit(1)
		return {}

	var repository := CREWResourceRepository.from_resource_folder(dataset_root)
	var page_started := Time.get_ticks_usec()
	var page := repository.collection(script, dataset_root) \
		.with_loading_policy(CREWResourceLoadingPolicy.indexed()) \
		.page(0, PAGE_SIZE) \
		.all()
	var page_usec := Time.get_ticks_usec() - page_started
	if not page.is_successful():
		push_error("Could not read benchmark page for %s." % dataset_root)
		quit(1)
		return {}
	var warm_page_started := Time.get_ticks_usec()
	var warm_page := repository.collection(script, dataset_root) \
		.with_loading_policy(CREWResourceLoadingPolicy.indexed()) \
		.page(0, PAGE_SIZE) \
		.all()
	var warm_page_usec := Time.get_ticks_usec() - warm_page_started
	if not warm_page.is_successful():
		push_error("Could not read the warm benchmark page for %s." % dataset_root)
		quit(1)
		return {}

	var identity_started := Time.get_ticks_usec()
	var identity := repository.collection(script, dataset_root) \
		.where_column(&"id").equals(StringName("%s_%06d" % ["heavy" if heavy else "light", count / 2])) \
		.all()
	var identity_usec := Time.get_ticks_usec() - identity_started
	var identity_warm_started := Time.get_ticks_usec()
	var identity_warm := repository.collection(script, dataset_root) \
		.where_column(&"id").equals(StringName("%s_%06d" % ["heavy" if heavy else "light", count / 2])) \
		.all()
	var identity_warm_usec := Time.get_ticks_usec() - identity_warm_started
	if not identity.is_successful() or not identity_warm.is_successful():
		push_error("Could not run identity benchmark for %s." % dataset_root)
		quit(1)
		return {}

	return {
		"kind": "heavy" if heavy else "light",
		"count": count,
		"seed_usec": seed_usec,
		"index_build_usec": index_usec,
		"index_reuse_usec": reuse_usec,
		"eager_discover_usec": eager_usec,
		"indexed_page_usec": page_usec,
		"indexed_page_warm_usec": warm_page_usec,
		"identity_cold_usec": identity_usec,
		"identity_warm_usec": identity_warm_usec,
		"page_rows": page.rows.size(),
		"identity_rows": identity.rows.size(),
		"repository_cached_sources": repository.cached_source_count(),
	}


func _parse_counts(raw: String) -> Array[int]:
	if raw.strip_edges().is_empty():
		return DEFAULT_COUNTS.duplicate()
	var counts: Array[int] = []
	for token in raw.split(","):
		var count := int(token.strip_edges())
		if count > 0:
			counts.append(count)
	return counts if not counts.is_empty() else DEFAULT_COUNTS.duplicate()
