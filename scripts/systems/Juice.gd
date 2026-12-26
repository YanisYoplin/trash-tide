class_name Juice
extends Node3D
## "Juice": all the little animations that make actions feel great.
##   * grabbed trash arcs through the air, tumbling, and lands on deck
##   * deposited trash hops from the deck into the recycler's funnel
##   * trash you let go of above the funnel drops in (first person)
##   * splash crowns + droplets + ripple rings where trash leaves the water
##   * optional "+3" numbers and announcements floating up from the world
##   * coins that pop out of the recycler's chute (the HUD counter counts up)
##   * JACKPOT: big popup, a fountain of coins and a split-second hit-stop
##   * Phase 3: pieces spiralling in to the magnet, getting sucked into the
##     vacuum nozzle, dumped from the crane's claw; the magnet's pulse ring
##   * Phase 5: "show" flights for big hauls (a few pieces fly for the whole
##     haul, which the Recycler already has), lump payouts (one big coin
##     shower), and the Black Hole Recycler stretching pieces like spaghetti
##
## Every flying piece carries the combo multiplier it was grabbed at, and hands
## it to the Recycler when it lands in the hopper.
##
## Everything is pooled: nodes are made once at startup and reused, so a busy
## second of cleaning never creates or frees anything. Effects animate every
## rendered frame and aim at the boat's *interpolated* position, so they stay
## glued to the bobbing deck at any frame rate.

## Where a flight ends: the deck pile, the Recycler's hopper, or into a node
## (the vacuum nozzle; the piece then shows up on deck, sent down the hose).
## SHOW flies into the hopper too but hands nothing over (the piece stands
## for a big haul the Recycler already took).
## SUCK: into the vacuum nozzle, just for show (the hose already sent it to the Recycler).
enum Goal { DECK, HOPPER, SHOW, WATER, SUCK }

const CROWN_POOL: int = 8
const DROPLET_POOL: int = 64
const POPUP_POOL: int = 16
const COIN_POOL: int = 32
const PULSE_POOL: int = 3
## Combos at least this big make the coin popup big and gold.
const BIG_COMBO: float = 1.5
const CROWN_SPIKES: int = 9
const DROPLET_LIFE: float = 0.6
const DROPLET_SIZE: float = 0.05
## Size of a piece when it disappears into the recycler's funnel.
const SWALLOW_SCALE: float = 0.3
const POPUP_COIN_COLOR := Color("ffd23f")
const POPUP_WARN_COLOR := Color("ff7a45")
const POPUP_JACKPOT_COLOR := Color("ffe14d")
const INK := Color("2b1a0e")
const ZERO_XFORM := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)


## One piece of trash in the air.
class Flight:
	var mi: MeshInstance3D
	var active: bool = false
	var goal: int = Goal.DECK
	var type_index: int = 0
	var paint: float = 0.0
	var seed_value: float = 0.0
	var piece_scale: float = 1.0
	var end_scale: float = 1.0
	var start_world := Vector3.ZERO
	var start_node: Node3D = null ## If set, the start point rides along with this node.
	var start_local := Vector3.ZERO
	var deck_index: int = 0
	var delay: float = 0.0
	var time: float = 0.0
	var duration: float = 0.4
	var arc: float = 1.0
	var spin_axis := Vector3.RIGHT
	var spin_turns: float = 1.0
	var yaw: float = 0.0
	## When set, the piece starts turned exactly like this (e.g. as it left your hand).
	var use_start_basis: bool = false
	var start_basis := Basis.IDENTITY
	## The combo multiplier it was grabbed at (paid out by the Recycler).
	var combo: float = 1.0
	## Turns it spirals around its path (the magnet's swirl), and how wide (m).
	var swirl_turns: float = 0.0
	var swirl_radius: float = 0.0
	## Goal.SUCK: the node it flies into (and where on it).
	var end_node: Node3D = null
	## Goal WATER: where on the sea the piece lands (ploughing hops).
	var end_world := Vector3.ZERO
	var end_local := Vector3.ZERO


class Crown:
	var mi: MeshInstance3D
	var time: float = -1.0
	var size: float = 1.0
	var where := Vector3.ZERO


class TextPopup:
	var label: Label
	var time: float = -1.0
	var duration: float = 1.0
	var anchor := Vector3.ZERO
	var rise: float = 70.0
	var big: bool = false
	## Highest quiet setting that still shows this label, regardless of font size.
	var allowed_through: int = Settings.Popups.OFF
	## Seconds it stays parked at its hold height (the rolling coin counter
	## parks while new payouts keep adding to it).
	var hold: float = 0.0
	## Extra scale kick that fades out (1 = just bumped).
	var bump: float = 0.0
	## True while this popup is the rolling coin counter.
	var is_tally: bool = false


class Coin:
	var icon: CoinIcon
	var time: float = -1.0
	var delay: float = 0.0
	var duration: float = 0.6
	var amount: float = 0.0
	var start := Vector2.ZERO
	## Where it peaks, relative to `start` (pixels).
	var peak := Vector2.ZERO


