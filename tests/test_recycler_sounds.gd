extends SceneTree
## godot --headless --path . --script res://tests/test_recycler_sounds.gd
## The Recycler makes noise, not music (YanisYoplin: "it should be randomized
## instead, not melody based"). Three promises:
## 1. Nothing it plays climbs a scale.
## 2. None of its recipes contain a tuned note or a bell.
## 3. What it plays is picked at random, never the same take twice in a row.

const BELLS: PackedStringArray = ["glock", "204636"]
var _failed: int = 0
var _checks: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


## Every sound you can hear when trash goes into a Recycler.
func _is_recycler_sound(id: String) -> bool:
	return (id.begins_with("drop_") or id.begins_with("crush_") or id.begins_with("bite_")) \
			or id in ["coin", "coin_pour", "void_pay", "swallow", "vacuum_thup", "pile_drop", "clunk"]


func _run() -> void:
	var bank := load("res://data/audio/sound_bank.tres") as SoundBankDef
	var climbing: PackedStringArray = []
	var few: PackedStringArray = []
	var count: int = 0
	for s: SoundDef in bank.sounds:
		if not _is_recycler_sound(s.id):
			continue
		count += 1
		if s.climbs:
			climbing.append(s.id)
		if s.clips.size() < 3:
			few.append(s.id)
	_check(count >= 25, "found the Recycler's sounds (%d)" % count)
	_check(climbing.is_empty(), "none of them climb a scale: %s" % ", ".join(climbing))
	_check(few.is_empty(), "each has at least 3 takes to pick from: %s" % ", ".join(few))
	var tuned: PackedStringArray = []
	for spec: Dictionary in SoundRecipes.specs():
		if not _is_recycler_sound(spec["id"]):
			continue
		if spec.has("ladder"):
			tuned.append(spec["id"])
		for layer: Dictionary in spec["layers"]:
			var bell: bool = false
			for rec: String in layer.get("rec", []):
				bell = bell or rec.get_slice("@", 0) in BELLS
			if bell or layer.has("notes") or layer.has("step") or layer.has("tune"):
				tuned.append(spec["id"])
	_check(tuned.is_empty(), "no tuned notes or bells in their recipes: %s" % ", ".join(tuned))
	_test_random_coins()
	await _test_eating()
	print("%d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_random_coins() -> void:
	var bus: Node = get_root().get_node(^"AudioBus")
	(bus.get(&"bank") as SoundBank).start()
	bus.call(&"_process", 0.016)
	var last: Dictionary = bus.get(&"_last_take")
	var takes: int = bus.call(&"steps_of", &"coin")
	var up_one: int = 0
	var before: int = -1
	var twice: bool = false
	var heard: Dictionary[int, bool] = {}
	for _i: int in 700:
		bus.call(&"_take", &"coin", -1)
		var now: int = last[&"coin"]
		twice = twice or now == before
		up_one += int(now == before + 1)
		heard[now] = true
		before = now
	_check(takes >= 12 and heard.size() == takes, "all %d coins get their turn (%d)" % [takes, heard.size()])
	_check(not twice, "never the same coin twice in a row")
	_check(up_one < 140, "they don't come in order (%d of 700 were 'the next one')" % up_one)
	var def: SoundDef = (bus.get(&"_defs") as Dictionary)[&"coin"]
	var lowest: float = 9.0
	var highest: float = 0.0
	for _i: int in 200:
		var p: float = bus.call(&"_pitch", def, 0.0)
		lowest = minf(lowest, p)
		highest = maxf(highest, p)
	_check(highest / lowest > 1.2, "every coin also lands at its own pitch (x%.2f to x%.2f)" % [lowest, highest])


## The real thing: the game world's Recycler eats, and coins clink.
func _test_eating() -> void:
	var bus: Node = get_root().get_node(^"AudioBus")
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	get_root().add_child(world)
	await process_frame
	var played: Dictionary = bus.get(&"played")
	var coins: int = played[&"coin"]
	var events: Node = get_root().get_node(^"EventBus")
	var waits: Dictionary[float, bool] = {}
	for _i: int in 12:
		events.emit_signal(&"piece_recycled", 1, 2.0, Vector3.ZERO, 1.0)
		for w: RefCounted in (bus.get(&"_waiting") as Array):
			if w.get(&"id") == &"coin" and float(w.get(&"left")) > 0.0:
				waits[w.get(&"left")] = true
		await create_timer(0.12).timeout
	await create_timer(0.3).timeout
	_check(played[&"coin"] - coins == 12, "12 pieces eaten, 12 coins (%d)" % (played[&"coin"] - coins))
	_check(waits.size() >= 6, "the coins don't keep a beat (%d different waits)" % waits.size())
	world.queue_free()
	# Let the last clinks and the band stop before the program closes.
	(bus.get(&"_flat_player") as AudioStreamPlayer).stop()
	for p: AudioStreamPlayer3D in bus.get(&"_players_3d"):
		p.stop()
	await create_timer(0.3).timeout
