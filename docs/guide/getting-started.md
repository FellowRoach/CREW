# Create your first workspace

This guide takes you from one Resource script to a visible CREW table. The
short version is:

```text
Resource script → metadata (optional) → source folder → Resource type → rows
```

::: tip Keep the first pass small
Start with one Resource type and two or three `.tres` files. Add metadata only
when a behavior needs an explicit meaning, such as identity or a relationship.
:::

## 1. Define the Resource schema

```gdscript
@tool
class_name ItemDefinition
extends Resource

@export var id: StringName
@export var display_name: StringName
@export var price: int = 0
```

Save the script in the project. It is the authoritative schema.

## 2. Add optional semantics

```gdscript
static func crew_metadata() -> CREWDefinitionMetadata:
    return CREWDefinitionMetadata.create({
        &"id": CREWPropertyMetadata.new().identity().required().unique(),
        &"display_name": CREWPropertyMetadata.new().localized().required(),
    })
```

Names and current values have no implicit meaning.

## 3. Create instances and open a folder

Create a few `.tres` or `.res` instances in a project-owned content folder.
Enable CREW, open the workbench, and choose that folder, or set it under
**Project → Project Settings → CREW → Content Folder**. Navigate from
**Sources** to the reflected Resource type and then to its definitions.

If the type does not appear, check that the script extends `Resource`, is
inside the project, and is attached to the instances you are scanning.

## 4. Inspect and query

The workbench generates a tabular projection for SELECT-style inspection. Game
code can continue to use ordinary Godot APIs:

```gdscript
var item := load("res://content/items/iron_sword.tres") as ItemDefinition
print(item.display_name)
```

For filtering in the editor, enable **WHERE**, choose a property, and select an
operator. For runtime filtering, use the same intent through a repository:

```gdscript
var affordable := repository.collection(ItemDefinition) \
    .where_column(&"price").less_than(100) \
    .all()
```

## 5. Edit with Godot

Select a row and press **Enter**, or double-click a property. CREW opens the
same Resource in Godot's native Inspector and focuses the matching property.
Godot remains responsible for undo, redo, and persistence.

::: warning No second editor
The table is a read-oriented projection. It does not create a parallel cell
editor for arrays, subresources, or complex Variants.
:::

## Where to go next

For constructed fluent lookup and page-scoped indexing across a configured
folder, see [Runtime Resource usage](./runtime-resources) and
[Indexing and performance](./performance). The repository is explicitly
constructed by the game and is not an autoload.

No database, save slot, migration, or runtime CREW service is needed.
