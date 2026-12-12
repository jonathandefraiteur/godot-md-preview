@tool
extends RefCounted

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const MdText := preload("res://addons/md_preview/markdown/md_text.gd")
const InlineParser := preload("res://addons/md_preview/markdown/inline_parser.gd")
const TableRows := preload("res://addons/md_preview/markdown/table_rows.gd")

enum Continuation { MATCHED, FAILED, LINE_DONE }
enum Start { NONE, CONTAINER, LEAF }

const CODE_INDENT: int = 4
const TAB_STOP: int = 4
const MAX_SPACES_AFTER_MARKER: int = 5
const HTML_BLOCK_TAGS: String = "address|article|aside|base|basefont|blockquote|body|caption|center|col|colgroup|dd|details|dialog|dir|div|dl|dt|fieldset|figcaption|figure|footer|form|frame|frameset|h[123456]|head|header|hr|html|iframe|legend|li|link|main|menu|menuitem|nav|noframes|ol|optgroup|option|p|param|search|section|summary|table|tbody|td|tfoot|th|thead|title|tr|track|ul"

static var _non_space: RegEx = RegEx.create_from_string("[^ \\t\\f\\v\\r\\n]")
static var _bullet_marker: RegEx = RegEx.create_from_string("^[*+-]")
static var _ordered_marker: RegEx = RegEx.create_from_string("^(\\d{1,9})([.)])")
static var _atx_marker: RegEx = RegEx.create_from_string("^#{1,6}(?:[ \\t]+|$)")
static var _atx_empty_closing: RegEx = RegEx.create_from_string("^[ \\t]*#+[ \\t]*$")
static var _atx_closing: RegEx = RegEx.create_from_string("[ \\t]+#+[ \\t]*$")
static var _code_fence: RegEx = RegEx.create_from_string("^`{3,}(?!.*`)|^~{3,}")
static var _closing_code_fence: RegEx = RegEx.create_from_string("^(?:`{3,}|~{3,})(?=[ \\t]*$)")
static var _setext_line: RegEx = RegEx.create_from_string("^(?:=+|-+)[ \\t]*$")
static var _thematic_break: RegEx = RegEx.create_from_string("^(?:\\*[ \\t]*){3,}$|^(?:_[ \\t]*){3,}$|^(?:-[ \\t]*){3,}$")
static var _maybe_special: RegEx = RegEx.create_from_string("^[#`~*+_=<>0-9|:-]")
static var _trailing_blank_lines: RegEx = RegEx.create_from_string("(\\n *)+$")
static var _blank_line: RegEx = RegEx.create_from_string("^[ \\t]*$")
static var _task_marker: RegEx = RegEx.create_from_string("^\\[([ xX])\\](?:[ \\t]+|$)")
static var _html_block_open: Array[RegEx] = [
	null,
	RegEx.create_from_string("(?i)^<(?:script|pre|textarea|style)(?:\\s|>|$)"),
	RegEx.create_from_string("^<!--"),
	RegEx.create_from_string("^<[?]"),
	RegEx.create_from_string("^<![A-Za-z]"),
	RegEx.create_from_string("^<!\\[CDATA\\["),
	RegEx.create_from_string("(?i)^<[/]?(?:" + HTML_BLOCK_TAGS + ")(?:\\s|[/]?[>]|$)"),
	RegEx.create_from_string("(?i)^(?:" + InlineParser.OPEN_TAG + "|" + InlineParser.CLOSE_TAG + ")\\s*$"),
]
static var _html_block_close: Array[RegEx] = [
	null,
	RegEx.create_from_string("(?i)</(?:script|pre|textarea|style)>"),
	RegEx.create_from_string("-->"),
	RegEx.create_from_string("\\?>"),
	RegEx.create_from_string(">"),
	RegEx.create_from_string("\\]\\]>"),
]

var _document: MdNode
var _open: Array[MdNode] = []
var _state: Dictionary = {}
var _references: Dictionary = {}
var _inline: InlineParser
var _line: String = ""
var _line_number: int = 0
var _offset: int = 0
var _column: int = 0
var _next_nonspace: int = 0
var _next_nonspace_column: int = 0
var _indent: int = 0
var _indented: bool = false
var _blank: bool = false
var _partially_consumed_tab: bool = false
var _all_closed: bool = true
var _last_matched_depth: int = 0
var _old_tip_depth: int = 0


