class_name PlayerControl
extends Node
## Turns mouse and keyboard into cleanup actions (spec sections 6 and 7).
##
##   point at trash  -> it lifts out of the water and gets a yellow outline
##   left click      -> grab it (if it's inside your reach and the hold has room)
##   E, or click the recycler -> dump the hold into the recycler for coins
##
## Picking never uses the physics engine: the mouse ray is tested against the
## trash grid (TrashField.pick), which only looks at the few cells under the
## cursor.

var field: TrashField
var renderer: TrashRenderer
var boat: Boat
var recycler: Recycler
var pile: HoldPile
var juice: Juice
var ocean: Ocean
var camera_rig: CameraRig
var feel: FeelDef
var tool: CleanupTool

var _hovered := Vector2i(-1, -1)
var _hover_recycler: bool = false
var _grab_held: bool = false
var _warn: float = 0.0
var _ring: float = 0.0
var _cursor_hand: bool = false
var _enabled: bool = true
var _ray_from := Vector3.ZERO
var _ray_dir := Vector3.FORWARD


func setup(trash_field: TrashField, trash_renderer: TrashRenderer, the_boat: Boat,
		the_recycler: Recycler, hold_pile: HoldPile, the_juice: Juice, the_ocean: Ocean,
		rig: CameraRig, game_feel: FeelDef, cleanup_tool: CleanupTool) -> void:
	field = trash_field
	renderer = trash_renderer
	boat = the_boat
	recycler = the_recycler
	pile = hold_pile
	juice = the_juice
	ocean = the_ocean
	camera_rig = rig
	feel = game_feel
	tool = cleanup_tool
	name = "PlayerControl"
	# Pick after the camera has moved this frame, so the ray matches the picture.
	process_priority = 10
	_ring = feel.reach_ring_alpha


## The piece under the mouse: Vector2i(cell index, slot), or (-1, -1).
func hovered() -> Vector2i:
	return _hovered


## Where the boat is being drawn this frame (the center of your reach).
func reach_center() -> Vector3:
	return boat.get_global_transform_interpolated().origin


func _unhandled_input(event: InputEvent) -> void:
	if not _can_act():
		return
	if event.is_action_pressed(&"grab"):
		_grab_held = true
		_click()
	elif event.is_action_released(&"grab"):
		_grab_held = false
	elif event.is_action_pressed(&"deposit"):
		deposit()


func _process(delta: float) -> void:
	tool.tick(delta)
	_warn = maxf(_warn - delta / maxf(feel.reach_warn_time, 0.01), 0.0)
	var can: bool = _can_act()
	if can:
		_update_hover()
		# Holding the button down keeps grabbing as fast as the tool allows.
		if _grab_held and _hovered.x >= 0 and tool.ready_to_use() and not GameState.is_hold_full():
			grab(_hovered)
	elif _enabled:
		_clear_hover()
	_enabled = can
	# The dashed reach circle on the water (brighter while you aim at trash).
	var aiming: bool = _hovered.x >= 0 or _hover_recycler
	_ring = move_toward(_ring, 1.0 if aiming else feel.reach_ring_alpha, delta * 3.0)
	RenderingServer.global_shader_parameter_set(&"reach_ring",
			Vector4(tool.reach(), _ring if can else 0.0, _warn, 0.0))
	var want_hand: bool = can and aiming
	if want_hand != _cursor_hand:
		_cursor_hand = want_hand
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if want_hand else Input.CURSOR_ARROW)


# =============================================================================
# Actions
# =============================================================================

## Grabs one use worth of pieces, starting with `target`. Returns true if
## anything was grabbed.
func grab(target: Vector2i) -> bool:
	if GameState.is_hold_full():
		_refuse(&"hold_full", _piece_world(target))
		recycler.nudge()
		return false
	var grabbed: int = 0
	for t: Vector2i in tool.targets(field, target):
		if GameState.is_hold_full():
			break
		var ty: int = field.slot_type(t.x, t.y)
		var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty)
		var piece_scale: float = renderer.slot_scale(t.x, t.y, ty)
		var from: Vector3 = _piece_world(t)
		if field.remove_piece(t.x, t.y) < 0:
			continue
		GameState.hold_push(ty)
		juice.launch_grab(ty, paint.x, paint.y, piece_scale, from, pile.count() + juice.deck_flights())
		juice.splash(from)
		ocean.add_ripple(from)
		EventBus.trash_collected.emit(field.cell_of_index(t.x), ty, 1)
		if field.types[ty].is_jackpot:
			EventBus.jackpot_found.emit(ty, from)
		grabbed += 1
	if grabbed > 0:
		tool.start_cooldown()
		_clear_hover()
	return grabbed > 0