var feel: FeelDef
var renderer: TrashRenderer
## Each trash type's sound for landing in the Recycler (TrashType.sound).
var _drop_sounds: Array[StringName] = []
var pile: HoldPile
var recycler: Recycler
var hud: HUD
## The toon effects kit (smoke, booms, flashes, wind streaks), set up by World.
var fx: ToonFx

var _flights: Array[Flight] = []
var _crowns: Array[Crown] = []
var _popups: Array[TextPopup] = []
## The rolling "+12,345" coin counter (one of _popups) and what it shows.
var _tally: TextPopup
var _tally_coins: float = 0.0
## Announcements waiting for their turn (big popups never overlap).
var _queue_text := PackedStringArray()
var _queue_anchor := PackedVector3Array()
var _queue_color := PackedColorArray()
var _coins: Array[Coin] = []
var _droplets: MultiMeshInstance3D
var _drop_pos := PackedVector3Array()
var _drop_vel := PackedVector3Array()
var _drop_age := PackedFloat32Array()
var _next_drop: int = 0
var _drops_alive: int = 0
var _canvas: CanvasLayer
var _rng := RandomNumberGenerator.new()
var _hitstop_left: float = 0.0
## When the last full JACKPOT! show played (ms; see feel.jackpot_show_gap).
var _jackpot_shown_at: int = -1000000
var _hitstop_start_usec: int = 0
var _pulses: Array[MeshInstance3D] = []
var _magnet_ring: ArrayMesh
var _foam_ring: ArrayMesh
var _pulse_age := PackedFloat32Array()
var _pulse_radius := PackedFloat32Array()


func setup(game_feel: FeelDef, trash_renderer: TrashRenderer, hold_pile: HoldPile,
		the_recycler: Recycler, the_hud: HUD) -> void:
	feel = game_feel
	renderer = trash_renderer
	for t: TrashType in renderer.types:
		_drop_sounds.append(StringName("drop_" + t.sound))
	pile = hold_pile
	recycler = the_recycler
	hud = the_hud
	name = "Juice"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Run after the camera has moved this frame (so popups line up exactly).
	process_priority = 20
	_rng.seed = 7
	_build_flights()
	_build_splashes()
	_build_canvas()
	EventBus.piece_recycled.connect(_on_piece_recycled)
	EventBus.action_refused.connect(_on_action_refused)
	EventBus.jackpot_found.connect(_on_jackpot)
	EventBus.bulk_recycled.connect(_on_bulk_recycled)


# =============================================================================
# Flights
# =============================================================================

## A piece just grabbed from the sea: fly it onto the deck pile.
## `delay` = seconds it waits in the water first (the net hasn't reached it
## yet); `swirl_turns` = how many times it spirals on the way (the magnet).
func launch_grab(type_index: int, paint: float, seed_value: float, piece_scale: float,
		from: Vector3, deck_index: int, combo: float = 1.0, delay: float = 0.0,
		swirl_turns: float = 0.0) -> void:
	var f: Flight = _free_flight()
	if f == null:
		# Pool exhausted (only possible with a huge burst): land it instantly.
		pile.add_piece(type_index, paint, seed_value, piece_scale, combo)
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.combo = combo
	f.goal = Goal.DECK
	f.start_world = from
	f.start_node = null
	f.deck_index = deck_index
	f.delay = delay
	if swirl_turns != 0.0:
		f.swirl_turns = swirl_turns
		f.swirl_radius = feel.magnet_swirl_radius
		f.duration = feel.grab_flight_time * feel.magnet_flight_stretch
	if swirl_turns == 0.0:
		f.duration = feel.grab_flight_time
	f.arc = feel.grab_arc_height
	f.end_scale = piece_scale * HoldPile.PILE_SCALE
	_place_flight(f, 0.0)


## A held piece hops from deck slot `deck_index` into the recycler.
func launch_deposit(type_index: int, paint: float, seed_value: float, piece_scale: float,
		deck_index: int, delay: float, combo: float = 1.0) -> void:
	var f: Flight = _free_flight()
	if f == null:
		recycler.accept(type_index, combo)
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.combo = combo
	f.goal = Goal.HOPPER
	f.start_node = pile
	f.start_local = pile.slot_local(mini(deck_index, HoldPile.MAX_SHOWN - 1))
	f.delay = delay
	f.duration = feel.deposit_flight_time
	f.arc = feel.deposit_arc_height
	f.piece_scale = piece_scale * HoldPile.PILE_SCALE
	f.end_scale = piece_scale * SWALLOW_SCALE
	f.spin_turns *= 0.5
	_place_flight(f, 0.0)


## First person: a piece you let go of above the funnel drops in. `from` is
## where it was (and how it was turned) the moment it left your hand.
func launch_drop(type_index: int, paint: float, seed_value: float, piece_scale: float,
		from: Transform3D, combo: float = 1.0) -> void:
	var f: Flight = _free_flight()
	if f == null:
		recycler.accept(type_index, combo)
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.combo = combo
	f.goal = Goal.HOPPER
	f.start_world = from.origin
	f.start_node = null
	f.delay = 0.0
	f.duration = feel.drop_fall_time
	f.arc = feel.drop_arc_height
	f.end_scale = piece_scale * SWALLOW_SCALE
	f.use_start_basis = true
	f.start_basis = from.basis.orthonormalized()
	f.spin_turns *= 0.15
	_place_flight(f, 0.0)


