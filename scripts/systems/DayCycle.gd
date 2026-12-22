class_name DayCycle
extends Node
## Day and night (spec 14.3). Moves the sun across the sky, sets it in a golden
## sunset, brings out the stars and a glowing moon, lights a lantern on deck,
## then pinks the sky at dawn. Numbers: res://data/day_cycle.tres.
##
## It changes: the sun light (by night it is the moonlight), the sky and cloud
## colors, the haze, the cool shadow tint, how bright unlit effects are, and the
## sea-glow. Settings > Graphics > "Time of day" can hold one time forever.
##
## The colors change slowly, so they repaint about twice a second; the light's
## direction is aimed every frame (around sunset it swings over to the moon, and
## stepping it would make the shadows jump).

## Seconds between repaints (the sun moves less than a pixel in that time).
const REPAINT_SECONDS: float = 0.5
## Fixed times for the "Always ..." settings (shares of the day).
const NOON: float = DayMath.NOON
const GLASS_SHADER: Shader = preload("res://shaders/lantern_glass.gdshader")
## Lantern frame colors (dark brass and a rope-brown hook).
const BRASS := Color("7a5a2e")
const BRASS_DARK := Color("4b3520")

var def: DayCycleDef
## Where we are in the day: 0 = sunrise, 1 = the next sunrise.
var time_of_day: float = 0.0
## Dev tools: hold this time (>= 0) whatever the setting says.
var hold_at: float = -1.0

## A show (the ending) moves the clock by itself: from, to, seconds, how far.
var _show_on: bool = false
var _show_from: float = 0.0
var _show_to: float = 0.0
var _show_seconds: float = 1.0
var _show_clock: float = 0.0

var _sun: DirectionalLight3D
var _env: Environment
var _sky: SkyDome
var _boat: Boat
var _day: DayLook
var _dawn: DayLook
var _sunset: DayLook
var _night: DayLook
var _look := DayLook.new()
var _lantern: OmniLight3D
## The little lantern hung under the masthead (frame + glowing glass).
var _lamp: Node3D
var _glass_material: ShaderMaterial
var _repaint_in: float = 0.0
var _painted_at: float = -1.0
var _aimed_at: float = -1.0


func setup(day_def: DayCycleDef, world_look: WorldLook, sun: DirectionalLight3D, env: Environment,
		sky: SkyDome, boat: Boat) -> void:
	def = day_def
	_sun = sun
	_env = env
	_sky = sky
	_boat = boat
	_day = DayLook.from_world_look(world_look)
	_dawn = def.dawn if def.dawn != null else DayCycleDef.default_dawn()
	_sunset = def.sunset if def.sunset != null else DayCycleDef.default_sunset()
	_night = def.night if def.night != null else DayCycleDef.default_night()
	time_of_day = def.start_at
	_lantern = OmniLight3D.new()
	_lantern.name = "DeckLantern"
	_lantern.light_color = def.lantern_color
	_lantern.shadow_enabled = false
	_lantern.omni_attenuation = 1.4
	_lantern.visible = false
	_boat.add_child(_lantern)
	_build_lamp()
	_place_lantern(_boat.boat_def)
	EventBus.boat_changed.connect(_place_lantern)
	EventBus.settings_changed.connect(_on_settings_changed)
	repaint()


## The time of day the world shows right now (a held time, or the clock).
func shown_time() -> float:
	if hold_at >= 0.0:
		return hold_at
	if _show_on:
		var u: float = clampf(_show_clock / _show_seconds, 0.0, 1.0)
		return fposmod(lerpf(_show_from, _show_to, u * u * (3.0 - 2.0 * u)), 1.0)
	match Settings.time_of_day:
		Settings.TimeOfDay.DAY:
			return NOON
		Settings.TimeOfDay.SUNSET:
			return def.sunset_at - 0.012
		Settings.TimeOfDay.NIGHT:
			return lerpf(def.night_from, def.night_until, 0.4)
	return time_of_day


## The ending: the sky glides on to time `t` in `seconds` and stays there
## until end_show(), whatever the Time of day setting says.
func show_time(t: float, seconds: float) -> void:
	_show_from = shown_time()
	_show_to = t if t >= _show_from else t + 1.0
	_show_seconds = maxf(seconds, 0.1)
	_show_clock = 0.0
	_show_on = true


## Back to the normal clock, which carries on from here.
func end_show() -> void:
	if not _show_on:
		return
	time_of_day = shown_time()
	_show_on = false


## 0 by day, 1 at full night (other systems may dim or glow with it).
func night_amount() -> float:
	return _look.lanterns


func _process(delta: float) -> void:
	if def == null:
		return
	if Settings.time_of_day == Settings.TimeOfDay.CYCLE and hold_at < 0.0:
		time_of_day = fposmod(time_of_day + delta / maxf(def.cycle_minutes * 60.0, 1.0), 1.0)
	if _show_on and _show_clock < _show_seconds:
		_show_clock += delta
		_repaint_in = 0.0
	_repaint_in -= delta
	if _repaint_in <= 0.0:
		repaint()
	else:
		_aim_light(shown_time())


