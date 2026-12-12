extends GutTest

const MermaidPageScript := preload("res://addons/md_preview/mermaid/mermaid_page_script.gd")


func test_font_urls_become_data_uris() -> void:
	var css: String = "src:url(../webfonts/fa-solid-900.woff2) format(\"woff2\")"
	var fonts: Dictionary = {"fa-solid-900.woff2": PackedByteArray([1, 2, 3])}

	var result: String = MermaidPageScript.font_awesome_css(css, fonts)

	assert_eq(result, "src:url(data:font/woff2;base64,AQID) format(\"woff2\")")


func test_render_expression_embeds_the_source_as_a_string_literal(params: Variant = use_parameters([
	"flowchart LR\n  A --> B",
	"A[\"quotes\"] --> B['single']",
	"backtick ` and ${template}",
	"</script><script>alert(1)</script>",
	"backslash \\ and unicode ∅",
])) -> void:
	var source: String = params

	var expression: String = MermaidPageScript.render_expression(source, "default", "id")

	assert_string_contains(expression, JSON.stringify(source))


func test_render_expression_uses_the_theme() -> void:
	var expression: String = MermaidPageScript.render_expression("pie", "dark", "id")

	assert_string_contains(expression, "theme: \"dark\"")


func test_bootstrap_expression_injects_the_stylesheet() -> void:
	var expression: String = MermaidPageScript.bootstrap_expression("var mermaid = {};", ".fa{color:red}")

	assert_string_contains(expression, JSON.stringify(".fa{color:red}"))
