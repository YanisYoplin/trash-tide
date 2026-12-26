class_name FirstPersonCamera
extends Node3D
## The deckhand's eyes: a first-person camera standing on the boat's deck.
##
##   click the game  = "capture" the mouse (it disappears and steers your view)
##   move the mouse  = look around
##   Esc             = settings menu (gives the mouse back)
##
## Your feet stand on the deck and ride every wave. Your head balances a bit
## more upright than the boat; the "Camera sway" setting picks how much it
## rocks along (0% = rock-steady horizon, for anyone who gets seasick).
## The camera is placed every rendered frame from the boat's *interpolated*
## transform, so it stays smooth at 144 fps even though the boat moves at 60 Hz.

## Both cameras need to pause their mouse gestures for non-pausing panels.
signal panels_changed(open: bool)

var def: FirstPersonDef
var boat: Boat
var camera: Camera3D
## The view-model hands (they sway when you turn quickly).
var hands: DeckhandHands
## You, walking the deck (Phase 5.5). Without one you stand at the tiller.
var walker: DeckWalker
## Where you're looking, relative to the boat (radians). Yaw 0 = the bow,
## positive yaw = turned left. Pitch positive = up.
var yaw: float = 0.0
var pitch: float = 0.0
## How fast the view is turning (radians per second, smoothed): x = yaw, y = pitch.
var look_velocity := Vector2.ZERO
## Dev tools switch this off so automated runs never grab the mouse.
var capture_allowed: bool = true

var _active: bool = false
var _captured: bool = false
var _resume_capture: bool = false
var _panels_open: int = 0
var _resume_after_panels: bool = false
var _was_paused: bool = false
var _tilt := Quaternion.IDENTITY
var _level := Basis.IDENTITY
var _lean := Vector3.ZERO
var _lean_goal := Vector3.ZERO
var _kick: float = 0.0
var _breathe: float = 0.0
var _last_yaw: float = 0.0
var _last_pitch: float = 0.0


func setup(first_person_def: FirstPersonDef, the_boat: Boat) -> void:
	def = first_person_def
	boat = the_boat
	name = "FirstPerson"
	add_to_group(&"first_person")
	# The world keeps bobbing behind the pause menu, so the camera keeps riding it.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Move before anything that aims or draws from this view (player 10, hands 15, juice 20).
	process_priority = -50
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.near = def.near_clip
	camera.far = 8000.0
	camera.fov = Settings.field_of_view
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	EventBus.settings_changed.connect(_on_settings_changed)
	snap_to(def.yaw_default, def.pitch_default)


## Turns the first-person view on (its camera becomes the one you see) or off.
func set_active(on: bool) -> void:
	_active = on
	if on:
		camera.make_current()
	else:
		_release()


func is_active() -> bool:
	return _active


## True while the mouse is steering the view.
func is_captured() -> bool:
	return _captured


## Jump straight to a view (degrees). Used at the start and by dev tools.
func snap_to(yaw_deg: float, pitch_deg: float) -> void:
	yaw = deg_to_rad(yaw_deg)
	pitch = clampf(deg_to_rad(pitch_deg), deg_to_rad(def.pitch_min), deg_to_rad(def.pitch_max))
	_last_yaw = yaw
	_last_pitch = pitch
	look_velocity = Vector2.ZERO
	_place(0.0)


## Turns the view to look straight at a point in the world (dev tools, tests).
func look_at_point(world: Vector3) -> void:
	_place(0.0)
	var a: Vector2 = LookMath.angles_toward(_level.inverse() * (world - camera.global_position))
	snap_to(rad_to_deg(a.x), rad_to_deg(a.y))


## Your feet on the deck, in the world. Also the center of your reach.
func feet_position() -> Vector3:
	return boat.get_global_transform_interpolated() * _feet_local()


## Your feet in the boat's own space: where the walker has you, or the tiller.
func _feet_local() -> Vector3:
	return walker.feet_local() if walker != null else boat.boat_def.stand_position


## Lean toward a point while reaching for it (amount 0 = stand up straight).
func lean_toward(world: Vector3, amount: float) -> void:
	var feet: Vector3 = feet_position()
	var flat := Vector3(world.x - feet.x, 0.0, world.z - feet.z)
	if flat.length_squared() > 1e-6:
		flat = flat.normalized()
	_lean_goal = (flat * def.lean_distance + Vector3.DOWN * def.lean_drop) * amount


## A small nod, e.g. when you yank trash aboard (1 = the full nod). Scaled by
## the Screen shake setting (0 = off), like every shake in the game.
func kick(amount: float = 1.0) -> void:
	_kick = maxf(_kick, deg_to_rad(def.kick_degrees) * amount * Settings.screen_shake)


# =============================================================================
# Input: the mouse steers the view
# =============================================================================

