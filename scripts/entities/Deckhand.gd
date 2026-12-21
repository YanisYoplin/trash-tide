class_name Deckhand
extends Node3D
## The Deckhand (spec section 14.5): the chibi sailor you play, standing at
## the tiller. You see them from the camera behind the boat (V) and in the
## NEW BOAT! show; in first person you ARE them (only the hands show).
##
## Moves: steering with one hand on the tiller, reaching for trash with a
## stretchy rubber-hose arm and tossing it aboard, wiping their brow when
## tired (early game, bare hands), fist pumps on milestones, a flinch when
## the boat bumps, panicking (sabotage, Phase 8) and a victory dance at 100%.
## The face swaps expressions with the moment.
##
## How it works: every 60 Hz tick each move says where the hands, feet,
## body and head WANT to be; the real ones glide there, so moves blend into
## each other. (Physics interpolation keeps it smooth at any frame rate.)

enum Move { IDLE, REACH, TOSS, WIPE, CHEER, FLINCH, PANIC, DANCE }

## How quickly body parts glide to where they want to be (per second).
const FOLLOW: float = 16.0
const FOLLOW_SLOW: float = 7.0
## Eyes stay shut this long for a blink.
const BLINK_SECONDS: float = 0.12
## The left hand rests here (Deckhand space) when it has nothing to do.
const REST_HAND := Vector3(-0.27, 0.43, 0.03)
const FOOT := Vector3(0.11, 0.0, 0.0)

var def: DeckhandDef
var boat: Boat
var field: TrashField

var move: Move = Move.IDLE
var _t: float = 0.0
## The win dance (Phase 5.5): how long it lasts and its beat, so the
## Deckhand dances in step with the animals. 0 = the usual short dance.
var _dance_seconds: float = 0.0
var _dance_bpm: float = 0.0
var _dance_lead_in: float = 0.0
var _life: float = 0.0
var _reach_target := Vector3.ZERO
var _toss_from := Vector3.ZERO
var _grabs_since_rest: int = 0
var _wants_wipe: bool = false
var _rng := RandomNumberGenerator.new()
var _blink_in: float = 2.0
var _blink_left: float = 0.0
var _glance_in: float = 2.0
var _glance := Vector2.ZERO
var _turn: float = 0.0
var _face_camera: bool = false
var _happy_left: float = 0.0
var _worried_left: float = 0.0

# Where things are now (Deckhand space), gliding toward where they want to be.
var _hand: Array[Vector3] = [REST_HAND, REST_HAND * Vector3(-1, 1, 1)]
var _foot: Array[Vector3] = [FOOT * Vector3(-1, 1, 1), FOOT]
var _hips := Vector3(0.0, DeckhandModels.HIP_HEIGHT, 0.0)
var _lean := Vector3.ZERO
var _head_turn := Vector3.ZERO

# The nodes (all children of this one, placed by hand each tick).
var _torso: MeshInstance3D
var _head: Node3D
var _arms: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []
var _legs: Array[MeshInstance3D] = []
var _shoes: Array[MeshInstance3D] = []
var _faces: Dictionary[StringName, MeshInstance3D] = {}


func setup(deckhand_def: DeckhandDef, the_boat: Boat, trash_field: TrashField) -> void:
	def = deckhand_def if deckhand_def != null else DeckhandDef.new()
	boat = the_boat
	field = trash_field
	_rng.seed = 4242
	process_physics_priority = 10 # after the boat has moved this tick
	_build()
	place_on_deck()
	EventBus.trash_collected.connect(_on_trash_collected)
	EventBus.bulk_collected.connect(_on_bulk_collected)
	EventBus.big_tool_fired.connect(_on_big_tool_fired)
	EventBus.boat_bumped.connect(_on_boat_bumped)
	EventBus.milestone_show.connect(_on_milestone_show)
	EventBus.new_boat_show.connect(_on_new_boat_show)
	EventBus.boat_changed.connect(_on_boat_changed)
	EventBus.combo_changed.connect(_on_combo_changed)
	EventBus.action_refused.connect(_on_action_refused)


