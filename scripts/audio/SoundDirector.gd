class_name SoundDirector
extends Node
## Decides which sound plays when. It listens to the EventBus and
## to the world's gear and asks AudioBus to play things. Some sounds belong
## so tightly to one moment that they're played right where it happens
## instead (footsteps in DeckWalker, splashes and coins in Juice, depth
## charges and drones in their own scripts).
##
## It also runs the looping sounds: the vacuum, the Recycler's hum (a
## different machine sound for each model), crane motors, the conveyor,
## drone buzz, the sweeper booms and the plough, each fading in and out with
## what that machine is doing. And the little life of the sea: gulls, the
## dolphins' whistles, whale song, trash knocking against the hull.
##
## The satisfying part, in short:
##   grab     a pop that climbs a scale, plus the thing itself (crinkle, clink)
##   grinder  the thing being crushed + this machine's own bite, then a coin
##            that climbs its scale while the money keeps coming
##   shop     a pip-POP and bells that start higher the closer the upgrade is
##            to its last level (big buys and MAXED get the cash register too)
##
## Numbers live in res://data/audio/audio.tres (AudioDef, "Game sounds" and
## "Buying things").

## Each Recycler model's hum (RecyclerDef.id -> sound id).
const HUMS: Dictionary[StringName, StringName] = {
	&"rusty_compactor": &"hum_rusty",
	&"shredder": &"hum_shredder",
	&"steam_recycler": &"hum_steam",
	&"plasma_recycler": &"hum_plasma",
	&"black_hole_recycler": &"hum_black_hole",
}
## ...and the bite it adds to everything it crushes.
const BITES: Dictionary[StringName, StringName] = {
	&"rusty_compactor": &"bite_rusty",
	&"shredder": &"bite_shredder",
	&"steam_recycler": &"bite_steam",
	&"plasma_recycler": &"bite_plasma",
	&"black_hole_recycler": &"swallow",
}
## This machine pays quietly, with one deep bell instead of a coin shower.
const QUIET_PAYER: StringName = &"black_hole_recycler"
## The shop's bells play a G chord going up: these notes of the "chime" ladder.
const CHORD: Array[int] = [0, 2, 3, 5, 7, 8, 10]
## The sound a hand tool makes when it strikes (ToolDef.kind -> sound id).
const STRIKES: Dictionary[StringName, StringName] = {
	&"stick": &"stick_snap",
	&"net": &"net_scoop",
	&"magnet": &"magnet_pulse",
}
## A perk's sound (EventBus.perk_triggered).
const PERKS: Dictionary[StringName, StringName] = {
	&"crit": &"crit",
	&"lucky_duck": &"duck_squeak",
	&"nitro": &"nitro",
	&"whirlpool": &"perk_whoosh",
	&"ram": &"bump",
	&"grinder": &"combo_up",
	&"bonus_coins": &"coin_pour",
}
## Old wooden boats creak and flap; the big steel ships don't.
const WOODEN_TIERS: int = 3

var def: AudioDef
var world: World

var _hum: int = 0
var _hum_id: StringName = &""
var _vacuum: int = 0
var _conveyor: int = 0
var _conveyor_node: Node3D
var _drones: int = 0
var _booms: int = 0
var _plough: int = 0
var _plough_level: float = 0.0
var _crane_loops: Dictionary[DeckCrane, int] = {}
## Each trash type's sounds in your hands and in the grinder.
var _grab_sounds: Array[StringName] = []
var _crush_sounds: Array[StringName] = []
var _bite_sound: StringName = &"bite_rusty"
var _quiet_payer: bool = false
## The Plasma's wub-wub stays on one note, so its hum never slides either.
var _steady_hum: bool = false
## Just bitten (1) .. recovered (0): drags the machine's hum down.
var _bite: float = 0.0
## What was grabbed this frame (trash type indices), and the kinds in it.
var _grabbed := PackedInt32Array()
var _kinds := PackedInt32Array()
## Bare hands: the pop waits until the fingers close on the thing.
var _reach_frame: int = -1
## Grabs in a row (this combo) and coins in a row: how high the notes are.
var _plip_step: int = 0
var _coin_step: int = 0
var _coin_quiet: float = 0.0
var _lump_quiet: float = 0.0
var _combo_whole: int = 1
var _rng := RandomNumberGenerator.new()
## Countdown timers (seconds) for the random sea sounds.
var _critter_wait: float = 3.0
var _knock_wait: float = 1.0
var _slap_wait: float = 1.0
var _creak_wait: float = 6.0
var _flap_wait: float = 0.0


