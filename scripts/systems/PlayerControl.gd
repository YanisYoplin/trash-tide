class_name PlayerControl
extends Node
## Turns mouse and keyboard into cleanup actions (spec sections 6 and 7).
##
## FIRST PERSON (how you normally play):
##   look at trash (the dot in the middle of the screen) -> it lifts and glows
##   left click  -> your hand reaches out, grabs it and pulls it aboard
##   look at the Recycler and click (or press E) -> drop your trash in for coins
## THIRD PERSON (the sailing camera behind the boat, V switches):
##   the mouse pointer aims instead, and grabbed trash flies onto the deck.
##
## Either way you can reach any trash inside the dashed line around the hull
## (your cartoon arms stretch); W/A/S/D sail the boat (see Boat).
##
## The rules happen instantly here (the piece leaves the grid, your hold fills,
## coins are counted); the hands and flying pieces are the show. Picking never
## uses the physics engine: the aim ray is tested against the trash grid
## (TrashField.pick), which only looks at the few cells under the ray.

var field: TrashField
var renderer: TrashRenderer
var boat: Boat
var recycler: Recycler
var pile: HoldPile
var juice: Juice
var ocean: Ocean
var camera_rig: CameraRig
var view: FirstPersonCamera
var hands: DeckhandHands
var feel: FeelDef
var tool: CleanupTool
## True = first-person play (view + hands); false = third-person overview.
var first_person: bool = true

var _hovered := Vector2i(-1, -1)
var _hover_recycler: bool = false
var _grab_held: bool = false
var _warn: float = 0.0
var _ring: float = 0.0
var _cursor_hand: bool = false
var _enabled: bool = true
var _aim: StringName = &"none"
var _ray_from := Vector3.ZERO
var _ray_dir := Vector3.FORWARD


func setup(trash_field: TrashField, trash_renderer: TrashRenderer, the_boat: Boat,
		the_recycler: Recycler, hold_pile: HoldPile, the_juice: Juice, the_ocean: Ocean,
		rig: CameraRig, first_person_view: FirstPersonCamera, deckhand_hands: DeckhandHands,
		game_feel: FeelDef, cleanup_tool: CleanupTool) -> void:
	field = trash_field
	renderer = trash_renderer
	boat = the_boat
	recycler = the_recycler
	pile = hold_pile
	juice = the_juice
	ocean = the_ocean
	camera_rig = rig
	view = first_person_view
	hands = deckhand_hands
	feel = game_feel
	tool = cleanup_tool
	name = "PlayerControl"
	# Aim after the camera has moved this frame, so the ray matches the picture.
	process_priority = 10
	_ring = feel.reach_ring_alpha
	hands.reach_started.connect(_on_reach_started)
	hands.reach_ended.connect(_on_reach_ended)
	hands.touched.connect(_on_hand_touched)
	hands.released.connect(_on_hand_released)


## The piece you're aiming at: Vector2i(cell index, slot), or (-1, -1).
func hovered() -> Vector2i:
	return _hovered


## What the crosshair shows: &"none", &"grab", &"full" (hands full), &"drop" or &"recycler".
func aim() -> StringName:
	return _aim


## The middle line of your reach zone around the hull, on the sea (from x, y to z, w).
func reach_segment() -> Vector4:
	var bt: Transform3D = boat.get_global_transform_interpolated()
	return HullShape.reach_segment(boat.boat_def, bt.origin, LookMath.heading_of(bt.basis))


## How far from that line you can grab (m).
func reach_radius() -> float:
	return HullShape.reach_radius(boat.boat_def, tool.reach())


func _unhandled_input(event: InputEvent) -> void:
	if not _can_act():
		return
	if event.is_action_pressed(&"grab"):
		_grab_held = true
		_click()
	elif event.is_action_released(&"grab"):
		_grab_held = false
	elif event.is_action_pressed(&"deposit"):
		_press_deposit_key()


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
	_update_aim()
	# The dashed reach line on the water (brighter while you aim at something).
	var aiming: bool = _aim != &"none"
	_ring = move_toward(_ring, 1.0 if aiming else feel.reach_ring_alpha, delta * 3.0)
	RenderingServer.global_shader_parameter_set(&"reach_segment", reach_segment())
	RenderingServer.global_shader_parameter_set(&"reach_ring",
			Vector4(reach_radius(), _ring if can else 0.0, _warn, 0.0))
	# Third person uses the mouse pointer: show a pointing hand over targets.
	var want_hand: bool = can and aiming and not first_person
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
		if first_person:
			hands.shake()
		return false
	if first_person and not hands.can_take():
		return false # still busy letting go of the last piece
	var grabbed: int = 0
	for t: Vector2i in tool.targets(field, target):
		if GameState.is_hold_full():
			break
		var ty: int = field.slot_type(t.x, t.y)
		var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty)
		var piece_scale: float = renderer.slot_scale(t.x, t.y, ty)
		var rot: Basis = renderer.slot_rotation(t.x, t.y)
		var from: Vector3 = _piece_world(t)
		if field.remove_piece(t.x, t.y) < 0:
			continue
		GameState.hold_push(ty)
		if first_person and hands.can_take():
			# Your hand goes and gets it (the splash happens when it arrives).
			hands.start_grab(ty, paint.x, paint.y, piece_scale, from, rot)
		else:
			juice.launch_grab(ty, paint.x, paint.y, piece_scale, from, pile.count() + juice.deck_flights())
			_splash(ty, from)
		EventBus.trash_collected.emit(field.cell_of_index(t.x), ty, 1)
		grabbed += 1
	if grabbed > 0:
		tool.start_cooldown()
		_clear_hover()
	return grabbed > 0


