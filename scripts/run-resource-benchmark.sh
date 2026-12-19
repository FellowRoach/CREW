#!/usr/bin/env bash
set -euo pipefail

REPOSITORY_ROOT="$(git rev-parse --show-toplevel)"
GODOT_EXECUTABLE="${GODOT_BIN:-godot}"
PROFILE="${1:-standard}"
case "$PROFILE" in
	smoke)
		DEFAULT_COUNTS="1000"
		;;
	standard)
		DEFAULT_COUNTS="1000,5000"
		;;
	full)
		DEFAULT_COUNTS="1000,5000,10000,50000"
		;;
	*)
		echo "Unknown benchmark profile '$PROFILE'. Use smoke, standard, or full."
		exit 2
		;;
esac
COUNTS="${CREW_RESOURCE_BENCHMARK_COUNTS:-$DEFAULT_COUNTS}"
BENCHMARK_ROOT="$(mktemp -d)"
BENCHMARK_PROJECT="$BENCHMARK_ROOT/project"

cleanup() {
	rm -rf "$BENCHMARK_ROOT"
}
trap cleanup EXIT

mkdir -p "$BENCHMARK_PROJECT/addons"
cp -R "$REPOSITORY_ROOT/addons/crew" "$BENCHMARK_PROJECT/addons/crew"
cp "$REPOSITORY_ROOT/scripts/benchmark/resource/project.godot" "$BENCHMARK_PROJECT/project.godot"
cp "$REPOSITORY_ROOT/scripts/benchmark/resource/benchmark.gd" "$BENCHMARK_PROJECT/benchmark.gd"
cp "$REPOSITORY_ROOT/scripts/benchmark/resource/benchmark_modifier.gd" "$BENCHMARK_PROJECT/benchmark_modifier.gd"
cp "$REPOSITORY_ROOT/scripts/benchmark/resource/benchmark_upgrade.gd" "$BENCHMARK_PROJECT/benchmark_upgrade.gd"
cp "$REPOSITORY_ROOT/scripts/benchmark/resource/benchmark_asset.svg" "$BENCHMARK_PROJECT/benchmark_asset.svg"
cp "$REPOSITORY_ROOT/tests/fixtures/crew_resource_definition.gd" "$BENCHMARK_PROJECT/benchmark_definition.gd"

export XDG_CONFIG_HOME="$BENCHMARK_ROOT/xdg-config"
export XDG_CACHE_HOME="$BENCHMARK_ROOT/xdg-cache"
export XDG_DATA_HOME="$BENCHMARK_ROOT/xdg-data"

"$GODOT_EXECUTABLE" --headless --editor --path "$BENCHMARK_PROJECT" --quit \
	--log-file "$BENCHMARK_ROOT/import.log" >/dev/null 2>&1

CREW_RESOURCE_BENCHMARK_COUNTS="$COUNTS" \
	"$GODOT_EXECUTABLE" --headless --path "$BENCHMARK_PROJECT" \
		--script res://benchmark.gd