## A piece flies straight from `from` (world) into the Recycler's hopper
## (the crane's claw, the conveyor belt, a whirlpool). `arc` = how high it
## hops (m); `swirl_turns` = how many times it spirals on the way.
func launch_to_hopper(type_index: int, paint: float, seed_value: float, piece_scale: float,
		from: Vector3, delay: float, duration: float, arc: float, combo: float = 1.0,
		swirl_turns: float = 0.0) -> void:
	var f: Flight = _free_flight()
	if f == null:
		recycler.accept(type_index, combo)
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.combo = combo
	f.goal = Goal.HOPPER
	f.start_world = from
	f.start_node = null
	f.delay = delay
	f.duration = duration
	f.arc = arc
	if swirl_turns != 0.0:
		f.swirl_turns = swirl_turns
		f.swirl_radius = feel.magnet_swirl_radius
	f.end_scale = piece_scale * SWALLOW_SCALE
	f.spin_turns *= 0.4
	_place_flight(f, 0.0)


## A piece of a big haul flies from `from` into the hopper, just for show
## (the Recycler already has it). Nothing happens when the pool is busy.
## `ballistic` = it's thrown from far away (a high arc, the laser's ash).
func launch_show(type_index: int, paint: float, seed_value: float, piece_scale: float,
		from: Vector3, delay: float, duration: float, arc: float, swirl_turns: float = 0.0) -> void:
	var f: Flight = _free_flight()
	if f == null:
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.goal = Goal.SHOW
	f.start_world = from
	f.start_node = null
	f.delay = delay
	f.duration = duration
	f.arc = arc
	if swirl_turns != 0.0:
		f.swirl_turns = swirl_turns
		f.swirl_radius = feel.magnet_swirl_radius
	f.end_scale = piece_scale * SWALLOW_SCALE
	f.spin_turns *= 0.5
	_place_flight(f, 0.0)


## A piece the hull shoved aside hops over the water from `from` to `to`
## (ploughing, Phase 5.5). Just for show: the trash field already has it at
## `to`. Nothing happens when the pool is busy.
func launch_hop(type_index: int, paint: float, seed_value: float, piece_scale: float,
		from: Vector3, to: Vector3) -> void:
	var f: Flight = _free_flight()
	if f == null:
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.goal = Goal.WATER
	f.start_world = from
	f.start_node = null
	f.end_world = to
	f.delay = 0.0
	f.duration = feel.plough_hop_time
	f.arc = feel.plough_hop_arc
	f.end_scale = piece_scale
	f.spin_turns *= 0.5
	_place_flight(f, 0.0)


## A piece dumped by chat (Phase 8) falls from `from` (a plane, a truck, a
## meteor) to its spot `to` on the water, after `delay` seconds. Just for show:
## the caller adds it to the trash field when it lands. Nothing happens when
## the pool is busy.
func launch_fall(type_index: int, paint: float, seed_value: float, piece_scale: float,
		from: Vector3, to: Vector3, delay: float, duration: float, arc: float) -> void:
	var f: Flight = _free_flight()
	if f == null:
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.goal = Goal.WATER
	f.start_world = from
	f.start_node = null
	f.end_world = to
	f.delay = delay
	f.duration = duration
	f.arc = arc
	f.end_scale = piece_scale
	_place_flight(f, 0.0)


## How many flights are free right now (big tools send fewer when busy).
func free_flights() -> int:
	var n: int = 0
	for f: Flight in _flights:
		if not f.active:
			n += 1
	return n


## A piece gets sucked into `node` (the vacuum nozzle, at `local` on it) and
## shrinks to nothing: just the show, the hose already took it to the
## Recycler (Phase 6.5). Nothing happens when the pool is busy.
func launch_suck(type_index: int, paint: float, seed_value: float, piece_scale: float,
		from: Vector3, node: Node3D, local: Vector3, duration: float) -> void:
	var f: Flight = _free_flight()
	if f == null:
		return
	_prepare(f, type_index, paint, seed_value, piece_scale)
	f.goal = Goal.SUCK
	f.start_world = from
	f.start_node = null
	f.end_node = node
	f.end_local = local
	f.delay = 0.0
	f.duration = duration
	f.arc = 0.05
	f.end_scale = 0.0
	f.spin_turns *= 1.6
	_place_flight(f, 0.0)


## The magnet's pulse: a ring that races out over the water to `radius` (m).
## `foam` = a white foam ring instead of the magnet's red stripes (a whale).
func pulse_ring(center: Vector3, radius: float, foam: bool = false) -> void:
	for i: int in PULSE_POOL:
		if _pulse_age[i] < 0.0:
			_pulse_age[i] = 0.0
			_pulse_radius[i] = radius
			_pulses[i].global_position = center + Vector3.UP * 0.06
			_pulses[i].mesh = _foam_ring if foam else _magnet_ring
			_pulses[i].scale = Vector3.ONE * 0.01
			_pulses[i].visible = true
			return


## Pieces still flying toward the deck (they'll join the pile when they land).
func deck_flights() -> int:
	var n: int = 0
	for f: Flight in _flights:
		if f.active and f.goal == Goal.DECK:
			n += 1
	return n


