@tool
extends EditorPlugin

const ScriptEditorBridge := preload("res://addons/md_preview/editor/script_editor_bridge.gd")
const MarkdownDocumentTracker := preload("res://addons/md_preview/editor/markdown_document_tracker.gd")
const PreviewPanel := preload("res://addons/md_preview/preview/preview_panel.gd")
const METADATA_SECTION: String = "md_preview"
const METADATA_VISIBLE: String = "preview_visible"
const TOGGLE_NAME: StringName = &"MarkdownPreviewToggle"

var _bridge: ScriptEditorBridge
var _tracker: MarkdownDocumentTracker
var _panel: PreviewPanel
var _toggle: Button


func _enter_tree() -> void:
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	_bridge = ScriptEditorBridge.new(script_editor)
	if not _bridge.is_supported():
		push_warning("Markdown Preview: the script editor layout of this Godot version is not supported.")
		return
	_panel = PreviewPanel.new()
	_panel.visible = false
	_bridge.split().add_child(_panel)
	_toggle = Button.new()
	_toggle.name = TOGGLE_NAME
	_toggle.text = "Preview"
	_toggle.tooltip_text = "Show or hide the Markdown preview."
	_toggle.toggle_mode = true
	_toggle.flat = true
	_toggle.button_pressed = _is_preview_wanted()
	_toggle.visible = false
	_toggle.toggled.connect(_on_toggled)
	_bridge.menu_bar().add_child(_toggle)
	_tracker = MarkdownDocumentTracker.new()
	_tracker.setup(_bridge, script_editor)
	_tracker.document_shown.connect(_on_document_shown)
	_tracker.document_changed.connect(_on_document_changed)
	_tracker.document_hidden.connect(_on_document_hidden)
	add_child(_tracker)


func _exit_tree() -> void:
	for node: Node in [_tracker, _panel, _toggle]:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_tracker = null
	_panel = null
	_toggle = null


func _on_document_shown(path: String, text: String) -> void:
	_panel.show_document(path, text)
	_toggle.visible = true
	_panel.visible = _toggle.button_pressed


func _on_document_changed(path: String, text: String) -> void:
	_panel.show_document(path, text)


func _on_document_hidden() -> void:
	_toggle.visible = false
	_panel.visible = false


func _on_toggled(pressed: bool) -> void:
	EditorInterface.get_editor_settings().set_project_metadata(METADATA_SECTION, METADATA_VISIBLE, pressed)
	_panel.visible = pressed and not _tracker.current_path().is_empty()


func _is_preview_wanted() -> bool:
	return EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, METADATA_VISIBLE, true)
