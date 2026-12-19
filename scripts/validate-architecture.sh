#!/usr/bin/env bash
set -euo pipefail

REPOSITORY_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPOSITORY_ROOT"

failures=0

for required_path in addons/crew/plugin.cfg addons/crew/plugin.gd addons/crew/core/metadata \
	addons/crew/core/projection addons/crew/core/sources addons/crew/editor; do
	if [ ! -e "$required_path" ]; then
		echo "required CREW path is missing: $required_path"
		failures=1
	fi
done

if rg -n "ProjectSettings\." addons/crew/core/metadata addons/crew/core/projection addons/crew/core/sources; then
	echo "metadata, projection, and source core must not read ProjectSettings"
	failures=1
fi

if rg -n "addons/crew/(editor|integrations|content|catalog|storage)" \
	addons/crew/core/metadata addons/crew/core/projection addons/crew/core/sources; then
	echo "metadata/projection/source core imports an outer integration boundary"
	failures=1
fi

if rg -n "CREWRuntime|CREWDatabase|SaveSlot|ManagedContent|DirectContent|Migration" \
	addons/crew/plugin.gd addons/crew/editor addons/crew/core/configuration; then
	echo "default composition references an obsolete product or storage concept"
	failures=1
fi

if rg -n "preload\(.*(mcp|runtime|database|migration|save|content)" addons/crew/plugin.gd; then
	echo "optional or obsolete features are preloaded by the default plugin"
	failures=1
fi

if ! rg -q 'version="0\.9\.[0-9]+"' addons/crew/plugin.cfg; then
	echo "plugin.cfg must declare a 0.9.x development release"
	failures=1
fi

if ! rg -q 'config/features=.*"4\.7"' project.godot; then
	echo "project.godot must target Godot 4.7"
	failures=1
fi

if [ "$failures" -ne 0 ]; then
	exit 1
fi

echo "CREW architecture boundaries passed."
