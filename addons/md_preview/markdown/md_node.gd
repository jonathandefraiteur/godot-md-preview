@tool
extends RefCounted

enum Type {
	DOCUMENT,
	BLOCK_QUOTE,
	LIST,
	ITEM,
	PARAGRAPH,
	HEADING,
	THEMATIC_BREAK,
	CODE_BLOCK,
	HTML_BLOCK,
	TABLE,
	TABLE_ROW,
	TABLE_CELL,
	TEXT,
	SOFT_BREAK,
	HARD_BREAK,
	EMPHASIS,
	STRONG,
	STRIKETHROUGH,
	CODE,
	LINK,
	IMAGE,
	HTML_INLINE,
}

enum Task { NONE, UNCHECKED, CHECKED }

enum Alignment { NONE, LEFT, CENTER, RIGHT }

var type: Type
var children: Array[RefCounted] = []
var literal: String = ""
var level: int = 0
var info: String = ""
var ordered: bool = false
var start: int = 1
var tight: bool = true
var task: Task = Task.NONE
var destination: String = ""
var title: String = ""
var alignments: Array[Alignment] = []
var header: bool = false
var start_line: int = 0
var end_line: int = 0
var references: Dictionary = {}


func _init(node_type: Type = Type.DOCUMENT) -> void:
	type = node_type


func append(child: RefCounted) -> void:
	children.append(child)


func last_child() -> RefCounted:
	return children.back() if not children.is_empty() else null


func first_child() -> RefCounted:
	return children.front() if not children.is_empty() else null


func is_block() -> bool:
	return type <= Type.TABLE_CELL


func plain_text() -> String:
	if type in [Type.TEXT, Type.CODE, Type.HTML_INLINE]:
		return literal
	if type in [Type.SOFT_BREAK, Type.HARD_BREAK]:
		return "\n"
	var parts: PackedStringArray = []
	for child: RefCounted in children:
		parts.append(child.call("plain_text"))
	return "".join(parts)
