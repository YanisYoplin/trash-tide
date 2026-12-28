class_name PlayerControl
extends Node
## Turns mouse and keyboard into cleanup actions (spec sections 6 and 7).
##
## FIRST PERSON (how you normally play):
##   look at trash (the dot in the middle of the screen) -> it lifts and glows
##   left click  -> your tool goes and gets it (hold the button to keep going)
##   click the Recycler, or right-click nearby without lining up the crosshair
## THIRD PERSON (the sailing camera behind the boat, V switches):
##   the mouse pointer aims instead, and grabbed trash flies onto the deck.
## Keys 1..9 switch between the tools on your hotbar (Phase 3).
##
## Tools (Phase 3):
##   Bare Hands / Grabber Stick  one piece at a time (the one you aim at)
##   Scoop Net / Magnet Pulse    every piece in a circle where you aim (the
##                               magnet only takes metal); the circle glows
##   Claw Crane                  the deck crane fetches a big clump and drops
##                               it straight into the Recycler
##   Vacuum Hose                 hold the button: sucks up a cone in front of you
##   Whirlpool Generator,        (Phase 5) one press opens a giant whirlpool /
##   Orbital Laser               calls down a laser where you aim (BigTools)
##   Channel Cutter              sweep a straight route toward the water you aim at
## Every grab feeds the combo: grab again quickly and the coin multiplier climbs.
## Sea-chart tricks (Phase 4): any grab can be a CRIT (Eagle Eye), net scoops
## also pull in nearby metal (Magnetic Mesh), and the crane can work by itself
## (Crane Autopilot asks for auto_crane). The other tricks live in Perks.
##
## The rules happen here (pieces leave the grid, your hold fills, coins are
## counted); the hands, props, crane and flying pieces are the show. Picking
## never uses the physics engine: rays are tested against the trash grid
## (TrashField.pick / gather), which only looks at the few cells involved.

## How often (per second) the crosshair checks whether an area tool would catch anything.
const AREA_CHECKS_PER_SECOND: float = 12.0
## The hotbar keys.
const TOOL_ACTIONS: Array[StringName] = [
	&"tool_1", &"tool_2", &"tool_3", &"tool_4", &"tool_5", &"tool_6", &"tool_7", &"tool_8", &"tool_9",
]
## tool_area_shape flags for the trash shader.
const AREA_CIRCLE: int = 1
const AREA_CONE: int = 2
const AREA_METAL: int = 4

var field: TrashField
var renderer: TrashRenderer
var boat: Boat
var recycler: Recycler
var pile: HoldPile
var juice: Juice
var ocean: Ocean
var camera_rig: CameraRig
var view: FirstPersonCamera
## You on deck (Phase 5.5): hand tools reach from where you stand.
var walker: DeckWalker
var hands: DeckhandHands
var tool_hands: ToolHands
var feel: FeelDef
## The numbers behind CRITs and Magnetic Mesh.
var perks: PerksDef
## The deck cranes (once you own the Claw Crane and your boat has mounts;
## Extra Crane adds more).
var cranes: Array[DeckCrane] = []
## The whirlpool and the laser (Phase 5).
var big_tools: BigTools
var tool: CleanupTool
## Keep the Cutter's long recharge running even if the captain swaps slots.
var _cutter: CleanupTool
var _refund_left: float = 0.0
var _refund_per_piece: float = 0.0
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
# --- Area tools (Phase 3) ---
var _area_center := Vector2.ZERO
var _area_ok: bool = false
var _area_has: bool = false
var _area_timer: float = 0.0
var _apex := Vector2.ZERO
var _facing := Vector2(0.0, -1.0)
var _targets: Array[Vector2i] = []
var _pending: Array[Vector2i] = []
## What each crane was sent for (same order as `cranes`).
var _crane_jobs: Array[CraneJob] = []
const Evolution = preload("res://scripts/systems/GearEvolution.gd")
var _magnet := Evolution.new()
var _pending_tool: ToolDef
var _hand_combo: float = 1.0
var _full_warned: bool = false
## The vacuum: suction banked for the next frame (pieces), and how many more
## may be shown flying into the nozzle.
var _suck_budget: float = 0.0
var _show_budget: float = 0.0
## Types of trash in the haul being sent to the Recycler (vacuum, magnet).
var _haul_types := PackedInt32Array()
var _mesh_targets: Array[Vector2i] = []
var _rng := RandomNumberGenerator.new()


