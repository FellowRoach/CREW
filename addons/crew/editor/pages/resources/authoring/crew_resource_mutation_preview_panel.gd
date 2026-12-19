@tool
class_name CREWResourceMutationPreviewPanel
extends PanelContainer
## Scene-backed review surface for one Resource mutation ticket.

signal commit_requested
signal cancel_requested

@onready var _summary: Label = %Summary
@onready var _details: Label = %Details
@onready var _diagnostics: Label = %Diagnostics
@onready var _commit: Button = %Commit
@onready var _cancel: Button = %Cancel


func _ready() -> void:
	_commit.pressed.connect(func() -> void: commit_requested.emit())
	_cancel.pressed.connect(func() -> void: cancel_requested.emit())
	clear_preview()


func show_preview(preview: CREWResourceMutationPreview) -> void:
	if preview == null or preview.ticket == null:
		clear_preview()
		return
	visible = true
	_summary.text = preview.summary
	var target := preview.ticket.target_locator
	var target_text := ""
	if not target.is_empty() and target != preview.ticket.locator:
		target_text = " → %s" % target
	_details.text = (
			"Dry run — nothing has changed yet.\nOperation: %s | Source: %s%s | Revision: %s"
			% [
				_operation_name(preview.ticket.operation),
				preview.ticket.locator,
				target_text,
				preview.ticket.expected_revision if not preview.ticket.expected_revision.is_empty() else "not required",
			]
	)
	if preview.diagnostics == null or preview.diagnostics.is_empty():
		_diagnostics.text = "No preview diagnostics."
	else:
		var diagnostic_lines := PackedStringArray()
		for entry in preview.diagnostics.entries:
			diagnostic_lines.append("[%s] %s" % [entry.code, entry.message])
		_diagnostics.text = "\n".join(diagnostic_lines)
	_commit.disabled = not preview.is_successful()
	_commit.text = "Confirm Delete" if preview.destructive else "Commit Change"


func clear_preview() -> void:
	visible = false
	_summary.text = "No pending mutation preview."
	_details.text = ""
	_diagnostics.text = ""
	_commit.disabled = true
	_commit.text = "Commit Change"


func _operation_name(operation: int) -> String:
	match operation:
		CREWResourceMutationTicket.Operation.CREATE:
			return "Create"
		CREWResourceMutationTicket.Operation.UPDATE:
			return "Update"
		CREWResourceMutationTicket.Operation.MOVE:
			return "Move"
		CREWResourceMutationTicket.Operation.DELETE:
			return "Delete"
	return "Unknown"