## Paints the world for the shown time of day (call after changing the time).
func repaint() -> void:
	_repaint_in = REPAINT_SECONDS
	var t: float = shown_time()
	if is_equal_approx(t, _painted_at):
		return
	_painted_at = t
	DayMath.look_at(def, _day, _dawn, _sunset, _night, t, _look)
	var sun_dir: Vector3 = DayMath.sun_direction(def, t)
	var moon_dir: Vector3 = DayMath.moon_direction(def, t)
	_aim_light(t)
	_sun.light_color = _look.light_color
	_sun.light_energy = _look.light_energy
	RenderingServer.global_shader_parameter_set(&"toon_shadow_tint", _linear3(_look.toon_shadow_tint))
	RenderingServer.global_shader_parameter_set(&"fx_unlit_tint", _linear3(_look.unlit_tint))
	RenderingServer.global_shader_parameter_set(&"sea_glow_boost", _look.sea_glow_boost)
	RenderingServer.global_shader_parameter_set(&"sea_tint", _linear3(_look.sea_tint))
	_env.fog_light_color = _look.fog_color
	_sky.apply_look(_look, sun_dir, moon_dir)
	_lantern.light_energy = def.lantern_energy * _look.lanterns
	_lantern.visible = _look.lanterns > 0.02
	_glass_material.set_shader_parameter(&"glow", _look.lanterns)


## Points the sun light (the moon's at night) for time `t`.
func _aim_light(t: float) -> void:
	if is_equal_approx(t, _aimed_at):
		return
	_aimed_at = t
	var light_to: Vector3 = DayMath.light_direction(def, t)
	var up: Vector3 = Vector3.UP if absf(light_to.y) < 0.99 else Vector3.FORWARD
	_sun.basis = Basis.looking_at(-light_to, up)
	RenderingServer.global_shader_parameter_set(&"sun_dir", light_to)


func _place_lantern(boat_def: BoatDef) -> void:
	var map: DeckMap = BoatModels.deck_map(boat_def.model_builder)
	_lantern.position = map.center + Vector3.UP * def.lantern_height
	_lantern.omni_range = boat_def.hull_half_length * 2.0 * def.lantern_range_scale + 2.0
	# The lamp hangs a little below the masthead, on a short arm to the side.
	var s: float = sqrt(maxf(boat_def.hull_half_length / 1.7, 1.0))
	_lamp.scale = Vector3.ONE * s
	_lamp.position = _boat.mast_top() + Vector3(0.14 * s, -0.45 * s, 0.0)


## A small storybook lantern: a cap, four corner posts, glowing glass, a base
## and a hook. Built once, at the dinghy's size (`lantern_size` tall).
func _build_lamp() -> void:
	var h: float = def.lantern_size
	var w: float = h * 0.62
	var frame := MeshKit.new()
	frame.frustum(Vector3(0.0, -0.06 * h, 0.0), Vector3.UP, 0.12 * h, w * 0.62, w * 0.62, 8, BRASS_DARK)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var c := Vector3(cos(a), 0.0, sin(a)) * w * 0.5
		frame.bar(c + Vector3.UP * 0.05 * h, c + Vector3.UP * 0.75 * h, 0.07 * h, BRASS)
	frame.frustum(Vector3(0.0, 0.74 * h, 0.0), Vector3.UP, 0.22 * h, w * 0.66, w * 0.12, 8, BRASS_DARK)
	frame.torus(Vector3(0.0, 1.04 * h, 0.0), Vector3.FORWARD, 0.09 * h, 0.025 * h, 10, 5, BRASS)
	frame.bar(Vector3(0.0, 1.1 * h, 0.0), Vector3(-0.3 * h, 1.45 * h, 0.0), 0.05 * h, BRASS_DARK)
	var glass := MeshKit.new()
	glass.frustum(Vector3(0.0, 0.06 * h, 0.0), Vector3.UP, 0.68 * h, w * 0.4, w * 0.46, 8, Color.WHITE)
	_glass_material = ShaderMaterial.new()
	_glass_material.shader = GLASS_SHADER
	_glass_material.set_shader_parameter(&"glow_color", def.lantern_color)
	_lamp = Node3D.new()
	_lamp.name = "MastheadLantern"
	var frame_mi := MeshInstance3D.new()
	frame_mi.mesh = frame.commit()
	frame_mi.material_override = ToonMaterials.toon_outlined()
	frame_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.add_child(frame_mi)
	var glass_mi := MeshInstance3D.new()
	glass_mi.mesh = glass.commit()
	glass_mi.material_override = _glass_material
	glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.add_child(glass_mi)
	_boat.add_child(_lamp)


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"graphics" and key == &"time_of_day":
		_painted_at = -1.0
		_aimed_at = -1.0
		repaint()


static func _linear3(c: Color) -> Vector3:
	var l: Color = c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)