func setup(trash_field: TrashField, trash_renderer: TrashRenderer, the_boat: Boat,
		the_recycler: Recycler, hold_pile: HoldPile, the_juice: Juice, the_ocean: Ocean,
		rig: CameraRig, first_person_view: FirstPersonCamera, deckhand_hands: DeckhandHands,
		hands_with_tools: ToolHands, game_feel: FeelDef, perks_def: PerksDef = null) -> void:
	field = trash_field
	renderer = trash_renderer
	boat = the_boat
	recycler = the_recycler
	pile = hold_pile
	juice = the_juice
	ocean = the_ocean
	camera_rig = rig
	camera_rig.orbit_clicked.connect(_press_deposit_key)
	view = first_person_view
	hands = deckhand_hands
	tool_hands = hands_with_tools
	feel = game_feel
	perks = perks_def if perks_def != null else PerksDef.new()
	_rng.randomize()
	name = "PlayerControl"
	# Aim after the camera has moved this frame, so the ray matches the picture.
	process_priority = 10
	_ring = feel.reach_ring_alpha
	hands.reach_started.connect(_on_reach_started)
	hands.reach_ended.connect(_on_reach_ended)
	hands.touched.connect(_on_hand_touched)
	hands.released.connect(_on_hand_released)
	tool_hands.struck.connect(_on_tool_struck)
	EventBus.tool_changed.connect(_on_tool_changed)
	EventBus.game_state_changed.connect(_on_state_changed)
	EventBus.look_captured.connect(_on_look_captured)
	# The chase camera already has a free pointer, so opening a panel
	# there doesn't trigger a mouse release. Cancel held tools anyway.
	view.panels_changed.connect(_on_panel_changed)
	_apply_tool(GameState.progress.active_tool())


func _on_panel_changed(open: bool) -> void:
	if open:
		_grab_held = false


func _on_look_captured(captured: bool) -> void:
	# A debug panel or another window can swallow the release of a click.
	if not captured:
		_grab_held = false


func _on_state_changed(_previous: int, current: int) -> void:
	# Menus can swallow the release of a held click. Don't start the vacuum
	# or repeat a grab on return until the player actually clicks again.
	if current != GameState.State.PLAYING:
		_grab_held = false


## One crane's job: the pieces it was sent for and their combo weight.
class CraneJob:
	var targets: Array[Vector2i] = []
	var weight: float = 1.0
	var radius: float = 0.0


## The deck cranes changed (bought one more, new boat, or none).
func set_cranes(list: Array[DeckCrane]) -> void:
	if list == cranes:
		return
	for k: int in cranes.size():
		var old: DeckCrane = cranes[k]
		if is_instance_valid(old):
			# Leave other listeners (like the claw sound) connected.
			old.clamped.disconnect(_on_crane_clamped.bind(k))
			if not list.has(old):
				old.unload_before_removal()
	# Adding a crane shouldn't make the others forget what they're reaching for.
	var jobs: Array[CraneJob] = []
	for k: int in list.size():
		var previous: int = cranes.find(list[k])
		jobs.append(_crane_jobs[previous] if previous >= 0 else CraneJob.new())
		list[k].clamped.connect(_on_crane_clamped.bind(k))
	cranes = list.duplicate()
	_crane_jobs = jobs


## The free crane closest to `where` (world), or -1 if they're all working.
func idle_crane_near(where: Vector3) -> int:
	var best: int = -1
	var best_d: float = INF
	for k: int in cranes.size():
		if cranes[k].is_busy():
			continue
		var d: float = cranes[k].global_position.distance_squared_to(where)
		if d < best_d:
			best_d = d
			best = k
	return best


## Where the busy cranes are working (so Crane Autopilot picks other spots).
func crane_goals(out: PackedVector2Array) -> void:
	out.clear()
	for c: DeckCrane in cranes:
		if c.is_busy():
			out.append(Vector2(c.work_spot().x, c.work_spot().z))


## Keep the Cutter's recharge visible while the hose or magnet earns it back.
func cutter_charge() -> float:
	if _cutter == null or GameState.progress.level(&"cut_recovery") == 0:
		return 1.0
	return _cutter.charge()


## 0..1: how ready the tool in your hands is (the hotbar's recharge sweep).
func tool_charge() -> float:
	if tool == null:
		return 1.0
	if tool.def.kind == &"crane" and not cranes.is_empty() and idle_crane_near(Vector3.ZERO) < 0:
		return 0.0
	if is_big_tool(tool.def.kind) and big_tools != null and big_tools.is_busy(tool.def.kind):
		return 0.0
	if tool.is_area() and first_person and not tool_hands.can_strike():
		return 0.0
	return tool.charge()


## The piece you're aiming at: Vector2i(cell index, slot), or (-1, -1).
func hovered() -> Vector2i:
	return _hovered


## What the crosshair shows: &"none", &"grab", &"full" (hands full), &"drop" or &"recycler".
func aim() -> StringName:
	return _aim


## Where an area tool would land right now (world), and whether you're aiming at water.
func area_target() -> Vector3:
	return Vector3(_area_center.x, 0.0, _area_center.y)


func area_ready() -> bool:
	return _area_ok


## The middle line of your reach zone, on the sea (from x, y to z, w).
## Hand tools reach from where you stand on deck (a circle: both ends are
## your feet); the deck crane reaches from the whole hull (a capsule).
func reach_segment() -> Vector4:
	if _reach_from_you():
		var f: Vector3 = walker.feet_world()
		return Vector4(f.x, f.z, f.x, f.z)
	var bt: Transform3D = boat.get_global_transform_interpolated()
	return HullShape.reach_segment(boat.boat_def, bt.origin, LookMath.heading_of(bt.basis))


