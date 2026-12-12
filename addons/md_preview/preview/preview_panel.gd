@tool
extends VBoxContainer

signal file_link_activated(path: String, anchor: String)
signal web_link_activated(url: String)

const MermaidRenderer := preload("res://addons/md_preview/mermaid/mermaid_renderer.gd")
const PreviewStyle := preload("res://addons/md_preview/preview/preview_style.gd")
const BlockViewBuilder := preload("res://addons/md_preview/preview/block_view_builder.gd")
const DocumentView := preload("res://addons/md_preview/preview/document_view.gd")
const DiagramView := preload("res://addons/md_preview/preview/diagram_view.gd")
const ImageLoader := preload("res://addons/md_preview/preview/image_loader.gd")
const LinkTarget := preload("res://addons/md_preview/preview/link_target.gd")
const PANEL_NAME: StringName = &"MarkdownPreviewPanel"

@export_range(120, 2000, 10) var minimum_width: int = 320

var _renderer: MermaidRenderer
var _style: PreviewStyle
var _error_color: Color = Color.RED
var _title: Label
var _scroll: ScrollContainer
var _margin: MarginContainer
var _document: DocumentView
var _images: ImageLoader = ImageLoader.new()
var _path: String = ""
var _text: String = ""
var _diagrams: Dictionary = {}


func _init() -> void:
	name = PANEL_NAME
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = Label.new()
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_title)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_margin)
	_document = DocumentView.new()
	_margin.add_child(_document)


func _ready() -> void:
	custom_minimum_size.x = minimum_width


func setup(renderer: MermaidRenderer, style: PreviewStyle, error_color: Color) -> void:
	if _renderer == null:
		_renderer = renderer
		_renderer.diagram_ready.connect(_on_diagram_ready)
		_renderer.diagram_failed.connect(_on_diagram_failed)
	_style = style
	_error_color = error_color
	for side: String in ["left", "top", "right", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, style.padding * 2)
	_document.configure(style, BlockViewBuilder.new(style, _diagram_for, _load_image, activate_link))
	_diagrams = {}
	if not _text.is_empty():
		_document.show_markdown(_text)


func show_document(path: String, text: String) -> void:
	if path != _path:
		_document.clear()
		_diagrams = {}
		_scroll.scroll_vertical = 0
	_path = path
	_text = text
	_title.text = path
	_title.tooltip_text = path
	_document.show_markdown(text)


func refresh() -> void:
	_document.clear()
	_diagrams = {}
	_document.show_markdown(_text)


func displayed_text() -> String:
	return _text


func current_path() -> String:
	return _path


func block_count() -> int:
	return _document.block_count()


func scroll_to_anchor(anchor: String) -> bool:
	var view: Control = _document.anchor_view(anchor)
	if view == null:
		return false
	_scroll.scroll_vertical = int(view.global_position.y - _document.global_position.y)
	return true


func diagram_count(status: DiagramView.Status) -> int:
	var count: int = 0
	for views: Array in _diagrams.values():
		for view: Variant in views:
			if is_instance_valid(view) and (view as DiagramView).is_inside_tree() and (view as DiagramView).status() == status:
				count += 1
	return count


func _diagram_for(source: String) -> Control:
	var key: String = _renderer.key_for(source)
	var view: DiagramView = DiagramView.new(key)
	var views: Array = _diagrams.get(key, []).filter(func(existing: Variant) -> bool: return is_instance_valid(existing))
	views.append(view)
	_diagrams[key] = views
	_renderer.request(source)
	return view


func _load_image(destination: String) -> Texture2D:
	return _images.load_texture(destination, _path)


func activate_link(destination: String) -> void:
	var target: LinkTarget = LinkTarget.new(destination, _path)
	match target.kind:
		LinkTarget.Kind.ANCHOR:
			scroll_to_anchor(target.anchor)
		LinkTarget.Kind.WEB:
			web_link_activated.emit(target.target)
		LinkTarget.Kind.FILE:
			if target.target == _path and not target.anchor.is_empty():
				scroll_to_anchor(target.anchor)
			else:
				file_link_activated.emit(target.target, target.anchor)


func _on_diagram_ready(key: String, texture: Texture2D) -> void:
	for view: Variant in _diagrams.get(key, []):
		if is_instance_valid(view):
			(view as DiagramView).show_texture(texture, _renderer.display_scale() * _style.scale)


func _on_diagram_failed(key: String, message: String) -> void:
	for view: Variant in _diagrams.get(key, []):
		if is_instance_valid(view):
			(view as DiagramView).show_error(message, _error_color)
