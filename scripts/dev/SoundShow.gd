class_name SoundShow
extends Node
## Records what the game really sounds like, for checking the mix (dev runs
## only; made by DevCapture):
##
##   --record=FILE.wav    records everything the speakers get during any run
##   --sound-show=FOLDER  plays the satisfying moments one after another (a
##                        grab combo, a net full, every Recycler eating, coins,
##                        buying things) and saves each one as its own .wav
##   --show-only=1,2,3_eating_4   just the moments whose file names start so
##                        (several runs side by side finish sooner)
##
## The speakers stay silent meanwhile.

var _tape: AudioEffectRecord
var _file: String = ""
var _world: World
## Which moments to play (the starts of their file names; empty = all).
var _only: PackedStringArray = []


func setup(world: World, file: String) -> void:
	_world = world
	_tape = AudioEffectRecord.new()
	_tape.format = AudioStreamWAV.FORMAT_16_BITS
	var master: int = AudioServer.get_bus_index(&"Master")
	AudioServer.add_bus_effect(master, _tape)
	# After the tape: turn it down to nothing, so only the tape hears it.
	var hush := AudioEffectAmplify.new()
	hush.volume_db = -80.0
	AudioServer.add_bus_effect(master, hush)
	if file != "":
		_file = file
		_tape.set_recording_active(true)


## Saves what --record has caught (called right before the run quits).
func finish() -> void:
	if _file != "":
		_save(_file)
		_file = ""


func _save(path: String) -> void:
	_tape.set_recording_active(false)
	var wav: AudioStreamWAV = _tape.get_recording()
	if wav != null:
		wav.save_to_wav(path)
		print("[SoundShow] %s: %.1f s" % [path.get_file(), wav.get_length()])


## --sound-show: every moment through the game's own events, music and sea off.
func run(folder: String) -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--show-only="):
			_only = arg.trim_prefix("--show-only=").split(",", false)
	DirAccess.make_dir_recursive_absolute(folder)
	Settings.volume_music = 0.0 # (dev runs never save settings)
	Settings.volume_ambient = 0.0
	AudioBus.apply_volumes()
	var types: Array[TrashType] = _world.trash_renderer.types
	await _take(folder, "1_ten_grabs", func() -> void:
		for i: int in 14:
			_grab([[0, 1, 2, 0, 3, 1, 0, 4, 0, 5, 1, 7, 0, 8][i] % types.size()])
			await _wait(0.33))
	await _take(folder, "2_net_scoops", func() -> void:
		for i: int in 5:
			AudioBus.play_at(&"net_scoop", _world.recycler.hopper_world_position())
			_grab([0, 1, 0, 2, 0, 3, 1, 0, 4, 0, 1, 2])
			await _wait(0.75))
	for r: RecyclerDef in _recyclers():
		if not _wanted("3_eating_%d_%s" % [r.tier, r.id]):
			continue
		_world.recycler.set_model(r)
		EventBus.recycler_changed.emit(r)
		await _wait(3.2)
		await _take(folder, "3_eating_%d_%s" % [r.tier, r.id], func() -> void:
			for i: int in 12:
				_eat([0, 1, 2, 0, 3, 4, 1, 5, 0, 6, 7, 8][i] % types.size())
				await _wait(0.42))
	await _take(folder, "4_buying_upgrades", func() -> void:
		var u: UpgradeDef = _levelled()
		for i: int in 5:
			EventBus.upgrade_purchased.emit(u, 1 if i < 3 else 10, 10.0)
			await _wait(1.1))
	for id: StringName in [&"upgrade_max", &"new_tool", &"new_recycler", &"jackpot"]:
		await _take(folder, "5_%s" % id, func() -> void:
			AudioBus.play(&"ka_ching", 0.0, AudioBus.def.register_db)
			AudioBus.play(id)
			await _wait(2.8))


## Records `moment` (a function that takes its time) into its own file.
func _take(folder: String, title: String, moment: Callable) -> void:
	if not _wanted(title):
		return
	await _wait(1.8)
	_tape.set_recording_active(true)
	await _wait(0.1)
	await moment.call()
	await _wait(1.0)
	_save("%s/%s.wav" % [folder, title])


func _wanted(title: String) -> bool:
	for start: String in _only:
		if title.begins_with(start):
			return true
	return _only.is_empty()


func _grab(kinds: Array) -> void:
	for k: int in kinds:
		EventBus.trash_collected.emit(Vector2i.ZERO, k, 1)


func _eat(type_index: int) -> void:
	EventBus.piece_recycled.emit(type_index, 2.0, _world.recycler.chute_world_position(), 1.0)


func _recyclers() -> Array[RecyclerDef]:
	var out: Array[RecyclerDef] = [_world.shop.starting_recycler]
	for u: UpgradeDef in _world.shop.upgrades:
		if u.grants_recycler != null:
			out.append(u.grants_recycler)
	return out


func _levelled() -> UpgradeDef:
	for u: UpgradeDef in _world.shop.upgrades:
		if not u.is_one_time() and u.grants_tool == null and u.grants_boat == null and u.grants_recycler == null:
			return u
	return null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout
