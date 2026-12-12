@tool
extends RefCounted

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const PreviewStyle := preload("res://addons/md_preview/preview/preview_style.gd")
const InlineBbcode := preload("res://addons/md_preview/preview/inline_bbcode.gd")
const FittedTexture := preload("res://addons/md_preview/preview/fitted_texture.gd")
const MERMAID_LANGUAGE: String = "mermaid"
const LINKS_META: StringName = &"md_links"
const ALIGNMENTS: Dictionary = {
	MdNode.Alignment.NONE: HORIZONTAL_ALIGNMENT_LEFT,
	MdNode.Alignment.LEFT: HORIZONTAL_ALIGNMENT_LEFT,
	MdNode.Alignment.CENTER: HORIZONTAL_ALIGNMENT_CENTER,
	MdNode.Alignment.RIGHT: HORIZONTAL_ALIGNMENT_RIGHT,
}

static var _html_comment: RegEx = RegEx.create_from_string("^\\s*<!--[\\s\\S]*-->\\s*$")

var _style: PreviewStyle
var _inline: InlineBbcode
var _diagram_factory: Callable
var _image_loader: Callable
var _link_handler: Callable


func _init(style: PreviewStyle, diagram_factory: Callable, image_loader: Callable, link_handler: Callable) -> void:
	_style = style
	_inline = InlineBbcode.new(style.code_color, style.code_background, style.link_color, style.muted_color)
	_diagram_factory = diagram_factory
	_image_loader = image_loader
	_link_handler = link_handler


func build(node: MdNode, depth: int = 0) -> Control:
	match node.type:
		MdNode.Type.PARAGRAPH:
			return _paragraph(node)
		MdNode.Type.HEADING:
			return _heading(node)
		MdNode.Type.CODE_BLOCK:
			return _code_block(node)
		MdNode.Type.HTML_BLOCK:
			return _html_block(node)
		MdNode.Type.THEMATIC_BREAK:
			return HSeparator.new()
		MdNode.Type.BLOCK_QUOTE:
			return _block_quote(node, depth)
		MdNode.Type.LIST:
			return _list(node, depth)
		MdNode.Type.TABLE:
			return _table(node)
	return null


func _plain_label() -> RichTextLabel:
	var label: RichTextLabel = RichTextLabel.new()
	label.fit_content = true
	label.selection_enabled = true
	label.scroll_active = false
	for stylebox: StringName in [&"normal", &"focus"]:
		label.add_theme_stylebox_override(stylebox, StyleBoxEmpty.new())
	return label


func _rich_text(bbcode: String, links: PackedStringArray) -> RichTextLabel:
	var label: RichTextLabel = _plain_label()
	label.bbcode_enabled = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("default_color", _style.text_color)
	label.add_theme_font_override("normal_font", _style.regular_font)
	label.add_theme_font_override("bold_font", _style.bold_font)
	label.add_theme_font_override("italics_font", _style.italic_font)
	label.add_theme_font_override("bold_italics_font", _style.bold_font)
	label.add_theme_font_override("mono_font", _style.mono_font)
	for font_size: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size"]:
		label.add_theme_font_size_override(font_size, _style.text_size)
	label.add_theme_font_size_override("mono_font_size", _style.mono_size)
	label.set_meta(LINKS_META, links)
	label.meta_clicked.connect(_on_meta_clicked.bind(label))
	label.meta_hover_started.connect(_on_meta_hover_started.bind(label))
	label.meta_hover_ended.connect(_on_meta_hover_ended.bind(label))
	label.text = bbcode
	return label


func _inline_text(node: MdNode) -> RichTextLabel:
	var bbcode: String = _inline.convert(node)
	return _rich_text(bbcode, _inline.links())


func _paragraph(node: MdNode) -> Control:
	var images: Array[MdNode] = _only_images(node)
	if images.is_empty():
		return _inline_text(node)
	var box: VBoxContainer = VBoxContainer.new()
	for image: MdNode in images:
		box.add_child(_image(image))
	return box


func _only_images(node: MdNode) -> Array[MdNode]:
	var images: Array[MdNode] = []
	for child: RefCounted in node.children:
		var inline: MdNode = child as MdNode
		if inline.type == MdNode.Type.IMAGE:
			images.append(inline)
		elif not (inline.type in [MdNode.Type.SOFT_BREAK, MdNode.Type.HARD_BREAK] or (inline.type == MdNode.Type.TEXT and inline.literal.strip_edges().is_empty())):
			return [] as Array[MdNode]
	return images


func _image(node: MdNode) -> Control:
	var texture: Texture2D = _image_loader.call(node.destination)
	if texture == null:
		var fallback: MdNode = MdNode.new(MdNode.Type.PARAGRAPH)
		fallback.append(node)
		return _inline_text(fallback)
	var view: FittedTexture = FittedTexture.new()
	view.show_texture(texture, _style.scale)
	view.tooltip_text = node.title if not node.title.is_empty() else node.plain_text()
	return view


func _heading(node: MdNode) -> Control:
	var label: RichTextLabel = _inline_text(node)
	var size: int = _style.heading_size(node.level)
	for font_size: StringName in [&"normal_font_size", &"bold_font_size", &"italics_font_size", &"bold_italics_font_size"]:
		label.add_theme_font_size_override(font_size, size)
	label.add_theme_font_override("normal_font", _style.bold_font)
	label.add_theme_color_override("default_color", _style.heading_color)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var space: Control = Control.new()
	space.custom_minimum_size.y = _style.block_spacing
	box.add_child(space)
	box.add_child(label)
	if node.level <= 2:
		box.add_child(HSeparator.new())
	return box