## How far from that line you can grab (m).
func reach_radius() -> float:
	if _reach_from_you():
		return tool.reach() + walker.def.arm_bonus
	return HullShape.reach_radius(boat.boat_def, tool.reach())


## In first person your hands reach from where you stand. From the camera
## behind the boat (you can't walk there) they reach all around the hull.
func _reach_from_you() -> bool:
	return walker != null and first_person and not tool.reaches_from_boat()


func _unhandled_input(event: InputEvent) -> void:
	# A click beside a simulator or cheat panel isn't a grab.
	if not _can_act():
		return
	if event.is_action_pressed(&"grab"):
		_grab_held = true
		_full_warned = false
		_click()
	elif event.is_action_released(&"grab"):
		_grab_held = false
	elif event.is_action_pressed(&"deposit"):
		_press_deposit_key()
	elif first_person and event is InputEventMouseButton and event.is_action_pressed(&"camera_orbit") \
			and InputDefaults.right_click_unloads():
		# Mouse look doesn't need a drag, so unload immediately on press.
		_press_deposit_key()
	else:
		for i: int in TOOL_ACTIONS.size():
			if event.is_action_pressed(TOOL_ACTIONS[i]):
				GameState.select_tool(i)
				get_viewport().set_input_as_handled()
				return


func _process(delta: float) -> void:
	tool.tick(delta)
	if _cutter != null and tool != _cutter:
		_cutter.tick(delta)
	_warn = maxf(_warn - delta / maxf(feel.reach_warn_time, 0.01), 0.0)
	if _pending_tool != null and _can_switch_tool():
		var next: ToolDef = _pending_tool
		_pending_tool = null
		_apply_tool(next)
	var can: bool = _can_act()
	if can:
		_update_hover(delta)
		if _grab_held:
			_keep_using(delta)
	elif _enabled:
		_clear_hover()
	_enabled = can
	tool_hands.set_sucking(can and _grab_held and tool.is_continuous())
	_update_aim()
	# The dashed reach line on the water (brighter while you aim at something).
	var aiming: bool = _aim != &"none"
	_ring = move_toward(_ring, 1.0 if aiming else feel.reach_ring_alpha, delta * 3.0)
	RenderingServer.global_shader_parameter_set(&"reach_segment", reach_segment())
	# The Cutter's dashed rails already show its full reach and width.
	var show_ring: bool = can and tool.def.kind != &"cutter"
	RenderingServer.global_shader_parameter_set(&"reach_ring",
			Vector4(reach_radius(), _ring if show_ring else 0.0, _warn, 0.0))
	_push_area_globals(can)
	# Third person uses the mouse pointer: show a pointing hand over targets.
	var want_hand: bool = can and aiming and not first_person
	if want_hand != _cursor_hand:
		_cursor_hand = want_hand
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if want_hand else Input.CURSOR_ARROW)


# =============================================================================
# Actions
# =============================================================================

## Grabs the piece `target` with a one-piece tool (hands, stick). Returns true
## if anything was grabbed.
func grab(target: Vector2i) -> bool:
	if GameState.is_hold_full():
		_refuse(&"hold_full", _piece_world(target))
		recycler.nudge()
		if first_person:
			hands.shake()
		return false
	if first_person and tool.def.kind != &"hands":
		# The Grabber Stick: the pincer goes to the piece; it's taken when it snaps shut.
		if not tool_hands.can_strike():
			return false
		_pending.clear()
		_pending.append(target)
		tool_hands.strike(_piece_world(target))
		tool.start_cooldown()
		_clear_hover()
		return true
	if first_person and (hands.driven or not hands.can_take()):
		return false # still putting away a tool or letting go of the last piece
	var ty: int = field.slot_type(target.x, target.y)
	var paint: Vector2 = renderer.slot_paint(target.x, target.y, ty)
	var piece_scale: float = renderer.slot_scale(target.x, target.y, ty)
	var rot: Basis = renderer.slot_rotation(target.x, target.y)
	var from: Vector3 = _piece_world(target)
	if field.remove_piece(target.x, target.y) < 0:
		return false
	GameState.hold_push(ty)
	var combo: float = _add_combo(tool.def.combo_weight, from)
	if first_person and hands.can_take():
		# Your hand goes and gets it (the splash happens when it arrives).
		_hand_combo = combo
		hands.start_grab(ty, paint.x, paint.y, piece_scale, from, rot)
	else:
		juice.launch_grab(ty, paint.x, paint.y, piece_scale, from, pile.count() + juice.deck_flights(), combo)
		_splash(ty, from)
	EventBus.trash_collected.emit(field.cell_of_index(target.x), ty, 1)
	tool.start_cooldown()
	_clear_hover()
	return true