## Stands at the boat's tiller spot (call again when the boat changes).
func place_on_deck() -> void:
	position = boat.boat_def.stand_position + def.deck_offset
	reset_physics_interpolation()


## Starts a move now (the cheat panel uses this to test them).
func play(m: Move) -> void:
	move = m
	_t = 0.0
	_face_camera = m == Move.CHEER or m == Move.PANIC or m == Move.DANCE


## The 100% win dance: dance for `seconds`, stepping on a beat of `bpm`
## that starts `lead_in` seconds from now (the animals' beat).
func dance(seconds: float, bpm: float, lead_in: float) -> void:
	_dance_seconds = seconds
	_dance_bpm = bpm
	_dance_lead_in = lead_in
	play(Move.DANCE)


## Reaches for a spot in the world, then tosses what it grabbed aboard.
func reach_for(world_point: Vector3) -> void:
	if move == Move.CHEER or move == Move.DANCE or move == Move.PANIC:
		return
	var local: Vector3 = global_transform.affine_inverse() * world_point
	# Rubber-hose arms stretch, but only so far.
	var shoulder: Vector3 = _shoulder(0)
	var d: Vector3 = local - shoulder
	var most: float = DeckhandModels.ARM_REST * def.max_arm_stretch
	if d.length() > most:
		d = d.normalized() * most
	_reach_target = shoulder + d
	play(Move.REACH)


func _physics_process(delta: float) -> void:
	if def == null:
		return
	_t += delta
	_life += delta
	_update_face_timers(delta)
	_update_move()
	if not is_visible_in_tree():
		return # nobody's looking (first person): skip the posing
	var goal := _Goal.new()
	_pose(goal)
	_glide(goal, delta)
	_apply()


# =============================================================================
# Events
# =============================================================================

func _on_trash_collected(cell: Vector2i, _type_index: int, _count: int) -> void:
	if field == null:
		return
	if is_visible_in_tree():
		var c: Vector2 = field.cell_center(cell)
		var y: float = WaveMath.height_at(c.x, c.y, WaveMath.sim_time)
		reach_for(Vector3(c.x, y, c.y))
	# Tired? (bare hands, early game: a little joke about the grind)
	var p: Progress = GameState.progress
	if p == null or p.tool_of_kind(&"grabber") != null or p.tool_of_kind(&"net") != null:
		return
	if GameState.play_time_seconds > def.tired_until_minutes * 60.0:
		return
	_grabs_since_rest += 1
	if _grabs_since_rest >= def.tired_after_grabs:
		_grabs_since_rest = 0
		_wants_wipe = true


## Big tools: points at the haul (the booms and drones work all the time,
## so only now and then).
func _on_bulk_collected(where: Vector3, _pieces: int, _source: StringName) -> void:
	if is_visible_in_tree() and move == Move.IDLE:
		reach_for(where)


## The whirlpool or the laser went off: woo-hoo!
func _on_big_tool_fired(_kind: StringName, _where: Vector3, _radius: float) -> void:
	if move != Move.DANCE:
		play(Move.CHEER)


func _on_boat_bumped(_where: Vector3, strength: float) -> void:
	if strength > 0.2 and move != Move.DANCE and move != Move.CHEER:
		play(Move.FLINCH)


func _on_milestone_show(index: int, started: bool) -> void:
	if not started:
		return
	var m: Milestones = GameState.milestones
	var last: bool = m != null and index == m.count() - 1 # 100%: the victory dance
	if last:
		if move != Move.DANCE:
			play(Move.DANCE) # (World starts the long win dance, in step with the animals)
	else:
		play(Move.CHEER)


func _on_new_boat_show(_boat_def: BoatDef, started: bool) -> void:
	if started:
		play(Move.CHEER)


func _on_boat_changed(_d: BoatDef) -> void:
	place_on_deck()


func _on_combo_changed(multiplier: float) -> void:
	if multiplier >= 2.0:
		_happy_left = 1.5


