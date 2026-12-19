class_name CREWContentPackageOrderer
extends RefCounted
## Validates and deterministically orders data-only content packages.
##
## Dependencies take precedence over priority. Priority and package ID provide
## deterministic ordering for otherwise independent packages.


func order(packages: Array = []) -> CREWOperationResult:
	var result := CREWOperationResult.new()
	var by_id: Dictionary[StringName, CREWContentPackage] = {}
	for package in packages:
		if package == null:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_INVALID",
				"Content package lists cannot contain null entries.",
			)
			continue
		if not package is CREWContentPackage:
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_TYPE_INVALID",
				"Content package lists may only contain CREWContentPackage values.",
				package,
			)
			continue
		var typed_package := package as CREWContentPackage
		if typed_package.package_id == &"":
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_ID_REQUIRED",
				"A content package requires a non-empty package ID.",
				typed_package,
			)
			continue
		if by_id.has(typed_package.package_id):
			result.diagnostics.add_error(
				&"CREW_CONTENT_PACKAGE_DUPLICATE_ID",
				"Content package ID '%s' is present more than once." % typed_package.package_id,
				typed_package,
			)
			continue
		by_id[typed_package.package_id] = typed_package
	for package in by_id.values():
		for dependency in package.dependencies:
			if not by_id.has(dependency):
				result.diagnostics.add_error(
					&"CREW_CONTENT_PACKAGE_DEPENDENCY_MISSING",
					"Content package '%s' requires missing package '%s'." % [package.package_id, dependency],
					package,
				)
		for conflict in package.conflicts:
			if by_id.has(conflict):
				var other := by_id[conflict] as CREWContentPackage
				if package.package_id == other.package_id or String(package.package_id) < String(other.package_id) \
						or not other.conflicts.has(package.package_id):
					result.diagnostics.add_error(
						&"CREW_CONTENT_PACKAGE_CONFLICT",
						"Content packages '%s' and '%s' cannot be loaded together." % [package.package_id, conflict],
						package,
					)
	if result.diagnostics.has_errors():
		return result

	var states: Dictionary[StringName, int] = {}
	var ordered: Array[CREWContentPackage] = []
	var candidates: Array = by_id.values()
	candidates.sort_custom(func(left: Variant, right: Variant) -> bool:
		var left_package := left as CREWContentPackage
		var right_package := right as CREWContentPackage
		if left_package.priority != right_package.priority:
			return left_package.priority < right_package.priority
		return String(left_package.package_id) < String(right_package.package_id)
	)
	for package in candidates:
		_visit(package as CREWContentPackage, by_id, states, ordered, result)
	if result.diagnostics.has_errors():
		return result
	result.value = ordered
	return result


func _visit(
		package: CREWContentPackage,
		by_id: Dictionary[StringName, CREWContentPackage],
		states: Dictionary[StringName, int],
		ordered: Array[CREWContentPackage],
		result: CREWOperationResult,
) -> void:
	var state := int(states.get(package.package_id, 0))
	if state == 2:
		return
	if state == 1:
		result.diagnostics.add_error(
			&"CREW_CONTENT_PACKAGE_DEPENDENCY_CYCLE",
			"Content package dependency cycle includes '%s'." % package.package_id,
			package,
		)
		return
	states[package.package_id] = 1
	var dependencies: Array = package.dependencies.duplicate()
	dependencies.sort_custom(func(left: Variant, right: Variant) -> bool:
		return String(left) < String(right)
	)
	for dependency in dependencies:
		var dependency_package := by_id.get(dependency) as CREWContentPackage
		if dependency_package != null:
			_visit(dependency_package, by_id, states, ordered, result)
	states[package.package_id] = 2
	if not ordered.has(package):
		ordered.append(package)
