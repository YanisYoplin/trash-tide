class_name ActCleanupBomb
extends ChatAct
## Cleanup Bomb (help, tier 2): a green eco-bomb whistles down onto the
## thickest trash nearby and bursts into a bubbly shockwave; the trash in the
## circle pops out of the water (nearest the middle first) into the Recycler.

## Seconds the shockwave takes to reach its edge.
const GROW_SECONDS: float = 0.6
## The clear gives up after this long even if pieces are left (s).
const CLEAR_MAX: float = 4.0

var _at := Vector2.ZERO
var _bomb: MeshInstance3D
var _job: ClearJob
var _boom_t: float = -1.0
var _trail_wait: float = 0.0


func begin() -> void:
	_at = ev.pick_spot(def.distance_min, def.distance_max, true)
	_bomb = ev.prop("EcoBomb", StreamModels.eco_bomb)
	_bomb.visible = true
	_place(0.0)
	AudioBus.play_at(&"bomb_whistle", Vector3(_at.x, def.height * 0.5, _at.y))


func _place(u: float) -> void:
	var sea: float = ev.sea_y(_at.x, _at.y)
	var y: float = lerpf(def.height, sea, u * u)
	var b := Basis(Vector3.UP, t * 6.0).scaled(Vector3.ONE * def.model_scale * 1.4)
	_bomb.global_transform = Transform3D(b, Vector3(_at.x, y, _at.y))


func update(delta: float) -> bool:
	t += delta
	if _boom_t < 0.0:
		var u: float = clampf(t / maxf(def.duration, 0.05), 0.0, 1.0)
		_place(u)
		show_tag(_bomb.global_position + Vector3.UP * 2.5)
		_trail_wait -= delta
		if _trail_wait <= 0.0:
			_trail_wait = 0.06
			ev.fx.puff(_bomb.global_position + Vector3.UP * 1.0, Vector3.UP * 1.5, ToonFx.Smoke.STEAM, 0.6, 0.6)
		if u >= 1.0:
			_burst()
		return false
	var since: float = t - _boom_t
	_job.reach_share = since / GROW_SECONDS
	types.clear()
	keys.clear()
	var got: int = _job.step(ev.field, mini(ev.take_budget, left()), types, keys)
	if got > 0:
		ev.take_budget -= got
		ev.pay(self, types, keys, Vector3(_at.x, 0.0, _at.y))
	return (_job.is_done() and since >= GROW_SECONDS) or since >= CLEAR_MAX or left() <= 0


func _burst() -> void:
	_boom_t = t
	_bomb.visible = false
	var r: float = def.radius * area_scale()
	var at := Vector3(_at.x, ev.sea_y(_at.x, _at.y), _at.y)
	_job = ClearJob.new(ev.field, _at, r, quota, &"chat")
	_job.reach_share = 0.0
	ev.fx.boom(at, 1.6, ToonFx.Smoke.STEAM, true)
	ev.fx.flash(at + Vector3.UP, 2.0, Color(0.7, 1.0, 0.8))
	ev.juice.pulse_ring(at, r, true)
	ev.juice.splash(at, 3.0)
	ev.ocean.add_ripple(at, 2.0)
	# Bubbles bursting all over the circle.
	for k: int in 14:
		var a: float = rng.randf() * TAU
		var d: float = sqrt(rng.randf()) * r
		var p := at + Vector3(cos(a) * d, 0.2, sin(a) * d)
		ev.fx.puff(p, Vector3.UP * rng.randf_range(2.0, 5.0), ToonFx.Smoke.STEAM, rng.randf_range(0.6, 1.3), 0.9)
	AudioBus.play_at(&"bubble_boom", at, 0.0, 2.0)


func _cleanup() -> void:
	_bomb.visible = false