## Deposit pressed while pieces are still in the air: send them straight to
## the recycler instead of the deck.
func redirect_to_hopper() -> void:
	for f: Flight in _flights:
		if not f.active or f.goal != Goal.DECK:
			continue
		f.start_world = f.mi.global_position
		f.swirl_turns = 0.0
		f.end_node = null
		f.start_node = null
		f.goal = Goal.HOPPER
		f.time = 0.0
		f.delay = 0.0
		f.duration = feel.deposit_flight_time
		f.arc = feel.deposit_arc_height * 0.6
		f.piece_scale = f.mi.scale.y
		f.end_scale = f.piece_scale * SWALLOW_SCALE


func _prepare(f: Flight, type_index: int, paint: float, seed_value: float, piece_scale: float) -> void:
	f.active = true
	f.type_index = type_index
	f.use_start_basis = false
	f.combo = 1.0
	f.swirl_turns = 0.0
	f.swirl_radius = 0.0
	f.end_node = null
	f.paint = paint
	f.seed_value = seed_value
	f.piece_scale = piece_scale
	f.time = 0.0
	f.yaw = seed_value * TAU
	f.spin_turns = feel.grab_spin_turns * (0.75 + _rng.randf() * 0.5) * (1.0 if _rng.randf() < 0.5 else -1.0)
	f.spin_axis = Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1.0, 1.0)).normalized()
	renderer.dress_loose_piece(f.mi, type_index, int(paint), seed_value)
	f.mi.visible = true


func _free_flight() -> Flight:
	for f: Flight in _flights:
		if not f.active:
			return f
	return null


func _flight_start(f: Flight) -> Vector3:
	if f.start_node != null:
		return f.start_node.get_global_transform_interpolated() * f.start_local
	return f.start_world


func _flight_end(f: Flight) -> Vector3:
	if f.goal == Goal.WATER:
		return f.end_world
	if f.goal == Goal.DECK:
		return pile.slot_world(f.deck_index)
	if f.goal == Goal.SUCK and is_instance_valid(f.end_node):
		return f.end_node.global_transform * f.end_local
	return recycler.hopper_world_position()


func _place_flight(f: Flight, u: float) -> void:
	var p0: Vector3 = _flight_start(f)
	var p1: Vector3 = _flight_end(f)
	# A curved path (quadratic Bezier) that peaks `arc` meters above the line.
	var ctrl: Vector3 = (p0 + p1) * 0.5 + Vector3.UP * (f.arc * 2.0)
	var a: Vector3 = p0.lerp(ctrl, u)
	var b: Vector3 = ctrl.lerp(p1, u)
	var pos: Vector3 = a.lerp(b, u)
	if f.swirl_turns != 0.0:
		# Spiral around the path (widest in the middle of the flight).
		var along: Vector3 = (p1 - p0).normalized()
		var side: Vector3 = along.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(along)
		var ang: float = f.swirl_turns * TAU * u + f.yaw
		pos += (side * cos(ang) + up * sin(ang)) * f.swirl_radius * sin(u * PI)
	# Tumble, plus a cartoon stretch in the middle of the flight.
	var turn: Basis = f.start_basis if f.use_start_basis else Basis(Vector3.UP, f.yaw)
	var spin: Basis = Basis(f.spin_axis, f.spin_turns * TAU * u) * turn
	var stretch: float = sin(u * PI) * 0.18
	var s: float = lerpf(f.piece_scale, f.end_scale, u * u)
	spin = spin.scaled(Vector3(s * (1.0 - stretch * 0.5), s * (1.0 + stretch), s * (1.0 - stretch * 0.5)))
	if (f.goal == Goal.HOPPER or f.goal == Goal.SHOW) and u > 0.55 and recycler.is_black_hole():
		# Spaghetti! Near the black hole a piece stretches thin toward it.
		var k: float = (u - 0.55) / 0.45
		var toward: Vector3 = (p1 - pos).normalized() if p1.distance_squared_to(pos) > 1e-6 else Vector3.DOWN
		var side: Vector3 = toward.cross(Vector3.UP if absf(toward.y) < 0.95 else Vector3.RIGHT).normalized()
		var up: Vector3 = side.cross(toward)
		var long: float = s * (1.0 + k * k * 6.0)
		var thin: float = s * (1.0 - k * 0.85)
		spin = Basis(side * thin, toward * long, up * thin)
	f.mi.global_transform = Transform3D(spin, pos)


func _arrive(f: Flight) -> void:
	f.active = false
	f.mi.visible = false
	if f.goal == Goal.DECK:
		pile.add_piece(f.type_index, f.paint, f.seed_value, f.piece_scale, f.combo)
		AudioBus.play(&"pile_drop")
	elif f.goal == Goal.HOPPER:
		recycler.accept(f.type_index, f.combo)
		AudioBus.play_at(_drop_sounds[f.type_index], recycler.hopper_world_position())
	elif f.goal == Goal.SUCK:
		AudioBus.play(&"vacuum_thup")



# =============================================================================
# Splashes
# =============================================================================