## Dumps the whole hold into the recycler. Returns true if anything went in.
func deposit() -> bool:
	if GameState.hold.is_empty():
		_refuse(&"hold_empty", recycler.hopper_world_position())
		recycler.nudge()
		return false
	var held: PackedInt32Array = GameState.hold_take_all()
	var coins: float = 0.0
	for ty: int in held:
		coins += Economy.coins_for_piece(field.types[ty], recycler.def)
	# Pieces sitting on deck hop in one after another...
	var on_deck: int = pile.count()
	for i: int in on_deck:
		var info: Vector4 = pile.piece_info(i)
		juice.launch_deposit(int(info.x), info.y, info.z, info.w, i, feel.deposit_stagger * float(i))
	pile.clear()
	# ...and any still flying toward the deck change course mid-air.
	juice.redirect_to_hopper()
	EventBus.trash_deposited.emit(held.size(), coins)
	return true


func _click() -> void:
	if _hover_recycler:
		deposit()
		return
	if _hovered.x >= 0:
		grab(_hovered)
		return
	# Clicked trash that's out of reach? Say so (instead of silently ignoring).
	if not _update_ray():
		return
	var far: Vector2i = field.pick(_ray_from, _ray_dir, WaveMath.shader_time, reach_center(), INF)
	if far.x >= 0:
		_refuse(&"too_far", _piece_world(far))


func _refuse(reason: StringName, where: Vector3) -> void:
	_warn = 1.0
	EventBus.action_refused.emit(reason, where)


# =============================================================================
# Hover
# =============================================================================

func _update_hover() -> void:
	if not _update_ray():
		_clear_hover()
		return
	# The recycler sits in front of the water, so it wins.
	var on_recycler: bool = recycler.hit_test(_ray_from, _ray_dir)
	if on_recycler != _hover_recycler:
		_hover_recycler = on_recycler
		recycler.set_highlight(on_recycler)
	var hit := Vector2i(-1, -1)
	if not on_recycler:
		hit = field.pick(_ray_from, _ray_dir, WaveMath.shader_time, reach_center(), tool.reach())
	if hit != _hovered:
		_hovered = hit
		renderer.set_hover(hit.x, hit.y)


func _clear_hover() -> void:
	if _hovered.x >= 0:
		_hovered = Vector2i(-1, -1)
		renderer.set_hover(-1, -1)
	if _hover_recycler:
		_hover_recycler = false
		recycler.set_highlight(false)


## Updates the mouse ray (_ray_from, _ray_dir). False if the mouse is outside the window.
func _update_ray() -> bool:
	var vp: Viewport = get_viewport()
	var mouse: Vector2 = vp.get_mouse_position()
	if not vp.get_visible_rect().has_point(mouse):
		return false
	var cam: Camera3D = camera_rig.camera
	_ray_from = cam.project_ray_origin(mouse)
	_ray_dir = cam.project_ray_normal(mouse)
	return true


## Where a piece is right now (riding the waves, lifted if hovered).
func _piece_world(t: Vector2i) -> Vector3:
	if t.x < 0:
		return reach_center()
	var p: Vector2 = field.slot_position(t.x, t.y)
	var d: Vector3 = WaveMath.displacement(p.x, p.y, WaveMath.shader_time)
	var ty: int = field.slot_type(t.x, t.y)
	var lift: float = feel.hover_lift if t == _hovered else 0.0
	return Vector3(p.x + d.x, d.y + field.types[ty].waterline_offset + lift, p.y + d.z)


func _can_act() -> bool:
	return GameState.is_playing() and not get_tree().paused
