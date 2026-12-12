@tool
extends RefCounted

const FONT_FAMILY_CHECKS: PackedStringArray = [
	"900 16px \"Font Awesome 6 Free\"",
	"400 16px \"Font Awesome 6 Free\"",
	"400 16px \"Font Awesome 6 Brands\"",
	"400 16px \"FontAwesome\"",
]
const CONTAINER_ID: String = "md-preview-diagram"


static func font_awesome_css(css: String, fonts: Dictionary) -> String:
	var result: String = css
	for file_name: String in fonts:
		var data_uri: String = "data:font/woff2;base64," + Marshalls.raw_to_base64(fonts[file_name] as PackedByteArray)
		result = result.replace("url(../webfonts/%s)" % file_name, "url(%s)" % data_uri)
	return result


static func bootstrap_expression(mermaid_js: String, css: String) -> String:
	return "%s;\n(async () => {\nconst style = document.createElement('style');\nstyle.textContent = %s;\ndocument.head.appendChild(style);\nawait Promise.all(%s.map((font) => document.fonts.load(font, '\\uf000').catch(() => null)));\nreturn typeof mermaid !== 'undefined' && typeof mermaid.render === 'function' ? 'ready' : 'missing';\n})()" % [
		mermaid_js,
		JSON.stringify(css),
		JSON.stringify(FONT_FAMILY_CHECKS),
	]


static func render_expression(source: String, theme: String, render_id: String) -> String:
	return "(async () => {\ndocument.body.style.margin = '0';\ndocument.body.innerHTML = '';\ntry {\nmermaid.initialize({ startOnLoad: false, theme: %s, securityLevel: 'strict' });\nconst result = await mermaid.render(%s, %s);\nconst container = document.createElement('div');\ncontainer.id = %s;\ncontainer.style.cssText = 'position: absolute; left: 0; top: 0; display: inline-block;';\ncontainer.innerHTML = result.svg;\ndocument.body.appendChild(container);\nconst svg = container.querySelector('svg');\nconst view = svg && svg.viewBox ? svg.viewBox.baseVal : null;\nif (view && view.width > 0 && view.height > 0) {\nsvg.style.maxWidth = 'none';\nsvg.setAttribute('width', String(view.width));\nsvg.setAttribute('height', String(view.height));\n}\nconst box = container.getBoundingClientRect();\nreturn { ok: true, x: box.x, y: box.y, width: box.width, height: box.height };\n} catch (error) {\ndocument.body.innerHTML = '';\nreturn { ok: false, error: String(error && error.message ? error.message : error) };\n}\n})()" % [
		JSON.stringify(theme),
		JSON.stringify(render_id),
		JSON.stringify(source),
		JSON.stringify(CONTAINER_ID),
	]
