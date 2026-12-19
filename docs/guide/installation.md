# Installation

CREW supports Godot 4.7.x. Copy `addons/crew` into the project, enable CREW
under **Project → Project Settings → Plugins**, and open its main screen.

The default path needs no autoload and creates no database. Set the content
folder under **Project → Project Settings → CREW → Content Folder**, or use the
first-run setup button in the workbench. A project may also keep one
version-controlled configuration Resource at:

```text
res://.crew/project_configuration.tres
```

The plugin's core dependencies are available even when optional packages,
MCP, or other integrations are absent.
