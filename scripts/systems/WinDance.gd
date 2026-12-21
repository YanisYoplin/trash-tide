class_name WinDance
extends RefCounted
## The 100% win dance (Phase 5.5, the user's note #14): every animal comes to
## the boat and dances in rings around it, all on one shared beat, while the
## Deckhand does the victory dance.
##
## This file is only the choreography: pure math, no nodes. For any animal at
## any beat it says where it is and how it's turned (boat space: the boat
## sits at the origin, bow toward -Z). Wildlife places the animals with it;
## the tests check that everyone moves in sync and nobody swims through a hull.
##
## The dance is 8 bars of 4 beats (WildlifeDef.dance_bpm beats a minute):
##   bar 0     RISE    everyone pops up around the boat, a ripple going round
##   bars 1-2  BOUNCE  the fish hop on every beat, the dolphins take turns
##                     leaping, the orcas bob upright, the turtles rock
##   bars 3-4  CONGA   the rings sail round the boat, a wave rolls through
##                     the fish, the dolphins leap one after another
##   bars 5-6  SPIN    everyone twirls on the beat, the dolphins leap together
##   bar 7     FINALE  a duck under, then EVERYONE jumps at once, the humpback
##                     breaches past the bow, and they all dive away
## Rings are rounded rectangles ("superellipses") a gap away from the hull,
## so they hug long ships as well as the little dinghy.

enum Kind { FISH, GULL, TURTLE, DOLPHIN, ORCA, WHALE }

## Where each part of the dance ends (in beats).
const RISE_END: float = 4.0
const BOUNCE_END: float = 12.0
const CONGA_END: float = 20.0
const SPIN_END: float = 28.0
const DUCK_END: float = 29.0
const JUMP_END: float = 31.0
const FINALE_END: float = 32.0
## How square the rings are (2 = an ellipse; higher hugs a long hull).
const SHAPE_POWER: float = 3.0
## The fish dance in this many rows.
const FISH_ROWS: int = 2
## How deep the animals wait before they rise, and dive away at the end (m).
const DEEP: float = 2.2
## How deep a dolphin swims between leaps (its fin shows), and an orca.
const DOLPHIN_SWIM: float = -0.35
const ORCA_SWIM: float = -0.45
## An orca standing upright with its head out ("spy-hop").
const SPY_PITCH: float = 1.3
const SPY_LOW: float = -1.25
const SPY_HIGH: float = -0.6


## Where one animal is and how it's turned. `pos.y` = height above the sea
## surface; yaw 0 = facing the bow (-Z); pitch + = nose up.
class Pose:
	extends RefCounted
	var pos := Vector3.ZERO
	var yaw: float = 0.0
	var pitch: float = 0.0
	var roll: float = 0.0
	var shown: bool = true


## How long the dance itself lasts (s), without the lead-in.
static func length_seconds(d: WildlifeDef) -> float:
	return FINALE_END * 60.0 / maxf(d.dance_bpm, 1.0)


## Which beat it is `seconds` after the 100% banner (negative in the lead-in).
static func beat_at(seconds: float, d: WildlifeDef) -> float:
	return (seconds - d.dance_lead_in) * d.dance_bpm / 60.0


## Fills `out` with where animal `i` of `n` of `kind` is at beat `b`.
## `hull` = the boat's half width and half length (m).
static func pose_into(out: Pose, kind: Kind, i: int, n: int, b: float, hull: Vector2, d: WildlifeDef) -> void:
	out.yaw = 0.0
	out.pitch = 0.0
	out.roll = 0.0
	out.shown = true
	match kind:
		Kind.FISH:
			_fish(out, i, n, b, hull, d)
		Kind.GULL:
			_gull(out, i, n, b, hull, d)
		Kind.TURTLE:
			_turtle(out, i, n, b, hull, d)
		Kind.DOLPHIN:
			_dolphin(out, i, n, b, hull, d)
		Kind.ORCA:
			_orca(out, i, n, b, hull, d)
		Kind.WHALE:
			_whale(out, b, hull, d)


