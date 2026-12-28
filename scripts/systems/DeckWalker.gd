class_name DeckWalker
extends Node
## You, walking around the deck (Phase 5.5, the user's note 1 and 2).
##
##   W A S D  = walk (toward where you look)        Space = jump
##   F        = take the tiller / let go of it
##
## At the tiller, W A S D sail the boat instead. In the chase camera they
## take over from Autopilot. Walking and jumping are first-person only.
##
## Your feet live in the boat's own space (x across, z along, y up), so you
## ride every wave and turn with the boat. Where you can stand comes from the
## boat's DeckMap: walk around things, step up onto low ones, jump over the
## rail ... and splash into the sea ("Man overboard!"). You're back on deck
## in a moment.
##
## Moves at the fixed 60 Hz like the boat; the camera reads feet_local(),
## smoothed between ticks, so it stays silky at 144 fps.

## You fell in the sea at `where` (world). The World plays the splash and the
## HUD the "Man overboard!" flash; you're put back on deck by yourself.
signal fell_overboard(where: Vector3)
## You took (true) or let go of (false) the tiller.
signal tiller_changed(at_tiller: bool)

const STEERING: Array[StringName] = [&"sail_forward", &"sail_back", &"sail_left", &"sail_right"]

var def: DeckDef
var boat: Boat
var map: DeckMap
## Which way you're looking, relative to the boat (radians, 0 = the bow,
## positive = turned left): the first-person camera keeps this up to date.
var look_yaw: float = 0.0
## Dev tools and tests can switch the keys off in either view.
var read_input: bool = true
var _first_person: bool = true

## Where your feet are (boat space) and how fast you move.
var pos := Vector3.ZERO
var velocity := Vector2.ZERO
var vy: float = 0.0
var on_ground: bool = true
var at_tiller: bool = true

var _prev := Vector3.ZERO
var _bob_phase: float = 0.0
var _bob_amount: float = 0.0
var _glide: float = 0.0
var _glide_from := Vector3.ZERO
var _overboard: float = -1.0
## Height you last jumped from (boat space), for vaulting the rail.
var _jumped_from: float = -INF
var _jump_wanted: bool = false


func setup(deck_def: DeckDef, the_boat: Boat, deck_map: DeckMap) -> void:
	def = deck_def
	boat = the_boat
	name = "DeckWalker"
	# Walk before the boat sails this tick (it reads at_helm), so the order
	# never lags a frame.
	process_physics_priority = -20
	set_map(deck_map)


## A new boat (or the first one): start at its tiller.
func set_map(deck_map: DeckMap) -> void:
	map = deck_map
	# The tiller spot is always somewhere you can stand.
	var t: Vector3 = tiller_spot()
	var patch: float = def.body_radius + 0.15
	map.add_area(t.x - patch, t.z - patch, t.x + patch, t.z + patch, t.y, t.y)
	pos = t
	_prev = pos
	velocity = Vector2.ZERO
	vy = 0.0
	on_ground = true
	_overboard = -1.0
	_set_tiller(true)


## Where you stand at the tiller (boat space).
func tiller_spot() -> Vector3:
	return boat.boat_def.stand_position if boat != null else Vector3.ZERO


## Your feet in boat space, smoothed between the 60 Hz ticks (the camera uses this).
func feet_local() -> Vector3:
	return _prev.lerp(pos, Engine.get_physics_interpolation_fraction())


## Your feet in the world.
func feet_world() -> Vector3:
	return boat.get_global_transform_interpolated() * feet_local()


## Up-and-down head bob while you walk (m).
func head_bob() -> float:
	return sin(_bob_phase * TAU) * _bob_amount


## True while you're close enough to grab the tiller.
func near_tiller() -> bool:
	var t: Vector3 = tiller_spot()
	return Vector2(pos.x - t.x, pos.z - t.z).length() <= def.tiller_reach and on_ground


## True while you're splashing about in the sea.
func is_overboard() -> bool:
	return _overboard >= 0.0


## Changing cameras must not re-engage the pilot: that would reset the
## route or capture a different cruising speed. Keep your spot on deck.
func set_first_person(on: bool) -> void:
	_first_person = on
	if not on:
		_jump_wanted = false
		velocity = Vector2.ZERO
		if not has_autopilot():
			take_tiller(true) # Without the upgrade, chase view is for sailing.


func has_autopilot() -> bool:
	return boat.autopilot != null and boat.autopilot.level > 0


## In first person, step up to the tiller. In chase view, switch directly
## between manual sailing and Autopilot without having to walk back.
func toggle_tiller() -> void:
	if not _first_person and not has_autopilot():
		return
	if at_tiller:
		_set_tiller(false)
	elif not _first_person or near_tiller():
		take_tiller(not _first_person)


## Puts you at the tiller: `instant` = no step over (the camera behind the boat).
func take_tiller(instant: bool) -> void:
	_glide_from = pos
	_glide = 0.0 if instant else 1.0
	if instant:
		pos = tiller_spot()
		_prev = pos
	velocity = Vector2.ZERO
	vy = 0.0
	on_ground = true
	_set_tiller(true)


func _set_tiller(on: bool) -> void:
	var changed: bool = on != at_tiller
	at_tiller = on
	if boat != null:
		boat.at_helm = on
	if changed:
		tiller_changed.emit(on)


# =============================================================================
# Every tick
# =============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if not read_input or not GameState.is_playing() or boat.panel_open:
		return
	if event.is_action_pressed(&"tiller"):
		toggle_tiller()
		get_viewport().set_input_as_handled()
	elif not _first_person and not at_tiller:
		# Keys don't repeat here. Sticks send motion even while held, so
		# only count the initial push past the sailing dead zone.
		for action: StringName in STEERING:
			if event.is_action_pressed(action) and (not event is InputEventJoypadMotion \
					or Input.is_action_just_pressed_by_event(action, event)):
				take_tiller(true)
				break
	elif _first_person and event.is_action_pressed(&"jump") and not at_tiller:
		_jump_wanted = true
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if boat == null or map == null:
		return
	var wish := Vector2.ZERO
	if read_input and _first_person and not at_tiller and GameState.is_playing() and not boat.panel_open:
		var ahead: float = Input.get_axis(&"sail_back", &"sail_forward")
		var side: float = Input.get_axis(&"sail_left", &"sail_right")
		wish = walk_direction(ahead, side, look_yaw)
	step(delta, wish, _jump_wanted)
	_jump_wanted = false


## Turns "forward / sideways" keys into a direction on the deck (boat space
## x, z), relative to where you look.
static func walk_direction(ahead: float, side: float, yaw: float) -> Vector2:
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var w: Vector2 = fwd * ahead + right * side
	return w.limit_length(1.0)


## One tick of walking: `wish` = where you want to go (boat space x, z,
## length 0..1), `jump` = Space was pressed. The tests call this directly.
func step(delta: float, wish: Vector2, jump: bool) -> void:
	_prev = pos
	if _overboard >= 0.0:
		_overboard += delta
		if _overboard >= def.overboard_seconds * 0.5:
			_back_on_deck()
		return
	if at_tiller:
		# Step over to the tiller, then stand there.
		if _glide > 0.0:
			_glide = maxf(_glide - delta / maxf(def.tiller_glide, 0.01), 0.0)
			var u: float = 1.0 - _glide
			pos = _glide_from.lerp(tiller_spot(), u * u * (3.0 - 2.0 * u))
		else:
			pos = tiller_spot()
		_bob_amount = move_toward(_bob_amount, 0.0, delta * 0.2)
		return
	# 1. Speed up toward where you want to go (less grip in the air).
	var grip: float = 1.0 if on_ground else def.air_control
	velocity = velocity.move_toward(wish * def.walk_speed, def.acceleration * grip * delta)
	# 2. Move, sliding along walls (try the whole step, then each axis).
	var step_xz: Vector2 = velocity * delta
	if step_xz.length_squared() > 0.0:
		if not _try_move(step_xz):
			var moved_x: bool = _try_move(Vector2(step_xz.x, 0.0))
			var moved_z: bool = _try_move(Vector2(0.0, step_xz.y))
			if not moved_x:
				velocity.x = 0.0
			if not moved_z:
				velocity.y = 0.0
	# 3. Up and down: jump, fall, land, step up smoothly.
	var ground: float = map.surface_at(pos.x, pos.z, def.body_radius)
	if on_ground and jump:
		AudioBus.play(&"jump")
		vy = def.jump_speed
		on_ground = false
		_jumped_from = pos.y
	if on_ground:
		if ground < pos.y - 0.05:
			on_ground = false # walked off a ledge, not a jump that can vault
			_jumped_from = -INF
		elif ground <= pos.y + def.step_height:
			pos.y = move_toward(pos.y, ground, def.step_smoothing * delta) if ground > pos.y else ground
		# (Higher than a step: you're inside something; stay put until you walk out.)
	if not on_ground:
		vy -= def.gravity * delta
		pos.y += vy * delta
		if ground > -INF and pos.y <= ground:
			pos.y = ground
			# Thump: louder the faster you came down.
			AudioBus.play(&"land", 0.0, linear_to_db(clampf(-vy / maxf(def.jump_speed, 0.1), 0.3, 1.3)))
			vy = 0.0
			on_ground = true
	# 4. Head bob: a step every `stride` metres while walking on deck.
	var speed: float = velocity.length() if on_ground else 0.0
	var half_before: int = int(_bob_phase * 2.0)
	_bob_phase = fposmod(_bob_phase + speed * delta / maxf(def.stride, 0.05) * 0.5, 1.0)
	# A footstep each time the bob passes a low point (twice per cycle).
	if int(_bob_phase * 2.0) != half_before and speed > def.walk_speed * 0.25:
		AudioBus.play(&"footstep", 0.0, linear_to_db(clampf(speed / def.walk_speed, 0.4, 1.0)))
	_bob_amount = move_toward(_bob_amount, def.head_bob * clampf(speed / def.walk_speed, 0.0, 1.0), delta * 0.3)
	# 5. Splash! Over the open sea and down at the waterline.
	if ground == -INF and pos.y <= 0.0:
		pos.y = 0.0
		velocity = Vector2.ZERO
		vy = 0.0
		_overboard = 0.0
		fell_overboard.emit(boat.global_transform * pos)


## Moves by `d` (boat space x, z) if nothing is in the way. A ledge higher
## than a step stops you, unless you've jumped up past it.
func _try_move(d: Vector2) -> bool:
	var nx: float = pos.x + d.x
	var nz: float = pos.z + d.y
	var h: float = map.solid_at(nx, nz, def.body_radius)
	var feet: float = pos.y + (def.step_height if on_ground else 0.02)
	# Stuck inside something (a new Recycler grew around you)? You can
	# always walk out toward lower ground. Check this before any vault.
	if h > feet and h >= map.solid_at(pos.x, pos.z, def.body_radius):
		return false
	# Walk into a rail and it stops you. Jump at it to vault, or walk
	# along it if you've already landed on top.
	var rail: float = map.rail_at(nx, nz, def.body_radius)
	if rail > -INF:
		var on_top: bool = pos.y >= rail - def.rail_clearance
		if on_ground and not on_top:
			return false
		if not on_ground:
			if rail - _jumped_from <= def.vault_height:
				pos.y = maxf(pos.y, rail)
			elif not on_top:
				return false
	pos.x = nx
	pos.z = nz
	return true


func _back_on_deck() -> void:
	_overboard = -1.0
	pos = map.center
	_prev = pos
	velocity = Vector2.ZERO
	vy = 0.0
	on_ground = true
