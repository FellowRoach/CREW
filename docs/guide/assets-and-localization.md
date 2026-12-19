# Assets and localization

Native typed Resource properties already preserve external assets and
subresources through Godot serialization. CREW does not force every Resource
through a custom locator or duplicate Godot's storage semantics in metadata.

Logical references are useful for deferred loading, package-relative assets, or
external scopes. The resolver owns physical paths and loading policy.

Localized properties store translation keys. CREW may validate and edit keys,
but Godot's TranslationServer remains the runtime translation service. No `_key`
suffix or project-name prefix is inferred.
