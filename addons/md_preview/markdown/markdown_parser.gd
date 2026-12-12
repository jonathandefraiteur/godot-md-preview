@tool
extends RefCounted

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")
const BlockParser := preload("res://addons/md_preview/markdown/block_parser.gd")


static func parse(markdown: String) -> MdNode:
	return BlockParser.new().parse(markdown)
