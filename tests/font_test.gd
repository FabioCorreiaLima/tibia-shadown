extends SceneTree
## Checks that the game's font draws every character of the game's texts. On the
## web there is no other font to help, and a missing one shows as a small box.
##
## Run: godot --headless --path . --audio-driver Dummy --script res://tests/font_test.gd
## Prints "FONT_TEST_PASSED" and exits 0 on success.

const FONT := preload("res://ui/theme/Rockboxcond12.ttf")
const FOLDERS: Array[String] = ["abilities", "autoload", "core", "effects", "entities", "items", "managers", "ui", "world"]

var _missing: Dictionary[String, String] = {}
var _files := 0


func _initialize() -> void:
	for folder in FOLDERS:
		_check_folder("res://" + folder)
	for character in _missing:
		printerr("FONT_TEST_FAILED: no \"%s\" (U+%04X) in the font, used in %s" % [character, character.unicode_at(0), _missing[character]])
	if _files < 100:
		printerr("FONT_TEST_FAILED: only %d files read" % _files)
	var ok := _missing.is_empty() and _files >= 100
	if ok:
		print("FONT_TEST_PASSED")
	quit(0 if ok else 1)


func _check_folder(path: String) -> void:
	for folder in DirAccess.get_directories_at(path):
		_check_folder(path.path_join(folder))
	for file in DirAccess.get_files_at(path):
		if file.get_extension() in ["gd", "tscn", "tres", "json"]:
			_check_file(path.path_join(file))


func _check_file(path: String) -> void:
	_files += 1
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if path.ends_with(".gd"):
			# Comments and the patterns of what may be typed are never shown.
			line = line.get_slice("# ", 0)
			if "\\u" in line or "À-ÿ" in line or line.strip_edges().begins_with("#"):
				continue
		for i in line.length():
			if line.unicode_at(i) > 126 and not FONT.has_char(line.unicode_at(i)):
				_missing[line[i]] = path