func setup(audio_def: AudioDef, the_world: World) -> void:
	def = audio_def
	world = the_world
	_rng.randomize()
	_vacuum = AudioBus.make_loop(&"vacuum")
	_drones = AudioBus.make_loop(&"drone_buzz")
	_booms = AudioBus.make_loop(&"booms_swish")
	_plough = AudioBus.make_loop(&"plough")
	for t: TrashType in world.trash_renderer.types:
		_grab_sounds.append(StringName("grab_" + t.sound))
		_crush_sounds.append(StringName("crush_" + t.sound))
	_set_hum(world.recycler.def)
	EventBus.boat_bumped.connect(_on_bumped)
	EventBus.boat_ploughed.connect(func(_at: Vector3, _n: int) -> void: _plough_level = 1.0)
	EventBus.view_toggled.connect(func(_fp: bool) -> void: AudioBus.play(&"grab_swish"))
	EventBus.trash_collected.connect(_on_trash_collected)
	EventBus.piece_recycled.connect(_on_piece_recycled)
	EventBus.bulk_recycled.connect(_on_bulk_recycled)
	EventBus.bulk_collected.connect(_on_bulk_collected)
	EventBus.upgrade_purchased.connect(_on_upgrade_purchased)
	EventBus.tool_changed.connect(func(_t: ToolDef, _s: int) -> void: AudioBus.play(&"tool_switch"))
	EventBus.combo_changed.connect(_on_combo_changed)
	EventBus.combo_ended.connect(_on_combo_ended)
	EventBus.shop_toggled.connect(func(open: bool) -> void: AudioBus.play(&"ui_open" if open else &"ui_close"))
	EventBus.skill_tree_toggled.connect(func(open: bool) -> void: AudioBus.play(&"chart_open" if open else &"ui_close"))
	EventBus.skill_purchased.connect(func(_n: SkillNodeDef) -> void: AudioBus.play(&"ink_splat"))
	EventBus.eco_points_changed.connect(_on_eco_points)
	EventBus.perk_triggered.connect(_on_perk)
	EventBus.milestone_show.connect(_on_milestone_show)
	EventBus.new_boat_show.connect(_on_new_boat_show)
	EventBus.recycler_changed.connect(_on_recycler_changed)
	EventBus.big_tool_fired.connect(_on_big_tool_fired)
	EventBus.sonar_pinged.connect(func(_n: int) -> void: AudioBus.play(&"sonar_ping"))
	EventBus.toast_requested.connect(func(_t: String, _k: StringName) -> void: AudioBus.play(&"toast"))
	world.walker.fell_overboard.connect(_on_overboard)
	world.walker.tiller_changed.connect(func(_on: bool) -> void: AudioBus.play(&"tiller"))
	world.hands.reach_started.connect(_on_reach_started)
	world.hands.touched.connect(_on_hand_touched)
	world.tool_hands.struck.connect(_on_tool_struck)


## AudioBus outlives each voyage. Release even the loops with no 3D
## parent when starting a new ocean or resetting from the Voyage menu.
func _exit_tree() -> void:
	for handle: int in [_vacuum, _drones, _booms, _plough, _conveyor, _hum]:
		AudioBus.free_loop(handle)
	for handle: int in _crane_loops.values():
		AudioBus.free_loop(handle)
	_crane_loops.clear()


func _process(delta: float) -> void:
	if world == null:
		return
	AudioBus.set_listener_focus(world.get_node(^"Boat").global_position)
	_coin_quiet += delta
	_lump_quiet += delta
	if _coin_quiet > def.coin_streak_time:
		_coin_step = 0
	_update_machines(delta)
	_update_sea(delta)


# ----------------------------------------------------------------------------
# Machines (loops)
# ----------------------------------------------------------------------------