## Empties the hold into the recycler. Returns true if anything went in.
func deposit() -> bool:
	if GameState.hold.is_empty():
		_refuse(&"hold_empty", recycler.hopper_world_position())
		recycler.nudge()
		return false
	var held: PackedInt32Array = GameState.hold_take_all()
	var coins: float = 0.0
	for ty: int in held:
		coins += Economy.coins_for_piece(field.types[ty], recycler.value_multiplier())
	# V hides the hands but doesn't empty them. Finish the same drop in
	# either view, even if the hand is still reaching for the piece.
	if hands.is_holding():
		hands.start_drop(recycler.hopper_world_position)
	# ...pieces sitting on deck hop in one after another...
	var on_deck: int = pile.count()
	for i: int in on_deck:
		var info: Vector4 = pile.piece_info(i)
		juice.launch_deposit(int(info.x), info.y, info.z, info.w, i, feel.deposit_stagger * float(i),
				pile.piece_combo(i))
	pile.clear()
	# ...and any still flying toward the deck change course mid-air.
	juice.redirect_to_hopper()
	EventBus.trash_deposited.emit(held.size(), coins)
	return true


func _click() -> void:
	if _hover_recycler:
		deposit()
		return
	if tool.is_continuous():
		return # the vacuum works while the button is held (_keep_using)
	if tool.is_area():
		_use_area()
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
		if first_person and tool.def.kind == &"hands":
			# The arm stretches as far as the dashed line (and a bit), then falls short.
			var edge: Vector2 = HullShape.clamp_to_reach(Vector2(where.x, where.z), seg, reach_radius())
			var edge3 := Vector3(edge.x, where.y, edge.y)
			hands.fall_short(where, view.camera.global_position.distance_to(edge3) + hands.def.fall_short_extra)


## Holding the button down keeps the tool going as fast as it allows.
func _keep_using(delta: float) -> void:
	if _hover_recycler:
		return
	if tool.is_continuous():
		_suck(delta)
		return
	if not tool.ready_to_use():
		return
	if tool.is_area():
		if _area_has and not (GameState.is_hold_full() and not tool.def.auto_deposit):
			_use_area()
	elif _hovered.x >= 0 and not GameState.is_hold_full():
		grab(_hovered)


## One use of a net, magnet or crane where you're aiming.
func _use_area() -> bool:
	if not _area_ok or not tool.ready_to_use():
		return false
	var where: Vector3 = _area_world()
	var room: int = _room_for(tool)
	if room <= 0:
		_refuse(&"hold_full", where)
		recycler.nudge()
		return false
	if is_big_tool(tool.def.kind):
		if big_tools == null or big_tools.is_busy(tool.def.kind):
			return false
		if tool.def.kind == &"cutter":
			if not big_tools.fire_cutter(_apex, _area_center, tool):
				_area_has = false
				return false
			# Hot Swap is earned on this shot only. Switching empty-handed
			# can't bank a refund or reset the original reload.
			_refund_left = tool.cooldown() * GameState.progress.stat(&"cut_recovery", 0.0)
			_refund_per_piece = _refund_left / float(big_tools.late.hot_swap_pieces)
		elif not big_tools.fire(tool.def.kind, where, tool.area_radius(), tool.max_pieces()):
			return false
		if first_person:
			tool_hands.strike(where)
		tool.start_cooldown()
		return true
	if tool.def.kind == &"crane":
		var k: int = idle_crane_near(where)
		if k < 0:
			return false
		tool.targets(field, Vector2i(-1, -1), _area_center, _apex, _facing, room, _crane_jobs[k].targets)
		_crane_jobs[k].weight = tool.def.combo_weight
		_crane_jobs[k].radius = tool.area_radius()
		cranes[k].grab_at(where)
		if first_person:
			tool_hands.strike(where)
		tool.start_cooldown()
		return true
	if first_person and not tool_hands.can_strike():
		return false
	tool.targets(field, Vector2i(-1, -1), _area_center, _apex, _facing, room, _pending)
	if first_person:
		tool_hands.strike(where)
	else:
		_take_pending(where)
	tool.start_cooldown()
	return true