## Empties the hold into the recycler. Returns true if anything went in.
func deposit() -> bool:
	if GameState.hold.is_empty():
		_refuse(&"hold_empty", recycler.hopper_world_position())
		recycler.nudge()
		return false
	var held: PackedInt32Array = GameState.hold_take_all()
	var coins: float = 0.0
	for ty: int in held:
		coins += Economy.coins_for_piece(field.types[ty], recycler.def)
	# What's in your hands gets dropped into the funnel...
	if first_person and hands.is_holding():
		hands.start_drop(recycler.hopper_world_position)
	# ...pieces sitting on deck hop in one after another...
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
	var seg: Vector4 = reach_segment()
	var far: Vector2i = field.pick(_ray_from, _ray_dir, WaveMath.shader_time, seg, INF)
	if far.x >= 0:
		var where: Vector3 = _piece_world(far)
		_refuse(&"too_far", where)
		if first_person:
			# The arm stretches as far as the dashed line (and a bit), then falls short.
			var edge: Vector2 = HullShape.clamp_to_reach(Vector2(where.x, where.z), seg, reach_radius())
			var edge3 := Vector3(edge.x, where.y, edge.y)
			hands.fall_short(where, view.camera.global_position.distance_to(edge3) + hands.def.fall_short_extra)


## E: in first person it drops your trash in, if you're looking at the Recycler.
func _press_deposit_key() -> void:
	if not first_person or _hover_recycler:
		deposit()
	elif GameState.hold.is_empty():
		_refuse(&"hold_empty", recycler.hopper_world_position())
	else:
		_refuse(&"look_at_recycler", recycler.hopper_world_position())
		recycler.nudge()


func _refuse(reason: StringName, where: Vector3) -> void:
	_warn = 1.0
	EventBus.action_refused.emit(reason, where)


## A piece leaves the water: splash, ripples, and the jackpot fanfare.
func _splash(type_index: int, where: Vector3) -> void:
	juice.splash(where)
	ocean.add_ripple(where)
	if field.types[type_index].is_jackpot:
		EventBus.jackpot_found.emit(type_index, where)


# =============================================================================
# The hands report back
# =============================================================================

func _on_reach_started(where: Vector3) -> void:
	view.lean_toward(where, 1.0)


func _on_reach_ended() -> void:
	view.lean_toward(Vector3.ZERO, 0.0)


func _on_hand_touched(type_index: int, where: Vector3) -> void:
	_splash(type_index, where)
	view.kick(1.0)


func _on_hand_released(type_index: int, paint: float, seed_value: float, piece_scale: float,
		where: Transform3D) -> void:
	juice.launch_drop(type_index, paint, seed_value, piece_scale, where)
	view.kick(0.5)


# =============================================================================
# Aiming
# =============================================================================

func _update_hover() -> void:
	if not _update_ray():
		_clear_hover()
		return
	# The recycler sits in front of the water, so it wins.
	var on_recycler: bool = recycler.hit_test(_ray_from, _ray_dir)
	if on_recycler and first_person:
		on_recycler = _ray_from.distance_to(recycler.hopper_world_position()) <= view.def.interact_distance
	if on_recycler != _hover_recycler:
		_hover_recycler = on_recycler
		recycler.set_highlight(on_recycler)
	var hit := Vector2i(-1, -1)
	# While a hand is still out fetching a piece, don't light up the next one.
	var busy: bool = first_person and hands.is_holding() and not hands.is_carrying()
	if not on_recycler and not busy:
		hit = field.pick(_ray_from, _ray_dir, WaveMath.shader_time, reach_segment(), reach_radius())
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


## Tells the HUD what the crosshair is over (only when it changes).
func _update_aim() -> void:
	var next: StringName = &"none"
	if _hovered.x >= 0:
		next = &"full" if GameState.is_hold_full() else &"grab"
	elif _hover_recycler:
		next = &"recycler" if GameState.hold.is_empty() else &"drop"
	if next != _aim:
		_aim = next
		EventBus.aim_changed.emit(next)


## Updates the aim ray (_ray_from, _ray_dir). First person aims through the
## middle of the screen; third person through the mouse pointer. False if
## there's nothing to aim with (pointer outside the window).
func _update_ray() -> bool:
	if first_person:
		var cam: Camera3D = view.camera
		_ray_from = cam.global_position
		_ray_dir = -cam.global_basis.z
		return true
	var vp: Viewport = get_viewport()
	var mouse: Vector2 = vp.get_mouse_position()
	if not vp.get_visible_rect().has_point(mouse):
		return false
	_ray_from = camera_rig.camera.project_ray_origin(mouse)
	_ray_dir = camera_rig.camera.project_ray_normal(mouse)
	return true


## Where a piece is right now (riding the waves, lifted if hovered).
func _piece_world(t: Vector2i) -> Vector3:
	if t.x < 0:
		return boat.get_global_transform_interpolated().origin
	var p: Vector2 = field.slot_position(t.x, t.y)
	var d: Vector3 = WaveMath.displacement(p.x, p.y, WaveMath.shader_time)
	var ty: int = field.slot_type(t.x, t.y)
	var lift: float = feel.hover_lift if t == _hovered else 0.0
	return Vector3(p.x + d.x, d.y + field.types[ty].waterline_offset + lift, p.y + d.z)


func _can_act() -> bool:
	return GameState.is_playing() and not get_tree().paused