func parse(markdown: String) -> MdNode:
	_document = MdNode.new(MdNode.Type.DOCUMENT)
	_document.start_line = 1
	_open = [_document]
	_state = {}
	_references = {}
	_inline = InlineParser.new(_references)
	_line_number = 0
	var text: String = markdown.replace("\r\n", "\n").replace("\r", "\n")
	var lines: PackedStringArray = text.split("\n")
	if text.ends_with("\n"):
		lines.resize(lines.size() - 1)
	for line: String in lines:
		_incorporate_line(line)
	while not _open.is_empty():
		_finalize_tip(lines.size())
	_mark_tasks(_document)
	_parse_inlines(_document)
	_document.references = _references
	_state = {}
	return _document


func _data(node: MdNode) -> Dictionary:
	var key: int = node.get_instance_id()
	if not _state.has(key):
		_state[key] = {"content": "", "open": true}
	return _state[key]


func _tip() -> MdNode:
	return _open.back()


func _incorporate_line(line: String) -> void:
	_line_number += 1
	_line = line
	_offset = 0
	_column = 0
	_blank = false
	_partially_consumed_tab = false
	_old_tip_depth = _open.size() - 1
	var depth: int = 0
	var all_matched: bool = true
	while depth + 1 < _open.size():
		var child: MdNode = _open[depth + 1]
		_find_next_nonspace()
		var result: Continuation = _continue(child, depth + 1)
		if result == Continuation.LINE_DONE:
			return
		if result == Continuation.FAILED:
			all_matched = false
			break
		depth += 1
	_all_closed = depth == _old_tip_depth
	_last_matched_depth = depth
	var container: MdNode = _open[depth]
	var matched_leaf: bool = container.type != MdNode.Type.PARAGRAPH and _accepts_lines(container)
	while not matched_leaf:
		_find_next_nonspace()
		if not _indented and _maybe_special.search(_line.substr(_next_nonspace)) == null:
			_advance_next_nonspace()
			break
		var started: Start = _try_block_starts(container)
		if started == Start.NONE:
			_advance_next_nonspace()
			break
		container = _tip()
		if started == Start.LEAF:
			matched_leaf = true
	if not _all_closed and not _blank and _tip().type == MdNode.Type.PARAGRAPH:
		_add_line()
		return
	_close_unmatched_blocks()
	if _accepts_lines(container):
		_add_line()
		if container.type == MdNode.Type.HTML_BLOCK:
			var html_type: int = _data(container)["html_type"]
			if html_type >= 1 and html_type <= 5 and _html_block_close[html_type].search(_line.substr(_offset)) != null:
				_finalize_tip(_line_number)
	elif container.type == MdNode.Type.TABLE and not _blank and _offset < _line.length():
		_add_table_row(container, _line.substr(_offset), false)
	elif _offset < _line.length() and not _blank:
		_add_child(MdNode.Type.PARAGRAPH)
		_advance_next_nonspace()
		_add_line()


func _accepts_lines(node: MdNode) -> bool:
	return node.type in [MdNode.Type.PARAGRAPH, MdNode.Type.CODE_BLOCK, MdNode.Type.HTML_BLOCK]


func _can_contain(parent: MdNode, child_type: MdNode.Type) -> bool:
	match parent.type:
		MdNode.Type.DOCUMENT, MdNode.Type.BLOCK_QUOTE, MdNode.Type.ITEM:
			return child_type != MdNode.Type.ITEM
		MdNode.Type.LIST:
			return child_type == MdNode.Type.ITEM
	return false


func _continue(node: MdNode, depth: int) -> Continuation:
	match node.type:
		MdNode.Type.BLOCK_QUOTE:
			if not _indented and _peek_at(_next_nonspace) == ">":
				_advance_next_nonspace()
				_advance_offset(1, false)
				if _is_space_or_tab(_peek_at(_offset)):
					_advance_offset(1, true)
				return Continuation.MATCHED
			return Continuation.FAILED
		MdNode.Type.ITEM:
			var data: Dictionary = _data(node)
			if _blank:
				if node.children.is_empty():
					return Continuation.FAILED
				_advance_next_nonspace()
			elif _indent >= int(data["marker_offset"]) + int(data["padding"]):
				_advance_offset(int(data["marker_offset"]) + int(data["padding"]), true)
			else:
				return Continuation.FAILED
			return Continuation.MATCHED
		MdNode.Type.CODE_BLOCK:
			return _continue_code_block(node, depth)
		MdNode.Type.HTML_BLOCK:
			var html_type: int = _data(node)["html_type"]
			return Continuation.FAILED if _blank and (html_type == 6 or html_type == 7) else Continuation.MATCHED
		MdNode.Type.PARAGRAPH, MdNode.Type.TABLE:
			return Continuation.FAILED if _blank else Continuation.MATCHED
		MdNode.Type.LIST:
			return Continuation.MATCHED
	return Continuation.FAILED


