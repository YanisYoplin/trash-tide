class_name ActBalloon
extends ChatAct
## New followers and stream likes (ChatSocial). A balloon floats down with a
## sack of trash hanging from it (a gold star for a follower, a pink heart
## for likes), pops, and the trash rains onto the water below. The follower's
## name, or "142 likes!", floats over it.

enum Step { WAIT, SINK, RAIN }

## It pops at this share of the height it starts at.
const POP_SHARE: float = 0.6
## Swings per second, and how far it tips (radians).
const SWING_SPEED: float = 2.4
const SWING: float = 0.16
## Pieces seen falling (the rest just appear on the water).
const SHOWN: int = 45
## How much of `per_cell` a dump_disc fills on average (thinner at the edge).
const FILL: float = 0.75

var _balloon: MeshInstance3D
var _at := Vector2.ZERO
var _step: int = Step.WAIT
var _t0: float = 0.0
var _shown: int = 0
var _pop := Vector3.ZERO
var _size: float = 1.0


func setup(events: ChatEvents, event: Dictionary, d: StreamEventDef) -> void:
	super(events, event, d)
	# The streamer chose the exact number of pieces: no skills, no merging.
	quota = maxi(int(e.get("pieces", d.pieces)), 1)
	var n: int = int(e.get("amount", 1))
	if e["social"] == ChatSocial.LIKE:
		who = "%s like%s!" % [Economy.group_digits(n), "" if n == 1 else "s"]
		color = ev.def.like_color
	else:
		color = ev.def.follow_color
		if n > 1:
			who = "%s new followers!" % Economy.group_digits(n)


func begin() -> void:
	var star: bool = e["social"] == ChatSocial.FOLLOW
	_balloon = ev.prop("FollowBalloon" if star else "LikeBalloon",
			StreamModels.star_balloon if star else StreamModels.heart_balloon)
	# Just wide enough for its pieces; a bigger pile gets a bigger balloon.
	var r: float = minf(sqrt(float(quota) / (float(def.per_cell) * FILL * PI)) + 1.0, def.radius)
	_size = def.model_scale * lerpf(1.0, 1.8, clampf(r / def.radius, 0.0, 1.0))
	_at = ev.pick_spot(def.distance_min + r, def.distance_max + r, false)
	# A huge pile gets thicker once it can't get any wider.
	var per: int = maxi(def.per_cell, ceili(float(quota) / (PI * r * r * FILL)))
	var amount: int = quota
	var c: Vector2 = _at
	var make := func(offset: Vector2) -> ChatEvents.Dump: return ev.dump_disc(c + offset, r, amount, per, 0.0)
	plan(make, _at - ev.boat_xz())


func update(delta: float) -> bool:
	t += delta
	match _step:
		Step.WAIT:
			if planned():
				_at += shift()
				_step = Step.SINK
				_t0 = t
				_balloon.visible = true
				_place(0.0)
		Step.SINK:
			var u: float = clampf((t - _t0) / maxf(def.duration, 0.1), 0.0, 1.0)
			_place(u)
			if u >= 1.0:
				_burst()
		Step.RAIN:
			show_tag(_pop + Vector3.UP * (1.0 + (t - _t0)))
			var before: int = pending_falls
			ev.land(self, dump, INF, _pop, maxi(SHOWN - _shown, 0))
			_shown += pending_falls - before
			# The name stays up long enough to read.
			return t - _t0 >= def.duration and dump.done()
	return false


func _place(u: float) -> void:
	var y: float = ev.sea_y(_at.x, _at.y) + def.height * lerpf(1.0, POP_SHARE, u * u * (3.0 - 2.0 * u))
	var swing: float = sin((t - _t0) * SWING_SPEED) * SWING
	# It faces your boat, so you can see what shape it is.
	var b: Basis = ChatAct.facing(ev.boat_xz() - _at, _size * minf(u * 8.0 + 0.1, 1.0)) * Basis(Vector3.BACK, swing)
	_pop = Vector3(_at.x, y, _at.y)
	_balloon.global_transform = Transform3D(b, _pop)
	show_tag(_pop + Vector3.UP * 1.6 * _size)


func _burst() -> void:
	_step = Step.RAIN
	_t0 = t
	_balloon.visible = false
	ev.fx.flash(_pop, 1.2 * _size, color.lightened(0.4))
	for k: int in 5:
		var a: float = TAU * float(k) / 5.0
		ev.fx.puff(_pop, Vector3(cos(a), 0.4, sin(a)) * 3.0, ToonFx.Smoke.STEAM, 0.6 * _size, 0.6)
	AudioBus.play_at(&"confetti_pop", _pop, -3.0, 3.0)


func _cleanup() -> void:
	_balloon.visible = false
