@tool
extends VBoxContainer

const MermaidRenderer := preload("res://addons/md_preview/mermaid/mermaid_renderer.gd")
const FencedBlockSplitter := preload("res://addons/md_preview/preview/fenced_block_splitter.gd")
const DiagramView := preload("res://addons/md_preview/preview/diagram_view.gd")
const PANEL_NAME: StringName = &"MarkdownPreviewPanel"

@export_range(120, 2000, 10) var minimum_width: int = 320
@export_range(0, 64, 1) var block_spacing: int = 12

var _renderer: MermaidRenderer
var _title: Label
var _content: VBoxContainer
var _text: String = ""
var _diagrams: Dictionary = {}


func _init() -> void:
	name = PANEL_NAME
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = Label.new()
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_title)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_content)


func _ready() -> void:
	custom_minimum_size.x = minimum_width
	_content.add_theme_constant_override("separation", block_spacing)


func set_renderer(renderer: MermaidRenderer) -> void:
	_renderer = renderer
	_renderer.diagram_ready.connect(_on_diagram_ready)
	_renderer.diagram_failed.connect(_on_diagram_failed)


func show_document(path: String, text: String) -> void:
	_title.text = path
	_title.tooltip_text = path
	_text = text
	_rebuild()


func refresh() -> void:
	for views: Array in _diagrams.values():
		for view: DiagramView in views:
			view.queue_free()
	_diagrams.clear()
	_rebuild()


func displayed_text() -> String:
	return _text


func diagram_count(status: DiagramView.Status) -> int:
	var count: int = 0
	for views: Array in _diagrams.values():
		for view: DiagramView in views:
			if view.status() == status:
				count += 1
	return count


func _rebuild() -> void:
	var reusable: Dictionary = _diagrams
	_diagrams = {}
	for child: Node in _content.get_children():
		_content.remove_child(child)
		if not child is DiagramView:
			child.queue_free()
	for segment: Dictionary in FencedBlockSplitter.split(_text):
		if segment["kind"] == FencedBlockSplitter.KIND_MERMAID and _renderer != null:
			_content.add_child(_diagram_for(segment["content"], reusable))
		else:
			_content.add_child(_text_block(segment["content"]))
	for views: Array in reusable.values():
		for view: DiagramView in views:
			view.queue_free()


func _diagram_for(source: String, reusable: Dictionary) -> DiagramView:
	var key: String = _renderer.key_for(source)
	var candidates: Array = reusable.get(key, [])
	var view: DiagramView = candidates.pop_back() if not candidates.is_empty() else DiagramView.new()
	if not _diagrams.has(key):
		_diagrams[key] = []
	(_diagrams[key] as Array).append(view)
	if view.status() != DiagramView.Status.READY:
		_renderer.request(source)
	return view


func _text_block(content: String) -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.bbcode_enabled = false
	label.fit_content = true
	label.selection_enabled = true
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.text = content
	return label


func _on_diagram_ready(key: String, texture: Texture2D) -> void:
	for view: DiagramView in _diagrams.get(key, []):
		view.show_texture(texture, _renderer.display_scale() * EditorInterface.get_editor_scale())


func _on_diagram_failed(key: String, message: String) -> void:
	for view: DiagramView in _diagrams.get(key, []):
		view.show_error(message)
