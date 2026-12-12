@tool
extends RefCounted

const MdNode := preload("res://addons/md_preview/markdown/md_node.gd")

static var _delimiter_cell: RegEx = RegEx.create_from_string("^:?-+:?$")


static func split_cells(line: String) -> PackedStringArray:
	var row: String = line.strip_edges()
	if row.begins_with("|"):
		row = row.substr(1)
	if row.ends_with("|") and not row.ends_with("\\|"):
		row = row.substr(0, row.length() - 1)
	var cells: PackedStringArray = []
	var cell: String = ""
	var index: int = 0
	while index < row.length():
		var character: String = row[index]
		if character == "\\" and index + 1 < row.length():
			var escaped: String = row[index + 1]
			cell += escaped if escaped == "|" else character + escaped
			index += 2
			continue
		if character == "|":
			cells.append(cell.strip_edges())
			cell = ""
		else:
			cell += character
		index += 1
	cells.append(cell.strip_edges())
	return cells


static func parse_alignments(line: String) -> Array[MdNode.Alignment]:
	var alignments: Array[MdNode.Alignment] = []
	if not line.contains("|"):
		return alignments
	for cell: String in split_cells(line):
		if _delimiter_cell.search(cell) == null:
			return [] as Array[MdNode.Alignment]
		var left: bool = cell.begins_with(":")
		var right: bool = cell.ends_with(":")
		if left and right:
			alignments.append(MdNode.Alignment.CENTER)
		elif left:
			alignments.append(MdNode.Alignment.LEFT)
		elif right:
			alignments.append(MdNode.Alignment.RIGHT)
		else:
			alignments.append(MdNode.Alignment.NONE)
	return alignments