func _on_action_refused(_reason: StringName, _where: Vector3) -> void:
	_worried_left = 1.0


# =============================================================================
# Moves
# =============================================================================

func _duration(m: Move) -> float:
	match m:
		Move.REACH:
			return def.reach_time
		Move.TOSS:
			return def.toss_time
		Move.WIPE:
			return def.wipe_time
		Move.CHEER:
			return def.cheer_time
		Move.FLINCH:
			return def.flinch_time
		Move.PANIC:
			return def.panic_time
		Move.DANCE:
			return _dance_seconds if _dance_seconds > 0.0 else def.dance_time
	return INF


func _update_move() -> void:
	if _t < _duration(move):
		if move == Move.IDLE and _wants_wipe and _t > 0.6:
			_wants_wipe = false
			play(Move.WIPE)
		return
	if move == Move.REACH:
		_toss_from = _hand[0]
		play(Move.TOSS)
	else:
		play(Move.IDLE)


## Where everything wants to be this tick.
class _Goal:
	var hand: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var foot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hips := Vector3.ZERO
	var lean := Vector3.ZERO
	var head := Vector3.ZERO
	var fast: bool = true
	var holds_tiller: bool = true
	var eyes: StringName = &"eyes_open"
	var mouth: StringName = &"mouth_smile"
	var worried: bool = false
	var sweat: bool = false