func _continue_code_block(node: MdNode, depth: int) -> Continuation:
	var data: Dictionary = _data(node)
	if data.get("fenced", false):
		var rest: String = _line.substr(_next_nonspace)
		var closing: RegExMatch = _closing_code_fence.search(rest) if _indent <= 3 and _peek_at(_next_nonspace) == data["fence_char"] else null
		if closing != null and closing.get_string().length() >= int(data["fence_length"]):
			while _open.size() > depth:
				_finalize_tip(_line_number)
			return Continuation.LINE_DONE
		var skip: int = data["fence_offset"]
		while skip > 0 and _is_space_or_tab(_peek_at(_offset)):
			_advance_offset(1, true)
			skip -= 1
		return Continuation.MATCHED
	if _indent >= CODE_INDENT:
		_advance_offset(CODE_INDENT, true)
	elif _blank:
		_advance_next_nonspace()
	else:
		return Continuation.FAILED
	return Continuation.MATCHED


func _try_block_starts(container: MdNode) -> Start:
	for starter: Callable in [_start_block_quote, _start_atx_heading, _start_fenced_code, _start_html_block, _start_table, _start_setext_heading, _start_thematic_break, _start_list_item, _start_indented_code]:
		var result: Start = starter.call(container)
		if result != Start.NONE:
			return result
	return Start.NONE


func _start_block_quote(_container: MdNode) -> Start:
	if _indented or _peek_at(_next_nonspace) != ">":
		return Start.NONE
	_advance_next_nonspace()
	_advance_offset(1, false)
	if _is_space_or_tab(_peek_at(_offset)):
		_advance_offset(1, true)
	_close_unmatched_blocks()
	_add_child(MdNode.Type.BLOCK_QUOTE)
	return Start.CONTAINER


func _start_atx_heading(_container: MdNode) -> Start:
	if _indented:
		return Start.NONE
	var marker: RegExMatch = _atx_marker.search(_line.substr(_next_nonspace))
	if marker == null:
		return Start.NONE
	_advance_next_nonspace()
	_advance_offset(marker.get_string().length(), false)
	_close_unmatched_blocks()
	var heading: MdNode = _add_child(MdNode.Type.HEADING)
	heading.level = marker.get_string().strip_edges().length()
	var content: String = _line.substr(_offset)
	content = _atx_empty_closing.sub(content, "")
	content = _atx_closing.sub(content, "")
	_data(heading)["content"] = content
	_advance_offset(_line.length() - _offset, false)
	return Start.LEAF


func _start_fenced_code(_container: MdNode) -> Start:
	if _indented:
		return Start.NONE
	var fence: RegExMatch = _code_fence.search(_line.substr(_next_nonspace))
	if fence == null:
		return Start.NONE
	_close_unmatched_blocks()
	var code: MdNode = _add_child(MdNode.Type.CODE_BLOCK)
	var data: Dictionary = _data(code)
	data["fenced"] = true
	data["fence_length"] = fence.get_string().length()
	data["fence_char"] = fence.get_string()[0]
	data["fence_offset"] = _indent
	_advance_next_nonspace()
	_advance_offset(fence.get_string().length(), false)
	return Start.LEAF


func _start_html_block(container: MdNode) -> Start:
	if _indented or _peek_at(_next_nonspace) != "<":
		return Start.NONE
	var rest: String = _line.substr(_next_nonspace)
	for html_type: int in range(1, 8):
		if _html_block_open[html_type].search(rest) == null:
			continue
		if html_type == 7 and (container.type == MdNode.Type.PARAGRAPH or (not _all_closed and not _blank and _tip().type == MdNode.Type.PARAGRAPH)):
			continue
		_close_unmatched_blocks()
		var html: MdNode = _add_child(MdNode.Type.HTML_BLOCK)
		_data(html)["html_type"] = html_type
		return Start.LEAF
	return Start.NONE


