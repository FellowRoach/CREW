# Compatibility

CREW currently targets Godot 4.7.x. The project is released on the 0.9.x line,
so the public API may still change before 1.0.

The supported default path is the Resource source and metadata/projection core.
Optional source adapters and integrations may have additional requirements.
When an environment lacks an optional dependency, the default plugin must still
load and report a structured configuration diagnostic.
