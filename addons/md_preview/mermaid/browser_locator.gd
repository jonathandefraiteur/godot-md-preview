@tool
extends RefCounted

const LINUX_COMMANDS: PackedStringArray = [
	"google-chrome",
	"google-chrome-stable",
	"chromium",
	"chromium-browser",
	"microsoft-edge",
	"microsoft-edge-stable",
	"brave-browser",
	"brave",
]
const MACOS_PATHS: PackedStringArray = [
	"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
	"/Applications/Chromium.app/Contents/MacOS/Chromium",
	"/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
	"/Applications/Brave Browser.app/Contents/MacOS/Brave Browser",
]
const WINDOWS_RELATIVE_PATHS: PackedStringArray = [
	"Google/Chrome/Application/chrome.exe",
	"Chromium/Application/chrome.exe",
	"Microsoft/Edge/Application/msedge.exe",
	"BraveSoftware/Brave-Browser/Application/brave.exe",
]
const WINDOWS_ROOT_VARIABLES: PackedStringArray = ["PROGRAMFILES", "PROGRAMFILES(X86)", "LOCALAPPDATA"]
const FLATPAK_INFO_FILE: String = "/.flatpak-info"

var _os_name: String
var _environment: Callable
var _file_exists: Callable


func _init(os_name: String = OS.get_name(), environment: Callable = OS.get_environment, file_exists: Callable = FileAccess.file_exists) -> void:
	_os_name = os_name
	_environment = environment
	_file_exists = file_exists


func find(preferred_path: String = "") -> String:
	if not preferred_path.is_empty():
		return preferred_path if _file_exists.call(preferred_path) else ""
	for candidate: String in candidates():
		if _file_exists.call(candidate):
			return candidate
	return ""


func sandbox_name() -> String:
	if not str(_environment.call("SNAP_NAME")).is_empty():
		return "Snap"
	if not str(_environment.call("FLATPAK_ID")).is_empty() or _file_exists.call(FLATPAK_INFO_FILE):
		return "Flatpak"
	return ""


func candidates() -> PackedStringArray:
	match _os_name:
		"Windows":
			return _windows_candidates()
		"macOS":
			return MACOS_PATHS
		_:
			return _path_candidates(LINUX_COMMANDS)


func _path_candidates(commands: PackedStringArray) -> PackedStringArray:
	var result: PackedStringArray = []
	var directories: PackedStringArray = (_environment.call("PATH") as String).split(":", false)
	for command: String in commands:
		for directory: String in directories:
			result.append(directory.path_join(command))
	return result


func _windows_candidates() -> PackedStringArray:
	var result: PackedStringArray = []
	for relative_path: String in WINDOWS_RELATIVE_PATHS:
		for variable: String in WINDOWS_ROOT_VARIABLES:
			var root: String = _environment.call(variable)
			if not root.is_empty():
				result.append(root.replace("\\", "/").path_join(relative_path))
	return result