# =============================================================================
# Rings
# =============================================================================

## A point on a ring `gap` metres out from the hull, `theta` around it
## (0 = straight out to starboard, PI/2 = behind the stern).
static func ring_point(theta: float, hull: Vector2, gap: float) -> Vector2:
	var e: float = 2.0 / SHAPE_POWER
	var c: float = cos(theta)
	var s: float = sin(theta)
	return Vector2(signf(c) * pow(absf(c), e) * (hull.x + gap), signf(s) * pow(absf(s), e) * (hull.y + gap))


## Facing along the ring (going round with theta), as a yaw.
static func ring_yaw(theta: float, hull: Vector2, gap: float) -> float:
	var dir: Vector2 = ring_point(theta + 0.01, hull, gap) - ring_point(theta - 0.01, hull, gap)
	return atan2(-dir.x, -dir.y)


## Facing the boat from a spot, as a yaw.
static func yaw_to_boat(at: Vector2) -> float:
	return atan2(at.x, at.y)


## How far the rings have sailed round the boat (radians): only in the conga.
static func conga_turn(b: float, d: WildlifeDef) -> float:
	var u: float = clampf((b - BOUNCE_END) / (CONGA_END - BOUNCE_END), 0.0, 1.0)
	return d.dance_conga_turns * TAU * u * u * (3.0 - 2.0 * u)


## Rising at the start (a ripple: `delay` beats late), diving away at the end.
static func _enter_exit(b: float, delay: float) -> float:
	var up: float = clampf((b - delay) / 2.0, 0.0, 1.0)
	var y: float = -DEEP * (1.0 - up * up * (3.0 - 2.0 * up))
	var down: float = clampf(b - JUMP_END, 0.0, 1.0)
	return y - DEEP * down * down


## One hop: 0 at both ends, 1 at the top.
static func _arc(u: float) -> float:
	return 4.0 * u * (1.0 - u)


# =============================================================================
# The dancers
# =============================================================================

## Fish: a conga line two rows deep, hugging the hull.
static func _fish(out: Pose, i: int, n: int, b: float, hull: Vector2, d: WildlifeDef) -> void:
	var row: int = i % FISH_ROWS
	var per_row: int = maxi(ceili(float(n) / float(FISH_ROWS)), 1)
	@warning_ignore("integer_division")
	var k: int = i / FISH_ROWS
	var gap: float = d.dance_fish_gap + float(row) * d.dance_row_spacing
	var share: float = (float(k) + 0.5 * float(row)) / float(per_row)
	var theta: float = TAU * share + conga_turn(b, d)
	var at: Vector2 = ring_point(theta, hull, gap)
	out.pos = Vector3(at.x, _enter_exit(b, share * 2.0), at.y)
	out.yaw = ring_yaw(theta, hull, gap)
	var hop: float = d.dance_hop_height
	if b >= RISE_END and b < BOUNCE_END:
		# A hop on every beat, all together.
		var u: float = fposmod(b, 1.0)
		out.pos.y += hop * _arc(u)
		out.pitch = (1.0 - 2.0 * u) * 0.9
	elif b >= BOUNCE_END and b < CONGA_END:
		# A wave rolling round the ring, twice.
		var w: float = fposmod(b - 4.0 * share, 2.0)
		if w < 1.0:
			out.pos.y += hop * _arc(w)
			out.pitch = (1.0 - 2.0 * w) * 0.9
	elif b >= CONGA_END and b < SPIN_END:
		# Hop and twirl on every beat.
		var u2: float = fposmod(b, 1.0)
		out.pos.y += hop * 1.2 * _arc(u2)
		out.yaw += TAU * u2 * u2 * (3.0 - 2.0 * u2)
	elif b >= SPIN_END:
		_finale(out, b, hop * 2.6, 1.1)


