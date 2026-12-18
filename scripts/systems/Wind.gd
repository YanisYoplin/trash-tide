class_name Wind
extends RefCounted
## The wind: one breeze for the whole ocean (spec section 14.3).
##
## It slowly swings back and forth and gusts now and then. Sails, the masthead
## pennant, clouds and the boat's speed all read it from here. Everything is
## a plain function of time, so the 60 Hz simulation and the picture drawn
## every frame always agree on the wind (no hidden state to drift apart).
##
## Directions are unit vectors on the sea (world X, world Z) pointing the way
## the wind blows TOWARD.

var def: WindDef


func _init(wind_def: WindDef) -> void:
	def = wind_def if wind_def != null else WindDef.new()


## Which way the wind blows at time t (seconds of the wave clock).
func direction_at(t: float) -> Vector2:
	var p: float = TAU / def.wander_period
	# Two slow waves at odd periods: the swing never repeats in an obvious way.
	var wander: float = sin(t * p) * 0.65 + sin(t * p * 2.71 + 1.3) * 0.35
	var ang: float = deg_to_rad(def.direction_deg + def.wander_deg * wander)
	return Vector2(sin(ang), -cos(ang))


## How hard it blows at time t (0 = calm, 1 = breeze, more during gusts).
func strength_at(t: float) -> float:
	var p: float = TAU / def.gust_period
	var g: float = sin(t * p) * 0.6 + sin(t * p * 2.33 + 2.1) * 0.4
	# Only the tops of the wave count as gusts; the rest is the steady breeze.
	return def.strength * (1.0 + def.gust_amount * maxf(g, 0.0))


## The wind's velocity (m/s, world X/Z) at time t.
func velocity_at(t: float) -> Vector2:
	return direction_at(t) * strength_at(t) * def.speed_ms


## Angle (degrees) between a boat's bow and where the wind comes FROM:
## 0 = sailing straight into it, 90 = wind from the side, 180 = from behind.
static func angle_off_bow(heading: float, toward: Vector2) -> float:
	var fwd := Vector2(-sin(heading), -cos(heading))
	return rad_to_deg(acos(clampf(-fwd.dot(toward.normalized()), -1.0, 1.0)))


## Share of its top speed a boat facing `heading` sails at, time t.
func speed_factor(heading: float, t: float) -> float:
	var off: float = angle_off_bow(heading, direction_at(t))
	if off < 90.0:
		return lerpf(def.upwind_speed, def.beam_speed, off / 90.0)
	return lerpf(def.beam_speed, def.downwind_speed, (off - 90.0) / 90.0)


## Tells every shader about the wind (sails billow, the pennant flutters).
func push_shader_globals(t: float) -> void:
	var d: Vector2 = direction_at(t)
	RenderingServer.global_shader_parameter_set(&"wind", Vector4(d.x, d.y, strength_at(t), 0.0))
