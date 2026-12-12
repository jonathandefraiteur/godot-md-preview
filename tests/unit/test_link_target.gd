extends GutTest

const LinkTarget := preload("res://addons/md_preview/preview/link_target.gd")
const DOCUMENT: String = "res://docs/guide.md"


func test_link_is_resolved(params: Variant = use_parameters([
	["#tables", LinkTarget.Kind.ANCHOR, "", "tables"],
	["https://godotengine.org", LinkTarget.Kind.WEB, "https://godotengine.org", ""],
	["mailto:someone@example.com", LinkTarget.Kind.WEB, "mailto:someone@example.com", ""],
	["res://samples/diagrams.md", LinkTarget.Kind.FILE, "res://samples/diagrams.md", ""],
	["other.md", LinkTarget.Kind.FILE, "res://docs/other.md", ""],
	["../README.md#usage", LinkTarget.Kind.FILE, "res://README.md", "usage"],
	["images/map%20plan.png", LinkTarget.Kind.FILE, "res://docs/images/map plan.png", ""],
	["/etc/passwd", LinkTarget.Kind.NONE, "", ""],
	["javascript:alert(1)", LinkTarget.Kind.NONE, "", ""],
	["", LinkTarget.Kind.NONE, "", ""],
])) -> void:
	var target: LinkTarget = LinkTarget.new(params[0], DOCUMENT)

	assert_eq([target.kind, target.target, target.anchor], [params[1], params[2], params[3]])


func test_heading_slug_follows_github(params: Variant = use_parameters([
	["Usage", "usage"],
	["Editor settings", "editor-settings"],
	["How diagrams are rendered?", "how-diagrams-are-rendered"],
	["Étape 2 : Mermaid", "étape-2--mermaid"],
	["snake_case & dash-case", "snake_case--dash-case"],
])) -> void:
	var slug: String = LinkTarget.slug(params[0])

	assert_eq(slug, params[1])


func test_repeated_headings_get_numbered_slugs() -> void:
	var slugs: PackedStringArray = LinkTarget.unique_slugs(["Notes", "Notes", "Other", "Notes"])

	assert_eq(slugs, PackedStringArray(["notes", "notes-1", "other", "notes-2"]))