## A splash crown + droplets where something leaves (or hits) the water.
func splash(where: Vector3, strength: float = 1.0) -> void:
	var crown: Crown = _crowns[0]
	for c: Crown in _crowns:
		if c.time < 0.0:
			crown = c
			break
		if c.time > crown.time:
			crown = c # all busy: reuse the oldest
	crown.time = 0.0
	crown.size = feel.splash_size * strength
	AudioBus.play_at(&"splash_big" if strength >= feel.big_splash_strength else &"splash_small", where,
			0.0, linear_to_db(clampf(strength, 0.35, 1.0)))
	crown.where = where
	crown.mi.visible = true
	_place_crown(crown, 0.0)
	var n: int = int(round(float(feel.splash_droplets) * strength))
	for i: int in n:
		var ang: float = TAU * (float(i) + _rng.randf() * 0.6) / float(maxi(n, 1))
		var out: float = feel.droplet_speed * _rng.randf_range(0.25, 0.5)
		var up: float = feel.droplet_speed * _rng.randf_range(0.75, 1.15) * sqrt(strength)
		var k: int = _next_drop
		_next_drop = (_next_drop + 1) % DROPLET_POOL
		if _drop_age[k] >= DROPLET_LIFE:
			_drops_alive += 1
		_drop_pos[k] = where + Vector3(cos(ang), 0.0, sin(ang)) * 0.08
		_drop_vel[k] = Vector3(cos(ang) * out, up, sin(ang) * out)
		_drop_age[k] = 0.0


func _place_crown(c: Crown, u: float) -> void:
	# Shoots up fast, then sinks back down while spreading out.
	var rise: float = sin(minf(u * 1.6, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.45, 1.0, u))
	var spread: float = c.size * (0.55 + 0.6 * u)
	var h: float = c.size * maxf(rise, 0.001)
	var y: float = WaveMath.height_at(c.where.x, c.where.z, WaveMath.shader_time)
	c.mi.global_transform = Transform3D(Basis.from_scale(Vector3(spread, h, spread)),
			Vector3(c.where.x, y - 0.02, c.where.z))


# =============================================================================
# Popups & coins (screen space)
# =============================================================================

## Use popup(..., true) for news like new equipment and Sonar instructions,
## and flavor_popup for optional effects. Essential notices survive Off.
## Big notices wait their turn; must_show lets small warnings bypass the cap.
func popup(text: String, anchor: Vector3, color: Color, big: bool = false, must_show: bool = false) -> void:
	var limit: int = Settings.Popups.OFF if must_show or big else Settings.Popups.ALL
	_request_popup(text, anchor, color, big, limit)


func wants_flavor() -> bool:
	return Settings.popups == Settings.Popups.ALL


## Even a large ZAP! is decoration, not news.
func flavor_popup(text: String, anchor: Vector3, color: Color, big: bool = false) -> void:
	_request_popup(text, anchor, color, big, Settings.Popups.ALL)


func _request_popup(text: String, anchor: Vector3, color: Color, big: bool, allowed_through: int) -> void:
	if Settings.popups > allowed_through:
		return
	# Holding a button or running a fast Recycler shouldn't stack identical words.
	for p: TextPopup in _popups:
		if p.time >= 0.0 and p.label.text == text:
			return
	if big:
		if _announcing() or not _queue_text.is_empty():
			# Only essential messages can wait. A delayed effect would appear
			# over old water, long after the splash and sound.
			if allowed_through == Settings.Popups.OFF:
				_queue_announcement(text, anchor, color)
			return
	elif allowed_through != Settings.Popups.OFF and _small_popups_alive() >= feel.max_small_popups:
		return
	_show_popup(text, anchor, color, big, allowed_through)


func _show_popup(text: String, anchor: Vector3, color: Color, big: bool, allowed_through: int,
		is_tally: bool = false) -> TextPopup:
	# A boosted payout gets larger type, but must not cut a notice short.
	if big and not is_tally:
		# A new announcement takes the stage: the one before it (already read
		# for a moment, see announce_overlap) bows out at once instead of
		# fading on top of it.
		for q: TextPopup in _popups:
			if q.time >= 0.0 and q.big and not q.is_tally:
				q.time = maxf(q.time, q.duration * feel.announce_cut)
	var p: TextPopup = _popups[0]
	for q: TextPopup in _popups:
		if q.time < 0.0:
			p = q
			break
		if q.time > p.time:
			p = q
	p.time = 0.0
	p.anchor = anchor
	p.allowed_through = allowed_through
	p.hold = 0.0
	p.bump = 0.0
	p.is_tally = is_tally
	p.duration = feel.popup_time * (1.8 if big else 1.0)
	p.rise = feel.popup_rise * (1.4 if big else 1.0)
	p.label.text = text
	_style_popup(p, color, big)
	p.label.visible = false
	return p


func _style_popup(p: TextPopup, color: Color, big: bool) -> void:
	p.big = big
	p.label.add_theme_color_override(&"font_color", color)
	p.label.add_theme_font_size_override(&"font_size", 64 if big else 34)
	p.label.reset_size()


## True while a big popup is still in its first part (the next one waits).
func _announcing() -> bool:
	for p: TextPopup in _popups:
		if p.time >= 0.0 and p.big and not p.is_tally and p.time < p.duration * feel.announce_overlap:
			return true
	return false


func _small_popups_alive() -> int:
	var n: int = 0
	for p: TextPopup in _popups:
		if p.time >= 0.0 and not p.big:
			n += 1
	return n