func _update_machines(delta: float) -> void:
	var r: Recycler = world.recycler
	var busy: bool = r.is_busy()
	_bite = move_toward(_bite, 0.0, def.hum_bite_recover * delta)
	var hum_pitch: float = lerpf(def.hum_busy_pitch if busy else 1.0, def.hum_bite_pitch, _bite * _bite)
	AudioBus.set_loop(_hum, 1.0 if busy else def.hum_idle, 1.0 if _steady_hum else hum_pitch)
	AudioBus.set_loop(_vacuum, 1.0 if world.tool_hands.is_sucking() else 0.0)
	var flying: int = world.drones.busy_count() if world.drones != null else 0
	AudioBus.set_loop(_drones, minf(float(flying) * def.drone_level_each, 1.0))
	var sweeping: bool = world.booms != null and world.booms.is_working() and absf(_boat().forward_speed()) > 0.2
	AudioBus.set_loop(_booms, 1.0 if sweeping else 0.0)
	_plough_level = maxf(_plough_level - def.plough_fade * delta, 0.0)
	AudioBus.set_loop(_plough, _plough_level)
	# The conveyor (bought later) hums while it carries something.
	if world.conveyor != null and world.conveyor != _conveyor_node:
		AudioBus.free_loop(_conveyor)
		_conveyor_node = world.conveyor
		_conveyor = AudioBus.make_loop(&"conveyor", _conveyor_node)
	if _conveyor_node != null:
		AudioBus.set_loop(_conveyor, 1.0 if world.hold_pile.count() > 0 else 0.0)
	_update_cranes()


## One motor sound per deck crane, running while it works.
func _update_cranes() -> void:
	for c: DeckCrane in _crane_loops.keys():
		if not is_instance_valid(c) or not world.cranes.has(c):
			AudioBus.free_loop(_crane_loops[c])
			_crane_loops.erase(c)
	for c: DeckCrane in world.cranes:
		if not _crane_loops.has(c):
			_crane_loops[c] = AudioBus.make_loop(&"crane_motor", c)
			c.clamped.connect(func(at: Vector3) -> void: AudioBus.play_at(&"claw_clank", at))
		AudioBus.set_loop(_crane_loops[c], 1.0 if c.is_busy() else 0.0)


func _set_hum(r: RecyclerDef) -> void:
	var id: StringName = HUMS.get(r.id, &"hum_rusty")
	_bite_sound = BITES.get(r.id, &"bite_rusty")
	_quiet_payer = r.id == QUIET_PAYER
	_steady_hum = _bite_sound == &"bite_plasma"
	if id == _hum_id:
		return
	AudioBus.free_loop(_hum)
	_hum_id = id
	_hum = AudioBus.make_loop(id, world.recycler)


# ----------------------------------------------------------------------------
# The sea around you
# ----------------------------------------------------------------------------

func _update_sea(delta: float) -> void:
	if not GameState.simulation_running():
		return
	var boat: Boat = _boat()
	var at: Vector3 = boat.global_position
	var speed_share: float = absf(boat.forward_speed()) / maxf(boat.boat_def.max_speed, 0.1)
	var wooden: bool = boat.boat_def.tier <= WOODEN_TIERS
	# Little waves slap the hull while you're slow.
	_slap_wait -= delta
	if _slap_wait <= 0.0:
		_slap_wait = _rng.randf_range(def.slap_gap_min, def.slap_gap_max)
		var quiet: float = 1.0 - clampf(speed_share / def.slap_fade_speed, 0.0, 1.0)
		if quiet > 0.05:
			AudioBus.play_at(&"hull_slap", at + _around(boat.boat_def.hull_half_width), 0.0, linear_to_db(quiet))
	# Floating junk knocks together when you're in it.
	_knock_wait -= delta
	if _knock_wait <= 0.0:
		_knock_wait = _rng.randf_range(def.knock_gap_min, def.knock_gap_max)
		if world.field.count_near(at.x, at.z, def.knock_radius) >= def.knock_min_pieces:
			AudioBus.play_at(&"trash_knock", at + _around(def.knock_radius * 0.6))
	if wooden:
		# Old wood creaks now and then.
		_creak_wait -= delta
		if _creak_wait <= 0.0:
			_creak_wait = _rng.randf_range(def.creak_gap_min, def.creak_gap_max)
			AudioBus.play_at(&"creak", at)
		# A sail pointed into the wind flaps.
		_flap_wait -= delta
		if _flap_wait <= 0.0 and boat.sail_luff > def.sail_flap_luff:
			_flap_wait = def.sail_flap_gap * _rng.randf_range(0.7, 1.3)
			AudioBus.play(&"sail_flap", 0.0, linear_to_db(boat.sail_luff))
	_critter_wait -= delta
	if _critter_wait <= 0.0:
		_critter_wait = _rng.randf_range(def.critter_gap_min, def.critter_gap_max)
		_critter_call(at)


