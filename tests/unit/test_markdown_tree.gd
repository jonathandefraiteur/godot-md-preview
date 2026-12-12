extends GutTest

const MarkdownParser := preload("res://addons/md_preview/markdown/markdown_parser.gd")
const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")


func _first(markdown: String) -> MdNode:
	return MarkdownParser.parse(markdown).first_child() as MdNode


func test_space_in_a_bare_destination_is_not_a_link() -> void:
	var paragraph: MdNode = _first("[Map](res://docs/map planning.md)")

	var link: MdNode = paragraph.first_child() as MdNode

	assert_eq([link.type, link.destination], [MdNode.Type.TEXT, ""], "a space ends the destination, so this is not a link")


func test_angle_bracket_destination_keeps_spaces_and_unicode() -> void:
	var paragraph: MdNode = _first("[Map](<res://docs/carte été.md> \"Title\")")

	var link: MdNode = paragraph.first_child() as MdNode

	assert_eq([link.type, link.destination, link.title], [MdNode.Type.LINK, "res://docs/carte été.md", "Title"])


func test_fenced_code_keeps_its_language_and_text() -> void:
	var code: MdNode = _first("```mermaid\nflowchart LR\n    A --> B\n```\n")

	assert_eq([code.type, code.info, code.literal], [MdNode.Type.CODE_BLOCK, "mermaid", "flowchart LR\n    A --> B\n"])


func test_heading_has_its_level() -> void:
	var heading: MdNode = _first("### Title")

	assert_eq([heading.type, heading.level, heading.plain_text()], [MdNode.Type.HEADING, 3, "Title"])


func test_blocks_know_their_source_lines() -> void:
	var document: MdNode = MarkdownParser.parse("# Title\n\nFirst line\nsecond line\n\n- item\n")

	var lines: Array = document.children.map(func(block: RefCounted) -> Array: return [(block as MdNode).start_line, (block as MdNode).end_line])

	assert_eq(lines, [[1, 1], [3, 4], [6, 6]])


func test_ordered_list_keeps_its_start_number() -> void:
	var list: MdNode = _first("3. three\n4. four\n")

	assert_eq([list.ordered, list.start, list.children.size()], [true, 3, 2])
