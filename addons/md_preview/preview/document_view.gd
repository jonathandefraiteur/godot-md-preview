@tool
extends VBoxContainer

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const MarkdownParser := preload("res://addons/md_preview/markdown/markdown_parser.gd")
const PreviewStyle := preload("res://addons/md_preview/preview/preview_style.gd")
const BlockViewBuilder := preload("res://addons/md_preview/preview/block_view_builder.gd")
const LinkTarget := preload("res://addons/md_preview/preview/link_target.gd")

var _builder: BlockViewBuilder
var _style: PreviewStyle
var _blocks: Dictionary = {}
var _anchors: Dictionary = {}


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func configure(style: PreviewStyle, builder: BlockViewBuilder) -> void:
	_style = style
	_builder = builder
	add_theme_constant_override("separation", style.block_spacing)
	clear()


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_blocks = {}
	_anchors = {}


func show_markdown(text: String) -> void:
	var document: MdNode = MarkdownParser.parse(text)
	var lines: PackedStringArray = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
	var references: int = document.references.hash()
	var previous: Dictionary = _blocks
	_blocks = {}
	_anchors = {}
	var wanted: Array[Control] = []
	var heading_texts: PackedStringArray = []
	var heading_views: Array[Control] = []
	for child: RefCounted in document.children:
		var block: MdNode = child as MdNode
		var key: String = "%d|%d|%s" % [block.type, references, "\n".join(lines.slice(block.start_line - 1, block.end_line))]
		var reusable: Array = previous.get(key, [])
		var view: Control = reusable.pop_back() if not reusable.is_empty() else _builder.build(block)
		if view == null:
			continue
		if not _blocks.has(key):
			_blocks[key] = []
		(_blocks[key] as Array).append(view)
		wanted.append(view)
		if block.type == MdNode.Type.HEADING:
			heading_texts.append(block.plain_text())
			heading_views.append(view)
	for views: Array in previous.values():
		for view: Control in views:
			remove_child(view)
			view.queue_free()
	for index: int in wanted.size():
		var view: Control = wanted[index]
		if view.get_parent() == null:
			add_child(view)
		if view.get_index() != index:
			move_child(view, index)
	var slugs: PackedStringArray = LinkTarget.unique_slugs(heading_texts)
	for index: int in slugs.size():
		_anchors[slugs[index]] = heading_views[index]


func anchor_view(anchor: String) -> Control:
	return _anchors.get(LinkTarget.slug(anchor), _anchors.get(anchor, null))


func block_count() -> int:
	return get_child_count()
