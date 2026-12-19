@tool
class_name CREWResourceSourceSetupPanel
extends PanelContainer
## First-run source setup. The selected folder is persisted by the workbench.

signal choose_requested

@onready var _choose: Button = %Choose
@onready var _explanation: Label = %Explanation

const DEFAULT_EXPLANATION := "Choose the project folder that contains the .tres and .res files you want CREW to inspect. CREW saves it as a project setting, so the choice can be shared with the project and changed later from Project Settings."


func _ready() -> void:
	_choose.pressed.connect(func() -> void: choose_requested.emit())


func show_setup() -> void:
	visible = true
	_explanation.text = DEFAULT_EXPLANATION


func hide_setup() -> void:
	visible = false


func show_error(message: String) -> void:
	visible = true
	_explanation.text = message