## The vacuum (Phase 6.5: a firehose): while the button is held it pulls a
## steady stream of trash out of the cone, nearest first, straight up the
## hose into the Recycler, so a full hold never stops it. It takes
## suction_rate() pieces a second; only some of them are shown flying into
## the nozzle, the rest just vanish into the suction.
func _suck(delta: float) -> void:
	if not _area_ok or big_tools == null:
		_suck_budget = 0.0
		return
	var rate: float = tool.suction_rate()
	_suck_budget = minf(_suck_budget + rate * delta, maxf(rate * delta * 2.0, 1.0))
	_show_budget = minf(_show_budget + feel.vacuum_shown_per_second * delta, 2.0)
	var want: int = mini(int(_suck_budget), feel.vacuum_max_per_frame)
	if want <= 0:
		return
	if tool.targets(field, Vector2i(-1, -1), _area_center, _apex, _facing, want, _targets) == 0:
		_suck_budget = 0.0 # nothing in the cone: don't bank suction for later
		return
	_suck_budget -= float(_targets.size())
	_haul_types.clear()
	var first_from := Vector3.ZERO
	for t: Vector2i in _targets:
		# High-power hoses can take dozens per frame, but only the few
		# shown flying need a paint colour, scale and wave position.
		var ty: int = field.slot_type(t.x, t.y)
		var flying: bool = _show_budget >= 1.0
		var from: Vector3 = _piece_world(t) if flying or _haul_types.is_empty() else Vector3.ZERO
		var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty) if flying else Vector2.ZERO
		var piece_scale: float = renderer.slot_scale(t.x, t.y, ty) if flying else 0.0
		if field.remove_piece(t.x, t.y) < 0:
			continue
		if _haul_types.is_empty():
			first_from = from
		_haul_types.append(ty)
		if flying:
			_show_budget -= 1.0
			if first_person:
				juice.launch_suck(ty, paint.x, paint.y, piece_scale, from, tool_hands.nozzle_tip(), Vector3.ZERO,
						feel.vacuum_flight_time)
			else:
				juice.launch_show(ty, paint.x, paint.y, piece_scale, from, 0.0,
						feel.vacuum_flight_time * 2.0, feel.deposit_arc_height * 0.5)
			ocean.add_ripple(from)
	if _haul_types.is_empty():
		return
	# Paid like the big tools: one haul, no per-piece perks (a Lucky Duck roll
	# or Whirlpool count every frame would go off far too often).
	big_tools.haul(_haul_types, first_from, &"vacuum", tool.def.combo_weight)
	refund_cutter(_haul_types.size())


## Crew and captain spend the same per-shot Hot Swap allowance. Only
## successful hose and magnet catches earn time back, even off slot.
func refund_cutter(pieces: int) -> void:
	if pieces <= 0 or _refund_left <= 0.0 or _cutter == null or _cutter.ready_to_use():
		return
	var seconds: float = minf(_refund_left, _refund_per_piece * pieces)
	_cutter.tick(seconds)
	_refund_left -= seconds


## Tools that fling their whole catch straight into the Recycler (the magnet,
## Phase 6.5): it's paid as one haul, and up to feel.magnet_shown_pieces of it
## swirl through the air into the hopper.
func _haul_pending(where: Vector3) -> void:
	_haul_types.clear()
	for t: Vector2i in _pending:
		var ty: int = field.slot_type(t.x, t.y)
		var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty)
		var piece_scale: float = renderer.slot_scale(t.x, t.y, ty)
		var from: Vector3 = _piece_world(t)
		if field.remove_piece(t.x, t.y) < 0:
			continue
		var shown: int = _haul_types.size()
		_haul_types.append(ty)
		if shown == 0:
			# BigTools.haul announces every duck, including the first one.
			juice.splash(from)
			ocean.add_ripple(from)
		if shown < feel.magnet_shown_pieces:
			juice.launch_show(ty, paint.x, paint.y, piece_scale, from, feel.net_stagger * 0.5 * float(shown),
					feel.deposit_flight_time * feel.magnet_flight_stretch * 2.0, feel.deposit_arc_height,
					feel.magnet_swirl_turns)
			if shown % 3 == 0:
				ocean.add_ripple(from)
	_pending.clear()
	if _haul_types.is_empty():
		return
	big_tools.haul(_haul_types, where, tool.def.kind, tool.def.combo_weight)
	if tool.def.kind == &"magnet":
		refund_cutter(_haul_types.size())


## A swing landed (stick, net, magnet): the pieces it was aimed at leave the
## water and fly onto the deck.
func _take_pending(where: Vector3) -> void:
	var kind: StringName = tool.def.kind
	if kind == &"magnet":
		juice.pulse_ring(where, tool.area_radius())
	if tool.def.auto_deposit:
		if _pending.is_empty():
			juice.splash(where, 0.6)
			ocean.add_ripple(where)
		else:
			_haul_pending(where)
		return
	var room: int = GameState.hold_space()
	var taking: int = mini(_pending.size(), room)
	if taking <= 0:
		if kind == &"net" or kind == &"magnet":
			juice.splash(where, 0.6)
			ocean.add_ripple(where)
		_pending.clear()
		if kind == &"net":
			_magnetic_mesh(where, 1.0, 0)
		return
	var combo: float = _add_combo(tool.def.combo_weight * float(taking), where)
	var n: int = 0
	for t: Vector2i in _pending:
		if GameState.is_hold_full():
			break
		var ty: int = field.slot_type(t.x, t.y)
		var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty)
		var piece_scale: float = renderer.slot_scale(t.x, t.y, ty)
		var from: Vector3 = _piece_world(t)
		if field.remove_piece(t.x, t.y) < 0:
			continue
		GameState.hold_push(ty)
		var deck: int = pile.count() + juice.deck_flights()
		match kind:
			&"net":
				juice.launch_grab(ty, paint.x, paint.y, piece_scale, from, deck, combo, feel.net_stagger * float(n))
			&"magnet":
				juice.launch_grab(ty, paint.x, paint.y, piece_scale, from, deck, combo,
						feel.net_stagger * 0.5 * float(n), feel.magnet_swirl_turns)
			_:
				juice.launch_grab(ty, paint.x, paint.y, piece_scale, from, deck, combo)
		if n == 0:
			_splash(ty, from)
		else:
			if n % 3 == 0:
				ocean.add_ripple(from)
			_check_jackpot(ty, from)
		EventBus.trash_collected.emit(field.cell_of_index(t.x), ty, 1)
		n += 1
	_pending.clear()
	if kind == &"net":
		_magnetic_mesh(where, combo, n)