## One sea creature (or a far buoy) calls out.
func _critter_call(at: Vector3) -> void:
	var w: Wildlife = world.wildlife
	var choices: Array[StringName] = []
	if w != null:
		for kind: StringName in [&"gulls", &"dolphins", &"orcas", &"whale", &"fish"]:
			if w.has(kind) and w.where_is(kind) != Vector3.INF:
				choices.append(kind)
	if choices.is_empty() or _rng.randf() < 0.2:
		var far: float = _rng.randf_range(def.critter_distance_min, def.critter_distance_max) * 2.0
		AudioBus.play_at(&"buoy_bell", at + _around(far))
		return
	var kind: StringName = choices[_rng.randi() % choices.size()]
	var where: Vector3 = w.where_is(kind)
	match kind:
		&"gulls":
			AudioBus.play_at(&"gull", where + Vector3.UP * 4.0)
		&"dolphins":
			AudioBus.play_at(&"dolphin", where)
		&"orcas":
			AudioBus.play_at(&"orca", where)
		&"whale":
			AudioBus.play_at(&"whale_song", where)
		&"fish":
			AudioBus.play_at(&"fish_flip", where)


## A random point on a circle of `radius` around nothing (add a position).
func _around(radius: float) -> Vector3:
	var a: float = _rng.randf() * TAU
	return Vector3(cos(a), 0.0, sin(a)) * radius


func _boat() -> Boat:
	return world.get_node(^"Boat") as Boat


# ----------------------------------------------------------------------------
# Events
# ----------------------------------------------------------------------------

func _on_bumped(at: Vector3, strength: float) -> void:
	AudioBus.play(&"bump", 0.0, linear_to_db(clampf(strength, 0.3, 1.2)))
	if _boat().boat_def.tier <= WOODEN_TIERS:
		AudioBus.play_at(&"creak", at)


func _on_reach_started(_at: Vector3) -> void:
	_reach_frame = Engine.get_process_frames()
	AudioBus.play(&"grab_swish")


## Something was grabbed. A net announces every piece at once, so collect them
## and play the lot when this frame's grabbing is done.
func _on_trash_collected(_cell: Vector2i, type_index: int, _count: int) -> void:
	if _reach_frame == Engine.get_process_frames():
		return # your hand is still on its way: _on_hand_touched
	if _grabbed.is_empty():
		_play_grabs.call_deferred()
	_grabbed.append(type_index)


func _on_hand_touched(type_index: int, _where: Vector3) -> void:
	_grabbed.append(type_index)
	_play_grabs()


## Pop-pop-pop! One pop per piece in a quick upward run, and the rarest kinds
## in the catch rattle. Each grab of a combo starts a note higher.
func _play_grabs() -> void:
	if _grabbed.is_empty():
		return
	var pops: int = mini(_grabbed.size(), def.grab_run_max)
	var first: int = _plip_step
	if pops > 1: # leave room above for the run to climb
		first = mini(first, maxi(AudioBus.steps_of(&"plip") - AudioBus.TOP_NOTES, 0))
	for i: int in pops:
		AudioBus.play_soon(float(i) * def.grab_run_gap, &"plip", first + i)
	_plip_step += 1
	_grabbed.sort() # the types are listed from common to rare
	_kinds.clear()
	for i: int in range(_grabbed.size() - 1, -1, -1):
		if not _kinds.has(_grabbed[i]) and _kinds.size() < def.grab_kinds_max:
			AudioBus.play_soon(float(_kinds.size()) * def.grab_run_gap * 1.5, _grab_sounds[_grabbed[i]])
			_kinds.append(_grabbed[i])
	_grabbed.clear()


func _on_combo_changed(multiplier: float) -> void:
	var whole: int = int(multiplier)
	if whole > _combo_whole:
		AudioBus.play_step(&"combo_up", mini(maxi(whole - 2, 0), 7))
	_combo_whole = whole


func _on_combo_ended(_best: float) -> void:
	_plip_step = 0
	_combo_whole = 1


func _on_piece_recycled(type_index: int, _coins: float, where: Vector3, _combo: float) -> void:
	_chew(type_index, where, 0.0)
	_ding(1)


## A fast Recycler pays in lumps: crunch something typical of the sea.
func _on_bulk_recycled(pieces: int, _coins: float, where: Vector3) -> void:
	_chew(_typical_type(), where, def.lump_crush_db)
	_coin_quiet = 0.0 # the streak goes on, even when this one is silent
	if _lump_quiet >= def.coin_lump_gap:
		_lump_quiet = 0.0
		_ding(mini(pieces, def.coin_run_max))
	if pieces >= def.coin_pour_pieces:
		AudioBus.play_soon(def.coin_wait, &"void_pay" if _quiet_payer else &"coin_pour")
	if _hum_id == &"hum_steam":
		AudioBus.play_at(&"steam_whistle", where)


