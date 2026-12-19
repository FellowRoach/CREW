# Introduction

CREW is a Resource-first content workbench. It reflects custom Godot Resource
scripts, discovers their `.tres` and `.res` instances, and presents generated
tabular projections for inspection and authoring.

The public product is CREW; `CREW*` names in the examples are the compatible
technical API namespace and remain unchanged for now.

The game remains free to load those files directly. CREW does not become the
save format, runtime state manager, migration system, or translation runtime.

The default flow is:

```text
Resource script → optional metadata → source folder → projection → query/editor
```

See [Create your first workspace](./getting-started) for the smallest useful
setup and [Core boundaries](../architecture/core) for the dependency rules.