## Gulls: circling over the boat (outside the masts), wings beating together,
## swooping down low for the finale.
static func _gull(out: Pose, i: int, n: int, b: float, hull: Vector2, d: WildlifeDef) -> void:
	var theta: float = TAU * float(i) / float(maxi(n, 1)) + b * TAU / 16.0
	var at: Vector2 = ring_point(theta, hull, d.dance_gull_gap)
	var h: float = d.dance_gull_height + sin(b * PI * 0.5) * 0.5
	if b >= DUCK_END and b < JUMP_END:
		h -= _arc((b - DUCK_END) / (JUMP_END - DUCK_END)) * d.dance_gull_height * 0.55
	out.pos = Vector3(at.x, h, at.y)
	out.yaw = ring_yaw(theta, hull, d.dance_gull_gap)
	out.roll = 0.35


## Turtles: rocking side to side, then quarter turns on the beat.
static func _turtle(out: Pose, i: int, n: int, b: float, hull: Vector2, d: WildlifeDef) -> void:
	var share: float = (float(i) + 0.25) / float(maxi(n, 1))
	var theta: float = TAU * share + conga_turn(b, d) * 0.8
	var at: Vector2 = ring_point(theta, hull, d.dance_turtle_gap)
	out.pos = Vector3(at.x, _enter_exit(b, share * 2.0), at.y)
	out.yaw = ring_yaw(theta, hull, d.dance_turtle_gap)
	if b >= RISE_END and b < BOUNCE_END:
		out.pos.y += 0.18 * absf(sin(PI * b))
		out.roll = 0.4 * sin(PI * b)
	elif b >= CONGA_END and b < SPIN_END:
		var u: float = fposmod(b, 1.0)
		out.yaw += PI * 0.5 * (floorf(b - CONGA_END) + u * u * (3.0 - 2.0 * u))
		out.pos.y += 0.12 * _arc(u)
	elif b >= SPIN_END:
		_finale(out, b, 0.6, 0.5)


## Dolphins: just under the surface between leaps; they take turns, then a
## relay round the ring, then corkscrew leaps all together.
static func _dolphin(out: Pose, i: int, n: int, b: float, hull: Vector2, d: WildlifeDef) -> void:
	var m: int = maxi(n, 1)
	var share: float = (float(i) + 0.125) / float(m)
	var theta: float = TAU * share + conga_turn(b, d)
	var at: Vector2 = ring_point(theta, hull, d.dance_dolphin_gap)
	out.yaw = ring_yaw(theta, hull, d.dance_dolphin_gap)
	var y: float = DOLPHIN_SWIM + _enter_exit(b, share * 2.0)
	var leap: float = -1.0 # where in a leap (0..1), or -1
	var height: float = d.dance_leap_height
	if b >= RISE_END and b < BOUNCE_END:
		# Every two beats, every other dolphin.
		if int(floorf(b * 0.5)) % 2 == i % 2:
			leap = fposmod(b * 0.5, 1.0)
	elif b >= BOUNCE_END and b < CONGA_END:
		# One after another round the ring.
		if int(floorf((b - BOUNCE_END) * 0.5)) % m == i:
			leap = fposmod((b - BOUNCE_END) * 0.5, 1.0)
	elif b >= CONGA_END and b < SPIN_END:
		# All together, spinning like corkscrews.
		leap = fposmod((b - CONGA_END) * 0.5, 1.0)
		out.roll = TAU * leap
	elif b >= SPIN_END:
		var base := Vector3(at.x, y, at.y)
		out.pos = base
		_finale(out, b, height * 1.4 + absf(DOLPHIN_SWIM), 1.0)
		return
	if leap >= 0.0:
		# Up and over, moving along the ring as it goes.
		var dy: float = 4.0 * (1.0 - 2.0 * leap) * (height - DOLPHIN_SWIM)
		y += _arc(leap) * (height - DOLPHIN_SWIM)
		out.pitch = atan2(dy, d.dance_leap_length)
		var along := Vector2(-sin(out.yaw), -cos(out.yaw))
		at += along * (leap - 0.5) * d.dance_leap_length
	out.pos = Vector3(at.x, y, at.y)


