extends SceneTree
## Strict code check: recompiles every .gd file in the project with ALL of
## Godot's usual GDScript warnings turned into errors, so not a single warning
## can sneak in.
##
## Godot only reads warning levels at startup, so the strict levels come from a
## temporary override.cfg (copied from tools/strict_warnings.cfg). From the
## project folder:
##   copy tools/strict_warnings.cfg to override.cfg
##   godot --headless --path . --script res://tools/check_scripts.gd
##   delete override.cfg   (it is git-ignored, but don't leave it lying around)
## Exits with code 1 (and prints the problems) if any script has a warning or error.

const STRICT_PROBE_SETTING: String = "debug/gdscript/warnings/unused_variable"
const ERROR_LEVEL: int = 2
const SKIP_DIRS: PackedStringArray = [".godot", ".git", "addons"]


func _initialize() -> void:
	if int(ProjectSettings.get_setting(STRICT_PROBE_SETTING, 0)) != ERROR_LEVEL:
		printerr("Strict warning levels are not active: copy tools/strict_warnings.cfg to override.cfg first.")
		quit(2)
		return
	var files := PackedStringArray()
	_collect("res://", files)
	var failed := PackedStringArray()
	# Never recompile this checker while it is running (that corrupts it mid-run).
	var self_path: String = (get_script() as Script).resource_path
	var checked: int = 0
	for path: String in files:
		if path == self_path:
			continue
		checked += 1
		var script := ResourceLoader.load(path, "GDScript", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
		if script == null or not script.can_instantiate():
			failed.append(path)
	print("Checked %d scripts with every warning treated as an error." % checked)
	if failed.is_empty():
		print("OK: no errors, no warnings.")
	else:
		printerr("Problems in:\n  " + "\n  ".join(failed))
	quit(0 if failed.is_empty() else 1)


func _collect(dir_path: String, out: PackedStringArray) -> void:
	for sub: String in DirAccess.get_directories_at(dir_path):
		if not SKIP_DIRS.has(sub):
			_collect(dir_path.path_join(sub), out)
	for file: String in DirAccess.get_files_at(dir_path):
		if file.get_extension() == "gd":
			out.append(dir_path.path_join(file))
