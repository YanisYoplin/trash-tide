class_name SoundDirector
extends Node
## Decides which sound plays when (Phase 7). It listens to the EventBus and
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
## Numbers live in res://data/audio/audio.tres (AudioDef, "Game sounds").

## Each Recycler model's hum (RecyclerDef.id -> sound id).
const HUMS: Dictionary[StringName, StringName] = {
	&"rusty_compactor": &"hum_rusty",
	&"shredder": &"hum_shredder",
	&"steam_recycler": &"hum_steam",
	&"plasma_recycler": &"hum_plasma",
	&"black_hole_recycler": &"hum_black_hole",
}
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
	&"bonus_coins": &"ka_ching",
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
var _plip_step: int = 0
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
	world.hands.reach_started.connect(func(_at: Vector3) -> void: AudioBus.play(&"grab_swish"))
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
	_update_machines(delta)
	_update_sea(delta)


# ----------------------------------------------------------------------------
# Machines (loops)
# ----------------------------------------------------------------------------

func _update_machines(delta: float) -> void:
	var r: Recycler = world.recycler
	var busy: bool = r.is_busy()
	AudioBus.set_loop(_hum, 1.0 if busy else def.hum_idle, def.hum_busy_pitch if busy else 1.0)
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
	if id == _hum_id:
		return
	AudioBus.free_loop(_hum)
	_hum_id = id
	_hum = AudioBus.make_loop(id, world.recycler)


# ----------------------------------------------------------------------------
# The sea around you
# ----------------------------------------------------------------------------

func _update_sea(delta: float) -> void:
	if not GameState.is_playing() and GameState.state != GameState.State.SHOP:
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


## The grab "plip": each grab in a combo climbs one note higher.
func _on_trash_collected(_cell: Vector2i, _type_index: int, _count: int) -> void:
	var steps: PackedFloat32Array = def.plip_steps
	var semis: float = steps[mini(_plip_step, steps.size() - 1)] if not steps.is_empty() else 0.0
	AudioBus.play(&"plip", semis)
	_plip_step += 1


func _on_combo_changed(multiplier: float) -> void:
	var whole: int = int(multiplier)
	if whole > _combo_whole:
		AudioBus.play(&"combo_up", float(mini(whole - 2, 7)))
	_combo_whole = whole


func _on_combo_ended(_best: float) -> void:
	_plip_step = 0
	_combo_whole = 1


func _on_piece_recycled(_type_index: int, _coins: float, where: Vector3, _combo: float) -> void:
	_chew(where)


func _on_bulk_recycled(_pieces: int, _coins: float, where: Vector3) -> void:
	_chew(where)
	if _hum_id == &"hum_steam":
		AudioBus.play_at(&"steam_whistle", where)


## The Recycler eats something: a crunch (the black hole swallows instead).
func _chew(where: Vector3) -> void:
	if world.recycler.is_black_hole():
		AudioBus.play_at(&"swallow", where)
	else:
		AudioBus.play_at(&"crunch", where, 3.0 if _hum_id == &"hum_plasma" else 0.0)


func _on_bulk_collected(where: Vector3, _pieces: int, source: StringName) -> void:
	if source == &"magnet":
		AudioBus.play_at(&"magnet_clinks", where)


func _on_tool_struck(where: Vector3) -> void:
	var id: StringName = STRIKES.get(world.tool_hands.kind, &"")
	if id != &"":
		AudioBus.play_at(id, where)


func _on_upgrade_purchased(u: UpgradeDef, _levels: int, _cost: float) -> void:
	# A new boat has its own big moment (the horn in the NEW BOAT! show).
	if u.grants_boat == null:
		AudioBus.play(&"ka_ching")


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
	AudioBus.play(&"confetti_pop")
	AudioBus.play_at(&"clunk", world.recycler.hopper_world_position())


func _on_big_tool_fired(kind: StringName, where: Vector3, _radius: float) -> void:
	match kind:
		&"whirlpool":
			AudioBus.play_at(&"whirlpool", where)
		&"laser":
			AudioBus.play(&"laser_charge")


func _on_overboard(_where: Vector3) -> void:
	AudioBus.play(&"overboard")
	AudioBus.go_underwater()
