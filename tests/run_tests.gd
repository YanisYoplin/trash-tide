extends SceneTree
## Automated checks. Run from the project folder:
##   godot --headless --path . --script res://tests/run_tests.gd
## Prints PASS/FAIL per check and exits with code 1 if anything failed.

const PRESET_IDS: Array[StringName] = [&"potato", &"low", &"medium", &"high", &"ultra"]

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	# The autoloads (Settings, EventBus...) join the tree after this call, so the
	# tests run on the first frame.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	print("Trash Tide tests")
	_test_data_resources()
	_test_wave_math()
	_test_settings_round_trip()
	_test_input_actions()
	print("\n%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  PASS  " + what)
	else:
		_failed += 1
		printerr("  FAIL  " + what)


# -----------------------------------------------------------------------------

func _test_data_resources() -> void:
	print("\n[data]")
	var orders: Dictionary[int, bool] = {}
	for id: StringName in PRESET_IDS:
		var p := load("res://data/quality_presets/%s.tres" % id) as QualityPreset
		_check(p != null, "preset %s loads" % id)
		if p == null:
			continue
		_check(p.preset_id == id, "preset %s has the matching id" % id)
		_check(p.render_scale >= 0.5 and p.render_scale <= 1.0, "preset %s render scale in 0.5..1" % id)
		_check(p.trash_instance_budget > 0, "preset %s has a trash budget" % id)
		orders[p.sort_order] = true
	_check(orders.size() == PRESET_IDS.size(), "presets have unique sort orders")

	var ocean := load("res://data/ocean.tres") as OceanDef
	_check(ocean != null, "ocean.tres loads")
	if ocean != null:
		_check(ocean.waves.size() == OceanDef.MAX_WAVES, "ocean has %d waves" % OceanDef.MAX_WAVES)
		var steep_sum: float = 0.0
		for w: WaveDef in ocean.waves:
			steep_sum += w.steepness
			_check(w.wavelength > 0.0 and w.amplitude >= 0.0, "wave %.1f m is sane" % w.wavelength)
		# Gerstner waves fold over into loops if their combined steepness gets too high.
		_check(steep_sum / float(ocean.waves.size()) < 1.0, "average wave steepness < 1 (no loops)")
		_check(ocean.foam_fade_start < ocean.foam_fade_end, "foam fades out with distance")

	var look := load("res://data/world_look.tres") as WorldLook
	_check(look != null, "world_look.tres loads")
	if look != null:
		_check(look.fog_begin < look.fog_end, "fog begins before it ends")
		_check(look.cloud_radius_min < look.cloud_radius_max, "cloud ring min < max")

	var rig := load("res://data/camera_rig.tres") as CameraRigDef
	_check(rig != null, "camera_rig.tres loads")
	if rig != null:
		_check(rig.distance_min <= rig.distance_default and rig.distance_default <= rig.distance_max,
				"camera zoom default sits between min and max")
		_check(rig.pitch_min <= rig.pitch_default and rig.pitch_default <= rig.pitch_max,
				"camera pitch default sits between min and max")

	var boat := load("res://data/boats/leaky_dinghy.tres") as BoatDef
	_check(boat != null, "leaky_dinghy.tres loads")
	if boat != null:
		_check(boat.waterline_half_width <= boat.hull_half_width, "waterline is inside the hull")
		_check(BoatModels.build(boat.model_builder).get_surface_count() > 0, "dinghy model builds")


