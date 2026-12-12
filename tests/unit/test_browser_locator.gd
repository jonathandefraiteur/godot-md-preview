extends GutTest

const BrowserLocator := preload("res://addons/md_preview/mermaid/browser_locator.gd")


func _locator(os_name: String, environment: Dictionary, existing: PackedStringArray) -> BrowserLocator:
	return BrowserLocator.new(
		os_name,
		func(name: String) -> String: return str(environment.get(name, "")),
		func(path: String) -> bool: return existing.has(path)
	)


func test_linux_finds_the_first_browser_on_the_path() -> void:
	var locator: BrowserLocator = _locator("Linux", {"PATH": "/usr/local/bin:/usr/bin"}, ["/usr/bin/chromium", "/usr/bin/microsoft-edge"])

	var found: String = locator.find()

	assert_eq(found, "/usr/bin/chromium")


func test_windows_looks_in_program_files() -> void:
	var locator: BrowserLocator = _locator("Windows", {"PROGRAMFILES": "C:\\Program Files"}, ["C:/Program Files/Microsoft/Edge/Application/msedge.exe"])

	var found: String = locator.find()

	assert_eq(found, "C:/Program Files/Microsoft/Edge/Application/msedge.exe")


func test_macos_looks_in_applications() -> void:
	var locator: BrowserLocator = _locator("macOS", {}, ["/Applications/Brave Browser.app/Contents/MacOS/Brave Browser"])

	var found: String = locator.find()

	assert_eq(found, "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser")


func test_preferred_path_wins_over_detection() -> void:
	var locator: BrowserLocator = _locator("Linux", {"PATH": "/usr/bin"}, ["/usr/bin/google-chrome", "/opt/custom/chrome"])

	var found: String = locator.find("/opt/custom/chrome")

	assert_eq(found, "/opt/custom/chrome")


func test_missing_preferred_path_finds_nothing() -> void:
	var locator: BrowserLocator = _locator("Linux", {"PATH": "/usr/bin"}, ["/usr/bin/google-chrome"])

	var found: String = locator.find("/opt/missing/chrome")

	assert_eq(found, "")


func test_no_browser_finds_nothing() -> void:
	var locator: BrowserLocator = _locator("Linux", {"PATH": "/usr/bin"}, [])

	var found: String = locator.find()

	assert_eq(found, "")


func test_sandbox_is_detected(params: Variant = use_parameters([
	[{"SNAP_NAME": "godot-4"}, [], "Snap"],
	[{"FLATPAK_ID": "org.godotengine.Godot"}, [], "Flatpak"],
	[{}, ["/.flatpak-info"], "Flatpak"],
	[{}, [], ""],
])) -> void:
	var locator: BrowserLocator = _locator("Linux", params[0], PackedStringArray(params[1]))

	var sandbox: String = locator.sandbox_name()

	assert_eq(sandbox, params[2])