func _start_table(container: MdNode) -> Start:
	if _indented or container.type != MdNode.Type.PARAGRAPH or not is_same(container, _tip()):
		return Start.NONE
	var delimiter_row: String = _line.substr(_next_nonspace)
	var alignments: Array[MdNode.Alignment] = TableRows.parse_alignments(delimiter_row)
	if alignments.is_empty():
		return Start.NONE
	var content: String = _data(container)["content"]
	var lines: PackedStringArray = content.trim_suffix("\n").split("\n")
	var header_cells: PackedStringArray = TableRows.split_cells(lines[lines.size() - 1])
	if header_cells.size() != alignments.size():
		return Start.NONE
	_close_unmatched_blocks()
	lines.resize(lines.size() - 1)
	_data(container)["content"] = "\n".join(lines) + ("\n" if not lines.is_empty() else "")
	var header_line: String = content.trim_suffix("\n").get_slice("\n", content.trim_suffix("\n").count("\n"))
	if lines.is_empty():
		_remove_tip_paragraph()
	else:
		_finalize_tip(_line_number - 1)
	var table: MdNode = _add_child(MdNode.Type.TABLE)
	table.alignments = alignments
	_add_table_row(table, header_line, true)
	_advance_offset(_line.length() - _offset, false)
	return Start.LEAF


func _start_setext_heading(container: MdNode) -> Start:
	if _indented or container.type != MdNode.Type.PARAGRAPH:
		return Start.NONE
	var marker: RegExMatch = _setext_line.search(_line.substr(_next_nonspace))
	if marker == null:
		return Start.NONE
	_close_unmatched_blocks()
	var data: Dictionary = _data(container)
	data["content"] = _strip_references(data["content"])
	if (data["content"] as String).is_empty():
		return Start.NONE
	var heading: MdNode = MdNode.new(MdNode.Type.HEADING)
	heading.level = 1 if marker.get_string()[0] == "=" else 2
	heading.start_line = container.start_line
	_data(heading)["content"] = data["content"]
	var parent: MdNode = _open[_open.size() - 2]
	parent.children[parent.children.size() - 1] = heading
	_open[_open.size() - 1] = heading
	_advance_offset(_line.length() - _offset, false)
	return Start.LEAF


func _start_thematic_break(_container: MdNode) -> Start:
	if _indented or _thematic_break.search(_line.substr(_next_nonspace)) == null:
		return Start.NONE
	_close_unmatched_blocks()
	_add_child(MdNode.Type.THEMATIC_BREAK)
	_advance_offset(_line.length() - _offset, false)
	return Start.LEAF


func _start_list_item(container: MdNode) -> Start:
	if _indented and container.type != MdNode.Type.LIST:
		return Start.NONE
	var data: Dictionary = _parse_list_marker(container)
	if data.is_empty():
		return Start.NONE
	_close_unmatched_blocks()
	var tip: MdNode = _tip()
	if tip.type != MdNode.Type.LIST or not _lists_match(_data(tip), data):
		var list: MdNode = _add_child(MdNode.Type.LIST)
		list.ordered = data["ordered"]
		list.start = data["start"]
		_data(list).merge(data, true)
	var item: MdNode = _add_child(MdNode.Type.ITEM)
	_data(item).merge(data, true)
	return Start.CONTAINER


func _start_indented_code(_container: MdNode) -> Start:
	if not _indented or _tip().type == MdNode.Type.PARAGRAPH or _blank:
		return Start.NONE
	_advance_offset(CODE_INDENT, true)
	_close_unmatched_blocks()
	_add_child(MdNode.Type.CODE_BLOCK)
	return Start.LEAF