func _test_wave_math() -> void:
	print("\n[waves]")
	var ocean := load("res://data/ocean.tres") as OceanDef
	if ocean == null:
		_check(false, "ocean.tres needed for wave tests")
		return
	WaveMath.configure(ocean)
	var amp: float = WaveMath.total_amplitude()
	_check(amp > 0.0, "total wave amplitude > 0")

	# Heights stay within the possible range, even after a very long session.
	var in_range: bool = true
	for t: float in [0.0, 13.7, 3600.0, 360000.0, 3.6e7]:
		for i: int in 25:
			var h: float = WaveMath.height_at(float(i) * 7.3 - 80.0, float(i) * -4.1 + 30.0, t)
			if is_nan(h) or absf(h) > amp + 0.001:
				in_range = false
	_check(in_range, "heights stay within +/- total amplitude (up to 10,000 hours)")

	# The surface moves smoothly in time (no pops when the boat samples it).
	var max_step: float = 0.0
	var t0: float = 1000.0
	var dt: float = 1.0 / 60.0
	for i: int in 600:
		var a: float = WaveMath.height_at(3.0, -2.0, t0 + float(i) * dt)
		var b: float = WaveMath.height_at(3.0, -2.0, t0 + float(i + 1) * dt)
		max_step = maxf(max_step, absf(b - a))
	_check(max_step < 0.05, "height changes smoothly per 60 Hz tick (max %.4f m)" % max_step)

	# ...and smoothly in space.
	var max_dx: float = 0.0
	for i: int in 400:
		var x: float = float(i) * 0.05
		max_dx = maxf(max_dx, absf(WaveMath.height_at(x + 0.05, 1.0, 20.0) - WaveMath.height_at(x, 1.0, 20.0)))
	_check(max_dx < 0.05, "height changes smoothly every 5 cm (max %.4f m)" % max_dx)

	# height_at finds the displaced surface: pushing the found calm-water point
	# through displacement() lands back on (x, z).
	var x0: float = 12.5
	var z0: float = -7.25
	var t1: float = 42.0
	var px: float = x0
	var pz: float = z0
	for _i: int in 8:
		var d: Vector3 = WaveMath.displacement(px, pz, t1)
		px = x0 - d.x
		pz = z0 - d.z
	var exact: float = WaveMath.displacement(px, pz, t1).y
	_check(absf(exact - WaveMath.height_at(x0, z0, t1)) < 0.01,
			"quick height lookup matches the exact surface within 1 cm")


func _test_settings_round_trip() -> void:
	print("\n[settings]")
	var settings_node: Node = root.get_node_or_null(^"Settings")
	_check(settings_node != null, "Settings autoload is running")
	if settings_node == null:
		return
	var settings_script := settings_node.get_script() as GDScript
	var a: Node = settings_script.new()
	a.set(&"vsync", 3)
	a.set(&"fps_cap", 165)
	a.set(&"render_scale", 0.75)
	a.set(&"resolution", Vector2i(1280, 720))
	a.set(&"preset_id", &"ultra")
	a.set(&"vignette", false)
	var path: String = OS.get_user_data_dir().path_join("test_settings.cfg")
	_check(a.call(&"save_to", path) == OK, "settings save to a file")
	var b: Node = settings_script.new()
	_check(b.call(&"load_from", path) == true, "settings load back")
	_check(b.get(&"vsync") == 3 and b.get(&"fps_cap") == 165, "vsync + fps cap survive")
	_check(is_equal_approx(b.get(&"render_scale"), 0.75), "render scale survives")
	_check(b.get(&"resolution") == Vector2i(1280, 720), "resolution survives")
	_check(b.get(&"preset_id") == &"ultra" and b.get(&"vignette") == false, "preset + vignette survive")

	# A broken file must never crash or poison the settings.
	var junk := ConfigFile.new()
	junk.set_value("display", "fps_cap", "lots")
	junk.set_value("display", "render_scale", 99.0)
	junk.save(path)
	var c: Node = settings_script.new()
	c.call(&"load_from", path)
	_check(c.get(&"fps_cap") == 0 or c.get(&"fps_cap") is int, "wrong-type values are ignored")
	_check(c.get(&"render_scale") <= 1.0, "out-of-range values are clamped")
	DirAccess.remove_absolute(path)
	a.free()
	b.free()
	c.free()


func _test_input_actions() -> void:
	print("\n[input]")
	InputDefaults.register_defaults()
	var missing: Array[StringName] = []
	for action: StringName in InputDefaults.all_actions():
		if not InputMap.has_action(action) or InputMap.action_get_events(action).is_empty():
			missing.append(action)
	_check(missing.is_empty(), "every control is bound (%d actions)%s" % [
			InputDefaults.all_actions().size(), "" if missing.is_empty() else " missing: " + str(missing)])
	for needed: StringName in [&"sail_forward", &"grab", &"deposit", &"camera_orbit", &"pause",
			&"toggle_debug", &"toggle_fullscreen"]:
		_check(InputMap.has_action(needed), "action %s exists" % needed)
