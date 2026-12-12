@tool
extends EditorPlugin

const ScriptEditorBridge := preload("res://addons/md_preview/editor/script_editor_bridge.gd")
const MarkdownDocumentTracker := preload("res://addons/md_preview/editor/markdown_document_tracker.gd")
const PreviewPanel := preload("res://addons/md_preview/preview/preview_panel.gd")
const MermaidRenderer := preload("res://addons/md_preview/mermaid/mermaid_renderer.gd")
const METADATA_SECTION: String = "md_preview"
const METADATA_VISIBLE: String = "preview_visible"
const TOGGLE_NAME: StringName = &"MarkdownPreviewToggle"
const RENDERER_NAME: StringName = &"MarkdownPreviewMermaidRenderer"
const SETTING_BROWSER_PATH: String = "markdown_preview/mermaid/browser_path"
const SETTING_RENDER_SCALE: String = "markdown_preview/mermaid/render_scale"
const SETTING_THEME: String = "markdown_preview/mermaid/theme"
const THEME_FOLLOW_EDITOR: String = "follow_editor"
const THEME_CHOICES: String = "follow_editor,default,dark,forest,neutral"
const DARK_LUMINANCE: float = 0.5

var _bridge: ScriptEditorBridge
var _tracker: MarkdownDocumentTracker
var _panel: PreviewPanel
var _toggle: Button
var _renderer: MermaidRenderer


func _enter_tree() -> void:
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	_bridge = ScriptEditorBridge.new(script_editor)
	if not _bridge.is_supported():
		push_warning("Markdown Preview: the script editor layout of this Godot version is not supported.")
		return
	_register_settings()
	_renderer = MermaidRenderer.new()
	_renderer.name = RENDERER_NAME
	_renderer.setup(EditorInterface.get_editor_paths().get_cache_dir().path_join("markdown_preview"))
	_apply_settings()
	add_child(_renderer)
	_panel = PreviewPanel.new()
	_panel.visible = false
	_panel.set_renderer(_renderer)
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
	EditorInterface.get_editor_settings().settings_changed.connect(_on_settings_changed)


func _exit_tree() -> void:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	if settings.settings_changed.is_connected(_on_settings_changed):
		settings.settings_changed.disconnect(_on_settings_changed)
	for node: Node in [_tracker, _panel, _toggle, _renderer]:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_tracker = null
	_panel = null
	_toggle = null
	_renderer = null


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


func _on_settings_changed() -> void:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	var changed: PackedStringArray = settings.get_changed_settings()
	_tracker.protect_markdown_indentation.call_deferred()
	var relevant: bool = false
	for setting: String in changed:
		if setting.begins_with("markdown_preview/") or setting.begins_with("interface/theme/"):
			relevant = true
	if relevant and _apply_settings():
		_panel.refresh()


func _is_preview_wanted() -> bool:
	return EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, METADATA_VISIBLE, true)


func _register_settings() -> void:
	_add_setting(SETTING_BROWSER_PATH, "", TYPE_STRING, PROPERTY_HINT_GLOBAL_FILE, "")
	_add_setting(SETTING_RENDER_SCALE, 2.0, TYPE_FLOAT, PROPERTY_HINT_RANGE, "1,4,0.5")
	_add_setting(SETTING_THEME, THEME_FOLLOW_EDITOR, TYPE_STRING, PROPERTY_HINT_ENUM, THEME_CHOICES)


func _add_setting(setting: String, default_value: Variant, type: Variant.Type, hint: PropertyHint, hint_string: String) -> void:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	if not settings.has_setting(setting):
		settings.set_setting(setting, default_value)
	settings.set_initial_value(setting, default_value, false)
	settings.add_property_info({"name": setting, "type": type, "hint": hint, "hint_string": hint_string})


func _apply_settings() -> bool:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	var browser_path: String = settings.get_setting(SETTING_BROWSER_PATH)
	var render_scale: float = settings.get_setting(SETTING_RENDER_SCALE)
	var theme: String = _mermaid_theme(settings)
	var changed: bool = browser_path != _renderer.browser_path or render_scale != _renderer.render_scale or theme != _renderer.theme
	_renderer.browser_path = browser_path
	_renderer.render_scale = render_scale
	_renderer.theme = theme
	return changed


func _mermaid_theme(settings: EditorSettings) -> String:
	var chosen: String = settings.get_setting(SETTING_THEME)
	if chosen != THEME_FOLLOW_EDITOR:
		return chosen
	var base_color: Color = settings.get_setting("interface/theme/base_color")
	return "dark" if base_color.get_luminance() < DARK_LUMINANCE else "default"