func _code_block(node: MdNode) -> Control:
	var language: String = node.info.get_slice(" ", 0).strip_edges().to_lower()
	if language == MERMAID_LANGUAGE and _diagram_factory.is_valid():
		return _diagram_factory.call(node.literal.trim_suffix("\n"))
	return _code_panel(node.literal.trim_suffix("\n"), _style.code_color)


func _code_panel(text: String, color: Color) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(_style.code_background, _style.corner_radius, Color.TRANSPARENT, _style.padding))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var label: RichTextLabel = _plain_label()
	label.bbcode_enabled = false
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_override("normal_font", _style.mono_font)
	label.add_theme_font_size_override("normal_font_size", _style.mono_size)
	label.add_theme_color_override("default_color", color)
	label.text = text
	scroll.add_child(label)
	return panel


func _html_block(node: MdNode) -> Control:
	if _html_comment.search(node.literal) != null:
		return null
	return _code_panel(node.literal, _style.muted_color)


func _block_quote(node: MdNode, depth: int) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = _box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 0)
	style.border_width_left = _style.quote_bar_width
	style.border_color = _style.quote_bar_color
	style.content_margin_left = _style.padding + _style.quote_bar_width
	panel.add_theme_stylebox_override("panel", style)
	panel.add_child(_blocks(node, depth, _style.block_spacing))
	return panel


func _list(node: MdNode, depth: int) -> Control:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", _style.list_spacing if node.tight else _style.block_spacing)
	var number: int = node.start
	for child: RefCounted in node.children:
		var item: MdNode = child as MdNode
		var row: HBoxContainer = HBoxContainer.new()
		row.add_child(_list_marker(item, node, depth, number))
		var content: Control = _blocks(item, depth + 1, _style.list_spacing if node.tight else _style.block_spacing)
		content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(content)
		box.add_child(row)
		number += 1
	return box


func _list_marker(item: MdNode, list: MdNode, depth: int, number: int) -> Control:
	if item.task != MdNode.Task.NONE:
		var icon: Texture2D = _style.checked_icon if item.task == MdNode.Task.CHECKED else _style.unchecked_icon
		if icon != null:
			var check: TextureRect = TextureRect.new()
			check.texture = icon
			check.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			check.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			check.custom_minimum_size = Vector2(_style.indent, _style.text_size * 1.4)
			return check
	var marker: RichTextLabel = _plain_label()
	marker.bbcode_enabled = false
	marker.selection_enabled = false
	marker.autowrap_mode = TextServer.AUTOWRAP_OFF
	if item.task != MdNode.Task.NONE:
		marker.text = "☑" if item.task == MdNode.Task.CHECKED else "☐"
	else:
		marker.text = "%d." % number if list.ordered else _style.bullet(depth)
	marker.custom_minimum_size.x = _style.indent
	marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if list.ordered else HORIZONTAL_ALIGNMENT_CENTER
	marker.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	marker.add_theme_font_override("normal_font", _style.regular_font)
	marker.add_theme_font_size_override("normal_font_size", _style.text_size)
	marker.add_theme_color_override("default_color", _style.muted_color)
	return marker


func _blocks(container: MdNode, depth: int, spacing: int) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	for child: RefCounted in container.children:
		var view: Control = build(child as MdNode, depth)
		if view != null:
			box.add_child(view)
	return box


func _table(node: MdNode) -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var frame: PanelContainer = PanelContainer.new()
	var frame_style: StyleBoxFlat = _box(Color.TRANSPARENT, 0, _style.border_color, 0)
	frame_style.border_width_left = 1
	frame_style.border_width_top = 1
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(frame)
	var grid: GridContainer = GridContainer.new()
	grid.columns = node.alignments.size()
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	frame.add_child(grid)
	for child: RefCounted in node.children:
		var row: MdNode = child as MdNode
		for column: int in row.children.size():
			grid.add_child(_table_cell(row.children[column] as MdNode, row.header, node.alignments[column]))
	return scroll


func _table_cell(cell: MdNode, header: bool, alignment: MdNode.Alignment) -> Control:
	var panel: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = _box(_style.table_header_background if header else Color.TRANSPARENT, 0, _style.border_color, _style.padding)
	style.border_width_right = 1
	style.border_width_bottom = 1
	panel.add_theme_stylebox_override("panel", style)
	var label: RichTextLabel = _inline_text(cell)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.horizontal_alignment = ALIGNMENTS[alignment]
	if header:
		label.add_theme_font_override("normal_font", _style.bold_font)
	panel.add_child(label)
	return panel


func _box(background: Color, corner: int, border: Color, margin: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_corner_radius_all(corner)
	style.set_content_margin_all(margin)
	return style


func _link_at(label: RichTextLabel, meta: Variant) -> String:
	var text: String = str(meta)
	if not text.begins_with(InlineBbcode.LINK_META_PREFIX):
		return ""
	var links: PackedStringArray = label.get_meta(LINKS_META, PackedStringArray())
	var index: int = text.substr(InlineBbcode.LINK_META_PREFIX.length()).to_int()
	return links[index] if index >= 0 and index < links.size() else ""


func _on_meta_clicked(meta: Variant, label: RichTextLabel) -> void:
	var destination: String = _link_at(label, meta)
	if not destination.is_empty() and _link_handler.is_valid():
		_link_handler.call(destination)


func _on_meta_hover_started(meta: Variant, label: RichTextLabel) -> void:
	label.tooltip_text = _link_at(label, meta)


func _on_meta_hover_ended(_meta: Variant, label: RichTextLabel) -> void:
	label.tooltip_text = ""
