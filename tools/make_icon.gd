extends SceneTree
## Turns icon.svg into icon.ico, the picture Windows shows for the game's .exe
## (seven sizes in one file, so it's crisp everywhere). Run it again after
## changing icon.svg:
##   godot --headless --path . --script res://tools/make_icon.gd
## Add `-- --preview=<file.png>` to also save a big picture to look at.

const SIZES: Array[int] = [256, 128, 64, 48, 32, 24, 16]


func _initialize() -> void:
	var svg: String = FileAccess.get_file_as_string("res://icon.svg")
	var pictures: Array[PackedByteArray] = []
	for size: int in SIZES:
		var img := Image.new()
		if img.load_svg_from_string(svg, float(size) / 256.0) != OK:
			printerr("icon.svg can't be read")
			quit(1)
			return
		img.convert(Image.FORMAT_RGBA8)
		pictures.append(img.save_png_to_buffer())
	# The .ico format: a small header, one 16-byte entry per picture, then the
	# pictures themselves (PNG).
	var out := StreamPeerBuffer.new()
	out.put_u16(0)
	out.put_u16(1)
	out.put_u16(SIZES.size())
	var at: int = 6 + 16 * SIZES.size()
	for i: int in SIZES.size():
		out.put_u8(SIZES[i] % 256) # 0 means 256
		out.put_u8(SIZES[i] % 256)
		out.put_u8(0)
		out.put_u8(0)
		out.put_u16(1)
		out.put_u16(32)
		out.put_u32(pictures[i].size())
		out.put_u32(at)
		at += pictures[i].size()
	for p: PackedByteArray in pictures:
		out.put_data(p)
	var file := FileAccess.open("res://icon.ico", FileAccess.WRITE)
	file.store_buffer(out.data_array)
	file.close()
	print("wrote icon.ico (%d KB, %d sizes)" % [at / 1024.0, SIZES.size()])
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--preview="):
			var img := Image.new()
			img.load_svg_from_string(svg, 2.0)
			img.save_png(arg.trim_prefix("--preview="))
	quit()