## Orcas: standing upright and bobbing with their heads out, sailing round the
## other way at the surface, twirling upright, then a big half breach.
static func _orca(out: Pose, i: int, n: int, b: float, hull: Vector2, d: WildlifeDef) -> void:
	var share: float = float(i) / float(maxi(n, 1))
	var theta: float = TAU * share - conga_turn(b, d) * 0.7
	var at: Vector2 = ring_point(theta, hull, d.dance_orca_gap)
	var enter: float = _enter_exit(b, share * 2.0)
	if b < BOUNCE_END:
		# Spy-hop facing the boat, bobbing every two beats.
		out.yaw = yaw_to_boat(at)
		out.pitch = SPY_PITCH
		out.pos = Vector3(at.x, lerpf(SPY_LOW, SPY_HIGH, absf(sin(PI * b * 0.5))) + enter, at.y)
	elif b < CONGA_END:
		out.yaw = ring_yaw(theta, hull, d.dance_orca_gap) + PI
		out.pos = Vector3(at.x, ORCA_SWIM, at.y)
		out.roll = 0.15 * sin(PI * b * 0.5)
	elif b < SPIN_END:
		var u: float = fposmod(b, 1.0)
		out.yaw = yaw_to_boat(at) + PI * 0.5 * (floorf(b - CONGA_END) + u * u * (3.0 - 2.0 * u))
		out.pitch = SPY_PITCH
		out.pos = Vector3(at.x, lerpf(SPY_LOW, SPY_HIGH, _arc(u)), at.y)
	else:
		out.yaw = ring_yaw(theta, hull, d.dance_orca_gap) + PI
		out.pos = Vector3(at.x, ORCA_SWIM + enter, at.y)
		_finale(out, b, 2.4, 0.9)


## The finale for anyone: duck under, jump as high as `height`, dive away.
static func _finale(out: Pose, b: float, height: float, tilt: float) -> void:
	if b < DUCK_END:
		out.pos.y -= 0.4 * sin(PI * (b - SPIN_END))
	elif b < JUMP_END:
		var u: float = (b - DUCK_END) / (JUMP_END - DUCK_END)
		out.pos.y += height * _arc(u)
		out.pitch = (1.0 - 2.0 * u) * tilt
	else:
		out.pitch = -0.7


## The humpback: only in the finale, a huge breach across the bow.
static func _whale(out: Pose, b: float, hull: Vector2, d: WildlifeDef) -> void:
	var u: float = (b - (SPIN_END - 0.5)) / (FINALE_END - SPIN_END + 0.5)
	if u <= 0.0 or u >= 1.0:
		out.shown = false
		out.pos = Vector3(0.0, -DEEP * 5.0, -(hull.y + d.dance_whale_gap))
		return
	# Rise nose-first, twist onto its side at the top, crash down, sink away
	# (the same breach as a wild humpback's, sped up to the beat).
	var y: float
	var along: float
	if u < 0.35:
		var e: float = 1.0 - pow(1.0 - u / 0.35, 2.0)
		y = lerpf(-10.0, 4.2, e)
		out.pitch = lerpf(1.45, 1.0, e)
		along = lerpf(-2.0, 1.5, e)
	elif u < 0.62:
		var e2: float = (u - 0.35) / 0.27
		y = lerpf(4.2, 0.2, e2 * e2)
		out.pitch = lerpf(1.0, 0.15, e2)
		out.roll = lerpf(0.0, 1.75, e2)
		along = lerpf(1.5, 4.0, e2)
	else:
		var e3: float = (u - 0.62) / 0.38
		y = lerpf(0.2, -10.0, e3)
		out.pitch = lerpf(0.15, -0.35, e3)
		out.roll = 1.75
		along = lerpf(4.0, 6.0, e3)
	# Swimming across in front of the bow (to starboard).
	out.pos = Vector3(along - 2.0, y, -(hull.y + d.dance_whale_gap))
	out.yaw = -PI * 0.5
