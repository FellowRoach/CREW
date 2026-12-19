<div align="center">

# CREW

**Content Resource Editing Workbench — Godot 内容资源编辑工作台**

[English](README.md) | **简体中文**

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godot-engine&logoColor=white)](https://godotengine.org)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Status: pre-1.0](https://img.shields.io/badge/status-pre--1.0-f59e0b)](docs/guide/compatibility.md)

</div>

CREW 是一个以 Godot `Resource` 为核心的内容工作台。它可以检查、查询、
验证和批量处理普通的自定义 Resource，同时保留 Godot 原生的加载、撤销/重做
和 Inspector 编辑行为。

## 基础流程

1. 创建一个自定义 `Resource` 脚本；导出属性就是结构定义。
2. 按需添加 `CREWDefinitionMetadata`，声明 identity、语言、本地资源或显示语义。
3. 在 CREW 中选择项目内的 `res://` 内容目录。
4. 选择 Resource 类型，使用表格、WHERE 条件和分页查看内容。
5. 选择行并按 Enter 或双击，使用 Godot 原生 Inspector 编辑 Resource。
6. 游戏代码继续使用普通的 `ResourceLoader` 或 `load()` 加载同一个 `.tres`/`.res` 文件。

```gdscript
@tool
class_name ItemDefinition
extends Resource

@export var id: StringName
@export var display_name: StringName
@export var cost: int = 0
```

## Patching 与属性更新

单个已授权 Resource 的普通编辑由 Godot 原生 Inspector 负责，不需要额外的
数据库提交或第二套保存流程。CREW 会在 Resource 发生变化后刷新表格。

可选的 semantic patch 用于内容包或非破坏性的内容变体：它根据稳定 identity
和属性路径，在内存中复制 Resource 并应用 `set`、`unset`、`merge`、`insert`、
`remove` 操作；原始 `.tres`/`.res` 文件不会被修改。它不执行代码、不修改 UI，
也不是存档系统。

```json
{
  "mod_id": "balance_mod",
  "patches": [
    {
      "target": {"collection": "items", "id": "iron_sword"},
      "operations": [{"op": "set", "path": "cost", "value": 15}]
    }
  ]
}
```

详细说明请阅读 [CREW 文档](docs/index.md)、[快速开始](docs/guide/getting-started.md)、
[可选功能](docs/guide/optional-features.md) 和 [API 参考](docs/guide/api-reference.md)。

## 当前边界

- 默认工作流不需要 autoload、数据库或运行时服务。
- 游戏负责存档、运行时进度和可用性规则。
- MCP、内容包和 patch 是可选能力。
- CREW 当前为 pre-1.0，支持 Godot 4.7。

公共产品名称是 CREW。现有的 `CREW*` 类名、`addons/crew` 技术目录和 `.crew`
配置路径暂时保留，以避免在 pre-1.0 迁移完成前破坏技术 API。

CREW 使用 [MIT License](LICENSE) 发布。
