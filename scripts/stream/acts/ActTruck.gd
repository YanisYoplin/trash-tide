class_name ActTruck
extends ChatAct
## Garbage Truck Drop (sabotage, tier 2): a garbage truck tumbles out of the
## sky, belly-flops into the sea with a huge splash and bursts open, flinging
## a ring of trash all around, then sinks with a gurgle.

enum Step { WAIT, FALL, SINK }

## Cartoon gravity (m/s^2) and seconds to sink.
const GRAVITY: float = 30.0
const SINK_SECONDS: float = 2.6
## Pieces seen flying out of the burst.
const SHOWN: int = 70

var _truck: MeshInstance3D
var _at := Vector2.ZERO
var _step: int = Step.WAIT
var _t0: float = 0.0
var _spin := Vector3.ZERO
var _trail: float = 0.0
var _shown: int = 0
var _impact := Vector3.ZERO


func begin() -> void:
	_truck = ev.prop("GarbageTruck", StreamModels.garbage_truck)
	var home: Vector2 = ev.boat_xz()
	_at = ev.pick_spot(def.distance_min, def.distance_max, false)
	var r: float = def.radius * area_scale()
	var amount: int = quota
	var per: int = def.per_cell
	var c: Vector2 = _at
	var make := func(offset: Vector2) -> ChatEvents.Dump: return ev.dump_disc(c + offset, r, amount, per, 0.0)
	plan(make, _at - home)
	_spin = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.5), rng.randf_range(-1.0, 1.0)).normalized()


func update(delta: float) -> bool:
	t += delta
	match _step:
		Step.WAIT:
			if planned():
				_at += shift()
				_step = Step.FALL
				_t0 = t
				_truck.visible = true
				AudioBus.play_at(&"bomb_whistle", Vector3(_at.x, def.height * 0.5, _at.y), -6.0, 2.0)
		Step.FALL:
			var tt: float = t - _t0
			var sea: float = ev.sea_y(_at.x, _at.y)
			var y: float = def.height - 0.5 * GRAVITY * tt * tt
			var b := Basis(_spin, tt * 2.2).scaled(Vector3.ONE * def.model_scale)
			_truck.global_transform = Transform3D(b, Vector3(_at.x, maxf(y, sea), _at.y))
			show_tag(Vector3(_at.x, maxf(y, sea) + 5.0, _at.y))
			_trail -= delta
			if _trail <= 0.0:
				_trail = 0.05
				ev.fx.puff(Vector3(_at.x, y + 2.0, _at.y), Vector3.UP * 2.0, ToonFx.Smoke.DUST, 1.1, 0.9, 0.3, -1.0, true)
			if y <= sea:
				_burst(Vector3(_at.x, sea, _at.y))
		Step.SINK:
			var u: float = clampf((t - _t0) / SINK_SECONDS, 0.0, 1.0)
			var b := Basis(Vector3.UP, 0.6) * Basis(Vector3.RIGHT, 0.5 * u) * Basis.from_scale(Vector3.ONE * def.model_scale)
			_truck.global_transform = Transform3D(b, _impact + Vector3.DOWN * (1.5 + 5.0 * u * u))
			show_tag(_impact + Vector3.UP * 5.0)
			var show: int = maxi(SHOWN - _shown, 0)
			var before: int = pending_falls
			ev.land(self, dump, INF, _impact + Vector3.UP * 2.0, show)
			_shown += pending_falls - before
			if u >= 0.3 and rng.randf() < delta * 6.0:
				ev.fx.puff(_impact + Vector3(rng.randf_range(-2.0, 2.0), 0.2, rng.randf_range(-2.0, 2.0)), Vector3.UP,
						ToonFx.Smoke.STEAM, 0.5, 0.6)
			return u >= 1.0 and dump.done()
	return false


func _burst(at: Vector3) -> void:
	_step = Step.SINK
	_t0 = t
	_impact = at
	ev.fx.boom(at + Vector3.UP, 1.8, ToonFx.Smoke.DUST, true)
	ev.fx.flash(at + Vector3.UP * 2.0, 2.2)
	ev.juice.splash(at, 4.0)
	ev.juice.pulse_ring(at, def.radius * area_scale(), true)
	ev.ocean.add_ripple(at, 2.5)
	AudioBus.play_at(&"truck_crash", at, 0.0, 2.0)


func _cleanup() -> void:
	_truck.visible = false