## Magnetic Mesh (sea chart): a net scoop also yanks in metal from a wider
## ring. `combo` = what the scoop pays, `n` = pieces already on their way.
func _magnetic_mesh(where: Vector3, combo: float, n: int) -> void:
	if not GameState.progress.perk(Progress.PERK_NET_MAGNET):
		return
	var room: int = mini(GameState.hold_space(), perks.net_magnet_pieces)
	var r: float = tool.area_radius() * perks.net_magnet_radius
	if room <= 0 or field.gather_capsule(Vector4(where.x, where.z, where.x, where.z), r, room,
			field.metal_mask(), _mesh_targets) == 0:
		return
	juice.pulse_ring(where, r)
	for t: Vector2i in _mesh_targets:
		var ty: int = field.slot_type(t.x, t.y)
		var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty)
		var piece_scale: float = renderer.slot_scale(t.x, t.y, ty)
		var from: Vector3 = _piece_world(t)
		if field.remove_piece(t.x, t.y) < 0:
			continue
		GameState.hold_push(ty)
		juice.launch_grab(ty, paint.x, paint.y, piece_scale, from, pile.count() + juice.deck_flights(),
				combo, feel.net_stagger * 0.5 * float(n), feel.magnet_swirl_turns)
		ocean.add_ripple(from)
		EventBus.trash_collected.emit(field.cell_of_index(t.x), ty, 1)
		n += 1


## Shared by the deposit button and its HUD prompt. This never changes the
## crosshair: a grab beside the Recycler still grabs what you're pointing at.
func can_deposit_here() -> bool:
	if not first_person:
		return true # The sailing camera has always let you unload from the helm.
	# The dedicated button only checks distance, even when looking out to sea.
	return _hopper_in_reach(recycler.hopper_world_position() - view.camera.global_position)


func _hopper_in_reach(toward: Vector3) -> bool:
	return (walker == null or not walker.is_overboard()) and toward.length() <= view.def.interact_distance


func _press_deposit_key() -> void:
	if GameState.hold.is_empty() or can_deposit_here():
		# Manual drops, unlike the conveyor, can still feed a busy hopper.
		deposit()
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
	_check_jackpot(type_index, where)


func _check_jackpot(type_index: int, where: Vector3) -> void:
	if field.types[type_index].is_jackpot:
		EventBus.jackpot_found.emit(type_index, where)


## A grab happened: the combo grows. Returns the multiplier the trash keeps
## (the combo, times the CRIT bonus if this grab was a lucky one).
func _add_combo(weight: float, where: Vector3) -> float:
	var m: float = GameState.combo.add(weight)
	EventBus.combo_changed.emit(m)
	var p: Progress = GameState.progress
	var chance: float = p.stat(Progress.CRIT_CHANCE, 0.0)
	if chance > 0.0 and _rng.randf() < chance:
		m *= perks.crit_multiplier + p.stat(Progress.CRIT_BONUS, 0.0)
		EventBus.perk_triggered.emit(&"crit", where)
	return m


## How many pieces `t` may take right now (tools that drop straight into the
## Recycler aren't limited by the hold).
func _room_for(t: CleanupTool) -> int:
	return t.max_pieces() if t.def.auto_deposit else GameState.hold_space()


# =============================================================================
# Tools
# =============================================================================

## A tool takes over the arms. Let them finish fetching a piece or releasing
## it over the hopper first, otherwise the release signal never gets sent.
func _can_switch_tool() -> bool:
	return hands.can_take() or hands.is_carrying()


func _on_tool_changed(next: ToolDef, _slot: int) -> void:
	if not _can_switch_tool():
		_pending_tool = next
		return
	_pending_tool = null
	_apply_tool(next)


func _apply_tool(next: ToolDef) -> void:
	if tool != null and next.id == tool.def.id:
		return
	if hands.is_carrying() and next.kind != &"hands":
		# Whatever's in your hand gets tossed onto the deck pile.
		var info: Vector4 = hands.held_info()
		var held: Transform3D = hands.let_go()
		juice.launch_grab(int(info.x), info.y, info.z, info.w, held.origin,
				pile.count() + juice.deck_flights(), _hand_combo)
	if _cutter != null and tool == _cutter and big_tools != null:
		big_tools.preview_cutter(false, _apex, _area_center, 0.0)
	if next.kind == &"cutter":
		if _cutter == null or _cutter.progress != GameState.progress:
			_cutter = CleanupTool.create(next, GameState.progress)
		tool = _cutter
	else:
		tool = CleanupTool.create(next, GameState.progress)
	tool_hands.set_tool(next)
	_pending.clear()
	_area_ok = false
	_area_has = false
	_area_timer = 0.0
	_clear_hover()