func _parse_list_marker(container: MdNode) -> Dictionary:
	if _indent >= CODE_INDENT:
		return {}
	var rest: String = _line.substr(_next_nonspace)
	var data: Dictionary = {"ordered": false, "start": 1, "bullet": "", "delimiter": "", "marker_offset": _indent, "padding": 0}
	var marker_length: int = 0
	var bullet: RegExMatch = _bullet_marker.search(rest)
	var ordered: RegExMatch = _ordered_marker.search(rest) if bullet == null else null
	if bullet != null:
		data["bullet"] = bullet.get_string()
		marker_length = 1
	elif ordered != null and (container.type != MdNode.Type.PARAGRAPH or ordered.get_string(1).to_int() == 1):
		data["ordered"] = true
		data["start"] = ordered.get_string(1).to_int()
		data["delimiter"] = ordered.get_string(2)
		marker_length = ordered.get_string().length()
	else:
		return {}
	var after: String = _peek_at(_next_nonspace + marker_length)
	if not (after.is_empty() or after == "\t" or after == " "):
		return {}
	if container.type == MdNode.Type.PARAGRAPH and _non_space.search(_line.substr(_next_nonspace + marker_length)) == null:
		return {}
	_advance_next_nonspace()
	_advance_offset(marker_length, true)
	var spaces_start_column: int = _column
	var spaces_start_offset: int = _offset
	while true:
		_advance_offset(1, true)
		if not (_column - spaces_start_column < MAX_SPACES_AFTER_MARKER and _is_space_or_tab(_peek_at(_offset))):
			break
	var blank_item: bool = _peek_at(_offset).is_empty()
	var spaces_after_marker: int = _column - spaces_start_column
	if spaces_after_marker >= MAX_SPACES_AFTER_MARKER or spaces_after_marker < 1 or blank_item:
		data["padding"] = marker_length + 1
		_column = spaces_start_column
		_offset = spaces_start_offset
		if _is_space_or_tab(_peek_at(_offset)):
			_advance_offset(1, true)
	else:
		data["padding"] = marker_length + spaces_after_marker
	return data


func _lists_match(list_data: Dictionary, item_data: Dictionary) -> bool:
	return list_data["ordered"] == item_data["ordered"] and list_data["delimiter"] == item_data["delimiter"] and list_data["bullet"] == item_data["bullet"]


func _add_table_row(table: MdNode, line: String, header: bool) -> void:
	var row: MdNode = MdNode.new(MdNode.Type.TABLE_ROW)
	row.header = header
	row.start_line = _line_number
	row.end_line = _line_number
	var cells: PackedStringArray = TableRows.split_cells(line)
	for column: int in table.alignments.size():
		var cell: MdNode = MdNode.new(MdNode.Type.TABLE_CELL)
		_data(cell)["content"] = cells[column] if column < cells.size() else ""
		row.append(cell)
	table.append(row)


func _find_next_nonspace() -> void:
	var index: int = _offset
	var columns: int = _column
	while index < _line.length():
		var character: String = _line[index]
		if character == " ":
			index += 1
			columns += 1
		elif character == "\t":
			index += 1
			columns += TAB_STOP - columns % TAB_STOP
		else:
			break
	_blank = index >= _line.length()
	_next_nonspace = index
	_next_nonspace_column = columns
	_indent = _next_nonspace_column - _column
	_indented = _indent >= CODE_INDENT


func _advance_next_nonspace() -> void:
	_offset = _next_nonspace
	_column = _next_nonspace_column
	_partially_consumed_tab = false


func _advance_offset(count: int, columns: bool) -> void:
	while count > 0 and _offset < _line.length():
		if _line[_offset] == "\t":
			var to_tab: int = TAB_STOP - _column % TAB_STOP
			if columns:
				_partially_consumed_tab = to_tab > count
				var advance: int = mini(to_tab, count)
				_column += advance
				_offset += 0 if _partially_consumed_tab else 1
				count -= advance
			else:
				_partially_consumed_tab = false
				_column += to_tab
				_offset += 1
				count -= 1
		else:
			_partially_consumed_tab = false
			_offset += 1
			_column += 1
			count -= 1


func _add_line() -> void:
	var data: Dictionary = _data(_tip())
	if _partially_consumed_tab:
		_offset += 1
		data["content"] += " ".repeat(TAB_STOP - _column % TAB_STOP)
	data["content"] += _line.substr(_offset) + "\n"


func _add_child(type: MdNode.Type) -> MdNode:
	while not _can_contain(_tip(), type):
		_finalize_tip(_line_number - 1)
	var node: MdNode = MdNode.new(type)
	node.start_line = _line_number
	_tip().append(node)
	_open.append(node)
	_data(node)
	return node


