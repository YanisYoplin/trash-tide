class_name DayMath
extends RefCounted
## Day/night math with no side effects (the tests use it): which look the
## world has at a time of day, and where the sun, the moon and the light are.
## Times are shares of a whole day: 0 = sunrise, `sunset_at` = sunset, 1 = the
## next sunrise.

## The time used for "Always day" (a share of the day: sun high in the sky).
const NOON: float = 0.31


## Blends dawn / day / sunset / night for time `t` (0..1) into `into`.
static func look_at(def: DayCycleDef, day: DayLook, dawn: DayLook, sunset: DayLook,
		night: DayLook, t: float, into: DayLook) -> void:
	var tt: float = fposmod(t, 1.0)
	# The keys around the clock: (time, look).
	if tt < def.day_from:
		DayLook.mix_looks(dawn, day, _ease(tt / maxf(def.day_from, 1e-4)), into)
	elif tt < def.day_until:
		DayLook.mix_looks(day, day, 0.0, into)
	elif tt < def.sunset_at:
		DayLook.mix_looks(day, sunset, _ease((tt - def.day_until) / maxf(def.sunset_at - def.day_until, 1e-4)), into)
	elif tt < def.night_from:
		DayLook.mix_looks(sunset, night, _ease((tt - def.sunset_at) / maxf(def.night_from - def.sunset_at, 1e-4)), into)
	elif tt < def.night_until:
		DayLook.mix_looks(night, night, 0.0, into)
	else:
		DayLook.mix_looks(night, dawn, _ease((tt - def.night_until) / maxf(1.0 - def.night_until, 1e-4)), into)


## Height of the sun above the horizon (degrees; below zero at night).
static func sun_elevation(def: DayCycleDef, t: float) -> float:
	var tt: float = fposmod(t, 1.0)
	if tt <= def.sunset_at:
		return def.sun_noon_elevation_deg * sin(PI * tt / maxf(def.sunset_at, 1e-4))
	return -30.0 * sin(PI * (tt - def.sunset_at) / maxf(1.0 - def.sunset_at, 1e-4))


static func sun_azimuth(def: DayCycleDef, t: float) -> float:
	var tt: float = fposmod(t, 1.0)
	if tt <= def.sunset_at:
		return lerpf(def.sun_rise_azimuth_deg, def.sun_set_azimuth_deg, tt / maxf(def.sunset_at, 1e-4))
	# Round the far side of the world, back to where it rises.
	return lerpf(def.sun_set_azimuth_deg, def.sun_rise_azimuth_deg + 360.0,
			(tt - def.sunset_at) / maxf(1.0 - def.sunset_at, 1e-4))


## The moon is up from sunset to sunrise.
static func moon_elevation(def: DayCycleDef, t: float) -> float:
	var tt: float = fposmod(t, 1.0)
	if tt >= def.sunset_at:
		return def.moon_top_elevation_deg * sin(PI * (tt - def.sunset_at) / maxf(1.0 - def.sunset_at, 1e-4))
	return -30.0 * sin(PI * tt / maxf(def.sunset_at, 1e-4))


static func moon_azimuth(def: DayCycleDef, t: float) -> float:
	var tt: float = fposmod(t, 1.0)
	if tt >= def.sunset_at:
		return lerpf(def.moon_rise_azimuth_deg, def.moon_set_azimuth_deg,
				(tt - def.sunset_at) / maxf(1.0 - def.sunset_at, 1e-4))
	return lerpf(def.moon_set_azimuth_deg, def.moon_rise_azimuth_deg + 360.0, tt / maxf(def.sunset_at, 1e-4))


## Direction TOWARD something at this height and compass direction (degrees).
static func direction(elevation_deg: float, azimuth_deg: float) -> Vector3:
	var el: float = deg_to_rad(elevation_deg)
	var az: float = deg_to_rad(azimuth_deg)
	return Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))


static func sun_direction(def: DayCycleDef, t: float) -> Vector3:
	return direction(sun_elevation(def, t), sun_azimuth(def, t))


static func moon_direction(def: DayCycleDef, t: float) -> Vector3:
	return direction(moon_elevation(def, t), moon_azimuth(def, t))


## How much the light comes from the moon (0 = the sun, 1 = the moon). The
## switch happens smoothly around sunset and around sunrise.
static func moon_share(def: DayCycleDef, t: float) -> float:
	var tt: float = fposmod(t, 1.0)
	if tt < def.sunset_at * 0.5:
		tt += 1.0
	var w: float = def.light_swap_share * 0.5
	var after_sunset: float = smoothstep(def.sunset_at - w, def.sunset_at + w, tt)
	var before_sunrise: float = 1.0 - smoothstep(1.0 - w, 1.0 + w, tt)
	return minf(after_sunset, before_sunrise)


## Direction TOWARD the light that lights the world (the sun by day, the moon
## by night), never lower than `light_min_elevation_deg`.
static func light_direction(def: DayCycleDef, t: float) -> Vector3:
	var low: float = def.light_min_elevation_deg
	var sun: Vector3 = direction(maxf(sun_elevation(def, t), low), sun_azimuth(def, t))
	var moon: Vector3 = direction(maxf(moon_elevation(def, t), low), moon_azimuth(def, t))
	var k: float = moon_share(def, t)
	if k <= 0.0:
		return sun
	if k >= 1.0:
		return moon
	return sun.slerp(moon, k).normalized()


static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))