func _queue_announcement(text: String, anchor: Vector3, color: Color) -> void:
	if _queue_text.has(text) or _queue_text.size() >= feel.announce_queue:
		return
	_queue_text.append(text)
	_queue_anchor.append(anchor)
	_queue_color.append(color)


## Every Recycler payout adds to one rolling "+12,345" above the Recycler
## instead of stacking up a column of numbers.
func _coin_popup(coins: float, where: Vector3, big: bool) -> void:
	if not wants_flavor():
		return
	var color: Color = POPUP_JACKPOT_COLOR if big else POPUP_COIN_COLOR
	if _tally != null and _tally.is_tally and _tally.time >= 0.0 and _tally.hold > 0.0:
		_tally_coins += coins
		_tally.hold = feel.coin_tally_hold
		_tally.bump = 1.0
		_tally.label.text = "+%s" % Economy.format_big(_tally_coins)
		if big and not _tally.big:
			_style_popup(_tally, color, true)
		else:
			_tally.label.reset_size()
		return
	_tally_coins = coins
	_tally = _show_popup("+%s" % Economy.format_big(coins), where, color, big, Settings.Popups.ALL, true)
	_tally.hold = feel.coin_tally_hold


## Pops `count` coins out of a point in the world (the Recycler's chute):
## they hop up, tumble down a little and fade right there, together carrying
## `amount` coins into the HUD counter as they go. `lift` = how high (1 = normal).
func pop_coins(from: Vector3, amount: float, count: int, lift: float = 1.0, spread_time: float = 0.2) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null or cam.is_position_behind(from):
		hud.coin_arrived(amount)
		return
	var start: Vector2 = cam.unproject_position(from)
	var n: int = maxi(count, 1)
	var share: float = amount / float(n)
	var thrown: float = 0.0
	for i: int in n:
		var c: Coin = _free_coin()
		if c == null:
			break
		c.time = 0.0
		c.delay = spread_time * float(i) / float(n)
		c.duration = feel.coin_pop_time * _rng.randf_range(0.85, 1.15)
		c.amount = share
		thrown += share
		c.start = start
		c.peak = Vector2(_rng.randf_range(-1.0, 1.0) * feel.coin_pop_spread,
				-feel.coin_pop_height * lift * _rng.randf_range(0.75, 1.15))
		c.icon.visible = false
	# Whatever didn't fit in the pool shows up right away.
	if amount - thrown > 0.0001:
		hud.coin_arrived(amount - thrown)


func _free_coin() -> Coin:
	for c: Coin in _coins:
		if c.time < 0.0:
			return c
	return null


func _on_piece_recycled(type_index: int, coins: float, where: Vector3, combo: float) -> void:
	hud.expect_coins(coins)
	var count: int = clampi(ceili(coins), 1, feel.max_coins_per_payout)
	if renderer.types[type_index].is_jackpot:
		count = feel.jackpot_coins
	pop_coins(where, coins, count, 1.6 if count > feel.max_coins_per_payout else 1.0)
	# Combo pieces make the coin counter bigger and golder.
	_coin_popup(coins, where + Vector3.UP * 0.25, combo >= BIG_COMBO)


## A lump payout from a fast Recycler: one coin shower and one popup.
func _on_bulk_recycled(pieces: int, coins: float, where: Vector3) -> void:
	hud.expect_coins(coins)
	pop_coins(where, coins, clampi(pieces, 1, feel.max_coins_per_payout))
	_coin_popup(coins, where + Vector3.UP * 0.3, pieces >= feel.max_coins_per_payout * 4)


func _on_action_refused(reason: StringName, where: Vector3) -> void:
	# The HUD already explains what to do. Keep the sound, not a second label.
	match reason:
		&"hold_full":
			AudioBus.play(&"hold_full")
		&"too_far":
			AudioBus.play(&"too_far")
		&"hold_empty":
			AudioBus.play_at(&"tok", where)


## A split second of slow motion (`seconds` of real time at `time_scale`),
## so a big moment lands. Through TimeScale, like everything slow.
func hitstop(seconds: float, time_scale: float) -> void:
	if seconds <= 0.0 or _hitstop_left > 0.0:
		return
	TimeScale.slow(&"jackpot", time_scale)
	_hitstop_left = seconds
	_hitstop_start_usec = Time.get_ticks_usec()


func _on_jackpot(_type_index: int, where: Vector3) -> void:
	splash(where, 2.0)
	AudioBus.play(&"jackpot")
	if fx != null:
		fx.flash(where + Vector3.UP * 0.4, 1.2, POPUP_JACKPOT_COLOR)
	# The big show only now and then (a late-game haul can find ducks often).
	var now: int = Time.get_ticks_msec()
	if now - _jackpot_shown_at < int(feel.jackpot_show_gap * 1000.0):
		return
	_jackpot_shown_at = now
	_request_popup("JACKPOT!", where + Vector3.UP * 0.5, POPUP_JACKPOT_COLOR, true, Settings.Popups.BIG_ONLY)
	if fx != null:
		fx.speed_lines(0.7, 0.2)
	# Hit-stop: a split second of slow motion so the moment lands.
	if feel.jackpot_hitstop > 0.0:
		TimeScale.slow(&"jackpot", feel.jackpot_time_scale)
		_hitstop_left = feel.jackpot_hitstop
		_hitstop_start_usec = Time.get_ticks_usec()


