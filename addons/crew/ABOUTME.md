# CREW

CREW (Content Resource Editing Workbench) is a Godot editor plugin for
authoring, inspecting, querying, validating, and organizing ordinary custom
Resources. The Resource script remains the schema, `.tres` and `.res` remain
normal Godot files, and the game remains responsible for runtime state,
modding policy, saves, and lifecycle decisions.

This file ships with the installed addon so the plugin’s purpose and product
boundary remain visible from the project itself.

For practical setup, metadata authoring, runtime usage, and AI-assisted
project work, read [`README.md`](README.md) and [`AGENTS.md`](AGENTS.md) in
this directory.

CREW does not install an autoload, database, save system, migration system, or
executable mod loader. It provides editor and runtime
building blocks over ordinary Godot Resources; the game remains in control of
runtime lifecycle and content policy.

Documentation: <https://joaofranciscoguarda.github.io/GDSQL-spin-off/>
