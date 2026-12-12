@tool
extends EditorPlugin

const ScriptEditorBridge := preload("res://addons/md_preview/editor/script_editor_bridge.gd")
const MarkdownDocumentTracker := preload("res://addons/md_preview/editor/markdown_document_tracker.gd")
const PreviewPanel := preload("res://addons/md_preview/preview/preview_panel.gd")
const MermaidRenderer := preload("res://addons/md_preview/mermaid/mermaid_renderer.gd")
const PreviewStyle := preload("res://addons/md_preview/preview/preview_style.gd")
const PreviewWidthKeeper := preload("res://addons/md_preview/editor/preview_width_keeper.gd")
const PreviewLayout := preload("res://addons/md_preview/editor/preview_layout.gd")
const ViewModeBar := preload("res://addons/md_preview/editor/view_mode_bar.gd")
const SCENE_EXTENSIONS: PackedStringArray = ["tscn", "scn"]
const RESOURCE_EXTENSIONS: PackedStringArray = ["gd", "tres", "res", "gdshader"]
const METADATA_SECTION: String = "md_preview"
const METADATA_MODE: String = "view_mode"
const METADATA_STACKED: String = "stacked"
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
var _modes: ViewModeBar
var _layout: PreviewLayout
var _renderer: MermaidRenderer
var _width_keeper: PreviewWidthKeeper
var _pending_anchor: Dictionary = {}


func _enter_tree() -> void:
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	_bridge = ScriptEditorBridge.new(script_editor)
	if not _bridge.is_supported():
		push_warning("Markdown & Mermaid Preview: the script editor layout of this Godot version is not supported.")
		return
	_register_settings()
	_renderer = MermaidRenderer.new()
	_renderer.name = RENDERER_NAME
	_renderer.setup(EditorInterface.get_editor_paths().get_cache_dir().path_join("markdown_preview"))
	_apply_settings()
	add_child(_renderer)
	_panel = PreviewPanel.new()
	_panel.visible = false
	_bridge.split().add_child(_panel)
	_width_keeper = PreviewWidthKeeper.new()
	_width_keeper.setup(_bridge.split(), _panel)
	add_child(_width_keeper)
	_apply_style()
	_panel.file_link_activated.connect(_on_file_link)
	_panel.web_link_activated.connect(_on_web_link)
	EditorInterface.get_base_control().theme_changed.connect(_apply_style)
	_layout = PreviewLayout.new()
	_layout.setup(_bridge.split(), _bridge.editor_column(), _bridge.tabs(), _panel, _width_keeper)
	add_child(_layout)
	_modes = ViewModeBar.new()
	_modes.visible = false
	_modes.mode = _saved_mode()
	_modes.stacked = EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, METADATA_STACKED, false)
	_modes.set_icons(EditorInterface.get_editor_theme())
	_modes.mode_changed.connect(_on_mode_changed)
	_bridge.menu_bar().add_child(_modes)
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
	var base: Control = EditorInterface.get_base_control()
	if base.theme_changed.is_connected(_apply_style):
		base.theme_changed.disconnect(_apply_style)
	if _layout != null:
		_layout.restore()
	for node: Node in [_layout, _width_keeper, _tracker, _panel, _modes, _renderer]:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_tracker = null
	_panel = null
	_modes = null
	_layout = null
	_renderer = null


func _on_document_shown(path: String, text: String) -> void:
	_panel.show_document(path, text)
	_modes.visible = true
	_layout.apply(_modes.mode, _modes.stacked, true)
	if _pending_anchor.get("path", "") == path:
		_panel.scroll_to_anchor.call_deferred(_pending_anchor["anchor"])
	_pending_anchor = {}


func _on_web_link(url: String) -> void:
	OS.shell_open(url)


func _on_file_link(path: String, anchor: String) -> void:
	if not FileAccess.file_exists(path):
		push_warning("Markdown & Mermaid Preview: %s does not exist." % path)
		return
	var extension: String = path.get_extension().to_lower()
	if SCENE_EXTENSIONS.has(extension):
		EditorInterface.open_scene_from_path(path)
	elif RESOURCE_EXTENSIONS.has(extension):
		EditorInterface.edit_resource(load(path))
	elif _bridge.is_text_file(path):
		_pending_anchor = {"path": path, "anchor": anchor}
		if not _bridge.open_text_file(path):
			EditorInterface.select_file(path)
	else:
		EditorInterface.select_file(path)


func _apply_style() -> void:
	var style: PreviewStyle = PreviewStyle.new()
	style.read_theme(EditorInterface.get_editor_theme(), EditorInterface.get_editor_scale())
	var theme: Theme = EditorInterface.get_editor_theme()
	var error_color: Color = theme.get_color("error_color", "Editor") if theme.has_color("error_color", "Editor") else Color.RED
	_panel.setup(_renderer, style, error_color)
	if _modes != null:
		_modes.set_icons(EditorInterface.get_editor_theme())


func _on_document_changed(path: String, text: String) -> void:
	_panel.show_document(path, text)


func _on_document_hidden() -> void:
	_modes.visible = false
	_layout.apply(_modes.mode, _modes.stacked, false)


func _on_mode_changed(mode: ViewModeBar.Mode, stacked: bool) -> void:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	settings.set_project_metadata(METADATA_SECTION, METADATA_MODE, int(mode))
	settings.set_project_metadata(METADATA_SECTION, METADATA_STACKED, stacked)
	_layout.apply(mode, stacked, not _tracker.current_path().is_empty())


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


func _saved_mode() -> ViewModeBar.Mode:
	var saved: int = EditorInterface.get_editor_settings().get_project_metadata(METADATA_SECTION, METADATA_MODE, int(ViewModeBar.Mode.SPLIT))
	return saved as ViewModeBar.Mode if saved >= 0 and saved < ViewModeBar.Mode.size() else ViewModeBar.Mode.SPLIT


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
