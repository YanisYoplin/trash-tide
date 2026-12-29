extends SceneTree
## godot --headless --path . --script res://tests/test_storm_sounds.gd
## The Storm Coil crackles, it doesn't play a tune (YanisYoplin: "it should be
## randomized instead, not melody based"). Three promises:
## 1. The zap has no scale, bell or tuned note in it.
## 2. The game picks zaps at random, never the same one twice in a row.
## 3. A real chain of lightning plays zaps, off the beat, and no bells.

const BELLS: PackedStringArray = ["glock", "204636"]
var _failed: int = 0
var _checks: int = 0
var _bus: Node


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	_bus = root.get_node(^"AudioBus")
	(_bus.get(&"bank") as SoundBank).start() # Tests have no speakers, so wake the sounds up.
	_bus.call(&"_process", 0.016)
	_test_recipe()
	_test_random_pick()
	await _test_real_chain()
	print("%d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_recipe() -> void:
	var zap: SoundDef = (_bus.get(&"_defs") as Dictionary)[&"zap"]
	_check(not zap.climbs, "the zap doesn't climb a scale")
	_check(zap.clips.size() >= 10, "plenty of different zaps (%d)" % zap.clips.size())
	var found: bool = false
	for spec: Dictionary in SoundRecipes.specs():
		if spec["id"] != &"zap":
			continue
		found = true
		_check(not spec.has("ladder"), "no scale in the recipe")
		for layer: Dictionary in spec["layers"]:
			for rec: String in layer.get("rec", []):
				_check(rec.get_slice("@", 0) not in BELLS, "no bells in the recipe (%s)" % rec)
			_check(not (layer.has("notes") or layer.has("step") or layer.has("tune")), "no tuned notes in the recipe")
	_check(found, "the zap has a recipe")


func _test_random_pick() -> void:
	var last: Dictionary = _bus.get(&"_last_take")
	var zap: SoundDef = (_bus.get(&"_defs") as Dictionary)[&"zap"]
	var before: int = -1
	var twice: bool = false
	var up_one: int = 0
	var heard: Dictionary[int, bool] = {}
	var lowest: float = 9.0
	var highest: float = 0.0
	for _i: int in 600:
		_bus.call(&"_take", &"zap", -1)
		var now: int = last[&"zap"]
		twice = twice or now == before
		up_one += int(now == before + 1)
		heard[now] = true
		before = now
		var pitch: float = _bus.call(&"_pitch", zap, 0.0)
		lowest = minf(lowest, pitch)
		highest = maxf(highest, pitch)
	_check(heard.size() == zap.clips.size(), "every zap gets its turn (%d)" % heard.size())
	_check(not twice, "never the same zap twice in a row")
	_check(up_one < 120, "they don't come in order (%d of 600 were 'the next one')" % up_one)
	_check(highest / lowest > 1.2, "each lands at its own pitch (x%.2f to x%.2f)" % [lowest, highest])


## A tiny sea with a row of clumps and a real coil jumping along it.
func _test_real_chain() -> void:
	var game: Node = root.get_node(^"GameState")
	var shop := load("res://data/shop.tres") as ShopDef
	var balance := load("res://data/balance.tres").duplicate() as BalanceDef
	balance.grid_size = 128
	balance.total_trash = 8000
	balance.min_per_cell = 0
	var field := TrashField.new()
	field.generate(balance)
	field.clear_nearest(Vector2.ZERO, field.total_trash, field.size)
	field.clear_dirty()
	game.call(&"reset_progress", balance, shop)
	game.set_state(game.State.PLAYING)
	_check(game.call(&"is_playing"), "the game is running")
	var progress: Progress = game.get(&"progress")
	progress.apply(shop.find(&"storm_coil"), 5)
	var recycler: Node3D = load("res://scripts/entities/Recycler.gd").new()
	var big: Node3D = load("res://scripts/systems/BigTools.gd").new()
	root.add_child(big)
	big.add_child(recycler)
	recycler.call(&"setup", RecyclerDef.new(), load("res://data/feel.tres"), field.types)
	big.call(&"setup", LateGameDef.new(), field, null, recycler, null, null, null, null)
	var coil: Node3D = big.get(&"coil")
	var played: Dictionary = _bus.get(&"played")
	var waits: Dictionary[float, bool] = {}
	var zaps: int = played[&"zap"]
	var strikes: int = 0
	# Building the little sea takes a moment. Let that slow frame pass first, or two
	# jumps land in it together and share one zap (as they should).
	for _i: int in 10:
		await process_frame
	for _chain: int in 2:
		for k: int in 5:
			for piece: int in 40:
				field.add_piece(field.index_of(field.world_to_cell(-20.0 + k * 10.0, 0.0)) + piece % 4, 0)
		coil.call(&"feed", Vector3(-29.0, 0.0, 0.0), 600)
		var until: int = Time.get_ticks_msec() + 1500
		while Time.get_ticks_msec() < until:
			await process_frame
			field.clear_dirty()
			for w: RefCounted in (_bus.get(&"_waiting") as Array):
				if w.get(&"id") == &"zap" and float(w.get(&"left")) > 0.0:
					waits[w.get(&"left")] = true
	strikes = coil.get(&"strikes")
	_check(strikes >= 8, "the lightning really jumped (%d times)" % strikes)
	_check(played[&"zap"] - zaps == strikes, "one zap for every jump (%d zaps, %d jumps)" % [played[&"zap"] - zaps, strikes])
	_check(played[&"chime"] == 0 and played[&"combo_up"] == 0, "and not one bell")
	_check(waits.size() >= 4, "the zaps don't keep a beat (%d different waits)" % waits.size())
	big.queue_free()
	# Let the last crackles stop before the program closes.
	for player: StringName in [&"_flat_player", &"_sea_player"]:
		(_bus.get(player) as AudioStreamPlayer).stop()
	for p: AudioStreamPlayer3D in _bus.get(&"_players_3d"):
		p.stop()
	await create_timer(0.3).timeout