## Angles here: leaning and looking use radians; + = back / up, - = forward /
## down (the Deckhand faces -Z).
func _pose(g: _Goal) -> void:
	var u: float = clampf(_t / maxf(_duration(move), 0.001), 0.0, 1.0)
	var breathe: float = sin(_life * TAU * def.breathe_speed)
	g.hips = Vector3(0.0, DeckhandModels.HIP_HEIGHT + breathe * 0.006, 0.0)
	g.lean = Vector3(-0.03 + breathe * 0.01, 0.0, 0.0)
	g.head = Vector3(_glance.y, _glance.x, 0.0)
	g.foot = [FOOT * Vector3(-1, 1, 1), FOOT]
	g.hand = [REST_HAND + Vector3(0.0, breathe * 0.008, sin(_life * 1.3) * 0.02), _tiller_hand()]
	match move:
		Move.REACH:
			var e: float = 1.0 - pow(1.0 - u, 3.0)
			g.hand[0] = _hand_rest_lerp(_reach_target, e)
			var side: Vector3 = _reach_target - Vector3(0.0, 0.7, 0.0)
			g.lean = Vector3(clampf(side.z * 0.25, -0.35, 0.35), 0.0, clampf(-side.x * 0.25, -0.35, 0.35))
			g.head = Vector3(-0.25, clampf(atan2(-side.x, -side.z), -1.0, 1.0), 0.0)
			g.mouth = &"mouth_o"
		Move.TOSS:
			# Up over the shoulder, then a flick toward the deck pile.
			var over := Vector3(-0.12, 1.28, 0.12)
			var flick := Vector3(-0.08, 0.86, -0.28)
			if u < 0.45:
				var e1: float = u / 0.45
				g.hand[0] = _toss_from.lerp(over, e1 * e1 * (3.0 - 2.0 * e1))
			else:
				var e2: float = (u - 0.45) / 0.55
				g.hand[0] = over.lerp(flick, 1.0 - pow(1.0 - e2, 2.0))
			g.lean = Vector3(0.14 - u * 0.24, 0.0, 0.0)
		Move.WIPE:
			# Hand to the brow, a long swipe across, a big "phew".
			var brow_y: float = DeckhandModels.HIP_HEIGHT + DeckhandModels.NECK + 0.3
			var sweep: float = clampf((u - 0.2) / 0.5, 0.0, 1.0)
			var x: float = lerpf(-0.2, 0.18, sweep * sweep * (3.0 - 2.0 * sweep))
			var at := Vector3(x, brow_y, -0.3)
			g.hand[0] = REST_HAND.lerp(at, clampf(u / 0.2, 0.0, 1.0)) if u < 0.75 else at.lerp(REST_HAND, (u - 0.75) / 0.25)
			g.lean = Vector3(-0.16, 0.0, -0.06)
			g.head = Vector3(-0.2 if u < 0.75 else 0.15, 0.0, 0.08)
			g.hips.y -= 0.025
			g.eyes = &"eyes_closed"
			g.mouth = &"mouth_worry" if u < 0.75 else &"mouth_o"
			g.sweat = u < 0.8
			g.fast = false
		Move.CHEER:
			# Fist pumps! Both arms up, a hop with each pump.
			var pump: float = absf(sin(_t * 9.0))
			g.holds_tiller = false
			for s: int in 2:
				var sx: float = -1.0 if s == 0 else 1.0
				g.hand[s] = Vector3(sx * 0.24, 1.32 + pump * 0.14, -0.04)
			g.hips.y += pump * 0.07 * (1.0 - u)
			g.lean = Vector3(0.1, 0.0, 0.0)
			g.head = Vector3(0.2, 0.0, sin(_t * 9.0) * 0.08)
			g.eyes = &"eyes_happy"
			g.mouth = &"mouth_grin"
		Move.FLINCH:
			var jolt: float = sin(minf(u * 2.0, 1.0) * PI)
			g.holds_tiller = false
			g.hand = [Vector3(-0.45, 0.95, 0.05), Vector3(0.45, 0.95, 0.05)]
			g.hips.y += jolt * 0.12
			g.lean = Vector3(0.28 * jolt, 0.0, 0.0)
			g.eyes = &"eyes_wide"
			g.mouth = &"mouth_o"
		Move.PANIC:
			# Hands on the head, running on the spot, head shaking.
			var run: float = _t * 16.0
			g.holds_tiller = false
			g.hand = [Vector3(-0.3, 1.02 + sin(run) * 0.06, -0.02), Vector3(0.3, 1.02 - sin(run) * 0.06, -0.02)]
			g.foot = [FOOT * Vector3(-1, 1, 1) + Vector3(0.0, maxf(sin(run), 0.0) * 0.12, 0.0),
					FOOT + Vector3(0.0, maxf(-sin(run), 0.0) * 0.12, 0.0)]
			g.hips.y += absf(sin(run)) * 0.04
			g.head = Vector3(0.0, sin(_t * 11.0) * 0.45, 0.0)
			g.eyes = &"eyes_wide"
			g.mouth = &"mouth_grin"
			g.worried = true
			g.sweat = true
		Move.DANCE:
			_pose_dance(g, u)
	if move == Move.IDLE or move == Move.REACH or move == Move.TOSS:
		if _happy_left > 0.0:
			g.eyes = &"eyes_happy"
			g.mouth = &"mouth_grin"
		elif _worried_left > 0.0:
			g.worried = true
			g.mouth = &"mouth_worry"
	if g.eyes == &"eyes_open" and _blink_left > 0.0:
		g.eyes = &"eyes_closed"
	if not g.holds_tiller:
		return
	g.hand[1] = _tiller_hand()