# =============================================================================
# Per-frame update
# =============================================================================

func _process(delta: float) -> void:
	if _hitstop_left > 0.0:
		var real: float = float(Time.get_ticks_usec() - _hitstop_start_usec) * 0.000001
		if real >= _hitstop_left:
			_hitstop_left = 0.0
			TimeScale.release(&"jackpot")
	for f: Flight in _flights:
		if not f.active:
			continue
		f.time += delta
		var u: float = clampf((f.time - f.delay) / maxf(f.duration, 0.01), 0.0, 1.0)
		if u >= 1.0:
			_arrive(f)
		else:
			_place_flight(f, u)
	for c: Crown in _crowns:
		if c.time < 0.0:
			continue
		c.time += delta
		var u: float = c.time / maxf(feel.splash_time, 0.01)
		if u >= 1.0:
			c.time = -1.0
			c.mi.visible = false
		else:
			_place_crown(c, u)
	if _drops_alive > 0:
		_update_droplets(delta)
	_update_popups(delta)
	_update_coins(delta)
	_update_pulses(delta)


func _update_pulses(delta: float) -> void:
	for i: int in PULSE_POOL:
		if _pulse_age[i] < 0.0:
			continue
		_pulse_age[i] += delta
		var u: float = _pulse_age[i] / maxf(feel.magnet_pulse_time, 0.01)
		if u >= 1.0:
			_pulse_age[i] = -1.0
			_pulses[i].visible = false
			continue
		var r: float = _pulse_radius[i] * (1.0 - pow(1.0 - u, 3.0))
		# Thin out as it spreads.
		_pulses[i].scale = Vector3(r, 1.0 - u * 0.7, r)


func _update_droplets(delta: float) -> void:
	var mm: MultiMesh = _droplets.multimesh
	var g: float = feel.droplet_gravity
	for k: int in DROPLET_POOL:
		var age: float = _drop_age[k]
		if age >= DROPLET_LIFE:
			continue
		age += delta
		_drop_age[k] = age
		if age >= DROPLET_LIFE:
			_drops_alive -= 1
			mm.set_instance_transform(k, ZERO_XFORM)
			continue
		var v: Vector3 = _drop_vel[k]
		v.y -= g * delta
		_drop_vel[k] = v
		var p: Vector3 = _drop_pos[k] + v * delta
		_drop_pos[k] = p
		var s: float = DROPLET_SIZE * (1.0 - age / DROPLET_LIFE * 0.6)
		# Stretch droplets along their motion a little.
		var b := Basis.from_scale(Vector3(s, s * (1.0 + absf(v.y) * 0.25), s))
		mm.set_instance_transform(k, Transform3D(b, p))