## One press, and BigTools does the rest.
static func is_big_tool(kind: StringName) -> bool:
	return kind == &"whirlpool" or kind == &"laser" or kind == &"cutter"


func _on_tool_struck(where: Vector3) -> void:
	if tool.def.kind == &"crane" or is_big_tool(tool.def.kind):
		return # the crane / BigTools do their own thing
	_take_pending(where)


## Crane Autopilot (sea chart): sends the free crane nearest `center` there on
## its own. `claw` = the crane tool with your upgrades. False if they're all
## busy or the spot is empty.
func auto_crane(claw: CleanupTool, center: Vector2) -> bool:
	var at := Vector3(center.x, WaveMath.height_at(center.x, center.y, WaveMath.shader_time), center.y)
	var k: int = idle_crane_near(at)
	if k < 0:
		return false
	var job: CraneJob = _crane_jobs[k]
	if claw.targets(field, Vector2i(-1, -1), center, center, _facing, claw.max_pieces(), job.targets) == 0:
		return false
	job.weight = claw.def.combo_weight
	job.radius = claw.area_radius()
	cranes[k].grab_at(at)
	return true


## A crane's claw closed: the clump it was sent for leaves the water.
func _on_crane_clamped(where: Vector3, k: int) -> void:
	if k >= cranes.size():
		return
	var job: CraneJob = _crane_jobs[k]
	var caught: Array[Vector4] = []
	# Another claw's sweep may have reached some reserved pieces first.
	# Only real catches build combo, not the stale targets.
	var live: int = 0
	for t: Vector2i in job.targets:
		if field.is_slot_alive(t.x, t.y):
			live += 1
	var combo: float = _add_combo(job.weight * float(live), where) if live > 0 else 1.0
	for t: Vector2i in job.targets:
		if not field.is_slot_alive(t.x, t.y):
			continue
		var ty: int = field.slot_type(t.x, t.y)
		var paint: Vector2 = renderer.slot_paint(t.x, t.y, ty)
		var piece_scale: float = renderer.slot_scale(t.x, t.y, ty)
		var from: Vector3 = _piece_world(t)
		if field.remove_piece(t.x, t.y) < 0:
			continue
		caught.append(Vector4(float(ty), paint.x, paint.y, piece_scale))
		_check_jackpot(ty, from)
		EventBus.trash_collected.emit(field.cell_of_index(t.x), ty, 1)
	job.targets.clear()
	GameState.count_collected(caught.size())
	juice.splash(where, 1.6)
	ocean.add_ripple(where)
	cranes[k].load_pieces(caught, combo)
	if big_tools != null and Evolution.active(Evolution.CRANE, GameState.progress):
		_magnetic_sweep(cranes[k].work_spot(), job)


## The same clamp fires for manual and automatic jobs. Sweep the original
## target even if the boat moved or the player switched tools mid-swing.
func _magnetic_sweep(at: Vector3, job: CraneJob) -> void:
	var radius: float = job.radius + Evolution.DEF.magnet_margin
	juice.pulse_ring(at, radius)
	AudioBus.play_at(&"magnet_pulse", at)
	var n: int = _magnet.sweep_metal(field, Vector2(at.x, at.z), radius)
	if n == 0:
		return
	# Bonus metal is already in the bulk lane. Never also load it on the claw.
	big_tools.haul(_magnet.types, at, &"crane", job.weight)
	var available: int = maxi(0, juice.free_flights() - Evolution.DEF.reserve_flights)
	for i: int in mini(n, mini(available, Evolution.DEF.magnet_flights)):
		big_tools.show_flight(_magnet.keys[i], _magnet.types[i], feel.net_stagger * float(i),
				feel.deposit_flight_time * feel.magnet_flight_stretch, feel.deposit_arc_height, feel.magnet_swirl_turns)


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
	juice.launch_drop(type_index, paint, seed_value, piece_scale, where, _hand_combo)
	view.kick(0.5)


# =============================================================================
# Aiming
# =============================================================================

func _update_hover(delta: float) -> void:
	if not _update_ray():
		_clear_hover()
		_area_ok = false
		return
	# The recycler sits in front of the water, so it wins.
	var on_recycler: bool = recycler.hit_test(_ray_from, _ray_dir)
	if on_recycler and first_person:
		on_recycler = _hopper_in_reach(recycler.hopper_world_position() - _ray_from)
	if on_recycler != _hover_recycler:
		_hover_recycler = on_recycler
		recycler.set_highlight(on_recycler)
	if tool.is_area():
		_update_area(delta)
		return
	var hit := Vector2i(-1, -1)
	# While a hand is still out fetching a piece, don't light up the next one.
	var busy: bool = first_person and hands.is_holding() and not hands.is_carrying()
	if not on_recycler and not busy:
		hit = field.pick(_ray_from, _ray_dir, WaveMath.shader_time, reach_segment(), reach_radius())
	if hit != _hovered:
		_hovered = hit
		renderer.set_hover(hit.x, hit.y)


