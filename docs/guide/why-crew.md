# Why CREW?

Godot Resources are pleasant to use in game code and version control, but a
folder full of instances is difficult to inspect, filter, validate, or edit in
bulk. A database-first tool solves those ergonomics by making the database the
authoritative schema, which is too much infrastructure for many projects.

CREW keeps the useful ergonomics while leaving authority with Godot:

| Concern | CREW boundary |
| --- | --- |
| Structure and types | Custom Resource script |
| Content instances | `.tres`/`.res` files |
| Bulk inspection | Generated tabular projections |
| Semantics | Explicit typed metadata |
| Runtime loading | Game code and Godot ResourceLoader |
| Runtime saves | Game-owned format and policy |

This makes the smallest workflow useful immediately, while packages, patches,
catalogs, and MCP remain optional for projects that need them.