func _close_unmatched_blocks() -> void:
	if _all_closed:
		return
	while _open.size() - 1 > _last_matched_depth:
		_finalize_tip(_line_number - 1)
	_all_closed = true


func _peek_at(index: int) -> String:
	return _line[index] if index >= 0 and index < _line.length() else ""


func _is_space_or_tab(character: String) -> bool:
	return character == " " or character == "\t"


func _remove_tip_paragraph() -> void:
	var paragraph: MdNode = _open.pop_back()
	var parent: MdNode = _tip()
	parent.children.erase(paragraph)
	_state.erase(paragraph.get_instance_id())


func _finalize_tip(line_number: int) -> void:
	var node: MdNode = _open.pop_back()
	var parent: MdNode = _open.back() if not _open.is_empty() else null
	var data: Dictionary = _data(node)
	data["open"] = false
	node.end_line = line_number
	match node.type:
		MdNode.Type.PARAGRAPH:
			var had_references: bool = (data["content"] as String).begins_with("[")
			data["content"] = _strip_references(data["content"])
			if had_references and _blank_line.search((data["content"] as String).replace("\n", "")) != null:
				parent.children.erase(node)
		MdNode.Type.CODE_BLOCK:
			_finalize_code_block(node, data)
		MdNode.Type.HTML_BLOCK:
			node.literal = _trailing_blank_lines.sub(data["content"], "")
		MdNode.Type.ITEM:
			if not node.children.is_empty():
				node.end_line = (node.last_child() as MdNode).end_line
			else:
				node.end_line = node.start_line
		MdNode.Type.LIST:
			node.end_line = (node.last_child() as MdNode).end_line
			node.tight = _is_tight(node)
		MdNode.Type.TABLE:
			node.end_line = (node.last_child() as MdNode).end_line


func _finalize_code_block(node: MdNode, data: Dictionary) -> void:
	var content: String = data["content"]
	if data.get("fenced", false):
		var newline: int = content.find("\n")
		node.info = MdText.unescape(content.substr(0, newline).strip_edges())
		node.literal = content.substr(newline + 1)
		return
	var lines: PackedStringArray = content.split("\n")
	while not lines.is_empty() and _blank_line.search(lines[lines.size() - 1]) != null:
		lines.resize(lines.size() - 1)
	node.literal = "\n".join(lines) + "\n"
	node.end_line = node.start_line + lines.size() - 1


func _strip_references(content: String) -> String:
	var remaining: String = content
	while remaining.begins_with("["):
		var consumed: int = _inline.parse_reference(remaining)
		if consumed == 0:
			break
		remaining = remaining.substr(consumed)
	return remaining


func _is_tight(list: MdNode) -> bool:
	for index: int in list.children.size():
		var item: MdNode = list.children[index]
		var has_next_item: bool = index + 1 < list.children.size()
		if has_next_item and _ends_with_blank_line(item, list.children[index + 1] as MdNode):
			return false
		for sub_index: int in item.children.size() - 1:
			if _ends_with_blank_line(item.children[sub_index] as MdNode, item.children[sub_index + 1] as MdNode):
				return false
	return true


func _ends_with_blank_line(block: MdNode, next: MdNode) -> bool:
	return block.end_line != next.start_line - 1


func _mark_tasks(node: MdNode) -> void:
	for child: RefCounted in node.children:
		var block: MdNode = child as MdNode
		if block.type == MdNode.Type.ITEM and not block.children.is_empty() and (block.first_child() as MdNode).type == MdNode.Type.PARAGRAPH:
			var paragraph: MdNode = block.first_child()
			var data: Dictionary = _data(paragraph)
			var marker: RegExMatch = _task_marker.search(data["content"])
			if marker != null:
				block.task = MdNode.Task.UNCHECKED if marker.get_string(1) == " " else MdNode.Task.CHECKED
				data["content"] = (data["content"] as String).substr(marker.get_end())
		_mark_tasks(block)


func _parse_inlines(node: MdNode) -> void:
	for child: RefCounted in node.children:
		var block: MdNode = child as MdNode
		if block.type in [MdNode.Type.PARAGRAPH, MdNode.Type.HEADING, MdNode.Type.TABLE_CELL]:
			_inline.parse(block, _data(block)["content"])
		else:
			_parse_inlines(block)