## The victory dance at 100%: hip sway, disco points, a spin, a big finish.
func _pose_dance(g: _Goal, u: float) -> void:
	# One sway every two beats: on the animals' beat in the win dance.
	var beat: float = _t * TAU * 1.1
	if _dance_bpm > 0.0:
		beat = (_t - _dance_lead_in) * TAU * _dance_bpm / 120.0
	g.holds_tiller = false
	g.eyes = &"eyes_happy"
	g.mouth = &"mouth_grin"
	var sway: float = sin(beat)
	g.hips = Vector3(sway * 0.06, DeckhandModels.HIP_HEIGHT + absf(cos(beat)) * 0.05, 0.0)
	g.lean = Vector3(0.0, 0.0, -sway * 0.15)
	g.head = Vector3(0.0, 0.0, sway * 0.2)
	var step_l: float = maxf(sin(beat), 0.0) * 0.1
	var step_r: float = maxf(-sin(beat), 0.0) * 0.1
	g.foot = [FOOT * Vector3(-1, 1, 1) + Vector3(0.0, step_l, 0.0), FOOT + Vector3(0.0, step_r, 0.0)]
	if u < 0.4 or (u > 0.6 and u < 0.85):
		# Disco: one arm points up across, the other down, then swap.
		var up_left: bool = sin(beat * 0.5) > 0.0
		var hi := Vector3(0.38, 1.45, -0.08)
		var lo := Vector3(0.32, 0.5, -0.1)
		g.hand[0] = (hi if up_left else lo) * Vector3(-1, 1, 1)
		g.hand[1] = lo if up_left else hi
	elif u <= 0.6:
		# Arms out for a spin (Deckhand turns all the way around).
		g.hand = [Vector3(-0.5, 0.95, 0.0), Vector3(0.5, 0.95, 0.0)]
		g.head = Vector3(0.2, 0.0, 0.0)
	else:
		# Big finish: both arms up, a jump.
		var e: float = (u - 0.85) / 0.15
		g.hand = [Vector3(-0.3, 1.5, -0.05), Vector3(0.3, 1.5, -0.05)]
		g.hips.y += sin(minf(e * 1.6, 1.0) * PI) * 0.16


func _hand_rest_lerp(to: Vector3, e: float) -> Vector3:
	return REST_HAND.lerp(to, e)


## Where the right hand holds the tiller (Deckhand space).
func _tiller_hand() -> Vector3:
	var handle: Vector3 = boat.tiller_handle()
	var local: Vector3 = transform.affine_inverse() * handle
	var shoulder: Vector3 = _shoulder(1)
	var d: Vector3 = local - shoulder
	var most: float = DeckhandModels.ARM_REST * 1.6
	if d.length() > most:
		d = d.normalized() * most
	return shoulder + d + Vector3(0.0, 0.05, 0.0)


func _update_face_timers(delta: float) -> void:
	_happy_left = maxf(_happy_left - delta, 0.0)
	_worried_left = maxf(_worried_left - delta, 0.0)
	_blink_left = maxf(_blink_left - delta, 0.0)
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = _rng.randf_range(def.blink_every.x, def.blink_every.y)
		_blink_left = BLINK_SECONDS
	_glance_in -= delta
	if _glance_in <= 0.0:
		_glance_in = _rng.randf_range(def.glance_every.x, def.glance_every.y)
		_glance = Vector2(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.15, 0.1))
		if _rng.randf() < 0.4:
			_glance = Vector2.ZERO


# =============================================================================
# Gliding and placing the parts
# =============================================================================

func _glide(g: _Goal, delta: float) -> void:
	var k: float = 1.0 - exp(-(FOLLOW if g.fast else FOLLOW_SLOW) * delta)
	var ks: float = 1.0 - exp(-FOLLOW_SLOW * delta)
	for s: int in 2:
		_hand[s] = _hand[s].lerp(g.hand[s], k)
		_foot[s] = _foot[s].lerp(g.foot[s], k)
	_hips = _hips.lerp(g.hips, k)
	_lean = _lean.lerp(g.lean, ks)
	_head_turn = _head_turn.lerp(g.head, ks)
	# Turn to face the camera for the big moments, else face the bow.
	var want: float = 0.0
	if _face_camera:
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var p: Vector3 = get_parent_node_3d().global_transform.affine_inverse() * cam.global_position - position
			want = atan2(-p.x, -p.z)
	if move == Move.DANCE:
		var u: float = _t / maxf(_duration(Move.DANCE), 0.001)
		if u > 0.4 and u <= 0.6:
			want += (u - 0.4) / 0.2 * TAU
	_turn = lerp_angle(_turn, want, ks) if move != Move.DANCE else lerpf(_turn, want, ks * 2.0)
	for f: StringName in _faces:
		_faces[f].visible = false
	_faces[g.eyes].visible = true
	_faces[g.mouth].visible = true
	_faces[&"cheeks"].visible = true
	_faces[&"brows_worried"].visible = g.worried
	_faces[&"sweat"].visible = g.sweat