func _input(event: InputEvent) -> void:
	# No looking around while a menu, the shop or the NEW BOAT! show is up.
	if not _active or _panels_open > 0 or get_tree().paused or not GameState.is_playing():
		return
	var button := event as InputEventMouseButton
	# A click on a panel's button (F2 chat simulator, F3 cheats) is for the button.
	if button != null and button.pressed and not _captured and capture_allowed \
			and get_viewport().gui_get_hovered_control() == null:
		# This click only grabs the mouse (it shouldn't also grab trash).
		_capture()
		get_viewport().set_input_as_handled()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _captured:
		var sens: float = deg_to_rad(def.degrees_per_pixel) * Settings.mouse_sensitivity
		var invert: float = -1.0 if Settings.invert_mouse_y else 1.0
		yaw = wrapf(yaw - motion.relative.x * sens, -PI, PI)
		pitch = clampf(pitch - motion.relative.y * sens * invert,
				deg_to_rad(def.pitch_min), deg_to_rad(def.pitch_max))


## Turns your head (the controller's stick): x = right, y = down (radians).
## The controller counts as "looking around", so the mouse is taken too.
func look_by(turn: Vector2) -> void:
	take_mouse()
	yaw = wrapf(yaw - turn.x, -PI, PI)
	pitch = clampf(pitch - turn.y, deg_to_rad(def.pitch_min), deg_to_rad(def.pitch_max))


func _notification(what: int) -> void:
	# Alt-tab: give the mouse back right away (a click brings it back).
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_resume_capture = false
		_resume_after_panels = false
		_release()


## Debug panels do not pause the game. Remember who had the mouse before
## the first panel, and only give it back when the last one has closed.
func watch_panel(panel: CanvasLayer) -> void:
	panel.visibility_changed.connect(_panel_changed.bind(panel))


func panel_open() -> bool:
	return _panels_open > 0


func _panel_changed(panel: CanvasLayer) -> void:
	if panel.visible:
		if _panels_open == 0:
			_resume_after_panels = _captured
		_panels_open += 1
		_release()
		if _panels_open == 1:
			panels_changed.emit(true)
	else:
		_panels_open -= 1
		if _panels_open == 0:
			panels_changed.emit(false)
		if _panels_open == 0 and _resume_after_panels:
			_resume_after_panels = false
			if GameState.is_playing() and not get_tree().paused:
				take_mouse()


## Gives the mouse pointer back (a panel opened); a click takes it again.
func release_mouse() -> void:
	_release()


## Starts looking around right away (you just pressed Continue).
func take_mouse() -> void:
	# A headless test has no desktop window to focus.
	if DisplayServer.window_is_focused() or DisplayServer.get_name() == "headless":
		_capture()


func _capture() -> void:
	if _captured or not _active or not capture_allowed or _panels_open > 0:
		return
	_captured = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	EventBus.look_captured.emit(true)


func _release() -> void:
	if not _captured:
		return
	_captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.look_captured.emit(false)


## The pause menu needs a mouse pointer; give it back, and take it again after.
func _follow_pause() -> void:
	# The shop, the title, the ending... want a mouse pointer too.
	var paused: bool = get_tree().paused or not (GameState.is_playing() \
			or GameState.state == GameState.State.CINEMATIC)
	if paused == _was_paused:
		return
	_was_paused = paused
	if paused:
		_resume_capture = _captured
		_release()
	elif _resume_capture and _active:
		take_mouse()


# =============================================================================
# Every frame: stand on the deck, balance, breathe, look
# =============================================================================

func _process(delta: float) -> void:
	_follow_pause()
	_place(delta)


func _place(delta: float) -> void:
	if boat == null:
		return
	var bt: Transform3D = boat.get_global_transform_interpolated()
	# Your head follows only part of the boat's rocking, and a moment late.
	var sway: float = clampf(def.sway_follow * Settings.camera_sway, 0.0, 1.0)
	var goal: Quaternion = Quaternion.IDENTITY.slerp(LookMath.tilt_of(bt.basis), sway)
	if delta > 0.0:
		_tilt = _tilt.slerp(goal, 1.0 - exp(-def.head_sharpness * delta))
		_lean = _lean.lerp(_lean_goal, 1.0 - exp(-def.lean_sharpness * delta))
		_kick *= exp(-def.kick_recover * delta)
		_breathe = fposmod(_breathe + delta * def.breathe_rate, 1.0)
		# How fast you're turning (the hands lag behind quick turns).
		var turned := Vector2(angle_difference(_last_yaw, yaw), pitch - _last_pitch) / delta
		look_velocity = look_velocity.lerp(turned, 1.0 - exp(-20.0 * delta))
	else:
		_tilt = goal
	_last_yaw = yaw
	_last_pitch = pitch
	_level = Basis(Vector3.UP, LookMath.heading_of(bt.basis)) * Basis(_tilt)
	var feet: Vector3 = bt * _feet_local()
	var head_up: float = def.eye_height + sin(_breathe * TAU) * def.breathe_amount
	if walker != null:
		head_up += walker.head_bob()
		walker.look_yaw = yaw
	var eye: Vector3 = feet + _level * Vector3(0.0, head_up, 0.0) + _lean
	var b: Basis = _level * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch - _kick)
	camera.global_transform = Transform3D(b, eye)
	if hands != null:
		hands.look_velocity = look_velocity


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"gameplay" and key == &"field_of_view":
		camera.fov = Settings.field_of_view


func _exit_tree() -> void:
	# Never leave the player without a mouse pointer.
	if _captured:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