## Where an area tool would land: the water under your aim, pulled back inside
## your reach (nets, magnets, the crane), or a cone from you (the vacuum).
func _update_area(delta: float) -> void:
	if _hovered.x >= 0:
		_hovered = Vector2i(-1, -1)
		renderer.set_hover(-1, -1)
	var hit: Vector3 = field.ray_water_hit(_ray_from, _ray_dir, WaveMath.shader_time)
	if tool.def.area == ToolDef.Area.CONE:
		var from: Vector3 = view.camera.global_position if first_person else boat.get_global_transform_interpolated().origin
		_apex = Vector2(from.x, from.z)
		var toward := Vector2(_ray_dir.x, _ray_dir.z)
		if hit != Vector3.INF and not first_person:
			toward = Vector2(hit.x, hit.z) - _apex
		if toward.length_squared() > 1e-4:
			_facing = toward.normalized()
		_area_center = _apex + _facing * tool.area_radius() * 0.5
		_area_ok = true
	else:
		if hit == Vector3.INF:
			_area_ok = false
			return
		if tool.def.kind == &"cutter":
			# Aim sets the bearing, not the distance. Even the controller's
			# close chase-camera target can open a full-length route.
			var ship: Vector3 = boat.get_global_transform_interpolated().origin
			_apex = Vector2(ship.x, ship.z)
			var mark := Vector2(hit.x, hit.z)
			_facing = _apex.direction_to(mark)
			if HullShape.distance_to_segment(mark, reach_segment()) <= boat.boat_def.waterline_half_width:
				# The ray met the water under the deck, possibly behind the
				# ship's centre. Use the direction of the camera instead.
				_facing = Vector2(_ray_dir.x, _ray_dir.z).normalized()
			_area_center = _apex + _facing * tool.reach()
			_area_ok = not _facing.is_zero_approx()
		else:
			_area_center = HullShape.clamp_to_reach(Vector2(hit.x, hit.z), reach_segment(), reach_radius())
			_area_ok = true
	_area_timer -= delta
	if _area_timer <= 0.0:
		_area_timer = 1.0 / AREA_CHECKS_PER_SECOND
		var mask: int = tool.type_mask(field)
		if tool.def.kind == &"cutter":
			_area_has = _area_ok and tool.ready_to_use() and big_tools != null \
					and big_tools.cutter_has_target(_apex, _area_center, tool.area_radius())
		elif tool.def.area == ToolDef.Area.CONE:
			_area_has = field.has_any_cone(_apex, _facing, tool.area_radius(),
					tool.cone_half_angle(), mask)
		else:
			_area_has = field.has_any_capsule(Vector4(_area_center.x, _area_center.y, _area_center.x,
					_area_center.y), tool.area_radius(), mask)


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
	var full: bool = GameState.is_hold_full() and not tool.def.auto_deposit
	if _hover_recycler:
		next = &"recycler" if GameState.hold.is_empty() else &"drop"
	elif tool.is_area():
		if _area_ok and _area_has:
			next = &"full" if full else &"grab"
	elif _hovered.x >= 0:
		next = &"full" if full else &"grab"
	if next != _aim:
		_aim = next
		EventBus.aim_changed.emit(next)


## The trash shader lights up every piece an area tool would catch.
func _push_area_globals(can: bool) -> void:
	var on: bool = can and tool.is_area() and _area_ok and not _hover_recycler
	var cutter: bool = tool.def.kind == &"cutter"
	if cutter and big_tools != null:
		big_tools.preview_cutter(on and tool.ready_to_use(), _apex, _area_center, tool.area_radius())
	# The Cutter has its own lane markers instead of lighting a false circle.
	var strength: float = 1.0 if on and not cutter else 0.0
	if tool.def.area == ToolDef.Area.CONE:
		RenderingServer.global_shader_parameter_set(&"tool_area",
				Vector4(_apex.x, _apex.y, tool.area_radius(), strength))
		RenderingServer.global_shader_parameter_set(&"tool_area_shape", Vector4(_facing.x, _facing.y,
				cos(tool.cone_half_angle()), float(AREA_CONE | _metal_flag())))
	else:
		RenderingServer.global_shader_parameter_set(&"tool_area",
				Vector4(_area_center.x, _area_center.y, tool.area_radius() if tool.is_area() else 0.0, strength))
		RenderingServer.global_shader_parameter_set(&"tool_area_shape",
				Vector4(0.0, 0.0, 0.0, float(AREA_CIRCLE | _metal_flag())))


func _metal_flag() -> int:
	return AREA_METAL if tool.def.metal_only else 0


func _area_world() -> Vector3:
	var h: float = WaveMath.height_at(_area_center.x, _area_center.y, WaveMath.shader_time)
	return Vector3(_area_center.x, h, _area_center.y)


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
	if InputDefaults.using_pad:
		# A controller has no pointer: aim a little in front of the boat.
		mouse = vp.get_visible_rect().size * Vector2(0.5, 0.42)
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
	return GameState.is_playing() and not get_tree().paused and not view.panel_open()