func _update_popups(delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	# The next announcement steps up once the current one is on its way out.
	if not _queue_text.is_empty() and not _announcing():
		_show_popup(_queue_text[0], _queue_anchor[0], _queue_color[0], true, Settings.Popups.OFF)
		_queue_text.remove_at(0)
		_queue_anchor.remove_at(0)
		_queue_color.remove_at(0)
	for p: TextPopup in _popups:
		if p.time < 0.0:
			continue
		if p.hold > 0.0:
			# Parked at its hold height while it is still counting up.
			p.hold -= delta
			p.time = minf(p.time + delta, p.duration * feel.coin_tally_park)
		else:
			p.time += delta
		p.bump = maxf(p.bump - delta * 5.0, 0.0)
		var u: float = p.time / p.duration
		if u >= 1.0 or Settings.popups > p.allowed_through or cam.is_position_behind(p.anchor):
			p.time = -1.0
			p.label.visible = false
			continue
		var screen: Vector2 = cam.unproject_position(p.anchor)
		var ease_up: float = 1.0 - pow(1.0 - u, 3.0)
		p.label.visible = true
		p.label.pivot_offset = p.label.size * 0.5
		p.label.position = screen - p.label.size * 0.5 - Vector2(0.0, p.rise * ease_up)
		# Pop in with an overshoot, fade out at the end.
		var pop: float = minf(u * 6.0, 1.0)
		var s: float = (1.0 + sin(pop * PI) * (0.5 if p.big else 0.3)) * pop + p.bump * 0.18
		p.label.scale = Vector2(s, s)
		p.label.modulate.a = 1.0 - smoothstep(0.65, 1.0, u)


func _update_coins(delta: float) -> void:
	for c: Coin in _coins:
		if c.time < 0.0:
			continue
		c.time += delta
		var u: float = (c.time - c.delay) / c.duration
		if u < 0.0:
			continue
		if u >= 1.0:
			c.time = -1.0
			c.icon.visible = false
			hud.coin_arrived(c.amount)
			continue
		# A little hop out of the chute: up to the peak at 40%, then half way
		# back down while it shrinks and fades. Sideways it just drifts.
		var up: float = 1.0 - pow((u - 0.4) / 0.4, 2.0) if u < 0.4 else 1.0 - 0.5 * pow((u - 0.4) / 0.6, 2.0)
		c.icon.visible = true
		c.icon.position = c.start + Vector2(c.peak.x * u, c.peak.y * up) - c.icon.size * 0.5
		var s: float = lerpf(0.6, 1.1, sin(minf(u * 2.5, 1.0) * PI * 0.5)) * (1.0 - 0.35 * smoothstep(0.6, 1.0, u))
		c.icon.scale = Vector2(s, s)
		c.icon.modulate.a = 1.0 - smoothstep(0.65, 1.0, u)


# =============================================================================
# Building the pools
# =============================================================================

func _build_flights() -> void:
	for i: int in feel.flying_pool_size:
		var f := Flight.new()
		f.mi = renderer.make_loose_piece(0)
		f.mi.name = "Flying%d" % i
		f.mi.visible = false
		add_child(f.mi)
		_flights.append(f)


func _build_splashes() -> void:
	var crown_mesh: ArrayMesh = _crown_mesh()
	for i: int in CROWN_POOL:
		var c := Crown.new()
		c.mi = MeshInstance3D.new()
		c.mi.name = "Splash%d" % i
		c.mi.mesh = crown_mesh
		c.mi.material_override = ToonMaterials.toon_outlined()
		c.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.mi.visible = false
		add_child(c.mi)
		_crowns.append(c)
	var kit := MeshKit.new()
	kit.ellipsoid(Vector3.ZERO, Vector3.ONE, 3, 6, Color.WHITE)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = kit.commit()
	mm.instance_count = DROPLET_POOL
	for k: int in DROPLET_POOL:
		mm.set_instance_transform(k, ZERO_XFORM)
	mm.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 200.0, 2e5))
	_droplets = MultiMeshInstance3D.new()
	_droplets.name = "Droplets"
	_droplets.multimesh = mm
	_droplets.material_override = ToonMaterials.toon_plain()
	_droplets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_droplets)
	_drop_pos.resize(DROPLET_POOL)
	_drop_vel.resize(DROPLET_POOL)
	_drop_age.resize(DROPLET_POOL)
	_drop_age.fill(DROPLET_LIFE)
	# Magnet pulse rings: a flat red-and-white striped hoop (unit radius).
	_magnet_ring = _ring_mesh(16, Color("ea4430"), Color("ffffff"))
	_foam_ring = _ring_mesh(32, Color("ffffff"), Color("e4f3ff"))
	for i: int in PULSE_POOL:
		var mi := MeshInstance3D.new()
		mi.name = "Pulse%d" % i
		mi.mesh = _magnet_ring
		mi.material_override = ToonMaterials.toon_plain()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_pulses.append(mi)
	_pulse_age.resize(PULSE_POOL)
	_pulse_age.fill(-1.0)
	_pulse_radius.resize(PULSE_POOL)


## A flat hoop (unit radius) with stripes in two colors.
func _ring_mesh(stripes: int, a: Color, b: Color) -> ArrayMesh:
	var kit := MeshKit.new()
	for k: int in stripes:
		var a0: float = TAU * float(k) / float(stripes)
		var a1: float = TAU * float(k + 1) / float(stripes)
		var o0 := Vector3(cos(a0), 0.0, sin(a0))
		var o1 := Vector3(cos(a1), 0.0, sin(a1))
		kit.quad(o0 * 0.9, o1 * 0.9, o1, o0, a if k % 2 == 0 else b, Vector3.UP)
	return kit.commit()


## A cartoon splash crown: a ring of white spikes leaning outward (unit size).
func _crown_mesh() -> ArrayMesh:
	var kit := MeshKit.new()
	var white := Color("ffffff")
	for i: int in CROWN_SPIKES:
		var ang: float = TAU * float(i) / float(CROWN_SPIKES)
		var out := Vector3(cos(ang), 0.0, sin(ang))
		var tall: float = 0.75 + 0.25 * sin(float(i) * 2.7)
		kit.frustum(out * 0.42, (Vector3.UP + out * 0.55).normalized(), tall, 0.13, 0.02, 5, white, false, false)
	kit.torus(Vector3.ZERO, Vector3.UP, 0.45, 0.1, CROWN_SPIKES * 2, 4, white)
	return kit.commit()


func _build_canvas() -> void:
	_canvas = CanvasLayer.new()
	_canvas.name = "JuiceCanvas"
	_canvas.layer = 11
	add_child(_canvas)
	for i: int in POPUP_POOL:
		var p := TextPopup.new()
		p.label = Label.new()
		p.label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.label.add_theme_font_override(&"font", UiTheme.display_font())
		p.label.add_theme_color_override(&"font_outline_color", INK)
		p.label.add_theme_constant_override(&"outline_size", 12)
		p.label.visible = false
		_canvas.add_child(p.label)
		_popups.append(p)
	for i: int in COIN_POOL:
		var c := Coin.new()
		c.icon = CoinIcon.new()
		c.icon.size = Vector2(30, 30)
		c.icon.pivot_offset = Vector2(15, 15)
		c.icon.visible = false
		_canvas.add_child(c.icon)
		_coins.append(c)


func _exit_tree() -> void:
	# Never leave the game stuck in slow motion.
	if _hitstop_left > 0.0:
		TimeScale.release(&"jackpot")
