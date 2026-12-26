class_name Perks
extends Node3D
## The sea chart's tricks that do something by themselves (spec section 11):
##
##   Maelstrom Hands   every 100th piece you grab opens a whirlpool in the
##                     thickest trash nearby; it feeds up to 40 pieces straight
##                     into the Recycler
##   Nitro Gust        Shift: a burst of speed, then it recharges
##   Ram Scoop         bumping into trash scoops the pieces at the bow
##   Sticky Hull       pieces you brush past while sailing stick and go in too
##   Crane Autopilot   the deck crane keeps working when you don't use it
##   Lucky Duck        (shop upgrade) any piece may hide a golden duck
##
## CRIT and Magnetic Mesh live in PlayerControl, Coin Fountain and Golden
## Grinder in the Recycler. All of them announce themselves with
## EventBus.perk_triggered, and this script shows the words for it.
## All the numbers are in data/perks.tres.

const WHIRLPOOL_SHADER: Shader = preload("res://shaders/whirlpool.gdshader")
const SPEED_LINES_SHADER: Shader = preload("res://shaders/ui/speed_lines.gdshader")
## The whirlpool swallows pieces between these shares of its life.
const SWALLOW_FROM: float = 0.14
const SWALLOW_TO: float = 0.8
## Turns per second the whirlpool spins at.
const WHIRL_SPIN: float = 0.9
## Spots the whirlpool compares to find the thickest trash.
const WHIRL_SPOTS: int = 24
const GOLD := Color("ffe14d")
const CRIT_RED := Color("ff5a3c")
const SEA := Color("8fe9ff")
const LIME := Color("b8f25a")

var def: PerksDef
var field: TrashField
var boat: Boat
var juice: Juice
var player: PlayerControl
var renderer: TrashRenderer
var ocean: Ocean
var view: FirstPersonCamera
var camera_rig: CameraRig

## Pieces grabbed since the last whirlpool (the count to 100).
var whirlpool_count: int = 0
var _rng := RandomNumberGenerator.new()
# The whirlpool.
var _whirl: MeshInstance3D
var _whirl_mat: ShaderMaterial
var _whirl_t: float = -1.0
var _whirl_at := Vector2.ZERO
var _whirl_targets: Array[Vector2i] = []
var _whirl_done: int = 0
var _whirl_waiting: int = 0
var _swallowing: bool = false
# Nitro.
var _nitro_cooldown: float = 0.0
var _lines: ColorRect
var _lines_mat: ShaderMaterial
var _lines_strength: float = 0.0
var _clock: float = 0.0
# Ram, sticky hull, autopilot, ducks, popups.
var _ram_wait: float = 0.0
var _sticky_wait: float = 0.0
var _crane_idle: float = 0.0
var _crane_followers: int = 0
var _busy_goals := PackedVector2Array()
var _claw: CleanupTool
var _found: Array[Vector2i] = []
var _duck_type: int = -1
var _crit_popup_wait: float = 0.0


func setup(perks_def: PerksDef, the_field: TrashField, the_boat: Boat, the_juice: Juice,
		player_control: PlayerControl, trash_renderer: TrashRenderer, the_ocean: Ocean,
		first_person_view: FirstPersonCamera, rig: CameraRig) -> void:
	def = perks_def if perks_def != null else PerksDef.new()
	field = the_field
	boat = the_boat
	juice = the_juice
	player = player_control
	renderer = trash_renderer
	ocean = the_ocean
	view = first_person_view
	camera_rig = rig
	name = "Perks"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rng.randomize()
	for i: int in field.types.size():
		if field.types[i].is_jackpot:
			_duck_type = i
	_build_whirlpool()
	_build_speed_lines()
	EventBus.trash_collected.connect(_on_trash_collected)
	EventBus.boat_bumped.connect(_on_boat_bumped)
	# Ploughing through trash counts as ramming it.
	EventBus.boat_ploughed.connect(func(where: Vector3, _pieces: int) -> void: _on_boat_bumped(where, 1.0))
	EventBus.perk_triggered.connect(_on_perk_triggered)


## 0..1: how ready the Nitro Gust is (1 = press Shift!).
func nitro_charge() -> float:
	return 1.0 - clampf(_nitro_cooldown / maxf(def.nitro_recharge, 0.01), 0.0, 1.0)


