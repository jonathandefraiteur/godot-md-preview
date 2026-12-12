extends GutTest

const MarkdownParser := preload("res://addons/md_preview/markdown/markdown_parser.gd")
const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const InlineBbcode := preload("res://addons/md_preview/preview/inline_bbcode.gd")

var _converter: InlineBbcode


func before_each() -> void:
	_converter = InlineBbcode.new(Color.RED, Color.BLACK, Color.BLUE, Color.GRAY)


func _bbcode(markdown: String) -> String:
	return _converter.convert(MarkdownParser.parse(markdown).first_child() as MdNode)


func test_inline_markup_becomes_bbcode(params: Variant = use_parameters([
	["plain text", "plain text"],
	["*em* **strong** ~~gone~~", "[i]em[/i] [b]strong[/b] [s]gone[/s]"],
	["***both***", "[i][b]both[/b][/i]"],
	["line  \nbreak", "line\nbreak"],
	["soft\nbreak", "soft break"],
	["a <br> b", "a \n b"],
	["press <kbd>Ctrl</kbd>", "press [code]Ctrl[/code]"],
	["hidden <!-- note --> text", "hidden  text"],
])) -> void:
	var bbcode: String = _bbcode(params[0])

	assert_eq(bbcode, params[1])


func test_brackets_are_escaped(params: Variant = use_parameters([
	["\\[b]not bold\\[/b]", "[lb]b]not bold[lb]/b]"],
	["`[url]`", "[lb]url]"],
])) -> void:
	var bbcode: String = _bbcode(params[0])

	assert_string_contains(bbcode, params[1])


func test_code_span_uses_code_colors() -> void:
	var bbcode: String = _bbcode("`x`")

	assert_eq(bbcode, "[bgcolor=#%s][color=#%s][code]x[/code][/color][/bgcolor]" % [Color.BLACK.to_html(), Color.RED.to_html()])


func test_links_are_numbered_in_order() -> void:
	var bbcode: String = _bbcode("[one](a.md) and [two](https://example.com)")

	assert_eq(_converter.links(), PackedStringArray(["a.md", "https://example.com"]))
	assert_string_contains(bbcode, "[url=md-link:1]")


func test_inline_image_becomes_a_link_to_the_image() -> void:
	var bbcode: String = _bbcode("see ![the map](map.png) here")

	assert_eq(_converter.links(), PackedStringArray(["map.png"]))
	assert_string_contains(bbcode, "the map")
