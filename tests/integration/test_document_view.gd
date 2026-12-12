extends GutTest

const PreviewStyle := preload("res://addons/md_preview/preview/preview_style.gd")
const BlockViewBuilder := preload("res://addons/md_preview/preview/block_view_builder.gd")
const DocumentView := preload("res://addons/md_preview/preview/document_view.gd")
const ImageLoader := preload("res://addons/md_preview/preview/image_loader.gd")
const FittedTexture := preload("res://addons/md_preview/preview/fitted_texture.gd")
const SAMPLE_PATH: String = "res://samples/features.md"
const SAMPLE_BLOCKS: int = 22

var _view: DocumentView
var _diagram_sources: PackedStringArray = []
var _clicked_links: PackedStringArray = []
var _images: ImageLoader = ImageLoader.new()


func before_each() -> void:
	_diagram_sources = []
	_clicked_links = []
	var style: PreviewStyle = PreviewStyle.new()
	style.read_theme(ThemeDB.get_default_theme(), 1.0)
	_view = DocumentView.new()
	add_child_autofree(_view)
	_view.configure(style, BlockViewBuilder.new(style, _fake_diagram, _load_image, func(destination: String) -> void: _clicked_links.append(destination)))


func _fake_diagram(source: String) -> Control:
	_diagram_sources.append(source)
	var label: Label = Label.new()
	label.text = "diagram"
	return label


func _load_image(destination: String) -> Texture2D:
	return _images.load_texture(destination, SAMPLE_PATH)


func _sample() -> String:
	return FileAccess.get_file_as_string(SAMPLE_PATH)


func _first(type: String) -> Node:
	var found: Array[Node] = _view.find_children("*", type, true, false)
	return found[0] if not found.is_empty() else null


func test_every_visible_block_gets_a_view() -> void:
	_view.show_markdown(_sample())

	assert_eq(_view.block_count(), SAMPLE_BLOCKS)


func test_table_has_one_cell_per_column_and_row() -> void:
	_view.show_markdown(_sample())

	var grid: GridContainer = _first("GridContainer") as GridContainer
	assert_eq([grid.columns, grid.get_child_count()], [3, 12])


func test_mermaid_block_asks_for_a_diagram() -> void:
	_view.show_markdown(_sample())

	assert_eq(_diagram_sources, PackedStringArray(["flowchart LR\n    Markdown --> Parser --> Controls\n    Parser --> Mermaid"]))


func test_local_image_is_loaded() -> void:
	_view.show_markdown(_sample())

	var image: FittedTexture = _view.find_children("*", "TextureRect", true, false).filter(func(node: Node) -> bool: return node is FittedTexture).front()
	assert_eq(image.texture.get_size(), Vector2(96, 64))


func test_headings_are_anchors() -> void:
	_view.show_markdown(_sample())

	assert_not_null(_view.anchor_view("tables"))
	assert_not_null(_view.anchor_view("Tables"))
	assert_null(_view.anchor_view("missing"))


func test_unchanged_blocks_are_reused() -> void:
	_view.show_markdown(_sample())
	var before: Array[Node] = _view.get_children()

	_view.show_markdown(_sample().replace("## Quote", "## Quoted text"))
	await wait_frames(1)

	var after: Array[Node] = _view.get_children()
	var reused: int = 0
	for index: int in after.size():
		if is_same(after[index], before[index]):
			reused += 1
	assert_eq(reused, SAMPLE_BLOCKS - 1)


func test_clicking_a_link_reports_its_destination() -> void:
	_view.show_markdown(_sample())
	var intro: RichTextLabel = _view.get_child(1) as RichTextLabel

	intro.meta_clicked.emit("md-link:0")

	assert_eq(_clicked_links, PackedStringArray(["diagrams.md"]))
