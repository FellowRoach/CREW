# Resource definitions

## The schema is the Resource script

Godot custom Resource declarations provide property names, Variant types,
native Resource types, defaults, hints, usage flags, and scripts. CREW copies
that declared information into `CREWPropertyDescriptor` values.

## Add meaning without duplicating the schema

`CREWPropertyMetadata` is intentionally sparse. It can mark identity,
requiredness, uniqueness, localization, relationships, patch policy, collection
item keys, validation IDs, and workbench presentation. It must
not repeat a declared type or infer semantics from a name such as `id`.

## What metadata changes

Reflected property order remains the declaration order. Metadata does not
reorder the spreadsheet. An explicit identity is the current source-backed
lookup index, so `.unique()` is only valid when chained on that identity. The
workbench validates required nulls and duplicate indexed identities without
mutating the Resource, and marks the affected headers and cells with feedback.

### Relationships

For relationships, a nested Resource already contains a native reference and
opens directly in Godot's Inspector. Use `.relationship(&"TargetClass")` for a
scalar identity reference that CREW should resolve on Enter; missing, ambiguous,
or unavailable targets are reported in the workbench status.

## Diagnostics and sidecars

Metadata keys are validated against current declarations. Deleted or renamed
properties, incompatible policies, duplicate identities, and invalid metadata
produce structured diagnostics. A definition without identity remains useful
for ordinary editing; package, patch, and catalog features explain when an
explicit stable identity is required.

Third-party scripts can use a sidecar metadata source once that optional feature
is enabled. Sidecars resolve to the same typed metadata object as inline data.
