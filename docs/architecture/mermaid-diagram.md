# Resource-first dependency map

```mermaid
flowchart TD
    Script["Godot custom Resource script"]
    Metadata["CREW metadata core"]
    Reflector["Resource reflector"]
    Sources["Definition source contracts"]
    ResourceSource[".tres/.res source adapter"]
    Projection["Tabular projection"]
    Query["Canonical query services"]
    Repository["Explicit Resource repository/collection"]
    Workbench["Editor workbench"]
    FolderWatcher["Editor folder watcher"]
    Catalog["Stable-ID content catalog"]
    Packages["Data-only packages"]
    Resolver["Layered patch resolver"]
    Optional["Optional catalogs/packages/MCP"]

    Script --> Reflector
    Metadata --> Reflector
    Reflector --> Projection
    Sources --> ResourceSource
    ResourceSource --> Projection
    Projection --> Query
    Query --> Repository
    Query --> Workbench
    Workbench --> FolderWatcher
    FolderWatcher --> ResourceSource
    ResourceSource --> Catalog
    Catalog --> Resolver
    Packages --> Resolver
    Resolver --> Query
    Query --> Optional
    Metadata --> Sources
    Metadata --> Query
```

## Runtime boundaries

```mermaid
flowchart LR
    Game["Game code"] --> Loader["Godot ResourceLoader"]
    Loader --> Files[".tres/.res files"]
    Workbench["CREW workbench"] --> Files
    Workbench --> Projection["Generated projection"]
    Projection --> Query["SELECT/query services"]
    Game -. explicit composition .-> Repository["Resource repository/collection"]
    Repository --> Projection["Generated projection"]
    Game -. optional domain service .-> Availability["Availability projection"]
    Availability --> Repository
    Game -. optional lookup .-> Catalog["Optional CREW catalog"]
    Catalog -. no save handling .-> Files
```

The workbench and game can both use the same ordinary Resource files. CREW
does not install a runtime autoload or mediate game saves.