## Opens a whirlpool in the thickest trash nearby right away (the cheat panel
## uses this too). False if there's no trash around.
func open_whirlpool() -> bool:
	if _whirl_t >= 0.0:
		_whirl_waiting += 1
		return true
	var at: Vector2 = _thickest_spot(player.reach_radius() + def.whirlpool_distance, def.whirlpool_radius, WHIRL_SPOTS)
	if at == Vector2.INF:
		return false
	field.gather_capsule(Vector4(at.x, at.y, at.x, at.y), def.whirlpool_radius, def.whirlpool_pieces, -1, _whirl_targets)
	if _whirl_targets.is_empty():
		return false
	_whirl_at = at
	_whirl_t = 0.0
	_whirl_done = 0
	_whirl.global_position = Vector3(at.x, 0.0, at.y)
	_whirl.scale = Vector3(def.whirlpool_radius, 1.0, def.whirlpool_radius)
	_whirl.visible = true
	var where := Vector3(at.x, WaveMath.height_at(at.x, at.y, WaveMath.shader_time), at.y)
	ocean.add_ripple(where, 1.5)
	EventBus.perk_triggered.emit(&"whirlpool", where)
	return true


## A gust in the sails. False if you don't have it or it's still recharging.
func nitro() -> bool:
	if not GameState.progress.perk(Progress.PERK_NITRO) or _nitro_cooldown > 0.0:
		return false
	_nitro_cooldown = def.nitro_recharge
	boat.boost(def.nitro_speed, def.nitro_seconds, def.nitro_punch)
	var back := Vector3(sin(boat.heading), 0.0, cos(boat.heading)) * boat.boat_def.waterline_half_length
	var stern: Vector3 = boat.global_position + back
	stern.y = WaveMath.height_at(stern.x, stern.z, WaveMath.shader_time)
	juice.splash(stern, 2.0)
	ocean.add_ripple(stern, 1.5)
	if view.is_active():
		view.kick(1.4)
	else:
		camera_rig.shake(0.12)
	# Spec 14.3: white wind streaks whip past during a dash.
	if ToonFx.current != null:
		var ahead := Vector3(-sin(boat.heading), 0.0, -cos(boat.heading))
		ToonFx.current.event_streaks(boat.global_position + ahead * 6.0 + Vector3.UP * 1.5)
	EventBus.perk_triggered.emit(&"nitro", stern)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"dash") and GameState.is_playing():
		if nitro():
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if def == null:
		return
	_clock += delta
	_ram_wait = maxf(_ram_wait - delta, 0.0)
	_crit_popup_wait = maxf(_crit_popup_wait - delta, 0.0)
	_nitro_cooldown = maxf(_nitro_cooldown - delta, 0.0)
	_update_whirlpool(delta)
	_update_speed_lines(delta)
	_update_sticky(delta)
	_update_autopilot(delta)


# =============================================================================
# Pieces that go straight into the Recycler
# =============================================================================

## Takes one piece out of the sea and flies it into the Recycler's hopper.
## It pays with your current combo. False if somebody else got it first.
func _swallow(t: Vector2i, delay: float, duration: float, arc: float, swirl: float = 0.0) -> bool:
	if not field.is_slot_alive(t.x, t.y):
		return false
	var ty: int = field.slot_type(t.x, t.y)
	var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty)
	var piece_scale: float = renderer.slot_scale(t.x, t.y, ty)
	var rest: Vector2 = field.slot_position(t.x, t.y)
	var d: Vector3 = WaveMath.displacement(rest.x, rest.y, WaveMath.shader_time)
	var from := Vector3(rest.x + d.x, d.y + field.types[ty].waterline_offset, rest.y + d.z)
	if field.remove_piece(t.x, t.y) < 0:
		return false
	juice.launch_to_hopper(ty, paint.x, paint.y, piece_scale, from, delay, duration, arc,
			GameState.combo.multiplier(), swirl)
	GameState.count_collected(1)
	if field.types[ty].is_jackpot:
		EventBus.jackpot_found.emit(ty, from)
	EventBus.trash_collected.emit(field.cell_of_index(t.x), ty, 1)
	return true


## The thickest trash within `far` meters of the hull's middle line: tries
## `spots` random places and keeps the fullest. Vector2.INF = nothing there.
func _thickest_spot(far: float, radius: float, spots: int,
		avoid: PackedVector2Array = PackedVector2Array()) -> Vector2:
	var d: BoatDef = boat.boat_def
	var seg: Vector4 = HullShape.reach_segment(d, boat.global_position, boat.heading)
	var near: float = d.waterline_half_width + radius * 0.5
	var best := Vector2.INF
	var most: int = 0
	for i: int in spots:
		var along: float = _rng.randf()
		var ang: float = TAU * (float(i) + _rng.randf()) / float(maxi(spots, 1))
		var dist: float = lerpf(minf(near, far), far, sqrt(_rng.randf()))
		var p := Vector2(lerpf(seg.x, seg.z, along), lerpf(seg.y, seg.w, along)) + Vector2(cos(ang), sin(ang)) * dist
		p = HullShape.clamp_to_reach(p, seg, far)
		if _near_any(p, avoid, radius * 2.0):
			continue
		var n: int = field.count_near(p.x, p.y, radius)
		if n > most:
			most = n
			best = p
	return best