## The Recycler eats something: the thing itself being crushed, this machine's
## own bite, and its motor groans for a moment.
func _chew(type_index: int, where: Vector3, volume_db: float) -> void:
	AudioBus.play_at(_crush_sounds[type_index], where, 0.0, volume_db)
	AudioBus.play_at(_bite_sound, where)
	_bite = 1.0


## Coins! Right after the crunch, one note higher each time.
func _ding(coins: int) -> void:
	_coin_quiet = 0.0
	var softer: float = def.quiet_coin_db if _quiet_payer else 0.0
	for i: int in coins:
		AudioBus.play_soon(def.coin_wait + float(i) * def.coin_run_gap, &"coin", _coin_step, softer)
		_coin_step += 1


## A trash type picked as often as the sea holds it.
func _typical_type() -> int:
	var types: Array[TrashType] = world.trash_renderer.types
	var total: float = 0.0
	for t: TrashType in types:
		total += t.rarity_weight
	var left: float = _rng.randf() * total
	for i: int in types.size():
		left -= types[i].rarity_weight
		if left <= 0.0:
			return i
	return 0


func _on_bulk_collected(where: Vector3, _pieces: int, source: StringName) -> void:
	if source == &"magnet":
		AudioBus.play_at(&"magnet_clinks", where)


func _on_tool_struck(where: Vector3) -> void:
	var id: StringName = STRIKES.get(world.tool_hands.kind, &"")
	if id != &"":
		AudioBus.play_at(id, where)


## Bought! The bigger the news, the bigger the sound.
func _on_upgrade_purchased(u: UpgradeDef, levels: int, _cost: float) -> void:
	# A new boat has its own big moment (the horn in the NEW BOAT! show).
	if u.grants_boat != null:
		return
	var big: bool = u.is_one_time() or u.grants_recycler != null or u.grants_tool != null
	if big or GameState.progress.is_maxed(u):
		AudioBus.play(&"ka_ching", 0.0, def.register_db)
	if u.grants_recycler != null:
		return # the machine makes its own entrance: _on_recycler_changed
	if big:
		AudioBus.play(&"new_tool")
	elif GameState.progress.is_maxed(u):
		AudioBus.play(&"upgrade_max")
	else:
		AudioBus.play(&"upgrade_hit")
		# Bells run up a chord; more of them when you buy many levels at once.
		var bells: int = mini(def.chime_notes + levels - 1, def.chime_notes_max)
		var share: float = float(GameState.progress.level(u.id)) / float(maxi(u.max_level, 1))
		var first: int = mini(roundi(share * float(def.chime_climb)), CHORD.size() - bells)
		for i: int in bells:
			AudioBus.play_soon(def.chime_wait + float(i) * def.chime_gap, &"chime", CHORD[maxi(first, 0) + i])


func _on_eco_points(_total: int, delta: int) -> void:
	if delta > 0:
		AudioBus.play(&"eco_point")


func _on_perk(perk: StringName, where: Vector3) -> void:
	var id: StringName = PERKS.get(perk, &"")
	if id != &"":
		AudioBus.play_at(id, where)


func _on_milestone_show(_index: int, started: bool) -> void:
	if started:
		AudioBus.play(&"banner_slam")
		AudioBus.play(&"confetti_pop")


func _on_new_boat_show(_boat_def: BoatDef, started: bool) -> void:
	if started:
		AudioBus.play(&"boat_horn")
		AudioBus.play(&"confetti_pop")
	else:
		AudioBus.play(&"ship_bell")


func _on_recycler_changed(r: RecyclerDef) -> void:
	_set_hum(r)
	AudioBus.play(&"new_recycler")
	AudioBus.play_soon(1.3, &"confetti_pop") # with its final chord


func _on_big_tool_fired(kind: StringName, where: Vector3, _radius: float) -> void:
	match kind:
		&"whirlpool":
			AudioBus.play_at(&"whirlpool", where)
		&"laser":
			AudioBus.play(&"laser_charge")


func _on_overboard(_where: Vector3) -> void:
	AudioBus.play(&"overboard")
	AudioBus.go_underwater()