func _shoulder(side: int) -> Vector3:
	var sx: float = -1.0 if side == 0 else 1.0
	return _hips + _lean_basis() * Vector3(sx * DeckhandModels.SHOULDER.x, DeckhandModels.SHOULDER.y, 0.0)


func _lean_basis() -> Basis:
	return Basis.from_euler(_lean)


func _apply() -> void:
	basis = Basis(Vector3.UP, _turn).scaled(Vector3.ONE * def.body_scale)
	var lean: Basis = _lean_basis()
	_torso.transform = Transform3D(lean, _hips)
	var neck: Vector3 = _hips + lean * Vector3(0.0, DeckhandModels.NECK, 0.0)
	_head.transform = Transform3D(lean * Basis.from_euler(_head_turn), neck)
	for s: int in 2:
		var shoulder: Vector3 = _shoulder(s)
		var hand: Vector3 = _hand[s]
		_hose(_arms[s], shoulder, hand, DeckhandModels.ARM_REST * 0.5)
		var dir: Vector3 = hand - shoulder
		_hands[s].transform = Transform3D(_down_basis(dir), hand + dir.normalized() * 0.03)
		var sx: float = -1.0 if s == 0 else 1.0
		var hip: Vector3 = _hips + Vector3(sx * DeckhandModels.HIP_JOINT.x, DeckhandModels.HIP_JOINT.y - DeckhandModels.HIP_HEIGHT, 0.0)
		var ankle: Vector3 = _foot[s] + Vector3(0.0, DeckhandModels.ANKLE_HEIGHT, 0.0)
		_hose(_legs[s], hip, ankle, DeckhandModels.LEG_REST * 0.5)
		_shoes[s].transform = Transform3D(Basis.IDENTITY, ankle)


## Stretches a 1 m hose (pointing down -Y) from `a` to `b`.
func _hose(mi: MeshInstance3D, a: Vector3, b: Vector3, shortest: float) -> void:
	var d: Vector3 = b - a
	var length: float = maxf(d.length(), shortest)
	mi.transform = Transform3D(_down_basis(d).scaled_local(Vector3(1.0, length, 1.0)), a)


## A rotation whose -Y points along `dir`.
static func _down_basis(dir: Vector3) -> Basis:
	var y: Vector3 = -dir.normalized() if dir.length_squared() > 1e-8 else Vector3.UP
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)


func _build() -> void:
	var mat: ShaderMaterial = ToonMaterials.toon_outlined()
	var plain: ShaderMaterial = ToonMaterials.toon_plain()
	_torso = _part("Torso", DeckhandModels.torso(), mat, self)
	_head = Node3D.new()
	_head.name = "Head"
	add_child(_head)
	_part("Face", DeckhandModels.head(), mat, _head)
	for f: StringName in [&"eyes_open", &"eyes_closed", &"eyes_happy", &"eyes_wide", &"brows_worried",
			&"mouth_smile", &"mouth_grin", &"mouth_worry", &"mouth_o", &"cheeks", &"sweat"]:
		_faces[f] = _part(String(f), DeckhandModels.face_part(f), plain, _head)
	var arm_mesh: ArrayMesh = DeckhandModels.arm()
	var hand_mesh: ArrayMesh = DeckhandModels.hand()
	var leg_mesh: ArrayMesh = DeckhandModels.leg()
	var shoe_mesh: ArrayMesh = DeckhandModels.shoe()
	for s: int in 2:
		_arms.append(_part("Arm%d" % s, arm_mesh, mat, self))
		_hands.append(_part("Hand%d" % s, hand_mesh, mat, self))
		_legs.append(_part("Leg%d" % s, leg_mesh, mat, self))
		_shoes.append(_part("Shoe%d" % s, shoe_mesh, mat, self))


func _part(node_name: String, mesh: ArrayMesh, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi
