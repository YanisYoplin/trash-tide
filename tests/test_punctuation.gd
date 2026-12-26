extends SceneTree
## godot --headless --path . --script res://tests/test_punctuation.gd
## Every description, effect, tip and reward line in data/ ends with a proper
## mark (. ! or ?), so new text can't slip in without one.

const FIELDS: PackedStringArray = ["description", "effect_text", "needs_text", "reward_text", "note", "shout"]
const MARKS: PackedStringArray = [".", "!", "?", ".\"", "!\"", "?\"", ".)", "!)", "?)"]

var _failed: int = 0
var _checks: int = 0


func _initialize() -> void:
	_scan("res://data")
	if _checks < 100:
		_failed += 1
		printerr("FAIL: only found %d lines of text. Did the data move?" % _checks)
	print("Punctuation: %d lines checked, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _scan(folder: String) -> void:
	for sub: String in DirAccess.get_directories_at(folder):
		_scan(folder.path_join(sub))
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() == "tres":
			_check_file(folder.path_join(file))


func _check_file(path: String) -> void:
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		var parts: PackedStringArray = line.strip_edges().split(" = ", true, 1)
		if parts.size() < 2 or not FIELDS.has(parts[0]) or not parts[1].begins_with("\""):
			continue
		var text: String = parts[1].trim_prefix("\"").trim_suffix("\"").c_unescape()
		if text.is_empty():
			continue
		_checks += 1
		var ends_well: bool = false
		for mark: String in MARKS:
			ends_well = ends_well or text.ends_with(mark)
		if not ends_well:
			_failed += 1
			printerr("FAIL: %s: \"%s\" needs a mark at the end" % [path.get_file(), text])