func _near_any(p: Vector2, spots: PackedVector2Array, gap: float) -> bool:
	for s: Vector2 in spots:
		if s.distance_to(p) < gap:
			return true
	return false


# =============================================================================
# Maelstrom Hands
# =============================================================================

func _build_whirlpool() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	plane.subdivide_width = 24
	plane.subdivide_depth = 24
	_whirl_mat = ShaderMaterial.new()
	_whirl_mat.shader = WHIRLPOOL_SHADER
	_whirl = MeshInstance3D.new()
	_whirl.name = "Whirlpool"
	_whirl.mesh = plane
	_whirl.material_override = _whirl_mat
	_whirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_whirl.visible = false
	add_child(_whirl)


func _update_whirlpool(delta: float) -> void:
	if _whirl_t < 0.0:
		if _whirl_waiting > 0 and GameState.simulation_running():
			_whirl_waiting -= 1
			open_whirlpool()
		return
	_whirl_t += delta
	var u: float = _whirl_t / maxf(def.whirlpool_seconds, 0.1)
	if u >= 1.0:
		_whirl_t = -1.0
		_whirl.visible = false
		return
	_whirl_mat.set_shader_parameter(&"age", u)
	_whirl_mat.set_shader_parameter(&"spin", _whirl_t * WHIRL_SPIN)
	# Feed pieces in, closest to the middle first, at a steady rate.
	var share: float = clampf((u - SWALLOW_FROM) / (SWALLOW_TO - SWALLOW_FROM), 0.0, 1.0)
	var due: int = int(ceil(share * float(_whirl_targets.size())))
	_swallowing = true
	while _whirl_done < due:
		if _swallow(_whirl_targets[_whirl_done], 0.0, 0.95, 1.3, 1.5) and _whirl_done % 6 == 0:
			ocean.add_ripple(Vector3(_whirl_at.x, 0.0, _whirl_at.y))
		_whirl_done += 1
	_swallowing = false


func _on_trash_collected(cell: Vector2i, _type_index: int, pieces: int) -> void:
	var p: Progress = GameState.progress
	# Whatever the whirlpool eats doesn't count toward the next one.
	if not _swallowing and p.perk(Progress.PERK_WHIRLPOOL):
		whirlpool_count += pieces
		if whirlpool_count >= maxi(def.whirlpool_every, 1):
			whirlpool_count = 0
			open_whirlpool.call_deferred()
	_roll_lucky_duck(cell, p.stat(Progress.DUCK_CHANCE, 0.0))


# =============================================================================
# Lucky Duck
# =============================================================================

## The piece you just took was hiding a golden duck! It hops into the Recycler
## (which pays its full worth) and counts as a jackpot (an Eco Point).
func _roll_lucky_duck(cell: Vector2i, chance: float) -> void:
	if _duck_type < 0 or chance <= 0.0 or _rng.randf() >= minf(chance, def.max_duck_chance):
		return
	var c: Vector2 = field.cell_center(cell)
	var where := Vector3(c.x, WaveMath.height_at(c.x, c.y, WaveMath.shader_time) + 0.1, c.y)
	juice.launch_to_hopper(_duck_type, 0.0, _rng.randf(), 1.0, where, 0.0, 1.1, 1.8, 1.0)
	# The jackpot show supplies the words; don't announce the duck twice.
	EventBus.perk_triggered.emit(&"lucky_duck", where)
	EventBus.jackpot_found.emit(_duck_type, where)


# =============================================================================
# Ram Scoop, Sticky Hull, Crane Autopilot
# =============================================================================

func _on_boat_bumped(where: Vector3, strength: float) -> void:
	if _ram_wait > 0.0 or strength < def.ram_min_strength or not GameState.progress.perk(Progress.PERK_RAM):
		return
	_ram_wait = def.ram_seconds
	if field.gather_capsule(Vector4(where.x, where.z, where.x, where.z), def.ram_radius, def.ram_pieces,
			-1, _found) == 0:
		return
	var n: int = 0
	for i: int in _found.size():
		if _swallow(_found[i], 0.03 * float(i), 0.6, 0.9):
			n += 1
	if n > 0:
		EventBus.perk_triggered.emit(&"ram", Vector3(where.x, 0.3, where.z))


