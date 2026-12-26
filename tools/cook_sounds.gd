extends SceneTree
## Cooks every sound effect into res://audio/sfx/ (see tools/SoundKitchen.gd
## for how, and tools/sound_designs.gd for the recipes).
##
##   godot --headless --path . --script res://tools/cook_sounds.gd -- --from=<folder of recordings> [--only=id,id] [--out=<folder>] [--list]
##
## The raw recordings aren't in the repo (they're big, and only the cook needs
## them): LICENSES.txt says where each one comes from. --list prints the names
## of the ones the recipes use. After cooking: import the project, then run
## tools/make_default_data.gd -- --force so the sound bank knows the new files.
##
## For each sound it prints: how many takes, seconds, how loud it is to the
## ear in the game (its volume_db included), how much the limiter squashed
## its peaks, and its highest peak in the game (over 0 dB = too hot).

var _kitchen := SoundKitchen.new()
var _jobs: Array[Vector2i] = []
var _specs: Array[Dictionary] = []
var _dishes: Array[SoundKitchen.Dish] = []
var _out: String = "res://audio/sfx"


func _initialize() -> void:
	var only: PackedStringArray = []
	var from: String = ""
	var listing: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7).split(",")
		elif arg.begins_with("--from="):
			from = arg.substr(7)
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg == "--list":
			listing = true
	var used: Dictionary[String, bool] = {}
	for spec: Dictionary in SoundDesigns.specs():
		if not only.is_empty() and not only.has(String(spec["id"])):
			continue
		_specs.append(spec)
		for l: Dictionary in spec["layers"]:
			for rec: String in l.get("rec", []):
				if rec == "glock":
					for midi: int in SoundKitchen.GLOCK:
						for g: String in SoundKitchen.GLOCK[midi]:
							used[g] = true
				else:
					used[rec.get_slice("@", 0)] = true
	if listing:
		print("\n".join(PackedStringArray(used.keys())))
		quit()
		return
	if from == "":
		push_error("cook_sounds: say where the recordings are with --from=<folder>")
		quit(1)
		return
	_kitchen.stock(from)
	var names: Array = used.keys()
	for n: String in names:
		if not _kitchen.has_recording(n):
			_kitchen.notes.append("missing recording %s" % n)
	_run(names.size(), func(i: int) -> void: _kitchen.load_tape(names[i]))
	for i: int in _specs.size():
		for take: int in takes_of(_specs[i]):
			_jobs.append(Vector2i(i, take))
	_dishes.resize(_jobs.size())
	DirAccess.make_dir_recursive_absolute(_out)
	_run(_jobs.size(), _cook_nth)
	_report()
	quit(0 if _kitchen.notes.is_empty() else 1)


## How many versions of a sound to make. (A climbing sound has every note
## "variants" times: all the notes, then all of them again, sung differently.)
static func takes_of(spec: Dictionary) -> int:
	if spec.has("ladder"):
		return (spec["ladder"] as Array).size() * int(spec.get("variants", 1))
	return int(spec.get("takes", 1))


func _run(count: int, job: Callable) -> void:
	if count > 0:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(job, count, -1, false))


func _cook_nth(n: int) -> void:
	var spec: Dictionary = _specs[_jobs[n].x]
	var dish: SoundKitchen.Dish = _kitchen.cook(spec, _jobs[n].y)
	_dishes[n] = dish
	var wav: AudioStreamWAV = Synth.to_stream(dish.pcm, dish.rate, false)
	wav.stereo = dish.stereo
	var path: String = "%s/%s_%d.wav" % [_out, spec["id"], _jobs[n].y + 1]
	wav.save_to_wav(path)
	if spec.get("loop", false) and _out.begins_with("res://"):
		_keep_whole(path + ".import")


## Loops are imported uncompressed: Godot's small "QOA" format plays one wrong
## sample where a loop starts over, which you'd hear as a click.
static func _keep_whole(path: String) -> void:
	var settings := ConfigFile.new()
	settings.load(path) # keeps what's there, if it was imported before
	settings.set_value("remap", "importer", "wav")
	settings.set_value("params", "compress/mode", 0)
	settings.save(path)


func _report() -> void:
	print("sound            takes   secs   ear dB  squash  peak dB")
	var total: float = 0.0
	for i: int in _specs.size():
		var secs: float = 0.0
		var loud: float = 0.0
		var squash: float = 0.0
		var peak: float = 0.0
		var n: int = 0
		for k: int in _jobs.size():
			if _jobs[k].x != i:
				continue
			var d: SoundKitchen.Dish = _dishes[k]
			n += 1
			secs += float(d.pcm.size()) / float(d.rate) / (2.0 if d.stereo else 1.0)
			loud += d.loud_db
			squash = maxf(squash, d.squash_db)
			for v: float in d.pcm:
				peak = maxf(peak, absf(v))
		total += secs
		var vol: float = _specs[i].get("volume_db", 0.0)
		var peak_db: float = linear_to_db(maxf(peak, 0.00001)) + vol
		print("%-16s %3d  %6.2f  %6.1f  %5.1f  %6.1f%s" % [_specs[i]["id"], n, secs / float(n), loud / float(n) + vol,
				squash, peak_db, "  TOO HOT" if peak_db > 0.1 else ""])
	print("%d sounds, %d files, %.0f seconds of audio (%.1f MB)" % [_specs.size(), _jobs.size(), total,
			total * SoundKitchen.RATE * 2.0 / 1048576.0])
	for note: String in _kitchen.notes:
		print("NOTE: ", note)
