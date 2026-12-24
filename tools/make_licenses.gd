extends SceneTree
## Writes LICENSES.txt: the notices that must travel with the game (Godot and
## the free software inside it, and the two fonts), and thanks to everyone whose
## recordings are in the sound effects. The build script runs it.
##   godot --headless --path . --script res://tools/make_licenses.gd

func _initialize() -> void:
	var out := PackedStringArray()
	out.append("TRASH TIDE: licenses of the free software and fonts it uses\n")
	out.append("=== Godot Engine (godotengine.org) ===\n")
	out.append(Engine.get_license_text())
	out.append("\n=== Fonts (SIL Open Font License 1.1) ===\n")
	for f: String in ["res://fonts/OFL-LilitaOne.txt", "res://fonts/OFL-Nunito.txt"]:
		out.append(FileAccess.get_file_as_string(f))
	out.append("\n=== Sound recordings (CC0 1.0, public domain) ===\n")
	out.append(FileAccess.get_file_as_string("res://audio/SOUND_CREDITS.txt"))
	out.append("\n=== Software inside the Godot Engine ===\n")
	for part: Dictionary in Engine.get_copyright_info():
		out.append("- %s" % part["name"])
		for p: Dictionary in part["parts"]:
			for c: String in p["copyright"]:
				out.append("    (c) %s" % c)
			out.append("    License: %s" % p["license"])
	out.append("\n=== The license texts named above ===\n")
	var texts: Dictionary = Engine.get_license_info()
	for id: String in texts:
		out.append("--- %s ---\n%s\n" % [id, texts[id]])
	var file := FileAccess.open("res://LICENSES.txt", FileAccess.WRITE)
	# Preserve the notices without trailing spaces or extra blank lines at EOF.
	var lines: PackedStringArray = "\n".join(out).strip_edges().split("\n")
	for i: int in lines.size():
		file.store_line(lines[i].rstrip(" \t\r"))
	file.close()
	print("wrote LICENSES.txt (%d lines)" % "\n".join(out).count("\n"))
	quit()