func _update_sticky(delta: float) -> void:
	if not GameState.progress.perk(Progress.PERK_STICKY) or absf(boat.forward_speed()) < def.sticky_min_speed:
		return
	_sticky_wait -= delta
	if _sticky_wait > 0.0:
		return
	_sticky_wait = def.sticky_seconds
	var d: BoatDef = boat.boat_def
	var seg: Vector4 = HullShape.hull_segment(d, boat.global_position, boat.heading)
	if field.gather_capsule(seg, d.waterline_half_width + def.sticky_margin, 1, -1, _found) > 0:
		_swallow(_found[0], 0.0, 0.5, 0.5)


## When you leave a crane alone for a few seconds it picks the thickest
## clump in reach by itself (with several cranes, each free one follows a
## moment after the last, to its own clump).
func _update_autopilot(delta: float) -> void:
	if player.cranes.is_empty() or not GameState.progress.perk(Progress.PERK_AUTOCRANE):
		return
	# Count the swing itself toward the advertised interval. A manual click
	# still gets the full grace period before the autopilot takes over.
	if GameState.state == GameState.State.CINEMATIC or (player.tool != null \
			and player.tool.def.kind == &"crane" and not player.tool.ready_to_use()):
		_crane_idle = 0.0
		_crane_followers = 0
		return
	_crane_idle += delta
	var interval: float = def.autocrane_stagger if _crane_followers > 0 else def.autocrane_seconds
	if _crane_idle < interval or player.idle_crane_near(boat.global_position) < 0:
		return
	var claw_def: ToolDef = GameState.progress.tool_of_kind(&"crane")
	if claw_def == null:
		return
	if _claw == null or _claw.def != claw_def:
		_claw = CleanupTool.create(claw_def, GameState.progress)
	var far: float = HullShape.reach_radius(boat.boat_def, _claw.reach())
	player.crane_goals(_busy_goals)
	var at: Vector2 = _thickest_spot(far, _claw.area_radius(), def.autocrane_spots, _busy_goals)
	if at == Vector2.INF or not player.auto_crane(_claw, at):
		# A miss retries soon but never earns extra swings.
		_crane_idle = interval - def.autocrane_stagger
		return
	# Only one dispatch per arm per group, even if a long search lets the
	# first crane return before the last one leaves.
	_crane_idle = 0.0
	if _crane_followers == 0:
		_crane_followers = player.cranes.size() - 1
	else:
		_crane_followers -= 1


# =============================================================================
# Words and speed lines
# =============================================================================

func _on_perk_triggered(perk: StringName, where: Vector3) -> void:
	# Perks can trigger many times per second. Skip building strings in quiet
	# modes, and never put them in line ahead of a real announcement.
	if not juice.wants_flavor():
		return
	var up: Vector3 = where + Vector3.UP * 0.55
	match perk:
		&"crit":
			if _crit_popup_wait <= 0.0:
				_crit_popup_wait = def.crit_popup_gap
				var m: float = def.crit_multiplier + GameState.progress.stat(Progress.CRIT_BONUS, 0.0)
				juice.flavor_popup("CRIT! x%s" % SkillNodeDef.number_text(m), up, CRIT_RED)
		&"bonus_coins":
			juice.flavor_popup("LUCKY! x%s" % SkillNodeDef.number_text(def.bonus_coin_multiplier), up, GOLD)
		&"grinder":
			juice.flavor_popup("GOLDEN GRINDER! x%s" % SkillNodeDef.number_text(def.grinder_multiplier), up, GOLD)
		&"whirlpool":
			juice.flavor_popup("MAELSTROM!", up + Vector3.UP * 0.4, SEA)
		&"ram":
			juice.flavor_popup("SCOOP!", up, LIME)


func _build_speed_lines() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SpeedLines"
	layer.layer = 5
	add_child(layer)
	_lines_mat = ShaderMaterial.new()
	_lines_mat.shader = SPEED_LINES_SHADER
	_lines = ColorRect.new()
	_lines.material = _lines_mat
	_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.visible = false
	layer.add_child(_lines)


func _update_speed_lines(delta: float) -> void:
	var want: float = 1.0 if boat.is_boosting() and GameState.is_playing() else 0.0
	if _lines_strength == want and want == 0.0:
		return
	_lines_strength = move_toward(_lines_strength, want, delta * (8.0 if want > 0.0 else 2.5))
	_lines.visible = _lines_strength > 0.001
	_lines_mat.set_shader_parameter(&"strength", _lines_strength)
	_lines_mat.set_shader_parameter(&"now", _clock)
	_lines_mat.set_shader_parameter(&"aspect", _lines.size.x / maxf(_lines.size.y, 1.0))
