extends SceneTree
## Automated checks. Run from the project folder:
##   godot --headless --path . --script res://tests/run_tests.gd
## Prints PASS/FAIL per check and exits with code 1 if anything failed.
##
## To finish sooner, run it as several programs at once, each doing its share:
##   ... --script res://tests/run_tests.gd -- --part=1/4      (then 2/4, 3/4, 4/4)
## or only the tests with a word in their name:  -- --only=audio,shop

const PRESET_IDS: Array[StringName] = [&"potato", &"low", &"medium", &"high", &"ultra"]

## A test that takes longer than this says so (milliseconds)...
const SLOW_MS: int = 1500
## ...and the slowest are listed here, so --part can share them out fairly.
const SLOWEST: Array[String] = ["_test_ploughing", "_test_audio", "_test_deck_walking", "_test_autopilot", "_test_trash_field"]

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	# The autoloads (Settings, EventBus...) join the tree after this call, so the
	# tests run on the first frame.
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	print("Trash Tide tests")
	var tests: Array[Callable] = [
		_test_data_resources,
		_test_wave_math,
		_test_settings_round_trip,
		_test_input_actions,
		_test_trash_data,
		_test_trash_field,
		_test_trash_renderer,
		_test_economy,
		_test_live_rates,
		_test_hold_and_recycler,
		_test_look_math,
		_test_first_person_data,
		_test_first_person_play,
		_test_wind,
		_test_hull_shape,
		_test_sailing,
		_test_shop_data,
		_test_progress,
		_test_combo,
		_test_tools,
		_test_buy_flow,
		_test_boat_models,
		_test_skill_data,
		_test_skill_tree,
		_test_milestones,
		_test_time_scale,
		_test_perk_effects,
		_test_wildlife_and_deckhand,
		_test_big_clears,
		_test_late_game_data,
		_test_late_game_progress,
		_test_recycler_bulk,
		_test_every_tool_pays,
		_test_deck_walking,
		_test_ploughing,
		_test_autopilot,
		_test_level_caps,
		_test_charges_and_cranes,
		_test_win_dance,
		_test_day_cycle,
		_test_audio,
		_test_stream_data,
		_test_chat_names,
		_test_chat_rules,
		_test_free_chat_commands,
		_test_stream_queue,
		_test_never_trapped,
		_test_stream_adapters,
		_test_chat_platforms,
		_test_save_codec,
		_test_field_save,
		_test_offline_and_new_ocean,
		_test_credits,
		_test_rebinding,
		_test_speed_test,
		_test_fireworks,
	]
	for test: Callable in _share_of(tests):
		var before: int = Time.get_ticks_msec()
		test.call()
		var took: int = Time.get_ticks_msec() - before
		if took > SLOW_MS:
			print("  (%s took %.1f s)" % [test.get_method(), float(took) / 1000.0])
	print("\n%d passed, %d failed" % [_passed, _failed])
	# Hush the sounds the tests started and let the mixer put them away first.
	var bus: Node = get_root().get_node(^"AudioBus")
	bus.process_mode = Node.PROCESS_MODE_DISABLED
	bus.call(&"_exit_tree")
	await create_timer(0.3).timeout
	quit(1 if _failed > 0 else 0)


## The tests this run should do: all of them, or what --part / --only ask for.
func _share_of(tests: Array[Callable]) -> Array[Callable]:
	var out: Array[Callable] = tests
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			var words: PackedStringArray = arg.substr(7).split(",", false)
			out = tests.filter(func(test: Callable) -> bool:
				for word: String in words:
					if test.get_method().contains(word):
						return true
				return false)
		elif arg.begins_with("--part="):
			var part: int = arg.substr(7).get_slice("/", 0).to_int()
			var parts: int = maxi(arg.get_slice("/", 1).to_int(), 1)
			# The slow ones are dealt out first, one to each part, then the rest.
			var order: Array[Callable] = []
			for slow: String in SLOWEST:
				for test: Callable in tests:
					if test.get_method() == slow:
						order.append(test)
			for test: Callable in tests:
				if not order.has(test):
					order.append(test)
			var mine: Array[Callable] = []
			for i: int in order.size():
				if i % parts == part - 1:
					mine.append(order[i])
			out = tests.filter(func(test: Callable) -> bool: return mine.has(test)) # in the usual order
	return out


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
		_check(BoatModels.build(boat.model_builder).hull.get_surface_count() > 0, "dinghy model builds")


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
	a.set(&"mouse_sensitivity", 1.7)
	a.set(&"invert_mouse_y", true)
	a.set(&"field_of_view", 90.0)
	a.set(&"camera_sway", 0.25)
	_check(a.get(&"free_chat_commands") == false, "free commands are opt-in for new streamers")
	a.set(&"free_chat_commands", true)
	a.set(&"twitch_on", true)
	a.set(&"twitch_channel", "test_channel")
	var path: String = OS.get_user_data_dir().path_join("test_settings.cfg")
	_check(a.call(&"save_to", path) == OK, "settings save to a file")
	var b: Node = settings_script.new()
	_check(b.call(&"load_from", path) == true, "settings load back")
	_check(b.get(&"vsync") == 3 and b.get(&"fps_cap") == 165, "vsync + fps cap survive")
	_check(is_equal_approx(b.get(&"render_scale"), 0.75), "render scale survives")
	_check(b.get(&"resolution") == Vector2i(1280, 720), "resolution survives")
	_check(b.get(&"preset_id") == &"ultra" and b.get(&"vignette") == false, "preset + vignette survive")
	_check(is_equal_approx(b.get(&"mouse_sensitivity"), 1.7) and b.get(&"invert_mouse_y") == true
			and is_equal_approx(b.get(&"field_of_view"), 90.0) and is_equal_approx(b.get(&"camera_sway"), 0.25),
			"first-person settings survive (mouse speed, invert, field of view, sway)")

	var capture_settings: Node = settings_script.new()
	_check(capture_settings.call(&"load_from", path, false) == true and capture_settings.get(&"fps_cap") == 165
			and not capture_settings.call(&"any_chat_on") and capture_settings.get(&"twitch_channel") == ""
			and b.get(&"twitch_on") == true, "captures load graphics without a saved live chat; normal play keeps it")
	_check(b.get(&"free_chat_commands") == true and capture_settings.get(&"free_chat_commands") == false,
			"explicit F2 opt-in survives restart but is ignored by captures")
	var legacy := ConfigFile.new()
	legacy.set_value("stream", "chat_commands", true)
	legacy.set_value("stream", "command_cooldown", 10.0)
	legacy.save(path)
	_check(capture_settings.call(&"load_from", path) and not capture_settings.get(&"free_chat_commands")
			and capture_settings.get(&"command_cooldown") == 10.0,
			"legacy auto-enabled commands require opt-in without losing cooldowns")
	capture_settings.free()

	# A broken file must never crash or poison the settings.
	var junk := ConfigFile.new()
	junk.set_value("display", "fps_cap", "lots")
	junk.set_value("display", "render_scale", 99.0)
	junk.set_value("gameplay", "field_of_view", 300.0)
	junk.save(path)
	var c: Node = settings_script.new()
	c.call(&"load_from", path)
	_check(c.get(&"fps_cap") == 0 or c.get(&"fps_cap") is int, "wrong-type values are ignored")
	_check(c.get(&"render_scale") <= 1.0 and c.get(&"field_of_view") <= 100.0, "out-of-range values are clamped")

	# Phase 6 graphics choices: an old settings file (no such keys) follows its
	# preset; a saved choice wins over the preset without changing the preset.
	var old := ConfigFile.new()
	old.set_value("graphics", "preset_id", &"potato")
	old.save(path)
	var d: Node = settings_script.new()
	d.call(&"load_presets")
	d.call(&"load_from", path)
	var potato := d.get(&"presets")[&"potato"] as QualityPreset
	var eff := d.call(&"effective_preset") as QualityPreset
	_check(eff.trash_instance_budget == potato.trash_instance_budget
			and is_equal_approx(eff.wildlife_multiplier, potato.wildlife_multiplier)
			and eff.small_trash_outlines == potato.small_trash_outlines and eff.foam_detail == potato.foam_detail,
			"an older settings file takes trash / wildlife / outlines / foam from its preset")
	old.set_value("graphics", "trash_budget", 25000)
	old.set_value("graphics", "wildlife_amount", 1.25)
	old.set_value("graphics", "small_trash_outlines", true)
	old.save(path)
	var e: Node = settings_script.new()
	e.call(&"load_presets")
	e.call(&"load_from", path)
	var mine := e.call(&"effective_preset") as QualityPreset
	_check(mine.trash_instance_budget == 25000 and is_equal_approx(mine.wildlife_multiplier, 1.25)
			and mine.small_trash_outlines, "the player's own trash / wildlife / outline picks are used")
	var e_potato := e.get(&"presets")[&"potato"] as QualityPreset
	_check(e_potato.trash_instance_budget == potato.trash_instance_budget and mine != e_potato,
			"picking them never changes the preset itself")
	DirAccess.remove_absolute(path)
	a.free()
	b.free()
	c.free()
	d.free()
	e.free()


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
			&"toggle_debug", &"toggle_fullscreen", &"open_skills", &"dash"]:
		_check(InputMap.has_action(needed), "action %s exists" % needed)


# -----------------------------------------------------------------------------
# Phase 1: trash, money, hold, recycler
# -----------------------------------------------------------------------------

func _test_trash_data() -> void:
	print("\n[trash data]")
	var b := load("res://data/balance.tres") as BalanceDef
	_check(b != null, "balance.tres loads")
	if b == null:
		return
	_check(b.trash_types.size() == 10, "there are 10 trash types (%d)" % b.trash_types.size())
	var ids: Dictionary[StringName, bool] = {}
	var jackpots: int = 0
	for t: TrashType in b.trash_types:
		ids[t.id] = true
		_check(t.value > 0.0 and t.rarity_weight > 0.0, "%s has a value and a rarity" % t.id)
		_check(t.scale_range.x > 0.0 and t.scale_range.x <= t.scale_range.y, "%s size range is sane" % t.id)
		_check(t.mesh_builder in TrashModels.BUILDERS, "%s has a known 3D model" % t.id)
		var mesh: ArrayMesh = TrashModels.build(t.mesh_builder)
		_check(mesh != null and mesh.get_surface_count() == 1 and mesh.surface_get_array_len(0) > 0,
				"%s model builds" % t.id)
		if t.is_jackpot:
			jackpots += 1
	_check(ids.size() == b.trash_types.size(), "trash type ids are unique")
	_check(jackpots == 1, "exactly one jackpot type (the golden duck)")
	_check(b.trash_types[0].value == 1.0, "plastic bottles are worth 1 coin (spec 4.2)")
	_check(load("res://data/feel.tres") is FeelDef, "feel.tres loads")
	_check(load("res://data/trash_look.tres") is TrashLookDef, "trash_look.tres loads")
	var hands := load("res://data/tools/bare_hands.tres") as ToolDef
	_check(hands != null and hands.pieces_per_action == 1 and hands.reach > 0.0, "bare hands: 1 piece per grab")
	_check(load("res://data/recyclers/rusty_compactor.tres") is RecyclerDef, "rusty_compactor.tres loads")
	_check(b.starting_hold_capacity == 1, "the hold starts with room for 1 piece")


func _test_trash_field() -> void:
	print("\n[trash field]")
	var b := load("res://data/balance.tres") as BalanceDef
	var ocean := load("res://data/ocean.tres") as OceanDef
	if b == null or ocean == null:
		_check(false, "balance + ocean data available")
		return
	WaveMath.configure(ocean)
	var t0: int = Time.get_ticks_msec()
	var f := TrashField.new()
	f.generate(b)
	var gen_ms: int = Time.get_ticks_msec() - t0
	_check(gen_ms < 3000, "generating the field takes under 3 s (%d ms)" % gen_ms)
	_check(f.total_trash == b.total_trash and f.remaining == b.total_trash, "exactly %s pieces" % Economy.group_digits(b.total_trash))

	# Scan everything once: totals, limits, bit masks, chunk counts.
	var sum: int = 0
	var cells: int = 0
	var over: int = 0
	var under: int = 0
	var bit_mismatch: int = 0
	var chunk_sum := PackedInt32Array()
	chunk_sum.resize(f.chunk_counts.size())
	for i: int in f.size * f.size:
		var c: int = f.count[i]
		sum += c
		chunk_sum[f.chunk_of_index(i)] += c
		if c > 0:
			cells += 1
			if c < b.min_per_cell:
				under += 1
		if c > b.max_per_cell:
			over += 1
		var bits: int = f.alive[i] & TrashField.MASK32
		var pop: int = 0
		while bits != 0:
			bits &= bits - 1
			pop += 1
		if pop != c:
			bit_mismatch += 1
	_check(sum == f.total_trash, "cell counts add up to the total (%d)" % sum)
	_check(cells == f.trash_cells, "trash cell count is right (%d)" % cells)
	_check(over == 0 and under == 0, "every cell holds between %d and %d pieces" % [b.min_per_cell, b.max_per_cell])
	_check(bit_mismatch == 0, "every cell's piece flags match its count")
	_check(chunk_sum == f.chunk_counts, "chunk totals match the cells")

	# The starting pocket is clear, and the boat's cell is navigable.
	var center: Vector2i = f.world_to_cell(0.0, 0.0)
	var pocket_clear: bool = true
	var r: int = ceili(b.start_pocket_radius)
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var cell: Vector2i = center + Vector2i(dx, dz)
			if f.cell_center(cell).length() < b.start_pocket_radius and f.pieces_at(cell) > 0:
				pocket_clear = false
	_check(pocket_clear, "the starting pocket (radius %.0f m) is clear" % b.start_pocket_radius)
	_check(f.is_navigable(center), "the spawn cell is navigable")
	_check(not f.is_navigable(Vector2i(-1, 0)), "outside the grid is not navigable")
	_check(f.percent_cleaned() == 0.0, "0%% cleaned at the start")

	# Same seed -> same ocean; another seed -> a different one.
	var f2 := TrashField.new()
	f2.generate(b)
	_check(f2.count == f.count and f2.alive == f.alive and f2.type_mix == f.type_mix, "same seed, same ocean")
	var b3: BalanceDef = b.duplicate()
	b3.field_seed = b.field_seed + 1
	var f3 := TrashField.new()
	f3.generate(b3)
	_check(f3.count != f.count and f3.total_trash == f.total_trash, "another seed, another ocean (same total)")

	# Pieces sit inside their own cell; types follow the rarity order.
	var outside: int = 0
	var hist := PackedInt32Array()
	hist.resize(f.types.size())
	for k: int in 6000:
		var ci: int = (k * 7919 + 13) % (f.size * f.size)
		var cell: Vector2i = f.cell_of_index(ci)
		for s: int in f.count[ci]:
			var p: Vector2 = f.slot_position(ci, s)
			if f.world_to_cell(p.x, p.y) != cell:
				outside += 1
			hist[f.slot_type(ci, s)] += 1
	_check(outside == 0, "every piece floats inside its own cell")
	_check(hist[0] > hist[1] and hist[1] > hist[4] and hist[4] > hist[8], "bottles > cans > crates > fridges")
	var duck: Vector2i = f.lucky_duck()
	_check(duck.x >= 0 and f.is_slot_alive(duck.x, duck.y) and f.types[f.slot_type(duck.x, duck.y)].is_jackpot,
			"a lucky golden duck floats near the start")

	# Picking with a mouse ray straight down onto a piece finds that piece.
	var target := Vector2i(-1, -1)
	for ci: int in range(f.index_of(center + Vector2i(5, 0)), f.size * f.size):
		if f.count[ci] > 0:
			for s: int in TrashField.SLOTS:
				if f.is_slot_alive(ci, s):
					target = Vector2i(ci, s)
					break
			break
	var at: Vector2 = f.slot_position(target.x, target.y)
	var d: Vector3 = WaveMath.displacement(at.x, at.y, 0.0)
	var above := Vector3(at.x + d.x, 10.0, at.y + d.z)
	# A zero-length reach line = a plain circle around `above`.
	var here := Vector4(above.x, above.z, above.x, above.z)
	var far_away := Vector4(above.x + 50.0, above.z, above.x + 50.0, above.z)
	_check(f.pick(above, Vector3.DOWN, 0.0, here, 2.0) == target, "a mouse ray onto a piece picks it")
	_check(f.pick(above, Vector3.DOWN, 0.0, far_away, 5.0) == Vector2i(-1, -1),
			"pieces out of reach can't be picked")
	_check(f.pick(above, Vector3.UP, 0.0, here, 5.0) == Vector2i(-1, -1), "looking at the sky picks nothing")

	# Removing pieces.
	var ty: int = f.slot_type(target.x, target.y)
	f.clear_dirty()
	_check(f.remove_piece(target.x, target.y) == ty, "removing a piece returns its type")
	_check(f.remaining == f.total_trash - 1 and f.removed == 1, "totals go down by one")
	_check(Economy.format_percent(f.removed, f.total_trash) == "0.0001%", "one piece = 0.0001%")
	_check(f.pending_removed.size() == 1 and f.dirty_rect.has_point(f.cell_of_index(target.x)),
			"the change is logged for the renderer")
	_check(f.remove_piece(target.x, target.y) == -1 and f.removed == 1, "a piece can't be removed twice")
	_check(f.remove_piece(-5, 0) == -1 and f.remove_piece(0, 99) == -1, "bad slots are ignored")
	var cells_before: int = f.trash_cells
	for s: int in TrashField.SLOTS:
		f.remove_piece(target.x, s)
	_check(f.count[target.x] == 0 and f.alive[target.x] == 0, "a cell can be emptied")
	_check(f.trash_cells == cells_before - 1 and f.is_navigable(f.cell_of_index(target.x)),
			"an empty cell becomes clear, navigable water")
	f.clear_dirty()
	_check(f.pending_removed.is_empty() and f.dirty_rect.size == Vector2i.ZERO, "the change log clears")


func _test_trash_renderer() -> void:
	print("\n[trash renderer]")
	var b := load("res://data/balance.tres") as BalanceDef
	var look := load("res://data/trash_look.tres") as TrashLookDef
	var feel := load("res://data/feel.tres") as FeelDef
	var preset := load("res://data/quality_presets/high.tres") as QualityPreset
	if b == null or look == null or feel == null or preset == null:
		_check(false, "renderer data available")
		return
	_check(look.detail_radius >= look.small_outline_fade.y,
			"outlines fade out before the outline-free band starts")
	var f := TrashField.new()
	f.generate(b)
	# The renderer follows a "focus" node (the boat); here it sits at the origin.
	var focus := Node3D.new()
	get_root().add_child(focus)
	var r := TrashRenderer.new()
	get_root().add_child(r)
	r.setup(f, look, feel, preset, focus)
	_check(r.stat_instances > 0 and r.stat_instances <= preset.trash_instance_budget,
			"near field fits the budget (%d of %d)" % [r.stat_instances, preset.trash_instance_budget])
	# Every chunk is in exactly the right band: detail (outlines) if close, outer if not.
	var cs_m: float = float(f.chunk_size) * f.cell_size
	var bands_ok: bool = true
	var detail_count: int = 0
	for chunk: int in r._included:
		var rect: Rect2i = f.chunk_rect(chunk)
		var x0: float = f.origin.x + float(rect.position.x) * f.cell_size
		var z0: float = f.origin.y + float(rect.position.y) * f.cell_size
		var dx: float = maxf(maxf(x0, -(x0 + cs_m)), 0.0)
		var dz: float = maxf(maxf(z0, -(z0 + cs_m)), 0.0)
		var near: bool = sqrt(dx * dx + dz * dz) < look.detail_radius
		var band: int = r._chunks[chunk].band
		if near:
			detail_count += 1
		if band != (0 if near else 1) or r._detail_chunks.has(chunk) != near:
			bands_ok = false
	_check(bands_ok, "chunks near the boat get outlines, far ones don't")
	_check(detail_count > 0 and detail_count < r._included.size(), "both bands are in use")
	var drawn: int = 0
	for mm: MultiMesh in r._mm:
		drawn += mm.instance_count
	_check(drawn == r.stat_instances, "the two bands together draw every near piece")
	# Grab one piece from a far-band chunk: the renderer must hide it there.
	var hidden: bool = false
	for chunk: int in r._included:
		var data: TrashRenderer.ChunkData = r._chunks[chunk]
		if data.band != 1:
			continue
		for ty: int in data.keys.size():
			if data.keys[ty].is_empty():
				continue
			var key: int = data.keys[ty][0]
			@warning_ignore("integer_division")
			f.remove_piece(key / TrashField.SLOTS, key % TrashField.SLOTS)
			r._process(1.0 / 60.0)
			hidden = data.keys[ty][0] == -1 and data.buffers[ty][0] == 0.0
			break
		break
	_check(hidden, "a grabbed piece in the outer band disappears")
	_test_small_budgets(r, focus)
	r.queue_free()
	focus.queue_free()


## Count actual uploaded positions inside the shader's full-size circle. A
## nonzero instance count alone used to pass even when everything faded out.
func _test_small_budgets(r: TrashRenderer, focus: Node3D) -> void:
	var f: TrashField = r.field
	for id: StringName in PRESET_IDS:
		var preset := load("res://data/quality_presets/%s.tres" % id) as QualityPreset
		r.apply_preset(preset)
		var full: float = r.stat_full_size_radius
		var sides: int = 0
		for buf: PackedFloat32Array in r._mm_bufs:
			for i: int in range(0, buf.size(), TrashRenderer.STRIDE):
				var p := Vector2(buf[i + 3], buf[i + 11])
				if buf[i + 5] > 0.0 and p.length() < full:
					sides |= 1 << (int(p.x > 0.0) + 2 * int(p.y > 0.0))
		_check(sides == 15 and r.stat_instances <= preset.trash_instance_budget,
				"%s: full-size pieces on all four sides at spawn (%d drawn, %.2f m radius)" % [
				id, r.stat_instances, r.stat_near_radius])
	# Leave a wide turning bay like New Ocean+. The first ring of pieces
	# outside it must not all shrink into the distant painted ocean.
	var potato := load("res://data/quality_presets/potato.tres") as QualityPreset
	var oceans := load("res://data/ocean_progression.tres") as OceanProgressionDef
	f.clear_nearest(Vector2.ZERO, f.remaining, oceans.starting_bay_meters)
	f.clear_dirty()
	r.apply_preset(potato)
	var closest: Vector2 = f.nearest_trash(Vector2.ZERO, r.stat_near_radius)
	_check(closest.length() < r.stat_full_size_radius, "Potato keeps full-size trash outside a wide starting bay")
	# Completely fill a different corner on High, then sail across it on Potato.
	r.apply_preset(load("res://data/quality_presets/high.tres") as QualityPreset)
	var edge: float = float(f.chunk_size) * f.cell_size
	var corner: Vector2i = f.world_to_cell(edge, edge)
	for z: int in range(corner.y - 8, corner.y + 8):
		for x: int in range(corner.x - 8, corner.x + 8):
			var cell: int = f.index_of(Vector2i(x, z))
			for slot: int in range(f.count[cell], TrashField.SLOTS):
				f.add_piece(cell, 0)
	f.clear_dirty()
	r.apply_preset(potato)
	focus.position = Vector3(edge, 0.0, edge)
	r._update_near_field(false)
	while r._has_pending:
		r._continue_pending()
	var covered: bool = true
	for dz: int in [-1, 0]:
		for dx: int in [-1, 0]:
			var cell: int = f.index_of(corner + Vector2i(dx, dz))
			var chunk: int = r._render_chunk(cell)
			var p: Vector2 = f.slot_position(cell, TrashField.SLOTS - 1)
			covered = covered and p.distance_to(r._near_center) < r.stat_full_size_radius \
					and r._included.has(chunk) and r._chunks[chunk].keys[0].has((cell + 1) * TrashField.SLOTS - 1)
	_check(covered and r.stat_instances <= potato.trash_instance_budget,
			"Potato covers a packed corner (%d drawn, %.2f m radius)" % [r.stat_instances, r.stat_near_radius])
	var target: int = f.index_of(corner)
	if not covered:
		return
	var data: TrashRenderer.ChunkData = r._chunks[r._render_chunk(target)]
	var last: int = TrashField.SLOTS - 1
	var key: int = target * TrashField.SLOTS + last
	var local: int = data.keys[0].find(key)
	r.set_hover(target, last)
	r._process(1.0 / 60.0)
	var offset: int = (data.offsets[0] + local) * TrashRenderer.STRIDE
	_check(r._mm_bufs[0][offset + 13] > 0.0, "hover lights the correct piece in a small patch")
	f.remove_piece(target, last)
	r._process(1.0 / 60.0)
	_check(data.keys[0][local] == -1 and r._mm_bufs[0][offset + 5] == 0.0, "grabs hide the highlighted piece")
	f.add_piece(target, 0)
	r._process(r.look.plough_upload_seconds)
	_check(data.keys[0].has(key) and r._hover_key == -1, "a replacement appears without inheriting hover")


func _test_economy() -> void:
	print("\n[economy]")
	var bottle := TrashType.new()
	bottle.value = 1.0
	var fridge := TrashType.new()
	fridge.value = 50.0
	var rusty := RecyclerDef.new()
	rusty.value_multiplier = 1.0
	_check(Economy.coins_for_piece(bottle, rusty.value_multiplier) == 1.0, "a bottle pays 1 coin")
	_check(Economy.coins_for_piece(fridge, rusty.value_multiplier, 2.0, 1.5) == 150.0, "value x recycler x skills x combo")
	rusty.value_multiplier = 3.0
	_check(Economy.coins_for_piece(fridge, rusty.value_multiplier) == 150.0, "recycler multiplier applies")
	_check(is_equal_approx(Economy.upgrade_cost(10.0, 1.15, 2), 13.225), "upgrade cost = base x growth^level")
	var cases: Dictionary[float, String] = {
		0.0: "0", 7.9: "7", 999.0: "999", 1234.0: "1,234", 9999.0: "9,999", 12345.0: "12.3K",
		999999.0: "999K", 4561234.0: "4.56M", 78900000000.0: "78.9B", 1.0e12: "1.00T",
	}
	for v: float in cases:
		_check(Economy.format_big(v) == cases[v], "format %s -> %s (got %s)" % [v, cases[v], Economy.format_big(v)])
	_check(Economy.group_digits(1000000) == "1,000,000" and Economy.group_digits(-4500) == "-4,500", "digit grouping")
	_check(Economy.format_percent(0, 1000000) == "0.0000%", "0.0000% at the start")
	_check(Economy.format_percent(999999, 1000000) == "99.9999%", "never rounds up to 100%")
	_check(Economy.format_percent(1000000, 1000000) == "100.0000%", "100.0000% when it's all gone")
	_check(Economy.format_percent(123456, 1000000) == "12.3456%", "4 decimal places")


func _test_live_rates() -> void:
	var feel := FeelDef.new()
	feel.rate_window_seconds = 2.0
	feel.rate_update_seconds = 0.5
	var meter := LiveRates.new(feel)
	meter.reset(300.0, 120)
	_check(not meter.tick(0.25, 300.0, 120), "live rates wait for the next sample")
	_check(meter.tick(0.25, 300.0, 121) and meter.coins_per_second == 0.0
			and meter.pieces_per_second == 2.0, "cleanup counts before the Recycler pays")
	meter.tick(0.5, 303.0, 121)
	meter.tick(0.5, 303.0, 121)
	meter.tick(0.5, 303.0, 121)
	_check(meter.coins_per_second == 1.5 and meter.pieces_per_second == 0.5,
			"live rates smooth staggered payouts and single grabs")
	meter.tick(0.5, 303.0, 121)
	_check(meter.pieces_per_second == 0.0 and meter.coins_per_second == 1.5,
			"the oldest grab expires before its payout")
	meter.tick(0.5, 303.0, 121)
	_check(meter.coins_per_second == 0.0, "idle gameplay returns both rates to zero")
	meter.reset(9000.0, 500000)
	meter.tick(0.5, 9000.0, 500000)
	_check(meter.pieces_per_second == 0.0 and meter.coins_per_second == 0.0,
			"loading a save doesn't count all previous earnings and cleanup again")
	_check(LiveRates.display(0.5) == "0.5" and LiveRates.display(2900000.0) == "2.90M",
			"the meter handles both hand collection and big hauls")


func _test_hold_and_recycler() -> void:
	print("\n[hold + recycler]")
	# (Autoloads are looked up by name: this test script is compiled before they exist.)
	var bus: Node = get_root().get_node(^"EventBus")
	var gs: Node = get_root().get_node(^"GameState")
	var b := load("res://data/balance.tres") as BalanceDef
	var coin_events: Array[float] = []
	var on_coins := func(_total: float, delta: float) -> void: coin_events.append(delta)
	bus.connect(&"coins_changed", on_coins)
	gs.call(&"reset_progress", b)
	_check(gs.get(&"coins") == 0.0 and (gs.get(&"hold") as PackedInt32Array).is_empty() and gs.get(&"hold_capacity") == 1, "fresh start: no coins, empty hold")
	_check(gs.call(&"hold_push", 2), "a piece fits in the empty hold")
	_check(gs.call(&"is_hold_full") and not gs.call(&"hold_push", 0), "a full hold refuses more")
	var taken: PackedInt32Array = gs.call(&"hold_take_all")
	_check(taken == PackedInt32Array([2]) and (gs.get(&"hold") as PackedInt32Array).is_empty(), "depositing empties the hold")
	gs.call(&"add_coins", 5.0)
	_check(gs.get(&"coins") == 5.0 and gs.get(&"lifetime_coins") == 5.0, "coins add up")

	# The recycler crunches queued pieces at its speed and pays for each.
	# (Loaded by path at run time: Recycler.gd uses the autoloads too.)
	var recycler_script: GDScript = load("res://scripts/entities/Recycler.gd")
	var r: Node3D = recycler_script.new()
	get_root().add_child(r)
	var rdef := RecyclerDef.new()
	rdef.process_speed = 2.0
	r.call(&"setup", rdef, FeelDef.new(), b.trash_types)
	gs.call(&"reset_progress", b)
	coin_events.clear()
	r.call(&"accept", 0)
	r.call(&"accept", 4)
	r.call(&"accept", 8)
	_check((r.get(&"queue") as PackedInt32Array).size() == 3 and gs.get(&"coins") == 0.0, "pieces wait in the recycler queue")
	for _i: int in 60:
		r.call(&"_physics_process", 1.0 / 60.0)
	var expected: float = b.trash_types[0].value + b.trash_types[4].value
	_check((r.get(&"queue") as PackedInt32Array).size() == 1 and is_equal_approx(gs.get(&"coins"), expected),
			"2 pieces/s: after 1 s two are recycled (%s coins)" % gs.get(&"coins"))
	for _i: int in 60:
		r.call(&"_physics_process", 1.0 / 60.0)
	_check((r.get(&"queue") as PackedInt32Array).is_empty() and is_equal_approx(gs.get(&"coins"), expected + b.trash_types[8].value),
			"the fridge pays 50 too")
	_check(coin_events.size() >= 3, "coins_changed fires for each payout")
	_check(gs.get(&"pieces_recycled") == 3, "recycled pieces are counted")
	bus.disconnect(&"coins_changed", on_coins)
	r.free()
	gs.call(&"reset_progress", b)


# -----------------------------------------------------------------------------
# Phase 1.5: first person
# -----------------------------------------------------------------------------

func _test_look_math() -> void:
	print("\n[look math]")
	var worst: float = 0.0
	for yaw_deg: float in [-170.0, -90.0, -24.0, 0.0, 20.0, 90.0, 179.0]:
		for pitch_deg: float in [-80.0, -17.0, 0.0, 45.0]:
			var dir: Vector3 = LookMath.direction(deg_to_rad(yaw_deg), deg_to_rad(pitch_deg))
			var back: Vector2 = LookMath.angles_toward(dir)
			worst = maxf(worst, absf(angle_difference(back.x, deg_to_rad(yaw_deg))))
			worst = maxf(worst, absf(back.y - deg_to_rad(pitch_deg)))
	_check(worst < 1e-4, "yaw/pitch -> direction -> yaw/pitch round trip (worst error %.6f rad)" % worst)
	var tilt := Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, -0.08)
	var heading: float = LookMath.heading_of(Basis(Vector3.UP, 0.7) * tilt)
	_check(absf(angle_difference(heading, 0.7)) < 0.02, "the boat's heading survives pitch and roll (%.3f)" % heading)
	var b: Basis = LookMath.basis_facing(Vector3(0.3, -0.2, -1.0), Vector3.UP)
	_check((-b.z).is_equal_approx(Vector3(0.3, -0.2, -1.0).normalized()) and b.is_conformal(),
			"basis_facing points -Z along the given direction")
	var straight_up: Basis = LookMath.basis_facing(Vector3.UP, Vector3.UP)
	_check(straight_up.determinant() > 0.99, "basis_facing survives looking straight up")


func _test_first_person_data() -> void:
	print("\n[first person data]")
	var fp := load("res://data/first_person.tres") as FirstPersonDef
	var hd := load("res://data/hands.tres") as HandsDef
	var boat := load("res://data/boats/leaky_dinghy.tres") as BoatDef
	var tool := load("res://data/tools/bare_hands.tres") as ToolDef
	_check(fp != null and hd != null and boat != null and tool != null, "first_person.tres + hands.tres load")
	if fp == null or hd == null or boat == null or tool == null:
		return
	_check(fp.pitch_min < fp.pitch_default and fp.pitch_default < fp.pitch_max, "starting pitch is inside the limits")
	_check(fp.eye_height > 0.8 and fp.near_clip > 0.0 and fp.near_clip < 0.1, "eye height and near clip make sense")
	_check(absf(boat.stand_position.x) < boat.hull_half_width and absf(boat.stand_position.z) < boat.hull_half_length,
			"you stand inside the boat")
	var eye: Vector3 = boat.stand_position + Vector3(0.0, fp.eye_height, 0.0)
	var hopper: Vector3 = boat.recycler_mount + RecyclerModels.RUSTY_HOPPER_TOP
	_check(eye.distance_to(hopper) + fp.lean_distance < fp.interact_distance,
			"the Recycler is within arm's length of your eyes (%.2f m)" % eye.distance_to(hopper))
	_check(tool.reach >= 1.0 and tool.reach <= 3.0,
			"bare hands reach about an arm's length past the hull (%.1f m)" % tool.reach)
	_check(hd.reach_time > 0.0 and hd.close_time > 0.0 and hd.pull_time > 0.0 and hd.drop_move_time > 0.0
			and hd.release_time > 0.0 and hd.return_time > 0.0 and hd.fall_short_time > 0.0, "every hand move takes time")
	_check(hd.arm_length > 0.2 and hd.hand_scale > 0.5, "the arms have a size")


func _test_first_person_play() -> void:
	print("\n[first person play]")
	var b := load("res://data/balance.tres") as BalanceDef
	var look := load("res://data/trash_look.tres") as TrashLookDef
	var feel := load("res://data/feel.tres") as FeelDef
	var preset := load("res://data/quality_presets/high.tres") as QualityPreset
	var fp := load("res://data/first_person.tres") as FirstPersonDef
	var hd := load("res://data/hands.tres") as HandsDef
	var boat_def := load("res://data/boats/leaky_dinghy.tres") as BoatDef
	var tool := load("res://data/tools/bare_hands.tres") as ToolDef
	if b == null or look == null or feel == null or preset == null or fp == null or hd == null or boat_def == null or tool == null:
		_check(false, "first-person play data available")
		return
	var f := TrashField.new()
	f.generate(b)
	# At the start there is trash within reach of the boat, and none under it.
	var seg: Vector4 = HullShape.reach_segment(boat_def, Vector3.ZERO, 0.0)
	var radius: float = HullShape.reach_radius(boat_def, tool.reach)
	var reachable: int = 0
	var under_boat: int = 0
	var r_cells: int = ceili(boat_def.waterline_half_length + tool.reach) + 2
	for z: int in range(-r_cells, r_cells + 1):
		for x: int in range(-r_cells, r_cells + 1):
			var cell: Vector2i = f.world_to_cell(float(x), float(z))
			if not f.in_bounds(cell):
				continue
			var ci: int = f.index_of(cell)
			for s: int in TrashField.SLOTS:
				if not f.is_slot_alive(ci, s):
					continue
				var p: Vector2 = f.slot_position(ci, s)
				if HullShape.distance_to_segment(p, seg) <= radius:
					reachable += 1
				if absf(p.x) < boat_def.hull_half_width and absf(p.y) < boat_def.hull_half_length:
					under_boat += 1
	_check(reachable >= 20, "plenty of trash within reach of the boat at the start (%d pieces)" % reachable)
	_check(under_boat == 0, "no trash floats inside the boat's outline")
	var ahead := Vector2(0.0, -(boat_def.waterline_half_length + tool.reach * 0.8) + boat_def.waterline_center_offset)
	_check(HullShape.distance_to_segment(ahead, seg) <= radius,
			"you can reach past the bow, so you can clear a path ahead")

	# The hands: grab -> carry -> drop, as a timeline.
	var focus := Node3D.new()
	get_root().add_child(focus)
	var r := TrashRenderer.new()
	get_root().add_child(r)
	r.setup(f, look, feel, preset, focus)
	var cam := Camera3D.new()
	get_root().add_child(cam)
	cam.global_transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-35.0)), Vector3(0.0, 1.3, 0.0))
	var hands := DeckhandHands.new()
	cam.add_child(hands)
	hands.setup(hd, r)
	var events: Array[StringName] = []
	hands.touched.connect(func(_t: int, _w: Vector3) -> void: events.append(&"touched"))
	hands.released.connect(func(_t: int, _p: float, _s: float, _sc: float, _w: Transform3D) -> void: events.append(&"released"))
	hands.reach_started.connect(func(_w: Vector3) -> void: events.append(&"reach_started"))
	hands.reach_ended.connect(func() -> void: events.append(&"reach_ended"))
	_check(hands.is_idle() and hands.can_take(), "hands start idle and free")
	var where := Vector3(0.4, 0.0, -1.8)
	hands.start_grab(0, 0.0, 0.5, 1.0, where, Basis.IDENTITY)
	_check(not hands.can_take() and hands.is_holding() and not hands.is_carrying(), "a grab starts with a reach")
	var dt: float = 1.0 / 144.0
	var reach_s: float = hd.reach_time + hd.reach_time_per_meter * 3.0
	_step_hands(hands, reach_s + hd.close_time + hd.pull_time + 0.05, dt)
	_check(hands.is_carrying(), "after reach + close + pull the piece is in your hands")
	_check(events.has(&"reach_started") and events.count(&"touched") == 1 and events.has(&"reach_ended"),
			"the reach leans in, splashes once, and straightens up")
	var hopper := Vector3(0.0, 0.8, 0.6)
	hands.start_drop(func() -> Vector3: return hopper)
	_step_hands(hands, hd.drop_move_time + 0.02, dt)
	_check(events.count(&"released") == 1, "dropping lets go of the piece once")
	_step_hands(hands, hd.release_time + hd.return_time + 0.05, dt)
	_check(hands.is_idle(), "the hands go back to rest after dropping")

	# Clicking the Recycler while the hand is still on its way: it drops as soon as it can.
	events.clear()
	hands.start_grab(0, 0.0, 0.5, 1.0, where, Basis.IDENTITY)
	_step_hands(hands, 0.05, dt)
	hands.start_drop(func() -> Vector3: return hopper)
	_step_hands(hands, reach_s + hd.close_time + hd.pull_time + hd.drop_move_time + 0.1, dt)
	_check(events.count(&"released") == 1, "a drop asked for mid-grab happens right after the pull")
	_step_hands(hands, hd.release_time + hd.return_time + 0.05, dt)

	# Big pieces get hugged with both hands (and still drop).
	var big_type: int = -1
	for i: int in f.types.size():
		if not f.types[i].is_small:
			big_type = i
			break
	events.clear()
	hands.start_grab(big_type, 0.0, 0.5, 1.0, where, Basis.IDENTITY)
	_step_hands(hands, reach_s + hd.close_time + hd.pull_time + 0.05, dt)
	_check(big_type >= 0 and hands.is_carrying(), "a big piece (%s) is carried too" % f.types[maxi(big_type, 0)].display_name)
	hands.start_drop(func() -> Vector3: return hopper)
	_step_hands(hands, hd.drop_move_time + hd.release_time + hd.return_time + 0.1, dt)
	_check(events.count(&"released") == 1 and hands.is_idle(), "a big piece drops and the hands rest again")

	# "Too far": the arm swipes, falls short and comes back empty.
	events.clear()
	hands.fall_short(Vector3(0.0, 0.0, -9.0), tool.reach + hd.fall_short_extra)
	_check(not hands.is_idle() and not hands.is_holding(), "a too-far swipe holds nothing")
	_step_hands(hands, hd.fall_short_time + 0.05, dt)
	_check(hands.is_idle() and not events.has(&"touched") and not events.has(&"released"),
			"after the swipe the hands rest again, no splash, no drop")
	cam.queue_free()
	r.queue_free()
	focus.queue_free()


func _step_hands(hands: DeckhandHands, seconds: float, dt: float) -> void:
	var steps: int = ceili(seconds / dt)
	for _i: int in steps:
		hands.advance(dt)


# -----------------------------------------------------------------------------
# Phase 2: sailing
# -----------------------------------------------------------------------------

func _test_wind() -> void:
	print("\n[wind]")
	var wd := load("res://data/wind.tres") as WindDef
	var sd := load("res://data/sailing.tres") as SailingDef
	_check(wd != null and sd != null, "wind.tres + sailing.tres load")
	if wd == null or sd == null:
		return
	_check(wd.boom_min_deg < wd.boom_max_deg and wd.luff_angle_deg > 0.0, "sail trim limits make sense")
	_check(sd.wake_life > 0.0 and sd.wake_spacing > 0.0 and sd.spray_life > 0.0, "wake and spray last a while")
	var wind := Wind.new(wd)
	var unit: bool = true
	var in_range: bool = true
	for i: int in 50:
		var t: float = float(i) * 37.3
		unit = unit and is_equal_approx(wind.direction_at(t).length(), 1.0)
		var s: float = wind.strength_at(t)
		in_range = in_range and s >= wd.strength - 1e-4 and s <= wd.strength * (1.0 + wd.gust_amount) + 1e-4
	_check(unit, "the wind always has a direction")
	_check(in_range, "gusts stay between calm and strength + gust")
	var t0: float = 12.0
	var dir: Vector2 = wind.direction_at(t0)
	# Facing the wind (bow toward where it comes from), across it, away from it.
	var into: float = atan2(dir.x, dir.y)
	var up: float = wind.speed_factor(into, t0)
	var beam: float = wind.speed_factor(into + PI * 0.5, t0)
	var down: float = wind.speed_factor(into + PI, t0)
	_check(is_equal_approx(Wind.angle_off_bow(into, dir), 0.0) or Wind.angle_off_bow(into, dir) < 0.01,
			"pointing into the wind = 0 degrees off the bow")
	_check(up < down and down < beam, "fastest across the wind, slowest into it (%.2f / %.2f / %.2f)" % [up, beam, down])
	_check(Wind.new(null).speed_factor(0.0, 0.0) > 0.0, "a missing wind file still gives a breeze")


func _test_hull_shape() -> void:
	print("\n[hull shape]")
	var d := load("res://data/boats/leaky_dinghy.tres") as BoatDef
	if d == null:
		_check(false, "boat data available")
		return
	var pts: PackedVector2Array = HullShape.footprint(d)
	_check(pts.size() >= HullShape.OUTLINE_POINTS, "the hull footprint has %d points" % pts.size())
	var inside: bool = true
	for p: Vector2 in pts:
		inside = inside and absf(p.x) <= d.waterline_half_width + 1e-4 \
				and absf(p.y - d.waterline_center_offset) <= d.waterline_half_length + 1e-4
	_check(inside, "every footprint point sits on or inside the waterline")
	var bow := Vector2(0.0, -d.waterline_half_length)
	var turned: Vector2 = HullShape.to_world(bow, 10.0, 5.0, PI * 0.5)
	_check(turned.distance_to(Vector2(10.0 - d.waterline_half_length, 5.0)) < 1e-3,
			"turned left a quarter, the bow points to -X")
	var seg: Vector4 = HullShape.reach_segment(d, Vector3.ZERO, 0.0)
	var length: float = Vector2(seg.x, seg.y).distance_to(Vector2(seg.z, seg.w))
	_check(is_equal_approx(length, 2.0 * (d.waterline_half_length - d.waterline_half_width)),
			"the reach line runs down the middle of the hull")
	var r: float = HullShape.reach_radius(d, 1.5)
	var clamped: Vector2 = HullShape.clamp_to_reach(Vector2(30.0, 0.0), seg, r)
	_check(absf(HullShape.distance_to_segment(clamped, seg) - r) < 1e-3, "too-far points clamp onto the dashed line")


func _test_sailing() -> void:
	print("\n[sailing]")
	var b := load("res://data/balance.tres") as BalanceDef
	var d := load("res://data/boats/leaky_dinghy.tres") as BoatDef
	var look := load("res://data/trash_look.tres") as TrashLookDef
	var feel := load("res://data/feel.tres") as FeelDef
	var preset := load("res://data/quality_presets/high.tres") as QualityPreset
	if b == null or d == null or look == null or feel == null or preset == null:
		_check(false, "sailing data available")
		return
	# The Boat script talks to autoloads, so it is loaded at run time.
	var boat_script := load("res://scripts/entities/Boat.gd") as GDScript
	var boat := boat_script.new() as Node3D
	boat.set(&"boat_def", d)
	get_root().add_child(boat)
	boat.set(&"read_input", false)
	var dt: float = 1.0 / 60.0

	# 1. Open sea (no trash grid): full sail ahead, then steer.
	boat.call(&"place", 0.0, 0.0, 0.0)
	boat.set(&"throttle", 1.0)
	_sail(boat, 6.0, dt)
	var speed: float = boat.call(&"forward_speed")
	_check(absf(speed - d.max_speed) < d.max_speed * 0.05, "full sail reaches top speed (%.2f m/s)" % speed)
	_check(boat.global_position.z < -8.0 and absf(boat.global_position.x) < 0.01, "the boat sails straight ahead (-Z)")
	boat.set(&"steer", 1.0)
	_sail(boat, 1.5, dt)
	_check(float(boat.get(&"heading")) < -0.5, "steering right turns the boat right")
	boat.set(&"steer", 0.0)
	boat.set(&"throttle", 0.0)
	_sail(boat, 8.0, dt)
	_check(absf(float(boat.call(&"forward_speed"))) < 0.3, "letting go of the sail coasts to a stop")

	# 2. A trash wall: the boat stops at it (bump), and never overlaps it.
	var f := TrashField.new()
	f.generate(b)
	f.clear_nearest(Vector2(0.0, -6.0), 1 << 30, 14.0)
	_check(f.newly_cleaned.size() > 100, "cleaning reports the fresh clean water (%d cells)" % f.newly_cleaned.size())
	_check(f.clean_age[f.newly_cleaned[0]] == 0, "fresh clean water starts murky (age 0)")
	var wall_z: float = -10.0
	for x: int in range(-12, 13):
		var cell: Vector2i = f.world_to_cell(float(x), wall_z)
		f.count[f.index_of(cell)] = 3
	boat.set(&"field", f)
	boat.call(&"place", 0.0, 0.0, 0.0)
	var bumps0: int = boat.get(&"bumps")
	boat.set(&"throttle", 1.0)
	var overlap: bool = false
	for _i: int in 360:
		boat.call(&"sail_step", dt)
		var p: Vector3 = boat.global_position
		overlap = overlap or not bool(boat.call(&"fits", p.x, p.z, float(boat.get(&"heading"))))
	_check(int(boat.get(&"bumps")) > bumps0, "sailing into trash makes a bump")
	_check(not overlap, "the hull never ends up on top of trash")
	var bow_z: float = boat.global_position.z - d.waterline_half_length + d.waterline_center_offset
	_check(bow_z > wall_z - 0.5 and boat.global_position.z < -3.0, "the boat stopped at the wall (bow at %.1f)" % bow_z)
	_check(absf(float(boat.call(&"forward_speed"))) < 0.5, "...and isn't pushing through it")

	# 3. Hitting the wall at an angle slides along it.
	boat.call(&"place", 0.0, -4.0, 0.6)
	_sail(boat, 5.0, dt)
	_check(boat.global_position.x < -2.0, "at an angle, the boat slides along the trash (x = %.1f)" % boat.global_position.x)

	# 4. Clear the wall: the way is open again.
	f.clear_dirty()
	for x: int in range(-12, 13):
		var cell: Vector2i = f.world_to_cell(float(x), wall_z)
		f.count[f.index_of(cell)] = 0
	boat.call(&"place", 0.0, 0.0, 0.0)
	_sail(boat, 6.0, dt)
	_check(boat.global_position.z < wall_z, "with the trash gone, the boat sails on")

	# 5. Fresh clean water fades from murky to blue in about a second.
	var focus := Node3D.new()
	get_root().add_child(focus)
	var r := TrashRenderer.new()
	get_root().add_child(r)
	r.setup(f, look, feel, preset, focus)
	var sparkles: Array[int] = [0]
	r.water_cleaned.connect(func(_w: Vector3) -> void: sparkles[0] += 1)
	var removed: int = f.clear_nearest(Vector2(0.0, 30.0), 1 << 30, 3.0)
	var fresh: PackedInt32Array = f.newly_cleaned.duplicate()
	r._process(look.clean_fade_time * 0.3)
	var mid: int = f.clean_age[fresh[0]]
	for _i: int in 10:
		r._process(look.clean_fade_time * 0.2)
	var settled: bool = true
	for i: int in fresh:
		settled = settled and f.clean_age[i] == TrashField.CLEAN_AGE_SETTLED
	_check(removed > 0 and mid > 0 and mid < TrashField.CLEAN_AGE_SETTLED, "clean water fades in gradually (age %d)" % mid)
	_check(settled, "...and is fully blue after a couple of seconds")
	_check(sparkles[0] > 0 and sparkles[0] <= look.cleaned_sparkles_per_frame, "fresh water sends a few sparkle bursts")

	r.queue_free()
	focus.queue_free()
	boat.queue_free()


func _sail(boat: Node3D, seconds: float, dt: float) -> void:
	for _i: int in int(seconds / dt):
		boat.call(&"sail_step", dt)


# -----------------------------------------------------------------------------
# Phase 3: shop, tools, combos, boats
# -----------------------------------------------------------------------------

const KNOWN_ICONS: Array[StringName] = [&"hands", &"stick", &"net", &"crane", &"magnet", &"vacuum",
	&"pockets", &"arms", &"quick", &"gears", &"coins", &"hopper", &"sail", &"boat", &"belt", &"lock",
	&"eco", &"captain", &"reach", &"crit", &"whirlpool", &"combo", &"grinder", &"helm", &"ram", &"wind",
	&"drone", &"sticky", &"moon", &"chat", &"shield", &"heart", &"star", &"duck",
	&"booms", &"laser", &"shredder", &"steam", &"plasma", &"black_hole", &"barge", &"clipper",
	&"mothership", &"sonar", &"charges", &"tidebreaker", &"ark", &"sentinel", &"horizon", &"crew",
	&"echo", &"cutter", &"wake_net", &"storm_coil"]
const KNOWN_KINDS: Array[StringName] = [&"hands", &"stick", &"net", &"crane", &"magnet", &"vacuum",
	&"drones", &"booms", &"whirlpool", &"laser", &"charges", &"cutter", &"wake_net"]


func _test_shop_data() -> void:
	print("\n[shop data]")
	var shop := load("res://data/shop.tres") as ShopDef
	_check(shop != null and shop.upgrades.size() >= 15, "shop.tres loads with %d upgrades" % (shop.upgrades.size() if shop else 0))
	if shop == null:
		return
	for id: StringName in [&"net_size", &"claw_size", &"magnet_strength", &"vacuum_power", &"whirlpool_size", &"laser_size"]:
		var upgrade: UpgradeDef = shop.find(id)
		_check(upgrade != null and shop.find(upgrade.requires) != null and upgrade.base_cost < shop.find(upgrade.requires).base_cost,
				"%s starts cheaper than its tool" % id)
	_check(shop.starting_tool != null and shop.starting_tool.kind == &"hands", "you start with bare hands")
	_check(shop.starting_boat != null and shop.starting_boat.tier == 1, "you start on the tier 1 boat")
	var ids: Dictionary[StringName, bool] = {}
	var all_ok: bool = true
	var tabs := PackedInt32Array()
	tabs.resize(UpgradeDef.Category.size())
	for u: UpgradeDef in shop.upgrades:
		var ok: bool = not ids.has(u.id) and u.base_cost > 0.0 and u.max_level >= 1 \
				and KNOWN_ICONS.has(u.icon) and u.display_name != "" and u.description != ""
		if u.requires != &"":
			ok = ok and shop.find(u.requires) != null
		if u.grants_tool != null:
			ok = ok and u.max_level == 1 and KNOWN_KINDS.has(u.grants_tool.kind)
		if u.grants_boat != null:
			ok = ok and u.max_level == 1 and u.grants_boat.tier >= 2
		if not u.is_one_time():
			ok = ok and u.stat != &"" and u.value_at(u.max_level) != u.value_at(0)
		if not ok:
			printerr("    bad upgrade: %s" % u.id)
		all_ok = all_ok and ok
		ids[u.id] = true
		tabs[int(u.category)] += 1
	_check(all_ok, "every upgrade has a unique id, price, icon, text and a real effect")
	_check(not tabs.has(0), "all shop tabs have something in them %s" % [tabs])
	var tools: Array[StringName] = []
	for u: UpgradeDef in shop.upgrades:
		if u.grants_tool != null:
			tools.append(u.grants_tool.kind)
	_check(tools.has(&"stick") and tools.has(&"net") and tools.has(&"crane") and tools.has(&"magnet") and tools.has(&"vacuum"),
			"tools 1-5 are for sale (stick, net, crane, magnet, vacuum)")
	var skiff := load("res://data/boats/fishing_skiff.tres") as BoatDef
	var trawler := load("res://data/boats/trawler.tres") as BoatDef
	var dinghy: BoatDef = shop.starting_boat
	_check(skiff.tier == 2 and trawler.tier == 3, "the skiff is tier 2, the trawler tier 3")
	_check(dinghy.tool_slots == 1 and skiff.tool_slots == 2 and trawler.tool_slots == 3, "tool slots 1 / 2 / 3")
	_check(skiff.crane_mounts.size() > 0 and trawler.crane_mounts.size() > 0 and dinghy.crane_mounts.is_empty(), "bigger boats have a crane mount")
	_check(dinghy.max_speed < skiff.max_speed and skiff.max_speed < trawler.max_speed, "each boat is faster")
	_check(dinghy.camera_zoom < skiff.camera_zoom and skiff.camera_zoom < trawler.camera_zoom, "the camera pulls back for bigger boats")
	_check(dinghy.waterline_half_width < skiff.waterline_half_width and skiff.waterline_half_width < trawler.waterline_half_width,
			"bigger hulls need wider lanes")
	var pace := load("res://data/pace.tres") as PaceDef
	var pace_ok: bool = pace != null and pace.target_ids.size() == pace.target_minutes.size() \
			and pace.target_ids.size() == pace.target_labels.size()
	if pace_ok:
		for i: int in pace.target_ids.size():
			pace_ok = pace_ok and (pace.target_ids[i] == &"first_sail" or String(pace.target_ids[i]).begins_with("clean_")
					or shop.find(pace.target_ids[i]) != null)
			if i > 0:
				pace_ok = pace_ok and pace.target_minutes[i] >= pace.target_minutes[i - 1]
	_check(pace_ok, "pace.tres: every target is a real upgrade (or first_sail / clean_N), in time order")


func _test_progress() -> void:
	print("\n[progress]")
	var shop := load("res://data/shop.tres") as ShopDef
	var p := Progress.new(shop)
	_check(p.slots.size() == 1 and p.active_tool() == shop.starting_tool and p.boat_tier() == 1,
			"a new game: one slot, bare hands, the dinghy")
	var pockets: UpgradeDef = shop.find(&"bigger_pockets")
	_check(is_equal_approx(Progress.price(pockets, 0, 1, 1.0), pockets.base_cost), "level 1 costs the base price")
	var three: float = pockets.base_cost * (1.0 + pockets.growth + pockets.growth * pockets.growth)
	_check(absf(Progress.price(pockets, 0, 3, 1.0) - three) < 0.01, "3 levels cost base x (1 + g + g^2)")
	_check(is_equal_approx(Progress.price(pockets, 0, 1, 2.0), pockets.base_cost * 0.5), "global pace 2 halves prices")
	var plan: Vector2 = p.plan(pockets, Progress.BUY_MAX, three + 1.0, 1.0)
	_check(int(plan.x) == 3 and absf(plan.y - three) < 0.01, "MAX buys as many levels as you can afford (3)")
	_check(int(p.plan(pockets, 10, three + 1.0, 1.0).x) == 3, "x10 with money for 3 buys 3")
	var poor: Vector2 = p.plan(pockets, 1, 1.0, 1.0)
	_check(poor.x == 0.0 and is_equal_approx(poor.y, pockets.base_cost), "too poor: buys nothing, shows the price")
	p.apply(pockets, 3)
	_check(int(p.stat(Progress.HOLD_CAPACITY, 1.0)) == int(pockets.value_at(3)), "Bigger Pockets 3 sets the hold to %d" % int(pockets.value_at(3)))
	var crane: UpgradeDef = shop.find(&"claw_crane")
	_check(not p.is_unlocked(crane, 0.0) and p.lock_reason(crane, 0.0).contains("boat"),
			"the Claw Crane needs a bigger boat ('%s')" % p.lock_reason(crane, 0.0))
	var net: UpgradeDef = shop.find(&"scoop_net")
	p.apply(net, 1)
	_check(p.owns_tool(&"scoop_net") and p.active_tool().id == &"scoop_net" and p.slots.size() == 1,
			"on the dinghy the new net takes the only slot")
	_check(p.owns_tool(shop.starting_tool.id), "...but you still own your bare hands")
	p.apply(shop.find(&"fishing_skiff"), 1)
	_check(p.boat_tier() == 2 and p.slots.size() == 2 and p.slot_of(shop.starting_tool.id) == 1,
			"the skiff adds a slot, and your hands fill it")
	_check(p.is_unlocked(crane, 0.0), "on the skiff the Claw Crane unlocks")
	p.apply(crane, 1)
	_check(p.slot_of(&"claw_crane") >= 0 and p.slot_of(&"scoop_net") >= 0 and p.slot_of(shop.starting_tool.id) < 0,
			"a full hotbar: the crane replaces the weakest tool (hands), the net stays")
	_check(p.active_tool().id == &"claw_crane", "...and the new tool is in your hands")
	_check(p.select_slot(p.slot_of(&"scoop_net")) and p.active_tool().id == &"scoop_net", "number keys switch tools")
	_check(not p.select_slot(5), "a slot you don't have does nothing")
	p.equip(shop.starting_tool, 0)
	_check(p.slots[0] == shop.starting_tool and p.active_slot == 0, "re-equipping from the shop puts a tool back")
	_check(not p.is_unlocked(shop.find(&"fishing_skiff"), 0.0), "you can't buy the boat you already have")
	var magnet: UpgradeDef = shop.find(&"magnet_strength")
	_check(p.lock_reason(magnet, 0.0).begins_with("Needs"), "size upgrades wait for their tool")


func _test_combo() -> void:
	print("\n[combo]")
	var b := load("res://data/balance.tres") as BalanceDef
	var c := Combo.new(b)
	_check(c.multiplier() == 1.0 and not c.is_active(), "no combo at the start (x1.0)")
	c.add(1.0)
	c.add(1.0)
	_check(is_equal_approx(c.multiplier(), 1.0 + 2.0 * b.combo_step), "two quick grabs: x%.1f" % c.multiplier())
	c.add(1000.0)
	_check(is_equal_approx(c.multiplier(), b.combo_max), "it tops out at x%.1f" % b.combo_max)
	_check(not c.tick(b.combo_window * 0.5) and c.is_active(), "half the window later it's still going")
	c.add(0.5)
	_check(not c.tick(b.combo_window * 0.9), "a grab refills the window")
	_check(c.tick(b.combo_window * 0.2) and c.multiplier() == 1.0, "wait too long and it drops back to x1.0")
	_check(is_equal_approx(c.best, b.combo_max), "the best combo is remembered")


func _test_tools() -> void:
	print("\n[tools]")
	var b := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	var p := Progress.new(shop)
	var field := TrashField.new()
	field.generate(b)
	var kinds: Dictionary[StringName, String] = {
		&"hands": "Hands", &"stick": "GrabberStick", &"net": "ScoopNet", &"crane": "ClawCrane",
		&"magnet": "MagnetPulse", &"vacuum": "VacuumHose",
		# Phase 5: the base rules are enough (the drones, booms and BigTools do the work).
		&"drones": "CleanupTool", &"booms": "CleanupTool", &"whirlpool": "CleanupTool",
		&"laser": "CleanupTool", &"charges": "CleanupTool",
		&"cutter": "CleanupTool", &"wake_net": "CleanupTool",
	}
	var made_ok: bool = true
	var defs: Dictionary[StringName, ToolDef] = {&"hands": shop.starting_tool}
	for u: UpgradeDef in shop.upgrades:
		if u.grants_tool != null:
			defs[u.grants_tool.kind] = u.grants_tool
	for k: StringName in defs:
		var t := CleanupTool.create(defs[k], p)
		made_ok = made_ok and t != null and (t.get_script() as Script).get_global_name() == StringName(kinds[k])
	_check(made_ok, "each tool kind makes its own tool")
	# Find a busy spot of water to test on.
	var spot := Vector2.ZERO
	var probe: Array[Vector2i] = []
	for r: float in [6.0, 10.0, 16.0, 24.0]:
		if field.gather_capsule(Vector4(r, 0.0, r, 0.0), 1.0, 20, -1, probe) >= 20:
			spot = Vector2(r, 0.0)
			break
	_check(spot != Vector2.ZERO, "found a trashy spot at %s" % spot)
	var out: Array[Vector2i] = []
	var net := CleanupTool.create(defs[&"net"], p)
	var n: int = net.targets(field, Vector2i(-1, -1), spot, Vector2.ZERO, Vector2.RIGHT, 99, out)
	var inside: bool = true
	for t: Vector2i in out:
		inside = inside and field.slot_position(t.x, t.y).distance_to(spot) <= net.area_radius() + 1e-3
	_check(n > 1 and n <= net.max_pieces() and inside, "the net scoops %d pieces, all inside its circle" % n)
	_check(net.targets(field, Vector2i(-1, -1), spot, Vector2.ZERO, Vector2.RIGHT, 2, out) == 2, "...but never more than the hold has room for")
	var magnet := CleanupTool.create(defs[&"magnet"], p)
	# Some stretches of sea are all plastic: find one with metal in it first.
	var metal_spot := Vector2.INF
	for k: int in 64:
		var a: float = float(k) * 0.7
		var s := Vector2(cos(a), sin(a)) * (6.0 + float(k))
		if field.gather_capsule(Vector4(s.x, s.y, s.x, s.y), magnet.area_radius(), 4, field.metal_mask(), probe) >= 4:
			metal_spot = s
			break
	n = magnet.targets(field, Vector2i(-1, -1), metal_spot, Vector2.ZERO, Vector2.RIGHT, 99, out) if metal_spot.is_finite() else 0
	var metal: bool = true
	for t: Vector2i in out:
		metal = metal and field.types[field.slot_type(t.x, t.y)].is_metal
	_check(n > 0 and metal, "the magnet pulls only metal (%d pieces)" % n)
	var vac := CleanupTool.create(defs[&"vacuum"], p)
	var apex: Vector2 = spot - Vector2(2.0, 0.0)
	n = vac.targets(field, Vector2i(-1, -1), Vector2.ZERO, apex, Vector2.RIGHT, 99, out)
	var in_cone: bool = true
	var half: float = deg_to_rad(defs[&"vacuum"].cone_half_angle_deg)
	for t: Vector2i in out:
		var d: Vector2 = field.slot_position(t.x, t.y) - apex
		in_cone = in_cone and d.length() <= vac.area_radius() + 1e-3 and absf(d.angle_to(Vector2.RIGHT)) <= half + 1e-3
	_check(n > 0 and in_cone, "the vacuum sucks from its cone (%d pieces)" % n)
	# Phase 6.5: the vacuum and magnet skip the hold, and Vacuum Power makes the
	# hose pull much harder (rate grows with the size squared).
	_check(defs[&"vacuum"].auto_deposit and defs[&"magnet"].auto_deposit,
			"the vacuum and magnet send their catch straight to the Recycler (a full hold never stops them)")
	var rate0: float = vac.suction_rate()
	var power: UpgradeDef = shop.find(&"vacuum_power")
	var p_max := Progress.new(shop)
	p_max.apply(power, power.max_level)
	var rate_max: float = CleanupTool.create(defs[&"vacuum"], p_max).suction_rate()
	_check(rate0 >= 20.0 and rate_max >= rate0 * 7.0,
			"the hose pulls %.0f pieces/s, %.0f at Vacuum Power %d" % [rate0, rate_max, power.max_level])
	# Upgrades change the numbers.
	var stick := CleanupTool.create(defs[&"stick"], p)
	var reach0: float = stick.reach()
	var cool0: float = stick.cooldown()
	p.apply(shop.find(&"longer_arms"), 2)
	p.apply(shop.find(&"quick_hands"), 2)
	p.apply(shop.find(&"net_size"), 3)
	_check(is_equal_approx(stick.reach(), reach0 + 0.5), "Longer Arms 2: reach %.2f -> %.2f m" % [reach0, stick.reach()])
	_check(stick.cooldown() < cool0, "Quick Hands: less waiting (%.2f -> %.2f s)" % [cool0, stick.cooldown()])
	_check(net.area_radius() > defs[&"net"].area_radius and net.max_pieces() > defs[&"net"].pieces_per_action,
			"a wider net catches more (%d pieces)" % net.max_pieces())
	stick.start_cooldown()
	_check(not stick.ready_to_use() and stick.charge() < 0.1, "after a use the tool recharges")
	stick.tick(10.0)
	_check(stick.ready_to_use() and is_equal_approx(stick.charge(), 1.0), "...and is ready again")


func _test_buy_flow() -> void:
	print("\n[buying]")
	var bus: Node = get_root().get_node(^"EventBus")
	var gs: Node = get_root().get_node(^"GameState")
	var b := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	gs.call(&"reset_progress", b, shop)
	var bought: Array[StringName] = []
	var on_buy := func(u: UpgradeDef, _n: int, _c: float) -> void: bought.append(u.id)
	bus.connect(&"upgrade_purchased", on_buy)
	var pockets: UpgradeDef = shop.find(&"bigger_pockets")
	_check(gs.call(&"buy", pockets, 1) == 0 and bought.is_empty(), "no coins, no sale")
	gs.call(&"add_coins", pockets.base_cost)
	_check(gs.call(&"buy", pockets, 1) == 1 and gs.get(&"coins") == 0.0, "with exactly enough: bought, purse empty")
	_check(gs.get(&"hold_capacity") == int(pockets.value_at(1)), "the hold grows at once (%d)" % gs.get(&"hold_capacity"))
	_check(bought == [&"bigger_pockets"], "the purchase is announced")
	_check((gs.get(&"milestone_times") as Dictionary).has(&"bigger_pockets"), "...and noted for the F1 pace line")
	var crane: UpgradeDef = shop.find(&"claw_crane")
	gs.call(&"add_coins", 1e9)
	_check(gs.call(&"buy", crane, 1) == 0, "a locked upgrade can't be bought, even when rich")
	var tools_changed: Array[StringName] = []
	var on_tool := func(t: ToolDef, _slot: int) -> void: tools_changed.append(t.id)
	bus.connect(&"tool_changed", on_tool)
	_check(gs.call(&"buy", shop.find(&"scoop_net"), 1) == 1 and tools_changed == [&"scoop_net"], "buying a tool puts it in your hands")
	gs.call(&"grant", shop.find(&"fishing_skiff"), 1)
	_check(gs.call(&"select_tool", 1) and tools_changed.back() == shop.starting_tool.id, "key 2 picks the second slot")
	bus.disconnect(&"upgrade_purchased", on_buy)
	bus.disconnect(&"tool_changed", on_tool)
	gs.call(&"reset_progress", b, shop)
	_check(gs.get(&"coins") == 0.0 and (gs.get(&"milestone_times") as Dictionary).is_empty(), "a new game forgets it all")


func _test_boat_models() -> void:
	print("\n[boat models]")
	for id: StringName in BOAT_IDS:
		var d := load("res://data/boats/%s.tres" % id) as BoatDef
		var parts: BoatModels.Parts = BoatModels.build(d.model_builder)
		var ok: bool = parts.hull != null and parts.hull.get_surface_count() > 0 and parts.boom != null \
				and parts.pennant != null and parts.rudder != null
		_check(ok, "%s builds (hull %d vertices)" % [d.display_name,
				parts.hull.surface_get_array_len(0) if ok else 0])
		var foot: PackedVector2Array = HullShape.footprint(d)
		var inside: bool = true
		for v: Vector3 in [d.recycler_mount, d.hold_pile_center, d.stand_position, d.conveyor_start, d.conveyor_end]:
			inside = inside and absf(v.x) < d.waterline_half_width + 0.2 and absf(v.z - d.waterline_center_offset) < d.waterline_half_length + 0.2
		_check(foot.size() > 8 and inside, "%s: recycler, pile, helm and belt are all on deck" % d.display_name)


# -----------------------------------------------------------------------------
# Phase 4: skill tree, milestones, wildlife, deckhand
# -----------------------------------------------------------------------------

const REWARDS: Array[StringName] = [&"", &"fish", &"gulls", &"turtles", &"dolphins", &"orcas",
	&"whale", &"glow", &"rainbow"]
const SKILL_FEATURES: Array[StringName] = [&"", &"net", &"crane", &"conveyor", &"drones", &"saves", &"streamer"]


func _test_skill_data() -> void:
	print("\n[skill tree data]")
	var tree := load("res://data/skill_tree.tres") as SkillTreeDef
	_check(tree != null and tree.nodes.size() >= 56, "skill_tree.tres loads with %d stops" % (tree.nodes.size() if tree else 0))
	if tree == null:
		return
	var ids: Dictionary[StringName, bool] = {}
	var keystones: Dictionary[int, int] = {}
	var notables: Dictionary[int, int] = {}
	var roots: int = 0
	var bad: int = 0
	var cost: int = 0
	for n: SkillNodeDef in tree.nodes:
		var ok: bool = not ids.has(n.id) and n.display_name != "" and KNOWN_ICONS.has(n.icon) \
				and SKILL_FEATURES.has(n.needs_feature) and n.chart_position.length() <= tree.chart_radius
		ids[n.id] = true
		if n.kind == SkillNodeDef.Kind.ROOT:
			roots += 1
		else:
			cost += n.cost
			ok = ok and n.cost > 0 and n.stat != &"" and n.effect_line() != "" and not n.requires.is_empty()
			ok = ok and (n.needs_feature == &"" or n.needs_text != "")
			# The tooltip must never show a leftover "%s".
			ok = ok and not n.effect_line().contains("%s")
		for r: StringName in n.requires:
			ok = ok and tree.find(r) != null
		if n.kind == SkillNodeDef.Kind.KEYSTONE:
			keystones[int(n.branch)] = keystones.get(int(n.branch), 0) + 1
		elif n.kind == SkillNodeDef.Kind.NOTABLE:
			notables[int(n.branch)] = notables.get(int(n.branch), 0) + 1
		if not ok:
			bad += 1
			printerr("    bad stop: %s" % n.id)
	_check(bad == 0, "every stop has a name, picture, price, exact effect and a way in")
	_check(roots == 1, "one Captain in the middle")
	var branches_ok: bool = keystones.size() == 5 and notables.size() == 5
	for k: int in keystones:
		branches_ok = branches_ok and keystones[k] == 1 and notables.get(k, 0) >= 1
	_check(branches_ok, "all five branches have notables and exactly one keystone")
	# No two medallions sit on top of each other.
	var closest: float = INF
	for i: int in tree.nodes.size():
		for j: int in range(i + 1, tree.nodes.size()):
			closest = minf(closest, tree.nodes[i].chart_position.distance_to(tree.nodes[j].chart_position))
	_check(closest > 70.0, "medallions don't overlap (closest pair: %.0f)" % closest)
	# Every stop can be reached from the Captain.
	var st := SkillTree.new(tree)
	var everything := func(_f: StringName) -> bool: return true
	var awards := load("res://data/milestones.tres") as MilestonesDef
	var budget: int = 0
	for award: MilestoneDef in awards.milestones:
		budget += award.eco_points
	var moved: bool = true
	while moved:
		moved = false
		for n: SkillNodeDef in tree.nodes:
			if st.can_buy(n, cost, everything):
				st.buy(n)
				moved = true
	_check(cost <= budget * 2, "two oceans of milestones can fund the whole chart without lucky ducks")
	_check(st.owned_count() == tree.nodes.size() - 1, "every stop can be reached (%d stops, %d Eco Points)" % [st.owned_count(), cost])
	_check(st.spent() == cost, "spent points add up")


func _test_skill_tree() -> void:
	print("\n[skill tree rules]")
	var tree := load("res://data/skill_tree.tres") as SkillTreeDef
	var st := SkillTree.new(tree)
	var nothing := func(_f: StringName) -> bool: return false
	var everything := func(_f: StringName) -> bool: return true
	var arms: SkillNodeDef = tree.find(&"long_arms")
	var sweep: SkillNodeDef = tree.find(&"wide_sweep")
	var mesh: SkillNodeDef = tree.find(&"magnetic_mesh")
	_check(st.is_owned(&"captain") and st.owned_count() == 0, "a fresh chart: only the Captain")
	_check(st.state(arms, nothing) == SkillTree.State.AVAILABLE and st.state(sweep, nothing) == SkillTree.State.LOCKED,
			"stops next to the Captain are open, the rest are locked")
	_check(not st.can_buy(arms, 0, nothing) and st.can_buy(arms, arms.cost, nothing), "you need enough Eco Points")
	_check(st.lock_reason(arms, 0, nothing).contains("Eco Point") and st.lock_reason(sweep, 99, nothing) != "",
			"the tooltip says why a stop is closed")
	st.buy(arms)
	_check(st.state(sweep, nothing) == SkillTree.State.AVAILABLE, "buying a stop opens its neighbors")
	st.buy(sweep)
	_check(st.state(mesh, nothing) == SkillTree.State.BLOCKED and st.state(mesh, everything) == SkillTree.State.AVAILABLE,
			"Magnetic Mesh waits until you own a net")
	var add: Dictionary[StringName, float] = {}
	var mul: Dictionary[StringName, float] = {}
	st.collect_mods(add, mul)
	_check(is_equal_approx(add.get(&"reach_bonus", 0.0), arms.value) and is_equal_approx(mul.get(&"area_mult", 1.0), sweep.value),
			"owned stops add up into stats")
	st.buy(tree.find(&"polished_gears"))
	st.buy(tree.find(&"fine_sorting"))
	st.collect_mods(add, mul)
	_check(is_equal_approx(mul.get(&"recycler_value", 1.0), 1.05 * 1.05), "two +5% stops multiply")
	var p := Progress.new(ShopDef.new())
	p.set_skill_mods(add, mul)
	_check(is_equal_approx(p.stat(&"recycler_value", 2.0), 2.0 * 1.05 * 1.05)
			and is_equal_approx(p.stat(&"reach_bonus", 1.0), 1.0 + arms.value) and not p.perk(Progress.PERK_NITRO),
			"stats = (shop + adds) x multipliers")
	st.reset()
	_check(st.owned_count() == 0 and st.is_owned(&"captain"), "reset folds the chart back up")


func _test_milestones() -> void:
	print("\n[milestones]")
	var md := load("res://data/milestones.tres") as MilestonesDef
	_check(md != null, "milestones.tres loads")
	if md == null:
		return
	var want: Array[float] = [0.1, 1.0, 5.0, 10.0, 25.0, 50.0, 75.0, 90.0, 99.0, 99.9, 100.0]
	var ok: bool = md.milestones.size() == want.size()
	var points: int = 0
	for i: int in mini(want.size(), md.milestones.size()):
		var m: MilestoneDef = md.milestones[i]
		points += m.eco_points
		ok = ok and is_equal_approx(m.percent, want[i]) and m.eco_points > 0 and m.title != "" \
				and m.reward_text != "" and REWARDS.has(m.reward)
	_check(ok, "the eleven milestones from the spec, each with points and a reward (%d points in all)" % points)
	var ms := Milestones.new(md)
	var out := PackedInt32Array()
	_check(ms.advance(0.05, out) == 0 and out.is_empty(), "0.05% is too early")
	_check(ms.advance(0.1, out) == 1 and out[0] == 0, "0.1% passes the first one")
	_check(ms.advance(0.1, out) == 0, "...and only once")
	_check(ms.advance(12.0, out) == 3 and out == PackedInt32Array([1, 2, 3]), "a big jump hands out every one it passed")
	_check(ms.has_reward(&"fish") and ms.has_reward(&"turtles") and not ms.has_reward(&"whale"), "rewards unlock with their milestone")
	_check(ms.next_milestone().percent == 25.0, "the next goal is 25%")
	ms.advance(100.0, out)
	_check(ms.reached == ms.count() and ms.next_milestone() == null, "100% finishes the list")

	# The same through GameState: points in the purse and one announcement each.
	var bus: Node = get_root().get_node(^"EventBus")
	var gs: Node = get_root().get_node(^"GameState")
	var b := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	var tree := load("res://data/skill_tree.tres") as SkillTreeDef
	gs.call(&"reset_progress", b, shop, tree, md)
	var shown: Array[int] = []
	var on_show := func(i: int, _p: float) -> void: shown.append(i)
	bus.connect(&"milestone_reached", on_show)
	gs.call(&"set_percent", 1.0)
	gs.call(&"set_percent", 1.0)
	bus.disconnect(&"milestone_reached", on_show)
	var expected: int = md.milestones[0].eco_points + md.milestones[1].eco_points
	_check(shown == [0, 1] and gs.get(&"eco_points") == expected, "1%% cleaned: two banners, %d Eco Points" % expected)
	_check(gs.get(&"percent_cleaned") == 1.0, "the game remembers how clean the sea is")
	bus.emit_signal(&"jackpot_found", 0, Vector3.ZERO)
	_check(gs.get(&"eco_points") == expected + md.duck_eco_points, "a golden duck is worth an Eco Point")

	# Spending them.
	var sold: Array[StringName] = []
	var on_sold := func(n: SkillNodeDef) -> void: sold.append(n.id)
	bus.connect(&"skill_purchased", on_sold)
	var arms: SkillNodeDef = tree.find(&"long_arms")
	var before: int = gs.get(&"eco_points")
	_check(not gs.call(&"buy_skill", tree.find(&"maelstrom_hands")), "a far-away keystone can't be bought")
	_check(gs.call(&"buy_skill", arms) and gs.get(&"eco_points") == before - arms.cost and sold == [&"long_arms"], "buying a stop takes its price")
	_check(not gs.call(&"buy_skill", arms), "you can't buy the same stop twice")
	_check(is_equal_approx((gs.get(&"progress") as Progress).stat(&"reach_bonus", 0.0), arms.value), "longer arms at once")
	var combo: Combo = gs.get(&"combo")
	var window: float = combo.window
	gs.call(&"grant_skill", tree.find(&"combo_spring"))
	_check(combo.window > window, "Combo Spring stretches the combo timer")
	_check(gs.get(&"lifetime_eco_points") == expected + md.duck_eco_points, "spending doesn't shrink the lifetime total")
	bus.disconnect(&"skill_purchased", on_sold)
	gs.call(&"reset_progress", b, shop, tree, md)
	_check(gs.get(&"eco_points") == 0 and (gs.get(&"skills") as SkillTree).owned_count() == 0
			and is_equal_approx((gs.get(&"combo") as Combo).window, window), "a new game starts with a fresh chart")
	gs.call(&"reset_progress", b)


func _test_time_scale() -> void:
	print("\n[slow motion]")
	TimeScale.reset()
	TimeScale.slow(&"duck", 0.1)
	TimeScale.slow(&"show", 0.3)
	_check(is_equal_approx(Engine.time_scale, 0.1), "two slow-mos: the slower one wins")
	TimeScale.release(&"duck")
	_check(is_equal_approx(Engine.time_scale, 0.3), "one ending doesn't cancel the other")
	TimeScale.set_base(2.0)
	_check(is_equal_approx(Engine.time_scale, 0.6), "the cheat speed still counts")
	TimeScale.reset()
	_check(Engine.time_scale == 1.0, "back to normal")


func _test_perk_effects() -> void:
	print("\n[skill effects]")
	var gs: Node = get_root().get_node(^"GameState")
	var bus: Node = get_root().get_node(^"EventBus")
	var b := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	var tree := load("res://data/skill_tree.tres") as SkillTreeDef
	var perks := load("res://data/perks.tres") as PerksDef
	_check(perks != null and perks.crit_multiplier > 1.0 and perks.grinder_every > 1 and perks.nitro_speed > 1.0, "perks.tres loads")

	# Golden Grinder: exactly every Nth crunch pays the big multiplier.
	gs.call(&"reset_progress", b, shop, tree)
	gs.call(&"grant_skill", tree.find(&"golden_grinder"))
	var recycler_script: GDScript = load("res://scripts/entities/Recycler.gd")
	var r: Node3D = recycler_script.new()
	get_root().add_child(r)
	var rdef := RecyclerDef.new()
	rdef.process_speed = 60.0
	rdef.queue_capacity = 1000
	var pd: PerksDef = perks.duplicate()
	pd.grinder_every = 5
	# (60 pieces a second would normally be paid in lumps: switch that off here.)
	var no_lumps := LateGameDef.new()
	no_lumps.lump_above_per_second = 1000.0
	r.call(&"setup", rdef, FeelDef.new(), b.trash_types, pd, no_lumps)
	var pays: Array[float] = []
	var on_recycled := func(_t: int, coins: float, _w: Vector3, _c: float) -> void: pays.append(coins)
	bus.connect(&"piece_recycled", on_recycled)
	for _i: int in 10:
		r.call(&"accept", 0)
	for _i: int in 60:
		r.call(&"_physics_process", 1.0 / 60.0)
	bus.disconnect(&"piece_recycled", on_recycled)
	r.free()
	var one: float = b.trash_types[0].value
	var right: bool = pays.size() == 10
	for i: int in pays.size():
		right = right and is_equal_approx(pays[i], one * (pd.grinder_multiplier if (i + 1) % 5 == 0 else 1.0))
	_check(right, "Golden Grinder: every 5th of 10 crunches pays x%.0f" % pd.grinder_multiplier)
	gs.call(&"reset_progress", b)

	# The boat: Nitro Gust, Quick Rudder, Narrow Keel.
	var d := load("res://data/boats/leaky_dinghy.tres") as BoatDef
	var boat := (load("res://scripts/entities/Boat.gd") as GDScript).new() as Node3D
	boat.set(&"boat_def", d)
	get_root().add_child(boat)
	boat.set(&"read_input", false)
	var dt: float = 1.0 / 60.0
	boat.call(&"place", 0.0, 0.0, 0.0)
	boat.set(&"throttle", 1.0)
	_sail(boat, 6.0, dt)
	var cruise: float = boat.call(&"forward_speed")
	boat.call(&"boost", perks.nitro_speed, perks.nitro_seconds, perks.nitro_punch)
	_sail(boat, perks.nitro_seconds * 0.9, dt)
	var fast: float = boat.call(&"forward_speed")
	_check(boat.call(&"is_boosting") and fast > cruise * 1.8, "Nitro Gust: %.2f -> %.2f m/s" % [cruise, fast])
	_sail(boat, 6.0, dt)
	_check(not boat.call(&"is_boosting") and absf(float(boat.call(&"forward_speed")) - cruise) < cruise * 0.1, "...and it wears off")
	var turned: Array[float] = []
	for m: float in [1.0, 1.15]:
		boat.call(&"place", 0.0, 0.0, 0.0)
		boat.call(&"set_turn_multiplier", m)
		boat.set(&"steer", 0.0)
		boat.set(&"throttle", 1.0)
		_sail(boat, 4.0, dt)
		boat.set(&"steer", 1.0)
		_sail(boat, 1.0, dt)
		turned.append(absf(float(boat.get(&"heading"))))
	_check(turned[1] > turned[0] * 1.08, "Quick Rudder turns faster (%.2f vs %.2f rad)" % [turned[1], turned[0]])
	boat.free()
	var big: PackedVector2Array = HullShape.footprint(d)
	var slim: PackedVector2Array = HullShape.footprint(d, 0.92)
	# (The first points are the outline; the rest run down the middle.)
	var smaller: bool = true
	for i: int in HullShape.OUTLINE_POINTS:
		smaller = smaller and absf(slim[i].x) <= absf(big[i].x) + 1e-5
	_check(smaller and slim[0].x < big[0].x * 0.95, "Narrow Keel squeezes through slimmer gaps")

	# Finding the thickest clump (Crane Autopilot).
	var f := TrashField.new()
	f.generate(b)
	_check(f.count_near(0.0, 0.0, b.start_pocket_radius) == 0 and f.count_near(0.0, 60.0, 4.0) > 0, "count_near: nothing in the pocket, plenty outside")
	var ducks: int = 0
	for ci: int in f.size * f.size:
		for s: int in f.count[ci]:
			if f.types[f.slot_type(ci, s)].is_jackpot:
				ducks += 1
	_check(ducks >= 100 and ducks <= 800, "golden ducks in the whole ocean: %d" % ducks)


func _test_wildlife_and_deckhand() -> void:
	print("\n[wildlife + deckhand]")
	var wd := load("res://data/wildlife.tres") as WildlifeDef
	var dd := load("res://data/deckhand.tres") as DeckhandDef
	_check(wd != null and wd.fish_schools > 0 and wd.gulls > 0 and wd.turtles > 0 and wd.dolphins > 0, "wildlife.tres loads")
	_check(dd != null and dd.body_scale > 0.0 and dd.cheer_time > 0.0, "deckhand.tres loads")
	var animals: Dictionary[String, ArrayMesh] = {
		"fish": CreatureModels.fish(), "flying gull": CreatureModels.gull_flying(),
		"sitting gull": CreatureModels.gull_perched(), "turtle": CreatureModels.turtle(),
		"dolphin": CreatureModels.dolphin(), "orca": CreatureModels.orca(), "whale": CreatureModels.whale(),
	}
	var ok: bool = true
	for animal: String in animals:
		var m: ArrayMesh = animals[animal]
		var box: AABB = m.get_aabb()
		# Every animal is longer than it is tall and centered sideways.
		var fine: bool = m.get_surface_count() > 0 and box.size.z > box.size.y and absf(box.get_center().x) < 0.02
		if not fine:
			printerr("    bad animal: %s %s" % [animal, box])
		ok = ok and fine
	_check(ok, "all %d animals build, facing forward" % animals.size())
	var faces: bool = true
	for part: StringName in [&"eyes_open", &"eyes_closed", &"eyes_happy", &"eyes_wide", &"brows_worried",
			&"mouth_smile", &"mouth_grin", &"mouth_worry", &"mouth_o", &"cheeks", &"sweat"]:
		var face: ArrayMesh = DeckhandModels.face_part(part)
		# On the front of the head: -Z is where the Deckhand looks.
		faces = faces and face.get_surface_count() > 0 and face.get_aabb().get_center().z < 0.0
	_check(faces, "every expression piece sits on the front of the face")
	for path: String in ["res://data/boats/leaky_dinghy.tres", "res://data/boats/fishing_skiff.tres", "res://data/boats/trawler.tres"]:
		var d := load(path) as BoatDef
		_check(BoatModels.perches(d.model_builder).size() >= 3, "%s has spots for gulls to land" % d.display_name)


# -----------------------------------------------------------------------------
# Phase 5: big clears, late-game boats/tools/recyclers, bulk payouts
# -----------------------------------------------------------------------------

func _test_big_clears() -> void:
	print("\n[big clears]")
	var late := load("res://data/late_game.tres") as LateGameDef
	var look := load("res://data/trash_look.tres") as TrashLookDef
	_check(late != null and late.pieces_per_frame > 0 and late.pieces_per_frame < look.mass_removal_threshold,
			"late_game.tres loads; a big clear takes %d a frame (under the renderer's %d rebuild line)" % [
			late.pieces_per_frame if late else 0, look.mass_removal_threshold])
	var b := load("res://data/balance.tres") as BalanceDef
	var field := TrashField.new()
	field.generate(b)
	# The biggest clump: a dense spot to work on.
	var top: PackedVector3Array = field.clumps(6, 1)
	var desc: bool = top.size() == 6
	for i: int in range(1, top.size()):
		desc = desc and top[i].y <= top[i - 1].y
	_check(desc, "clumps: the 6 biggest, biggest first (%d pieces in the top one)" % (int(top[0].y) if top.size() > 0 else 0))
	var spot := Vector2(top[0].x, top[0].z)
	var slack: float = field.cell_size * 0.71 + 1e-3
	# Circle: every cell holds trash, sits inside, nearest first.
	var cells := PackedInt32Array()
	var n: int = field.cells_in_circle(spot, 4.0, cells)
	var ok: bool = n > 10
	var last: float = -1.0
	for i: int in cells:
		var d: float = field.cell_center(field.cell_of_index(i)).distance_to(spot)
		ok = ok and field.count[i] > 0 and d <= 4.0 + slack and d >= last - 0.002
		last = d
	_check(ok, "cells_in_circle: %d cells, all inside, all holding trash, nearest first" % n)
	# Cone: every cell is ahead.
	var cone := PackedInt32Array()
	var half: float = deg_to_rad(30.0)
	field.cells_in_cone(spot, Vector2.RIGHT, 6.0, half, cone)
	var ahead: bool = cone.size() > 0
	for i: int in cone:
		var off: Vector2 = field.cell_center(field.cell_of_index(i)) - spot
		ahead = ahead and (off.length() <= slack or off.normalized().dot(Vector2.RIGHT) >= cos(half) - 1e-4)
	_check(ahead, "cells_in_cone: %d cells, all in front of the apex" % cone.size())
	# take_from_cell: INF empties a whole cell; the limit is respected.
	var c0: int = cells[0]
	var had: int = field.count[c0]
	var before: int = field.remaining
	var types := PackedInt32Array()
	var keys := PackedInt32Array()
	var got: int = field.take_from_cell(c0, spot, INF, 1000, types, keys)
	var keys_ok: bool = keys.size() == got
	for k: int in keys:
		keys_ok = keys_ok and k >= c0 * TrashField.SLOTS and k < (c0 + 1) * TrashField.SLOTS
	_check(got == had and field.count[c0] == 0 and field.remaining == before - had and types.size() == had and keys_ok,
			"take_from_cell empties a cell (%d pieces, types and slot keys listed)" % had)
	var c1: int = cells[1]
	var had1: int = field.count[c1]
	var got1: int = field.take_from_cell(c1, spot, INF, 2, types)
	_check(got1 == mini(2, had1) and field.count[c1] == had1 - got1, "take_from_cell stops at its limit")
	# A ClearJob eats a circle a frame's budget at a time, and leaves nothing inside.
	var job := ClearJob.new(field, spot, 5.0, 1 << 30, &"test")
	var start: int = field.remaining
	var steps: int = 0
	var within: bool = true
	while not job.is_done() and steps < 2000:
		types.clear()
		within = within and job.step(field, late.pieces_per_frame, types) <= late.pieces_per_frame
		steps += 1
	var probe: Array[Vector2i] = []
	var leftover: int = field.gather_capsule(Vector4(spot.x, spot.y, spot.x, spot.y), 4.95, 50, -1, probe)
	_check(job.is_done() and within and steps > 1 and job.taken == start - field.remaining and leftover == 0,
			"ClearJob: %d pieces in %d frames of at most %d, nothing left inside" % [job.taken, steps, late.pieces_per_frame])
	# Its limit, and its growing edge (reach_share).
	var spot2 := Vector2(top[1].x, top[1].z)
	var capped := ClearJob.new(field, spot2, 6.0, 50, &"test")
	while not capped.is_done():
		capped.step(field, late.pieces_per_frame, types)
	_check(capped.taken == 50, "a ClearJob stops at its piece limit")
	var spot3 := Vector2(top[2].x, top[2].z)
	var growing := ClearJob.new(field, spot3, 6.0, 1 << 30, &"test")
	growing.reach_share = 0.0
	growing.step(field, 100000, types)
	var far_left: int = field.gather_capsule(Vector4(spot3.x, spot3.y, spot3.x, spot3.y), 6.0, 5000, -1, probe)
	_check(not growing.is_done() and far_left > 0 and growing.pieces_left(field) > 0,
			"a growing clear only takes what its edge has reached (%d still waiting)" % far_left)


func _test_late_game_data() -> void:
	print("\n[late game data]")
	var boats: Array[BoatDef] = []
	for id: StringName in BOAT_IDS.slice(2): # From the Trawler up.
		boats.append(load("res://data/boats/%s.tres" % id) as BoatDef)
	var ladder: bool = true
	for i: int in range(1, boats.size()):
		var a: BoatDef = boats[i - 1]
		var c: BoatDef = boats[i]
		ladder = ladder and c.tier == a.tier + 1 and c.tool_slots == mini(c.tier, 8) and c.max_speed > a.max_speed \
				and c.camera_zoom > a.camera_zoom and c.waterline_half_width >= a.waterline_half_width
	_check(ladder, "ships 4-10: slots grow to eight, each faster and bigger, the camera pulls back")
	var pads_ok: bool = true
	for k: int in range(1, boats.size()):
		pads_ok = pads_ok and boats[k].drone_pads.size() >= 3 and boats[k].drone_pads.size() >= boats[k - 1].drone_pads.size()
	_check(pads_ok and boats[5].drone_pads.size() >= 8, "the ships have drone pads, more on bigger ones (the Ark: %d)" % boats[5].drone_pads.size())
	_check(not boats[1].has_boom_mounts and boats[2].has_boom_mounts and boats[3].has_boom_mounts and boats[3].has_uplink
			and boats[4].has_uplink and boats[5].has_uplink and boats[5].has_boom_mounts,
			"the Clipper and bigger have boom mounts; the Mothership and bigger have the laser uplink")
	var recyclers: Array[RecyclerDef] = []
	for id: String in ["rusty_compactor", "shredder", "steam_recycler", "plasma_recycler", "black_hole_recycler"]:
		recyclers.append(load("res://data/recyclers/%s.tres" % id) as RecyclerDef)
	var better: bool = true
	for i: int in range(1, recyclers.size()):
		var a: RecyclerDef = recyclers[i - 1]
		var c: RecyclerDef = recyclers[i]
		better = better and c.tier == a.tier + 1 and c.process_speed > a.process_speed \
				and c.value_multiplier > a.value_multiplier and c.queue_capacity > a.queue_capacity
	_check(better, "Recyclers 1-5: each faster, richer and roomier")
	var spaghetti: Array[bool] = []
	for r: RecyclerDef in recyclers:
		var l: RecyclerModels.Layout = RecyclerModels.layout(r.model_builder)
		spaghetti.append(l.spaghetti)
	_check(spaghetti == [false, false, false, false, true], "only the Black Hole spaghettifies")
	var shop := load("res://data/shop.tres") as ShopDef
	_check(shop.starting_recycler != null and shop.starting_recycler.tier == 1, "you start with the Rusty Compactor")
	var kinds: Array[StringName] = []
	var passive: Array[StringName] = []
	for u: UpgradeDef in shop.upgrades:
		if u.grants_tool != null:
			kinds.append(u.grants_tool.kind)
			if u.grants_tool.passive:
				passive.append(u.grants_tool.kind)
	_check(kinds.has(&"drones") and kinds.has(&"booms") and kinds.has(&"whirlpool") and kinds.has(&"laser"),
			"tools 6-9 are for sale (drones, booms, whirlpool, laser)")
	_check(passive == [&"drones", &"charges", &"booms", &"wake_net"], "drones, charges, booms and wake nets are passive")


func _test_late_game_progress() -> void:
	print("\n[late game progress]")
	var shop := load("res://data/shop.tres") as ShopDef
	var p := Progress.new(shop)
	var drones: UpgradeDef = shop.find(&"cleaner_drones")
	_check(not p.is_unlocked(drones, 0.0) and p.lock_reason(drones, 0.0) != "",
			"drones are locked on a small boat: \"%s\"" % p.lock_reason(drones, 0.0))
	p.apply(shop.find(&"mothership"), 1)
	_check(p.boat_tier() == 6 and p.slots.size() == 6, "the Mothership gives six tool slots")
	var before: Array[ToolDef] = p.slots.duplicate()
	p.apply(drones, 1)
	p.apply(shop.find(&"sweeper_booms"), 1)
	_check(p.owns_tool_kind(&"drones") and p.owns_tool_kind(&"booms") and p.slots == before
			and p.slot_of(&"cleaner_drones") == -1 and p.slot_of(&"sweeper_booms") == -1,
			"passive tools never take a hotbar slot")
	p.equip(p.tool_of_kind(&"drones"), 1)
	_check(p.slot_of(&"cleaner_drones") == -1, "...and can't be equipped")
	p.apply(shop.find(&"whirlpool_generator"), 1)
	_check(p.slot_of(&"whirlpool_generator") >= 0, "the Whirlpool Generator goes on the hotbar")
	_check(p.stat(Progress.DRONE_COUNT, 0.0) == 3.0, "three drones to start with")
	p.apply(shop.find(&"drone_count"), 2)
	_check(p.stat(Progress.DRONE_COUNT, 0.0) == 5.0, "More Drones x2 = five drones")
	# Recyclers: each one replaces a worse one; never a downgrade.
	_check(p.recycler.tier == 1, "a new game has the Rusty Compactor")
	var steam: UpgradeDef = shop.find(&"steam_recycler")
	_check(not p.is_unlocked(steam, 0.0), "the Steam Recycler needs the Shredder first")
	p.apply(shop.find(&"shredder"), 1)
	p.apply(steam, 1)
	_check(p.recycler.id == &"steam_recycler", "buying the Steam Recycler swaps it in")
	var q := Progress.new(shop)
	q.apply(shop.find(&"black_hole_recycler"), 1)
	q.apply(shop.find(&"shredder"), 1)
	_check(q.recycler.id == &"black_hole_recycler" and q.lock_reason(steam, 0.0) != "",
			"a worse Recycler never replaces a better one")


func _test_recycler_bulk() -> void:
	print("\n[recycler bulk]")
	var gs: Node = get_root().get_node(^"GameState")
	var bus: Node = get_root().get_node(^"EventBus")
	var b := load("res://data/balance.tres") as BalanceDef
	var shop := load("res://data/shop.tres") as ShopDef
	var tree := load("res://data/skill_tree.tres") as SkillTreeDef
	var late := load("res://data/late_game.tres") as LateGameDef
	gs.call(&"reset_progress", b, shop, tree)
	var r: Node3D = (load("res://scripts/entities/Recycler.gd") as GDScript).new()
	get_root().add_child(r)
	var hole := load("res://data/recyclers/black_hole_recycler.tres") as RecyclerDef
	r.call(&"setup", hole, FeelDef.new(), b.trash_types, null, late)
	var paid: Array[float] = [0.0, 0.0, 0.0]
	var on_bulk := func(pieces: int, coins: float, _w: Vector3) -> void:
		paid[0] += float(pieces)
		paid[1] += coins
		paid[2] += 1.0
	bus.connect(&"bulk_recycled", on_bulk)
	var coins_before: float = gs.get(&"coins")
	r.call(&"accept_bulk", 3000, 3000.0)
	_check(r.call(&"waiting") == 3000 and r.call(&"is_busy"), "a 3,000-piece haul waits in the backlog")
	for _i: int in 120:
		r.call(&"_physics_process", 1.0 / 60.0)
	var want: float = 3000.0 * hole.value_multiplier
	_check(int(paid[0]) == 3000 and absf(paid[1] - want) < 0.5 and not r.call(&"is_busy"),
			"the Black Hole crunches it all in 2 s and pays %s coins" % Economy.format_big(paid[1]))
	_check(paid[2] >= 3.0 and paid[2] <= 10.0, "...in a few lumps (%d payouts), not 3,000 tiny ones" % int(paid[2]))
	_check(absf(float(gs.get(&"coins")) - coins_before - want) < 0.5, "...and the coins land in your wallet")
	# A fast machine pays ordinary pieces in lumps too.
	paid[0] = 0.0
	paid[1] = 0.0
	paid[2] = 0.0
	for _i: int in 40:
		r.call(&"accept", 0)
	for _i: int in 60:
		r.call(&"_physics_process", 1.0 / 60.0)
	_check(int(paid[0]) == 40 and paid[2] <= 4.0, "40 pieces through the Black Hole: %d lump(s)" % int(paid[2]))
	bus.disconnect(&"bulk_recycled", on_bulk)
	r.free()
	gs.call(&"reset_progress", b)


## Every tool earns money, soon, whichever Recycler you own and however busy it
## is (the vacuum once waited minutes behind everything else).
func _test_every_tool_pays() -> void:
	print("\n[every tool pays]")
	var gs: Node = get_root().get_node(^"GameState")
	var b := load("res://data/balance.tres") as BalanceDef
	var late := load("res://data/late_game.tres") as LateGameDef
	gs.call(&"reset_progress", b, load("res://data/shop.tres"), load("res://data/skill_tree.tres"))
	const TICK: float = 1.0 / 60.0
	const BUSY: int = 100
	for machine: String in ["rusty_compactor", "shredder", "steam_recycler", "plasma_recycler", "black_hole_recycler"]:
		var def := load("res://data/recyclers/%s.tres" % machine) as RecyclerDef
		var late_ones := PackedStringArray()
		var wrong := PackedStringArray()
		var tools: int = 0
		for file: String in ResourceLoader.list_directory("res://data/tools"):
			var t := load("res://data/tools/" + file) as ToolDef
			if t == null:
				continue
			tools += 1
			var r: Node3D = (load("res://scripts/entities/Recycler.gd") as GDScript).new()
			get_root().add_child(r)
			r.call(&"setup", def, FeelDef.new(), b.trash_types, null, late)
			# A pile from your hands is already waiting, then this tool's catch.
			var before: float = gs.get(&"coins")
			for _i: int in BUSY:
				r.call(&"accept", 0)
			var n: int = maxi(t.pieces_per_action, 1)
			if t.kind == &"vacuum":
				n = roundi(CleanupTool.create(t, null).suction_rate())
			var bulk: bool = t.auto_deposit and t.kind != &"crane"
			if bulk:
				r.call(&"accept_bulk", n, float(n) * b.trash_types[0].value)
			else:
				for _i: int in n:
					r.call(&"accept", 0)
			var first: float = -1.0
			var done: float = -1.0
			for i: int in ceili((late.pay_within_seconds + 2.0) / TICK):
				r.call(&"_physics_process", TICK)
				if first < 0.0 and float(gs.get(&"coins")) > before:
					first = float(i) * TICK
				if done < 0.0 and int(r.call(&"waiting")) == 0:
					done = float(i) * TICK
			var want: float = float(BUSY + n) * b.trash_types[0].value * def.value_multiplier
			if first < 0.0 or first > 1.0 or done < 0.0 or done > late.pay_within_seconds + 0.5:
				late_ones.append("%s first %.1f s, all %.1f s" % [t.id, first, done])
			if absf(float(gs.get(&"coins")) - before - want) > 0.01 * want:
				wrong.append("%s %.1f of %.1f" % [t.id, float(gs.get(&"coins")) - before, want])
			r.free()
		_check(late_ones.is_empty(), "%s: %d tools pay in seconds, even when busy %s" % [machine, tools,
				", ".join(late_ones)])
		_check(wrong.is_empty() and tools >= 13, "%s: ...and the full price %s" % [machine, ", ".join(wrong)])
	# Holding the vacuum for 20 s while the belt keeps feeding the slowest machine.
	var slow: Node3D = (load("res://scripts/entities/Recycler.gd") as GDScript).new()
	get_root().add_child(slow)
	slow.call(&"setup", load("res://data/recyclers/rusty_compactor.tres"), FeelDef.new(), b.trash_types, null, late)
	var taken: int = 0
	var most: int = 0
	for i: int in 1200:
		if i % 12 == 0:
			slow.call(&"accept_bulk", 5, 5.0)
			taken += 5
		if i % 20 == 0:
			slow.call(&"accept", 0)
		slow.call(&"_physics_process", TICK)
		most = maxi(most, int(slow.get(&"bulk_pieces")))
	_check(most <= ceili(25.0 * (late.pay_within_seconds + 1.0)),
			"20 s of vacuuming on the Rusty Compactor: never more than %d of %d pieces waiting" % [most, taken])
	slow.free()
	gs.call(&"reset_progress", b)


# -----------------------------------------------------------------------------
# Phase 5.5: walking the deck, the Autopilot, the bigger level caps.

const BOAT_IDS: Array[StringName] = [&"leaky_dinghy", &"fishing_skiff", &"trawler",
		&"cleanup_barge", &"eco_clipper", &"mothership", &"tidebreaker", &"ocean_ark", &"harbor_sentinel", &"horizon"]


## Runs the walker for `seconds` with the same wish (and jumps when asked).
func _walk(walker: Node, seconds: float, wish: Vector2, jump: bool = false) -> void:
	var dt: float = 1.0 / 60.0
	var t: float = 0.0
	while t < seconds:
		walker.call(&"step", dt, wish, jump)
		t += dt


func _test_deck_walking() -> void:
	print("\n[deck walking]")
	var deck := load("res://data/deck.tres") as DeckDef
	_check(deck != null, "deck walking data loads")
	if deck == null:
		return
	var boat_script := load("res://scripts/entities/Boat.gd") as GDScript
	var walker_script := load("res://scripts/systems/DeckWalker.gd") as GDScript
	for id: StringName in BOAT_IDS:
		var d := load("res://data/boats/%s.tres" % id) as BoatDef
		if d == null:
			_check(false, "%s data loads" % id)
			continue
		var boat := boat_script.new() as Node3D
		boat.set(&"boat_def", d)
		get_root().add_child(boat)
		boat.set(&"read_input", false)
		boat.call(&"place", 0.0, 0.0, 0.0)
		var map: DeckMap = BoatModels.deck_map(d.model_builder)
		var walker := walker_script.new() as Node
		walker.set(&"read_input", false)
		get_root().add_child(walker)
		walker.call(&"setup", deck, boat, map)
		var t: Vector3 = d.stand_position
		var feet: Vector3 = walker.get(&"pos")
		_check(feet.distance_to(t) < 0.01 and bool(walker.get(&"at_tiller")), "%s: you start at the tiller" % id)
		var floor_at_tiller: float = map.surface_at(t.x, t.z, deck.body_radius)
		_check(absf(floor_at_tiller - t.y) < 0.03, "%s: you can stand at the tiller (floor %.2f, feet %.2f)" % [id, floor_at_tiller, t.y])
		var c: Vector3 = map.center
		_check(absf(map.surface_at(c.x, c.z, deck.body_radius) - c.y) < 0.03, "%s: the deck centre is open floor" % id)
		_check(map.surface_at(map.deck_half_width(0.0) + 3.0, 0.0, 0.0) == -INF, "%s: beside the boat is open sea" % id)
		# Let go of the tiller and wander: forward, then into the side rail.
		walker.call(&"toggle_tiller")
		_check(not bool(walker.get(&"at_tiller")) and not bool(boat.get(&"at_helm")), "%s: F lets go of the tiller" % id)
		var splashes: Array[int] = [0]
		var on_splash := func(_where: Vector3) -> void: splashes[0] += 1
		walker.connect(&"fell_overboard", on_splash)
		_walk(walker, 4.0, Vector2(0.0, -1.0))
		var p: Vector3 = walker.get(&"pos")
		_check(p.z < t.z - 0.5 and map.over_boat(p.x, p.z), "%s: you walk toward the bow and stay aboard (z %.2f)" % [id, p.z])
		walker.call(&"_back_on_deck")
		_walk(walker, 3.0, Vector2(1.0, 0.0))
		p = walker.get(&"pos")
		_check(splashes[0] == 0 and absf(p.x) <= map.deck_half_width(p.z) + 0.01,
				"%s: the rail stops you walking off (x %.2f, deck edge %.2f)" % [id, p.x, map.deck_half_width(p.z)])
		# Jump over it: splash, then back at the deck centre.
		var tries: int = 0
		while splashes[0] == 0 and tries < 6:
			walker.call(&"step", 1.0 / 60.0, Vector2(1.0, 0.0), true)
			# (Stop pushing the moment you splash: from a big ship's high
			# deck the fall can take longer than one try.)
			var frames: int = 0
			while splashes[0] == 0 and frames < 54:
				walker.call(&"step", 1.0 / 60.0, Vector2(1.0, 0.0), false)
				frames += 1
			tries += 1
		_check(splashes[0] == 1, "%s: jumping over the rail drops you in the sea (rail top %.2f, floor %.2f)" % [
				id, map.rail_top(p.z), p.y])
		_walk(walker, deck.overboard_seconds, Vector2.ZERO)
		p = walker.get(&"pos")
		_check(p.distance_to(c) < 0.01 and not bool(walker.call(&"is_overboard")), "%s: after the splash you're back at the deck centre" % id)
		# Land right on top of the rail: you can still step off into the sea.
		var rz: float = c.z
		var rx: float = map.deck_half_width(rz) + map.wall * 0.5 + deck.body_radius
		walker.set(&"pos", Vector3(rx, map.rail_top(rz), rz))
		walker.set(&"on_ground", true)
		_walk(walker, 1.5, Vector2(1.0, 0.0))
		_check(splashes[0] == 2, "%s: standing on the rail top, you can step off into the sea" % id)
		_walk(walker, deck.overboard_seconds, Vector2.ZERO)
		# Walk back to the tiller (up the stair on the ships) and take it.
		var guard: int = 0
		var route: PackedVector3Array = map.waypoints.duplicate()
		route.append(t)
		var leg: int = 0
		while not bool(walker.call(&"near_tiller")) and guard < 1500:
			var here: Vector3 = walker.get(&"pos")
			var goal: Vector3 = route[leg]
			if leg < route.size() - 1 and Vector2(goal.x - here.x, goal.z - here.z).length() < 0.15:
				leg += 1
				goal = route[leg]
			walker.call(&"step", 1.0 / 60.0, Vector2(goal.x - here.x, goal.z - here.z).normalized(), false)
			guard += 1
		walker.call(&"toggle_tiller")
		_walk(walker, deck.tiller_glide + 0.1, Vector2.ZERO)
		_check(bool(walker.get(&"at_tiller")) and (walker.get(&"pos") as Vector3).distance_to(t) < 0.01,
				"%s: walk back and F takes the tiller again (%.1f s)" % [id, guard / 60.0])
		if ShipModels.is_ship(d.model_builder):
			walker.call(&"toggle_tiller")
			_test_bridge_edges(walker, map, deck, ShipModels.plan(d.model_builder))
		walker.disconnect(&"fell_overboard", on_splash)
		walker.free()
		boat.free()


## Reproduce the Ark fall on both sides, then try the same route on
## every ship that has a raised bridge. These use real walking ticks.
func _test_bridge_edges(walker: Node, map: DeckMap, deck: DeckDef, p: ShipModels.Plan) -> void:
	var top: float = p.bridge_y()
	var front: float = p.house_front
	var mid: float = (front + p.stair_bottom()) * 0.5
	var rear: float = p.stern_z()
	var side_z: float = front + 0.8
	var radius: float = deck.body_radius
	for side: float in [-1.0, 1.0]:
		var label: String = "%s %s" % [p.id, "port" if side < 0.0 else "starboard"]
		if p.id == &"ocean_ark":
			_check(is_equal_approx(map.surface_at(side * 4.25, 6.0, radius), top),
					"%s: visible planks at the recorded fall support your feet" % label)
		var x: float = side * (p.half_width - 0.8)
		var pos: Vector3 = _walk_from(walker, Vector3(x, top, side_z), Vector2(side, 0.0))
		_check(is_equal_approx(pos.y, top) and absf(pos.x) > p.half_width - 0.35
				and absf(pos.x) < p.half_width - radius, "%s: walk to the upper side rail without dropping" % label)
		var edge: Vector3 = pos
		pos = _walk_from(walker, Vector3(x, top, side_z), Vector2.UP)
		_check(is_equal_approx(pos.y, top) and pos.z > front and pos.z < front + 0.3,
				"%s: front rail beside the stair stops you" % label)
		pos = _walk_from(walker, Vector3(x, top, side_z), Vector2(side, -1.0).normalized())
		_check(is_equal_approx(pos.y, top) and pos.z > front and absf(pos.x) < p.half_width,
				"%s: no seam through the front corner" % label)
		var stern_x: float = side * (p.stations[-1].y - 0.4)
		pos = _walk_from(walker, Vector3(stern_x, top, rear - 0.7), Vector2.DOWN)
		_check(is_equal_approx(pos.y, top) and pos.z < rear and pos.z > rear - 0.3,
				"%s: stern rail stops you" % label)
		pos = _walk_from(walker, Vector3(x, p.deck_y, front - 0.5), Vector2.DOWN)
		_check(is_equal_approx(pos.y, p.deck_y) and pos.z <= front - radius,
				"%s: cannot walk through the deckhouse wall from below" % label)
		# Jumping against the house from below must not use the upper
		# rail to teleport onto the roof, even on the shortest ship.
		walker.call(&"step", 1.0 / 60.0, Vector2.DOWN, true)
		_walk(walker, 1.0, Vector2.DOWN)
		pos = walker.get(&"pos")
		_check(is_equal_approx(pos.y, p.deck_y) and pos.z <= front - radius,
				"%s: no vault through the deckhouse wall" % label)
		var half_y: float = (p.deck_y + top) * 0.5
		pos = _walk_from(walker, Vector3(0.0, half_y, mid), Vector2(side, 0.0))
		_check(is_equal_approx(pos.y, half_y) and absf(pos.x) < ShipModels.STAIR_HALF_WIDTH,
				"%s: handrail keeps you on the stairs" % label)
		walker.set(&"pos", edge)
		walker.set(&"velocity", Vector2.ZERO)
		var outward := Vector2(side, 0.0)
		walker.call(&"step", 1.0 / 60.0, outward, true)
		for tick: int in 120:
			if bool(walker.call(&"is_overboard")):
				break
			walker.call(&"step", 1.0 / 60.0, outward, false)
		_check(bool(walker.call(&"is_overboard")), "%s: an intentional jump still clears the upper rail" % label)
		_walk(walker, deck.overboard_seconds, Vector2.ZERO)
		_check((walker.get(&"pos") as Vector3).is_equal_approx(map.center), "%s: recover on the working deck" % label)
	var down: Vector3 = _walk_from(walker, Vector3(0.0, top, front + 0.3), Vector2.UP,
			(front - p.stair_bottom() + 0.75) / deck.walk_speed)
	_check(is_equal_approx(down.y, p.deck_y) and down.z < p.stair_bottom(), "%s: walk down the open stair" % p.id)


func _walk_from(walker: Node, start: Vector3, wish: Vector2, seconds: float = 0.75) -> Vector3:
	walker.set(&"pos", start)
	walker.set(&"velocity", Vector2.ZERO)
	walker.set(&"vy", 0.0)
	walker.set(&"on_ground", true)
	_walk(walker, seconds, wish)
	return walker.get(&"pos")


func _test_autopilot() -> void:
	print("\n[autopilot]")
	var deck := load("res://data/deck.tres") as DeckDef
	var b := load("res://data/balance.tres") as BalanceDef
	var d := load("res://data/boats/fishing_skiff.tres") as BoatDef
	if deck == null or b == null or d == null:
		_check(false, "autopilot data available")
		return
	var boat_script := load("res://scripts/entities/Boat.gd") as GDScript
	var boat := boat_script.new() as Node3D
	boat.set(&"boat_def", d)
	get_root().add_child(boat)
	boat.set(&"read_input", false)
	boat.call(&"place", 0.0, 0.0, 0.0)
	var pilot := Autopilot.new(deck, null)
	var bn := boat as Node3D
	_check(pilot.command(bn.global_position, 0.0, d, 0.016) == Vector2.ZERO, "no Autopilot: letting go coasts (no throttle)")
	pilot.level = 1
	pilot.engage(0.8, 0.3)
	var cmd: Vector2 = pilot.command(bn.global_position, 0.0, d, 0.016)
	_check(is_equal_approx(cmd.x, 0.8), "Cruise Control keeps your sail setting")
	# Heading grows to the left; steer + turns right. Wanted 0.3 = a bit left.
	_check(cmd.y < 0.0, "Cruise Control steers back to the heading you left it on (steers %+.2f)" % cmd.y)
	# Trash Seeker: a cleared bay, trash all around it. The skiff, then the
	# Ocean Ark (fast and heavy: it has to start braking much earlier).
	var f := TrashField.new()
	f.generate(b)
	pilot.field = f
	pilot.level = 2
	boat.set(&"field", f)
	var dt: float = 1.0 / 60.0
	for boat_path: String in ["res://data/boats/fishing_skiff.tres", "res://data/boats/ocean_ark.tres"]:
		var sd := load(boat_path) as BoatDef
		boat.call(&"change_def", sd)
		boat.call(&"place", 0.0, 0.0, 0.0)
		f.clear_nearest(Vector2.ZERO, 1 << 30, 12.0 + sd.hull_half_length * 2.0)
		pilot.engage(0.0, 0.0)
		var t: float = 0.0
		var start: Vector3 = bn.global_position
		while t < 30.0:
			var c: Vector2 = pilot.command(bn.global_position, float(boat.get(&"heading")), sd, dt,
					float(boat.call(&"forward_speed")))
			boat.set(&"throttle", c.x)
			boat.set(&"steer", c.y)
			boat.call(&"_sail", dt)
			t += dt
		var moved: float = bn.global_position.distance_to(start)
		_check(pilot.target != Vector2.INF, "%s: Trash Seeker finds trash past a cleared bay" % sd.display_name)
		var seg: Vector4 = HullShape.hull_segment(sd, bn.global_position, float(boat.get(&"heading")))
		var gap: float = HullShape.distance_to_segment(pilot.target, seg) - sd.waterline_half_width
		_check(moved > 5.0 and gap >= -0.2 and gap <= deck.seek_stop_gap + 0.6,
				"%s: Trash Seeker sails to it and stops beside it (moved %.1f m, %.2f m from the hull)" % [
				sd.display_name, moved, gap])
		_check(absf(float(boat.call(&"forward_speed"))) < 0.4, "...and waits there (speed %.2f)" %
				float(boat.call(&"forward_speed")))
	boat.call(&"change_def", d)
	# Cruise Control holds your SPEED: let go while still speeding up and the
	# boat neither keeps speeding up nor slows down.
	f.clear_nearest(Vector2.ZERO, 1 << 30, 40.0)
	boat.call(&"place", 0.0, 0.0, 0.0)
	boat.set(&"steer", 0.0)
	boat.set(&"throttle", 1.0)
	for _i: int in 50:
		boat.call(&"_sail", dt)
	var v0: float = boat.call(&"forward_speed")
	boat.set(&"throttle", float(boat.call(&"cruise_throttle")))
	for _i: int in 150:
		boat.call(&"_sail", dt)
	var v1: float = boat.call(&"forward_speed")
	_check(v0 > 0.5 and v0 < d.max_speed * 0.9 and absf(v1 - v0) < v0 * 0.1,
			"Cruise Control keeps the speed you let go at (%.2f -> %.2f m/s, top %.1f)" % [v0, v1, d.max_speed])
	_test_seeker_navigation(boat, deck, b)
	boat.free()


func _test_seeker_navigation(boat: Node3D, deck: DeckDef, balance: BalanceDef) -> void:
	# One distant cell on an otherwise empty, non-chunk-aligned chart. Chat
	# dumps and helpers use the same add/remove calls as these tests.
	var b := balance.duplicate() as BalanceDef
	b.grid_size = 126
	b.total_trash = 0
	b.min_per_cell = 0
	var f := TrashField.new()
	f.generate(b)
	var pilot := Autopilot.new(deck, f)
	pilot.level = 2
	var ark := load("res://data/boats/ocean_ark.tres") as BoatDef
	var dt: float = 1.0 / 60.0
	var far: int = f.count.size() - 1
	var near: int = f.index_of(f.world_to_cell(0.0, -18.0))
	var aft: int = f.index_of(f.world_to_cell(0.0, 16.0))
	var idle: Vector2 = pilot.command(Vector3.ZERO, 0.0, ark, dt)
	_check(idle == Vector2.ZERO and pilot.target == Vector2.INF, "Trash Seeker rests on an empty ocean")
	f.add_piece(far, 0)
	pilot.command(Vector3.ZERO, 0.0, ark, dt)
	var corner: Vector2 = f.cell_center(f.cell_of_index(far))
	_check(pilot.target == corner and corner.length() > deck.seek_radius, "a distant chat dump restarts the pilot across a cleared bay")
	f.add_piece(near, 0)
	pilot.command(Vector3.ZERO, 0.0, ark, deck.seek_every)
	_check(pilot.target == f.cell_center(f.cell_of_index(near)), "a closer dump becomes the new target")
	f.remove_piece(near, 0)
	pilot.command(Vector3.ZERO, 0.0, ark, dt)
	_check(pilot.target == corner, "when a helper empties the cell the pilot reroutes on the next tick")
	f.remove_piece(far, 0)
	f.add_piece(near, 0)
	f.add_piece(aft, 0)
	pilot.sweep_reach = ark.waterline_half_length
	var sweep: Vector2 = pilot.command(Vector3.ZERO, 0.0, ark, dt)
	_check(pilot.target.y < 0.0 and sweep.x > 0.0, "booms prefer the lane ahead over a closer piece behind")
	f.remove_piece(aft, 0)
	var beside := Vector3(0.0, 0.0, -4.0)
	var pushing: Vector2 = pilot.command(beside, 0.0, ark, dt)
	pilot.sweep_reach = 0.0
	var waiting: Vector2 = pilot.command(beside, 0.0, ark, dt)
	_check(pushing.x > 0.1 and waiting.x == 0.0, "at the same patch, keep sweeping with booms but wait for hand tools without them")
	f.remove_piece(near, 0)
	# Use real hull collisions, with the bow pointed straight into each
	# corner. Both the bow and stern need room during the turn.
	boat.call(&"change_def", ark)
	boat.set(&"autopilot", pilot)
	boat.set(&"field", f)
	boat.set(&"read_input", true)
	var extent: float = 0.0
	for p: Vector2 in HullShape.footprint(ark):
		extent = maxf(extent, absf(HullShape.to_world(p, 0.0, 0.0, PI * 0.25).x))
	for axis: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var start: Vector2 = axis * (-f.origin.x - extent - 0.25)
		var angle: float = atan2(-axis.x, -axis.y)
		var drop: Vector2 = start - axis * 22.0
		var i: int = f.index_of(f.world_to_cell(drop.x, drop.y))
		f.add_piece(i, 0)
		boat.call(&"place", start.x, start.y, angle)
		boat.set(&"at_helm", false)
		var bumps: int = int(boat.get(&"bumps"))
		var fits: bool = true
		for tick: int in 60 * 25:
			boat.call(&"sail_step", dt)
			if tick % 15 == 0:
				fits = fits and bool(boat.call(&"fits", boat.global_position.x, boat.global_position.z, boat.get(&"heading")))
		var seg: Vector4 = HullShape.hull_segment(ark, boat.global_position, float(boat.get(&"heading")))
		var gap: float = HullShape.distance_to_segment(f.cell_center(f.cell_of_index(i)), seg) - ark.waterline_half_width
		_check(fits and gap >= -0.2 and gap < deck.seek_stop_gap + 0.6 and bumps == int(boat.get(&"bumps"))
				and absf(float(boat.call(&"forward_speed"))) < 0.4 and f.count[i] == 1,
				"Ark leaves corner %s without bumping and stops beside the piece (gap %.2f m)" % [axis, gap])
		boat.set(&"at_helm", true)
		boat.call(&"sail_step", dt)
		_check(is_zero_approx(float(boat.get(&"throttle"))) and is_zero_approx(float(boat.get(&"steer"))),
				"taking the tiller returns control immediately")
		f.remove_piece(i, 0)
	_test_seeker_booms(boat, pilot, b, ark)


func _test_seeker_booms(boat: Node3D, pilot: Autopilot, b: BalanceDef, ark: BoatDef) -> void:
	# A swept lane narrower than the ship's turning circle used to pin the
	# stern. Check actual catches after the turn, not just throttle or speed.
	var boom_script := load("res://scripts/entities/SweeperBooms.gd") as GDScript
	var booms := boom_script.new() as Node3D
	var late := load("res://data/late_game.tres") as LateGameDef
	var gear := load("res://data/tools/sweeper_booms.tres") as ToolDef
	booms.set(&"boat", boat)
	booms.set(&"late", late)
	booms.set(&"_tool", CleanupTool.create(gear, null))
	pilot.sweep_reach = gear.reach * cos(deg_to_rad(late.boom_angle_deg)) - ark.boom_mount.z
	b.grid_size = 96
	b.start_pocket_radius = 18.0
	b.lucky_duck_distance = 0.0
	for dense: bool in [true, false]:
		b.min_per_cell = 1 if dense else 0
		b.total_trash = 60000 if dense else 0
		var f := TrashField.new()
		f.generate(b)
		if not dense:
			f.add_piece(f.index_of(f.world_to_cell(-6.5, -2.5)), 0)
		booms.set(&"_timer", 0.0)
		booms.set(&"_allowance", 0.0)
		pilot.field = f
		booms.set(&"field", f)
		boat.set(&"field", f)
		boat.call(&"place", 0.0, 0.0, 0.0)
		boat.set(&"at_helm", false)
		var halfway: int = 0
		var caught: int = 0
		var dt: float = 1.0 / 60.0
		for tick: int in 60 * 30:
			boat.call(&"sail_step", dt)
			var xf := Transform3D(Basis(Vector3.UP, float(boat.get(&"heading"))), boat.global_position)
			if bool(booms.call(&"_collect", dt, xf)):
				caught += (booms.get(&"_types") as PackedInt32Array).size()
			if tick == 60 * 15:
				halfway = caught
			if f.remaining == 0:
				break
		_check(caught == f.removed and caught + f.remaining == f.total_trash, "only the boom catch counts as cleaned, not ploughed pieces")
		if dense:
			_check(halfway > 0 and caught > halfway, "Ark keeps sweeping after reaching the boundary (%d then %d)" % [halfway, caught])
		else:
			_check(caught == 1, "booms pick up a final stray beside the ship rather than circling it")
		boat.set(&"at_helm", true)
	booms.free()


func _test_level_caps() -> void:
	print("\n[level caps]")
	var shop := load("res://data/shop.tres") as ShopDef
	if shop == null:
		_check(false, "shop data available")
		return
	var at_25: int = 0
	for u: UpgradeDef in shop.upgrades:
		if u.max_level >= 25:
			at_25 += 1
		if u.stat == &"" or u.max_level < 2:
			continue
		# Every level moves the same way (up, or down for cooldowns).
		var ups: int = 0
		var downs: int = 0
		for lv: int in range(1, u.max_level + 1):
			var change: float = u.value_at(lv) - u.value_at(lv - 1)
			if change > 1e-6:
				ups += 1
			elif change < -1e-6:
				downs += 1
		if ups > 0 and downs > 0:
			_check(false, "%s: every level moves the same way" % u.id)
	_check(at_25 >= 15, "most upgrades now go to level 25 (%d do)" % at_25)
	var arms: UpgradeDef = shop.find(&"longer_arms")
	if arms != null:
		var top: float = arms.value_at(arms.max_level)
		_check(top < 5.0, "tapering keeps Longer Arms sensible at level %d (+%.1f m)" % [arms.max_level, top])
	var range_up: UpgradeDef = shop.find(&"drone_range")
	_check(range_up != null and range_up.requires == &"cleaner_drones", "Drone Range needs the drones first")
	var pilot: UpgradeDef = shop.find(&"autopilot")
	_check(pilot != null and pilot.max_level == 2 and is_equal_approx(pilot.value_at(2), 2.0), "Autopilot has two levels")


## Fills cell `j` up to `n` pieces by moving them in from far-off cells.
func _fill_cell(f: TrashField, j: int, n: int, source: Vector2i) -> void:
	var src: Vector2i = source
	while f.count[j] < n:
		var i: int = f.index_of(src)
		if f.alive[i] == 0:
			src.x += 1
			continue
		for slot: int in TrashField.SLOTS:
			if f.is_slot_alive(i, slot):
				f.move_piece(i, slot, j)
				break


# -----------------------------------------------------------------------------
# Phase 5.5: Depth Charge Racks and extra cranes
# -----------------------------------------------------------------------------

## The 100% win dance (Phase 5.5): everyone in step, nobody through a hull.
func _test_win_dance() -> void:
	print("\n[win dance]")
	var d := load("res://data/wildlife.tres") as WildlifeDef
	if d == null:
		_check(false, "wildlife data available")
		return
	_check(is_equal_approx(WinDance.length_seconds(d), WinDance.FINALE_END * 60.0 / d.dance_bpm),
			"the dance is 8 bars of 4 beats (%.1f s at %d bpm)" % [WinDance.length_seconds(d), int(d.dance_bpm)])
	_check(WinDance.beat_at(d.dance_lead_in, d) == 0.0 and WinDance.beat_at(0.0, d) < 0.0,
			"the first beat comes after the lead-in")
	var pose := WinDance.Pose.new()
	var hull := Vector2(1.0, 2.0)
	var fish: int = d.fish_schools * d.fish_per_school
	# In step: every fish at the same height at the same moment.
	for b: float in [6.5, 7.25, 24.5, 30.0]:
		var lo: float = INF
		var hi: float = -INF
		for i: int in fish:
			WinDance.pose_into(pose, WinDance.Kind.FISH, i, fish, b, hull, d)
			lo = minf(lo, pose.pos.y)
			hi = maxf(hi, pose.pos.y)
		_check(hi - lo < 0.001 and hi > 0.05, "beat %.2f: every fish hops together (%.2f m up)" % [b, hi])
	# The conga: a wave rolls round the ring (some up, some down).
	var up: int = 0
	for i: int in fish:
		WinDance.pose_into(pose, WinDance.Kind.FISH, i, fish, 15.5, hull, d)
		up += 1 if pose.pos.y > 0.05 else 0
	var fifth: int = floori(float(fish) * 0.2)
	_check(up > fifth and up < fish - fifth, "the conga: a wave rolls through the fish (%d of %d up)" % [up, fish])
	# Dolphins take turns in the bounce, all leap together in the spin.
	var air: Array[bool] = []
	for k: int in 4:
		WinDance.pose_into(pose, WinDance.Kind.DOLPHIN, k, 4, 9.0, hull, d)
		air.append(pose.pos.y > 0.5)
	_check(air[0] and air[2] and not air[1] and not air[3], "the bounce: every other dolphin leaps")
	var all_up: bool = true
	for k: int in 4:
		WinDance.pose_into(pose, WinDance.Kind.DOLPHIN, k, 4, 25.0, hull, d)
		all_up = all_up and pose.pos.y > 1.0
	_check(all_up, "the spin: the dolphins leap together")
	# The finale: everybody jumps at once, the humpback only now.
	var jumping: bool = true
	for kind: WinDance.Kind in [WinDance.Kind.FISH, WinDance.Kind.TURTLE, WinDance.Kind.DOLPHIN, WinDance.Kind.ORCA]:
		for k: int in 3:
			WinDance.pose_into(pose, kind, k, 3, 30.0, hull, d)
			jumping = jumping and pose.pos.y > 0.2
	_check(jumping, "the finale: everyone jumps at once")
	WinDance.pose_into(pose, WinDance.Kind.WHALE, 0, 1, 12.0, hull, d)
	var hidden: bool = not pose.shown
	WinDance.pose_into(pose, WinDance.Kind.WHALE, 0, 1, 29.5, hull, d)
	_check(hidden and pose.shown and pose.pos.y > 0.0 and pose.pos.z < -hull.y - 5.0,
			"the humpback waits for the finale, then breaches past the bow")
	WinDance.pose_into(pose, WinDance.Kind.FISH, 0, fish, WinDance.FINALE_END - 0.01, hull, d)
	_check(pose.pos.y < -1.5, "at the end everyone dives away")
	# Nobody swims through a hull, on any boat, at any beat.
	var worst: float = INF
	var worst_where: String = ""
	var kinds: Array[WinDance.Kind] = [WinDance.Kind.FISH, WinDance.Kind.TURTLE, WinDance.Kind.DOLPHIN,
			WinDance.Kind.ORCA, WinDance.Kind.GULL]
	var counts: Array[int] = [fish, d.turtles, d.dolphins, d.orcas, d.gulls]
	for id: String in BOAT_IDS:
		var bd := load("res://data/boats/%s.tres" % id) as BoatDef
		var h := Vector2(bd.hull_half_width, bd.hull_half_length)
		var seg: Vector4 = HullShape.hull_segment(bd, Vector3.ZERO, 0.0)
		var b: float = -2.0
		while b < WinDance.FINALE_END:
			for j: int in kinds.size():
				for k: int in counts[j]:
					WinDance.pose_into(pose, kinds[j], k, counts[j], b, h, d)
					var gap: float = HullShape.distance_to_segment(Vector2(pose.pos.x, pose.pos.z), seg) - bd.hull_half_width
					if gap < worst:
						worst = gap
						worst_where = "%s, %s at beat %.2f" % [id, WinDance.Kind.keys()[kinds[j]], b]
			b += 0.25
	_check(worst > 0.8, "every dancer stays clear of every hull (closest %.2f m: %s)" % [worst, worst_where])


func _test_charges_and_cranes() -> void:
	print("\n[depth charges and cranes]")
	# The crane's telescope: its sections add up to the full reach, and at full
	# stretch each one still has a hand-width tucked inside the one before it.
	var crane_consts: Dictionary = (load("res://scripts/entities/DeckCrane.gd") as GDScript).get_script_constant_map()
	var travel: Array[float] = ToolModels.CRANE_STAGE_TRAVEL
	var reach: float = 0.0
	var tucked: float = ToolModels.CRANE_JIB_OUTER - travel[0]
	for k: int in travel.size():
		reach += travel[k]
		if k > 0:
			tucked = minf(tucked, ToolModels.CRANE_STAGE_LENGTH - travel[k])
	_check(is_equal_approx(reach, float(crane_consts["MAX_EXTEND"])) and tucked >= 0.25,
			"the crane's arm reaches %.1f m out in %d sections and never comes apart (%.2f m always tucked in)"
			% [reach, travel.size(), tucked])
	var shop := load("res://data/shop.tres") as ShopDef
	var late := load("res://data/late_game.tres") as LateGameDef
	var b := load("res://data/balance.tres") as BalanceDef
	if shop == null or late == null or b == null:
		_check(false, "depth charge data available")
		return
	var charges: UpgradeDef = shop.find(&"depth_charges")
	_check(charges != null and charges.grants_tool != null and charges.grants_tool.kind == &"charges"
			and charges.grants_tool.passive and charges.requires_boat_tier == 3,
			"Depth Charge Racks: an automatic tool that needs a Trawler")
	var needs: bool = true
	for id: StringName in [&"charge_radius", &"charge_reload", &"charge_racks"]:
		var u: UpgradeDef = shop.find(id)
		needs = needs and u != null and u.requires == &"depth_charges"
	_check(needs, "Blast Radius, Reload Speed and Extra Racks need the racks first")
	var reload: UpgradeDef = shop.find(&"charge_reload")
	_check(reload.value_at(25) < reload.value_at(0) and reload.value_at(25) > 0.1,
			"Reload Speed shortens the wait (x%.2f at level 25), never to nothing" % reload.value_at(25))
	# Racks and crane spots grow with the boats.
	var racks: Array[int] = []
	var crane_spots: Array[int] = []
	for id: String in BOAT_IDS:
		var d := load("res://data/boats/%s.tres" % id) as BoatDef
		racks.append(d.charge_mounts.size())
		crane_spots.append(d.crane_mounts.size())
	var grows: bool = racks[0] == 0 and racks[1] == 0 and racks[2] >= 1
	var cranes_grow: bool = crane_spots[0] == 0 and crane_spots[1] == 1
	for k: int in range(1, racks.size()):
		grows = grows and racks[k] >= racks[k - 1]
		cranes_grow = cranes_grow and crane_spots[k] >= crane_spots[k - 1]
	_check(grows, "no racks on the dinghy or skiff; bigger boats carry as many or more (%s)" % str(racks))
	_check(cranes_grow and crane_spots[crane_spots.size() - 1] >= 2,
			"crane spots: none on the dinghy, one on the skiff, more on big ships (%s)" % str(crane_spots))
	var extra: UpgradeDef = shop.find(&"extra_crane")
	_check(extra != null and extra.requires == &"claw_crane" and extra.stat == &"extra_cranes",
			"Extra Crane needs the Claw Crane")
	var p := Progress.new(shop)
	p.apply(extra, 2)
	_check(p.stat(Progress.EXTRA_CRANES, 0.0) == 2.0, "Extra Crane x2 = two more cranes")
	# Aiming: each side picks the thickest trash on its own side.
	var f := TrashField.new()
	f.generate(b)
	f.clear_nearest(Vector2.ZERO, 200000, 22.0)
	f.clear_dirty()
	var aim := load("res://scripts/entities/DepthCharges.gd") as GDScript
	var none: Vector2 = aim.call(&"find_target", f, late, Vector2.ZERO, 0.0, 1.0, 4.0, 14.0, 3.0, PackedVector2Array())
	_check(none == Vector2.INF, "an empty sea: the racks hold their fire")
	# Heading 0 = the bow points at -Z, so starboard (right) is +X.
	var right: int = f.index_of(f.world_to_cell(8.0, 0.0))
	var left: int = f.index_of(f.world_to_cell(-9.0, 1.0))
	_fill_cell(f, right, 30, Vector2i(10, 10))
	_fill_cell(f, left, 20, Vector2i(10, 40))
	var star: Vector2 = aim.call(&"find_target", f, late, Vector2.ZERO, 0.0, 1.0, 4.0, 14.0, 3.0, PackedVector2Array())
	var port: Vector2 = aim.call(&"find_target", f, late, Vector2.ZERO, 0.0, -1.0, 4.0, 14.0, 3.0, PackedVector2Array())
	_check(star != Vector2.INF and star.x > 0.0 and star.distance_to(Vector2(8.0, 0.0)) <= 3.0,
			"starboard aims at the clump on the right (%s)" % str(star))
	_check(port != Vector2.INF and port.x < 0.0 and port.distance_to(Vector2(-9.0, 1.0)) <= 3.0,
			"port aims at the clump on the left (%s)" % str(port))
	var turned: Vector2 = aim.call(&"find_target", f, late, Vector2.ZERO, PI, -1.0, 4.0, 14.0, 3.0, PackedVector2Array())
	_check(turned != Vector2.INF and turned.x > 0.0, "turn the boat round and port faces the right-hand clump")
	var again: Vector2 = aim.call(&"find_target", f, late, Vector2.ZERO, 0.0, 1.0, 4.0, 14.0, 3.0, PackedVector2Array([star]))
	_check(again == Vector2.INF or again.distance_to(star) >= 4.5, "a second barrel never lands on the first one's spot")


## A wall of trash `n` pieces thick per cell across x -5..5 at row z.

func _trash_wall(f: TrashField, z: float, n: int) -> void:
	for x: int in range(-5, 6):
		for dz: int in 2:
			var cell: Vector2i = f.world_to_cell(float(x) + 0.5, z - float(dz))
			_fill_cell(f, f.index_of(cell), n, f.world_to_cell(60.0, 60.0))


func _test_ploughing() -> void:
	print("\n[ploughing]")
	var b := load("res://data/balance.tres") as BalanceDef
	if b == null:
		_check(false, "ploughing data available")
		return
	var f := TrashField.new()
	f.generate(b)
	var nt: int = f.types.size()
	var before := PackedInt32Array()
	for ty: int in nt:
		before.append(f.count_type(ty))
	var remaining: int = f.remaining
	var removed: int = f.removed
	# Shove a busy cell sideways.
	var half: int = floori(float(f.size) * 0.5)
	var cell := Vector2i(half + 20, half + 20)
	var i: int = f.index_of(cell)
	_fill_cell(f, i, 12, cell + Vector2i(30, 0))
	var n: int = f.count[i]
	var types_in := PackedInt32Array()
	for slot: int in TrashField.SLOTS:
		if f.is_slot_alive(i, slot):
			types_in.append(f.slot_type(i, slot))
	var c: Vector2 = f.cell_center(cell)
	var hull := Vector4(c.x, c.y - 1.0, c.x, c.y + 1.0)
	f.clear_dirty()
	var moved: int = f.shove_cell(i, Vector2.RIGHT, hull, 1.2, 8)
	_check(moved == n and f.count[i] == 0, "shoving moves every piece out of the cell (%d of %d)" % [moved, n])
	_check(f.remaining == remaining and f.removed == removed, "...and cleans nothing: the totals stay the same")
	var same: bool = true
	for ty: int in nt:
		if f.count_type(ty) != before[ty]:
			same = false
	_check(same, "every piece keeps its type when it moves")
	var landed_ok: bool = true
	for k: int in f.pending_added.size():
		var to: int = f.cell_index_of_key(f.pending_moves[k * 2 + 1])
		if HullShape.distance_to_segment(f.cell_center(f.cell_of_index(to)), hull) < 1.2:
			landed_ok = false
	_check(landed_ok, "shoved trash lands outside the hull's keep-out")
	_check(f.pending_removed.size() == f.pending_added.size() and f.pending_moves.size() == 2 * f.pending_added.size(),
			"the renderer hears about every move")
	f.clear_dirty()
	# The Lucky Duck stays lucky when shoved.
	var duck: Vector2i = f.lucky_duck()
	if duck.x >= 0:
		var duck_type: int = f.slot_type(duck.x, duck.y)
		var dest: int = f.index_of(f.cell_of_index(duck.x) + Vector2i(3, 0))
		var tries: int = 0
		while f.count[dest] >= TrashField.SLOTS and tries < 10:
			dest += 1
			tries += 1
		var to_slot: int = f.move_piece(duck.x, duck.y, dest)
		_check(to_slot >= 0 and f.lucky_duck() == Vector2i(dest, to_slot) and f.slot_type(dest, to_slot) == duck_type,
				"the Lucky Duck is still the Lucky Duck after a shove")
	# Boats plough: thin trash for the dinghy, thick trash for the big ones.
	var boat_script := load("res://scripts/entities/Boat.gd") as GDScript
	var cases: Array = [
		[&"leaky_dinghy", 5, true], [&"leaky_dinghy", 14, false],
		[&"trawler", 16, true], [&"trawler", 24, false], [&"mothership", 28, true],
	]
	for case: Array in cases:
		var d := load("res://data/boats/%s.tres" % case[0]) as BoatDef
		var field := TrashField.new()
		field.generate(b)
		field.clear_nearest(Vector2.ZERO, 1 << 30, 30.0)
		_trash_wall(field, -9.0, int(case[1]))
		field.clear_dirty()
		var left: int = field.remaining
		var boat := boat_script.new() as Node3D
		boat.set(&"boat_def", d)
		get_root().add_child(boat)
		boat.set(&"read_input", false)
		boat.set(&"field", field)
		boat.call(&"place", 0.0, 0.0, 0.0)
		boat.set(&"throttle", 1.0)
		_sail(boat, 12.0, 1.0 / 60.0)
		var z: float = boat.global_position.z
		var through: bool = z < -13.0
		var stuck: int = boat.call(&"_blocked_points", boat.global_position.x, z, float(boat.get(&"heading")))
		_check(through == bool(case[2]) and field.remaining == left and stuck == 0,
				"%s vs a wall %d thick: %s (z %.1f, shoved %d, nothing lost)" % [case[0], case[1],
				"ploughs through" if through else "stops", z, int(boat.get(&"ploughed"))])
		boat.free()
	# At the edge of the map (a wall for sailing) part of the hull pokes past
	# the last row of cells. Ploughing must skip those spots (there's no cell
	# there) and still shove the trash on the map side.
	var south: Dictionary = _plough_at_edge(b, true)
	_check(typeof(south["result"]) == TYPE_INT and int(south["past"]) > 0 and int(south["cells"]) > 0
			and bool(south["shoved"]) and bool(south["kept"]),
			"at the bottom edge the hull pokes past it (%d spots) and still shoves the %d trash cells on the map side"
			% [south["past"], south["cells"]])
	# Past the right edge a cell number would wrap to the far LEFT side of
	# the map: that trash must stay where it is.
	var east: Dictionary = _plough_at_edge(b, false)
	_check(int(east["past"]) > 0 and int(east["decoys"]) > 0 and bool(east["decoys_kept"])
			and bool(east["shoved"]) and bool(east["kept"]),
			"at the right edge it never touches trash on the far side of the map (%d decoy cells)" % east["decoys"])


## Puts a dinghy across the bottom (south) or right edge of the map with its
## centerline just inside, fills the map-side cells under the hull with thin
## trash and ploughs once. "Decoys" are the cells a spot past the edge would
## wrap to if nobody checked the edge (only the right edge has them).
func _plough_at_edge(b: BalanceDef, south: bool) -> Dictionary:
	var f := TrashField.new()
	f.generate(b)
	var mid: int = floori(float(f.size) * 0.5)
	var corner: Vector2 = f.cell_center(Vector2i(f.size - 1, f.size - 1)) + Vector2.ONE * f.cell_size * 0.5
	var at := Vector2(corner.x - f.cell_size * 0.4, f.cell_center(Vector2i(mid, mid)).y)
	var heading: float = 0.0 # bow to -Z, hull along the right edge
	if south:
		at = Vector2(f.cell_center(Vector2i(mid, mid)).x, corner.y - f.cell_size * 0.4)
		heading = PI * 0.5 # bow to -X, hull along the bottom edge
	f.clear_nearest(at, 1 << 30, 14.0)
	var boat := (load("res://scripts/entities/Boat.gd") as GDScript).new() as Node3D
	boat.set(&"boat_def", load("res://data/boats/leaky_dinghy.tres") as BoatDef)
	get_root().add_child(boat)
	boat.set(&"read_input", false)
	boat.set(&"field", f)
	boat.call(&"place", at.x, at.y, heading)
	var c: float = cos(heading)
	var s: float = sin(heading)
	var source := Vector2i(mid - 40, mid - 40)
	var past: int = 0
	var cells: Array[int] = []
	var decoys: Array[int] = []
	for p: Vector2 in boat.get(&"_footprint") as PackedVector2Array:
		var spot: Vector2i = f.world_to_cell(at.x + c * p.x + s * p.y, at.y - s * p.x + c * p.y)
		var k: int = f.index_of(spot)
		if f.in_bounds(spot):
			if not cells.has(k):
				_fill_cell(f, k, 3, source)
				cells.append(k)
		else:
			past += 1
			if k >= 0 and k < f.count.size() and not decoys.has(k):
				decoys.append(k)
	for k: int in decoys: # clear around them all first: they sit side by side
		f.clear_nearest(f.cell_center(f.cell_of_index(k)), 1 << 30, 2.0)
	for k: int in decoys:
		_fill_cell(f, k, 3, source)
	f.clear_dirty()
	var left: int = f.remaining
	var result: Variant = boat.call(&"_plough", at.x, at.y, 10.0)
	var shoved: bool = true
	for k: int in cells:
		if not f.is_navigable(f.cell_of_index(k)):
			shoved = false
	var decoys_kept: bool = true
	for k: int in decoys:
		if f.count[k] != 3:
			decoys_kept = false
	boat.free()
	return {"result": result, "past": past, "cells": cells.size(), "shoved": shoved,
		"kept": f.remaining == left, "decoys": decoys.size(), "decoys_kept": decoys_kept}


# --- Phase 6: day and night ---------------------------------------------------
func _test_day_cycle() -> void:
	print("\n[Day and night]")
	var def := load("res://data/day_cycle.tres") as DayCycleDef
	var look := load("res://data/world_look.tres") as WorldLook
	_check(def != null and def.dawn != null and def.sunset != null and def.night != null,
			"day_cycle.tres loads with dawn, sunset and night looks")
	if def == null or def.dawn == null or def.sunset == null or def.night == null:
		return
	_check(def.day_from < def.day_until and def.day_until < def.sunset_at
			and def.sunset_at < def.night_from and def.night_from < def.night_until
			and def.night_until < 1.0, "the schedule runs in order (day, sunset, night, dawn)")
	var day := DayLook.from_world_look(look)
	var out := DayLook.new()
	# Full day = exactly the world's normal look (nothing changes for day screenshots).
	DayMath.look_at(def, day, def.dawn, def.sunset, def.night, DayMath.NOON, out)
	_check(out.sky_zenith.is_equal_approx(look.sky_zenith) and is_equal_approx(out.light_energy, look.sun_energy)
			and out.star_amount == 0.0, "noon looks exactly like the normal daytime world")
	DayMath.look_at(def, day, def.dawn, def.sunset, def.night, 0.8, out)
	_check(out.sky_zenith.is_equal_approx(def.night.sky_zenith) and out.star_amount > 0.99
			and out.lanterns > 0.99, "deep night: night sky, full stars, lanterns lit")
	# The blend is smooth: no jumps anywhere around the clock.
	var prev := DayLook.new()
	DayMath.look_at(def, day, def.dawn, def.sunset, def.night, 0.0, prev)
	var worst: float = 0.0
	for i: int in range(1, 1001):
		DayMath.look_at(def, day, def.dawn, def.sunset, def.night, i / 1000.0, out)
		worst = maxf(worst, _color_jump(prev.sky_horizon, out.sky_horizon))
		worst = maxf(worst, absf(prev.light_energy - out.light_energy))
		DayLook.mix_looks(out, out, 0.0, prev)
	_check(worst < 0.05, "the look changes smoothly all day (biggest step %.3f)" % worst)
	# The sun is up by day, down at night; the moon is the other way round.
	_check(DayMath.sun_elevation(def, DayMath.NOON) > 40.0 and DayMath.sun_elevation(def, 0.8) < 0.0,
			"the sun is high at noon and below the sea at night")
	_check(DayMath.moon_elevation(def, 0.8) > 20.0 and DayMath.moon_elevation(def, DayMath.NOON) < 0.0,
			"the moon is up at night and down by day")
	_check(absf(DayMath.sun_elevation(def, def.sunset_at)) < 0.01, "the sun touches the sea at sunset")
	# The light never comes from below the horizon, and swaps sun -> moon smoothly.
	var lowest: float = 90.0
	var biggest_turn: float = 0.0
	var last: Vector3 = DayMath.light_direction(def, 0.0)
	for i: int in range(1, 2001):
		var d: Vector3 = DayMath.light_direction(def, i / 2000.0)
		lowest = minf(lowest, rad_to_deg(asin(clampf(d.y, -1.0, 1.0))))
		biggest_turn = maxf(biggest_turn, rad_to_deg(last.angle_to(d)))
		last = d
	_check(lowest >= def.light_min_elevation_deg - 0.01,
			"the light never comes from under the sea (lowest %.1f deg)" % lowest)
	_check(biggest_turn < 6.0, "the light swings smoothly from sun to moon (biggest step %.2f deg)" % biggest_turn)
	_check(DayMath.moon_share(def, DayMath.NOON) == 0.0 and DayMath.moon_share(def, 0.8) == 1.0,
			"by day the sun lights the world, at night the moon")
	var s := load("res://scripts/autoload/Settings.gd") as GDScript
	_check(s != null and (s.get_script_constant_map()[&"TIME_OF_DAY_NAMES"] as PackedStringArray).size() == 4,
			"Settings offers 4 time-of-day choices")


func _color_jump(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))


# =============================================================================
# Phase 7: audio
# =============================================================================

func _test_audio() -> void:
	print("\n[Audio: synth, sound bank, shanty, band, sea]")
	var bank := load("res://data/audio/sound_bank.tres") as SoundBankDef
	_check(bank != null and bank.sounds.size() >= 80, "the sound bank has %d sounds" % (bank.sounds.size() if bank else 0))
	var ids: Dictionary[StringName, bool] = {}
	var dupes: int = 0
	for s: SoundDef in bank.sounds:
		if ids.has(s.id):
			dupes += 1
		ids[s.id] = true
	_check(dupes == 0, "every sound has its own name")
	# Every sound the code asks for by name exists (catches typos).
	var asked: Dictionary[StringName, String] = {}
	var re := RegEx.new()
	re.compile("(?:play|play_at|make_loop)\\(&\"([a-z_0-9]+)\"|: &\"([a-z_0-9]+)\",?\\s*$")
	for path: String in _gd_files("res://scripts"):
		var text: String = FileAccess.get_file_as_string(path)
		for m: RegExMatch in re.search_all(text):
			if m.get_string(1) != "":
				asked[StringName(m.get_string(1))] = path.get_file()
	for path: String in ["res://scripts/audio/SoundDirector.gd"]:
		var text: String = FileAccess.get_file_as_string(path)
		var re2 := RegEx.new()
		re2.compile("&\"[a-z_]+\": &\"([a-z_0-9]+)\"")
		for m: RegExMatch in re2.search_all(text):
			asked[StringName(m.get_string(1))] = path.get_file()
	var missing: PackedStringArray = []
	for id: StringName in asked:
		if not ids.has(id):
			missing.append("%s (%s)" % [id, asked[id]])
	_check(asked.size() >= 60 and missing.is_empty(), "all %d sounds the game plays exist%s" % [
			asked.size(), "" if missing.is_empty() else ": missing " + ", ".join(missing)])
	for need: StringName in [&"plip", &"clunk", &"crush_can", &"coin", &"ka_ching", &"bump", &"splash_small", &"gull",
			&"whale_song", &"meteor_whoosh", &"meteor_boom", &"tornado", &"fanfare", &"win_jingle"]:
		_check(ids.has(need), "spec 16 sound '%s' is in the bank" % need)
	# Every kind of trash has its three sounds: in your hands, in the hopper,
	# in the grinder.
	var balance := load("res://data/balance.tres") as BalanceDef
	var voiceless: PackedStringArray = []
	for t: TrashType in balance.trash_types:
		for moment: String in ["grab_", "drop_", "crush_"]:
			if not ids.has(StringName(moment + t.sound)):
				voiceless.append(moment + t.sound)
	_check(voiceless.is_empty(), "all %d kinds of trash can be heard when grabbed, dropped and crushed%s" % [
			balance.trash_types.size(), "" if voiceless.is_empty() else ": missing " + ", ".join(voiceless)])
	_test_sound_files(bank)
	_test_sound_ladders(bank)
	_test_sounds_really_play()
	# The synth: same recipe + seed = the same sound; never NaN; peak as asked.
	var chirp := SoundDef.new()
	var voice := SoundLayer.new()
	voice.frequency = 300.0
	voice.frequency_end = 900.0
	voice.noise_mix = 0.3
	chirp.layers = [voice]
	var a: PackedFloat32Array = Synth.render(chirp, bank.mix_rate, bank.peak, 3)
	var b: PackedFloat32Array = Synth.render(chirp, bank.mix_rate, bank.peak, 3)
	_check(a == b, "the synth is repeatable (same seed, same samples)")
	var top: float = 0.0
	for v: float in a:
		top = maxf(top, absf(v))
	_check(absf(top - bank.peak) < 0.001, "a synth sound peaks right at the bank level (%.3f)" % top)
	# Pitch: a 440 Hz sine crosses zero 880 times a second.
	var tone := SoundDef.new()
	var layer := SoundLayer.new()
	layer.frequency = 440.0
	layer.attack = 0.0
	layer.hold = 1.0
	layer.decay = 0.0
	layer.release = 0.0001
	tone.layers = [layer]
	var pcm440: PackedFloat32Array = Synth.render(tone, 32000, 0.9, 1)
	var crossings: int = 0
	for i: int in range(1, mini(pcm440.size(), 32000)):
		if (pcm440[i - 1] < 0.0) != (pcm440[i] < 0.0):
			crossings += 1
	_check(absi(crossings - 880) <= 2, "the synth plays in tune (440 Hz: %d zero crossings a second)" % crossings)
	# Packed for Godot: 16-bit, right length, loops marked.
	var wav: AudioStreamWAV = Synth.to_stream(pcm440, 32000, true)
	_check(wav.data.size() == pcm440.size() * 2 and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD,
			"sounds pack into 16-bit looping streams")
	_test_shanty()
	_test_song_book()
	_test_band()
	_test_sea(bank)


## Every sound has its files; nothing is silent, broken or too hot, one-shots
## start at once (or they'd feel late) and loops have no click at the seam.
func _test_sound_files(bank: SoundBankDef) -> void:
	var made := SoundBank.new(bank)
	made.build_now()
	_check(made.is_ready() and made.takes.size() == bank.sounds.size(), "the sound bank gets all %d sounds ready (%d recordings, %.0f ms)" % [
			bank.sounds.size(), made.take_count(), made.build_ms])
	var empty: PackedStringArray = []
	var silent: PackedStringArray = []
	var hot: PackedStringArray = []
	var late: PackedStringArray = []
	var seams: PackedStringArray = []
	var loops: int = 0
	# These build up on purpose (a whoosh, a wave, a wheel spinning up...).
	var swells: Array[StringName] = [&"swallow", &"whale_song", &"sea_parts", &"whirlpool", &"laser_charge", &"meteor_whoosh",
			&"perk_whoosh", &"grab_swish", &"gull", &"boat_horn", &"cargo_horn", &"steam_whistle", &"drone_launch",
			&"firework_launch", &"bomb_whistle", &"orca", &"creak", &"chart_open", &"nitro", &"jackpot", &"shield_up", &"new_tool",
			&"sea_wave", &"net_scoop", &"void_pay"]
	for s: SoundDef in bank.sounds:
		if s.clips.is_empty():
			empty.append(s.id)
			continue
		for i: int in s.clips.size():
			var c: AudioStreamWAV = s.clips[i]
			var seconds: float = c.get_length() + (0.2 if s.loop else 0.0)
			var pcm: PackedFloat32Array = _listen(c, seconds)
			var top: float = 0.0
			for v: float in pcm:
				top = maxf(top, absf(v))
			var where: String = "%s_%d" % [s.id, i + 1]
			if not (top > 0.02):
				silent.append(where)
				continue
			if linear_to_db(top) + s.volume_db > 0.5:
				hot.append(where)
			if s.loop:
				loops += 1
				# Compare the jump at the seam with how much the sound moves anyway.
				var seam: int = int(round(c.get_length() * float(AudioServer.get_mix_rate())))
				var here: float = 0.0
				var usual: float = 0.0
				for k: int in range(1, pcm.size()):
					var jump: float = absf(pcm[k] - pcm[k - 1])
					usual = maxf(usual, jump) if absi(k - seam) > 40 else usual
					here = maxf(here, jump) if absi(k - seam) <= 40 else here
				if here > usual * 1.05 or seam + 100 > pcm.size() or absf(_loudest(pcm, seam + 100, pcm.size())) < 0.005:
					seams.append("%s (%.3f, usual %.3f)" % [where, here, usual])
			elif not swells.has(s.id):
				var first: int = 0
				while first < pcm.size() and absf(pcm[first]) < top * 0.12:
					first += 1
				if float(first) / float(AudioServer.get_mix_rate()) > 0.03:
					late.append("%s (%.0f ms)" % [where, 1000.0 * float(first) / float(AudioServer.get_mix_rate())])
	_check(empty.is_empty(), "every sound has its files%s" % _list(empty))
	_check(silent.is_empty(), "no recording is silent or broken%s" % _list(silent))
	_check(hot.is_empty(), "no recording is too loud%s" % _list(hot))
	_check(late.is_empty(), "every hit lands at once (under 30 ms)%s" % _list(late))
	_check(loops >= 10 and seams.is_empty(), "all %d loops run on with no click at the seam%s" % [loops, _list(seams)])


## Grabs and the shop's bells climb: each file of a "climbing" sound is a higher
## note than the one before, and a long streak keeps moving at the top.
func _test_sound_ladders(bank: SoundBankDef) -> void:
	var climbing: int = 0
	for s: SoundDef in bank.sounds:
		if s.climbs:
			climbing += 1
			_check(s.clips.size() % s.variants == 0 and s.clips.size() >= 8 * s.variants, "'%s' climbs %d notes%s" % [
					s.id, floori(float(s.clips.size()) / float(s.variants)), "" if s.variants == 1 else ", %d versions of each" % s.variants])
	_check(climbing >= 3, "%d sounds climb a scale (never the Recycler's)" % climbing)
	var bus: GDScript = load("res://scripts/autoload/AudioBus.gd")
	var ok: bool = true
	var last: int = -1
	var lowest_after: int = 99
	for step: int in 60:
		var note: int = bus.call(&"climb", step, 11)
		ok = ok and note >= 0 and note <= 10 and note != last and (step > 10 or note == step)
		if step > 10:
			lowest_after = mini(lowest_after, note)
		last = note
	_check(ok, "a streak goes straight up the scale, then never repeats a note twice in a row")
	_check(lowest_after == 6, "...wandering among the top five notes (lowest %d)" % lowest_after)
	_check(int(bus.call(&"climb", 5, 1)) == 0, "a one-note sound just plays its note")
	# 11 notes in 4 versions: whatever played last, the next is another version.
	var fresh: bool = true
	var heard: Dictionary[int, bool] = {}
	for last_clip: int in range(-1, 44):
		for dice: int in 12:
			var version: int = bus.call(&"other_variant", last_clip, 11, 4, dice)
			heard[version] = true
			fresh = fresh and version >= 0 and version < 4 and (last_clip < 0 or version != floori(last_clip / 11.0))
	_check(fresh and heard.size() == 4, "a pop is never the same version twice in a row, and all four get their turn")


## Asking for a sound really starts one: pops and coins (flat), a crunch (at a
## spot in the world), and one that's due in a moment.
func _test_sounds_really_play() -> void:
	var bus: Node = get_root().get_node(^"AudioBus")
	var sounds: SoundBank = bus.get(&"bank")
	sounds.start()
	bus.call(&"_process", 0.016)
	_check(bus.call(&"is_ready"), "the sound player switches on once the sounds are there")
	if not bus.call(&"is_ready"):
		return
	var voices: Dictionary = bus.get(&"_flat_voices")
	bus.call(&"play", &"coin")
	_check(voices[&"coin"].size() == 1, "a coin clinks")
	bus.call(&"play_soon", 0.05, &"plip", 2)
	_check(voices[&"plip"].is_empty(), "a pop that's due in a moment waits...")
	bus.call(&"_process", 0.1)
	_check(voices[&"plip"].size() == 1, "...and then plays")
	bus.call(&"play_at", &"crush_can", Vector3.ZERO)
	var played: Dictionary = bus.get(&"played")
	var busy: int = 0
	for p: AudioStreamPlayer3D in bus.get(&"_players_3d"):
		busy += 1 if p.playing else 0
	_check(busy == 1 and played[&"crush_can"] == 1, "a crushed can crunches at its spot")
	# The sea has a player of its own, so the "Sea and wind" volume moves it.
	bus.call(&"play", &"sea_wave")
	var sea_player: AudioStreamPlayer = bus.get(&"_sea_player")
	var sea_voices: AudioStreamPlaybackPolyphonic = bus.get(&"_sea_flat")
	_check(sea_player.bus == &"Ambient" and voices[&"sea_wave"].size() == 1 and sea_voices.is_stream_playing(voices[&"sea_wave"][0]),
			"a wave rolls in on the sea's own volume")
	# All tests run in one frame. Stop the test mixer here so the audio thread
	# can release the coin and pop before the tree shuts down.
	var player: AudioStreamPlayer = bus.get(&"_flat_player")
	player.stop()


## What a recording sounds like coming out of the game's player (left ear).
func _listen(c: AudioStreamWAV, seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var play: AudioStreamPlayback = c.instantiate_playback()
	play.start(0.0)
	var frames: PackedVector2Array = play.mix_audio(1.0, int(seconds * AudioServer.get_mix_rate()))
	out.resize(frames.size())
	for i: int in frames.size():
		out[i] = frames[i].x
	return out


func _loudest(pcm: PackedFloat32Array, from: int, to: int) -> float:
	var top: float = 0.0
	for i: int in range(from, to):
		top = maxf(top, absf(pcm[i]))
	return top


func _list(names: PackedStringArray) -> String:
	return "" if names.is_empty() else ": " + ", ".join(names)


func _gd_files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for sub: String in d.get_directories():
		out.append_array(_gd_files(dir + "/" + sub))
	return out


func _test_shanty() -> void:
	var music := load("res://data/audio/music.tres") as MusicDef
	_check(music != null and music.pluck != null and music.stomp != null, "music.tres has its instruments")
	_check(music.join_percent == PackedFloat32Array([25.0, 50.0, 75.0]),
			"the band gains a player at 25 / 50 / 75%% (spec 16)")
	var major: Array[int] = [0, 2, 4, 5, 7, 9, 11]
	for steps: int in [6, 8]:
		for home: bool in [true, false]:
			for seed_value: int in [1, 7, 99, 12345]:
				var sec: ShantyComposer.Section = ShantyComposer.compose(seed_value, steps, home, music.key_root,
						music.melody_low, music.melody_high, music.fiddle_low, music.fiddle_high)
				var in_key: bool = true
				var in_range: bool = true
				var next_start: int = 0
				var gapless: bool = true
				for k: int in sec.note_count():
					var m: int = sec.melody[k * 3 + 2]
					in_key = in_key and major.has(posmod(m - music.key_root, 12))
					in_range = in_range and m >= music.melody_low and m <= music.melody_high
					gapless = gapless and sec.melody[k * 3] == next_start
					next_start += sec.melody[k * 3 + 1]
				for k: int in floori(sec.fiddle.size() / 3.0):
					var m: int = sec.fiddle[k * 3 + 2]
					in_key = in_key and major.has(posmod(m - music.key_root, 12))
					in_range = in_range and m >= music.fiddle_low and m <= music.fiddle_high
				var last: int = sec.melody[sec.melody.size() - 1]
				var ends_on: int = posmod(last - music.key_root, 12)
				var label: String = "%s %s seed %d" % ["6/8" if steps == 6 else "4/4", "A" if home else "B", seed_value]
				_check(in_key and in_range, "%s: every note is in the key and in range" % label)
				_check(gapless and next_start == steps * ShantyComposer.BARS, "%s: the melody fills all 8 bars exactly" % label)
				_check(ends_on == (0 if home else 7), "%s: it ends %s" % [label, "home" if home else "on V (leading back in)"])
	var s1: ShantyComposer.Section = ShantyComposer.compose(5, 6, true, 55, 64, 86, 74, 93)
	var s2: ShantyComposer.Section = ShantyComposer.compose(5, 6, true, 55, 64, 86, 74, 93)
	var s3: ShantyComposer.Section = ShantyComposer.compose(6, 6, true, 55, 64, 86, 74, 93)
	_check(s1.melody == s2.melody, "the same seed writes the same tune")
	_check(s1.melody != s3.melody, "a new seed writes a new tune")


## Every tune in the song book: well made, in tune with the pops and coins.
func _test_song_book() -> void:
	var music := load("res://data/audio/music.tres") as MusicDef
	var days: int = 0
	var nights: int = 0
	var titles: Dictionary[String, bool] = {}
	var themes: Dictionary[PackedInt32Array, bool] = {}
	var wrong: PackedStringArray = []
	for song: ShantyDef in music.songs:
		titles[song.title] = true
		if song.night:
			nights += 1
		else:
			days += 1
		# The pops and coins play G A B D E: all five must fit the tune's key.
		for note: int in [7, 9, 11, 2, 4]:
			if not ShantyComposer.MAJOR.has(posmod(note - song.key_root, 12)):
				wrong.append("%s clashes with the pops" % song.title)
		for variant: int in 4:
			var sec: ShantyComposer.Section = MusicEngine.write_section(music, song, variant, variant == 0)
			if variant == 0:
				themes[sec.melody] = true
			var next_start: int = 0
			for k: int in sec.note_count():
				if sec.melody[k * 3] != next_start or not ShantyComposer.MAJOR.has(posmod(sec.melody[k * 3 + 2] - song.key_root, 12)):
					wrong.append("%s part %d note %d" % [song.title, variant, k])
				next_start += sec.melody[k * 3 + 1]
			var ends_on: int = posmod(sec.melody[sec.melody.size() - 1] - song.key_root, 12)
			var should: int = 7 if variant > 0 else (9 if song.minor else 0)
			if next_start != song.steps * ShantyComposer.BARS or ends_on != should:
				wrong.append("%s part %d ends wrong" % [song.title, variant])
	_check(days >= 6 and nights >= 3, "the band knows %d day tunes and %d calm night tunes" % [days, nights])
	_check(titles.size() == music.songs.size() and themes.size() == music.songs.size(), "every tune has its own name and its own melody")
	_check(wrong.is_empty(), "every tune is in key, fills its bars and ends home%s" % _list(wrong))
	_check(music.songs[0].seed_value == 1717 and is_equal_approx(music.songs[0].tempo_bpm, 76.0) and not music.songs[0].night,
			"the game's theme is still tune number one")
	# The band goes through the book: a breath between tunes, no repeats, calm
	# ones after dark. (A quick copy: fast tunes, once through, low quality.)
	var fast := music.duplicate() as MusicDef
	var book: Array[ShantyDef] = []
	for song: ShantyDef in music.songs:
		var copy := song.duplicate() as ShantyDef
		copy.tempo_bpm = 600.0
		copy.rounds = 1
		book.append(copy)
	fast.songs = book
	fast.song_gap = 1.0
	var band := MusicEngine.new(fast, 8000)
	band.prepare()
	var all := PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0])
	var buf := PackedVector2Array()
	buf.resize(512)
	var order := PackedInt32Array([0])
	var quietest: float = 1.0
	for chunk: int in int(60.0 * 8000.0 / 512.0):
		band.set_mix(all, 1.0, chunk * 512 > 40 * 8000) # dark after 40 seconds
		band.fill(buf)
		var top: float = 0.0
		for v: Vector2 in buf:
			top = maxf(top, absf(v.x))
		quietest = minf(quietest, top) if order.size() > 1 else quietest
		if band.song_index != order[order.size() - 1]:
			order.append(band.song_index)
	var before_dark: Dictionary[int, bool] = {}
	var day_order: int = 0
	for i: int in order:
		if not music.songs[i].night:
			before_dark[i] = true
			day_order += 1
	_check(day_order >= 4 and before_dark.size() == day_order, "the band moves on to a new tune each time (%s)" % str(order))
	_check(music.songs[order[order.size() - 1]].night, "...and changes to a calm one after dark")
	_check(quietest < 0.12, "...with a breath of only waves in between (%.3f)" % quietest)


func _test_band() -> void:
	var music := load("res://data/audio/music.tres") as MusicDef
	var band := MusicEngine.new(music, 32000)
	band.prepare()
	var buf := PackedVector2Array()
	buf.resize(512)
	var quiet: float = _band_rms(band, buf, 3.0)
	band.set_mix(PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 1.0]), 1.0)
	_band_rms(band, buf, music.join_fade + 0.5)
	var full: float = _band_rms(band, buf, 3.0)
	_check(quiet > 0.01, "the squeezebox and bass play from the start (rms %.3f)" % quiet)
	_check(full > quiet * 1.3, "the whole band is louder (rms %.3f vs %.3f)" % [full, quiet])
	_check(_band_peak < 1.0001 and not _band_nan, "the band never clips or breaks (peak %.3f)" % _band_peak)
	# Tempo: 6/8 = 2 beats a bar.
	var dancer := MusicEngine.new(music, 32000)
	dancer.prepare()
	_band_rms(dancer, buf, 0.05)
	var bars0: int = dancer.bars_played
	_band_rms(dancer, buf, 60.0 / music.songs[0].tempo_bpm * 2.0 * 8.0)
	_check(absi(dancer.bars_played - bars0 - 8) <= 1, "8 bars of shanty take 8 bars of time (%d)" % (dancer.bars_played - bars0))
	dancer.start_dance(0.0, 120.0)
	_band_rms(dancer, buf, 0.05)
	var d0: int = dancer.bars_played
	_band_rms(dancer, buf, 16.0)
	_check(absi(dancer.bars_played - d0 - 8) <= 1, "the dance tune plays 4/4 at 120 bpm (8 bars in 16 s: %d)" % (dancer.bars_played - d0))


## The calm sea: waves that roll in and out, a few seconds apart, with water
## along the hull only when you sail.
func _test_sea(bank: SoundBankDef) -> void:
	var audio := load("res://data/audio/audio.tres") as AudioDef
	var sea := SeaSounds.new(audio, 5)
	var gaps := PackedFloat32Array()
	var since: float = 0.0
	for tick: int in 60 * 300: # five minutes
		since += 1.0 / 60.0
		if sea.next_wave(1.0 / 60.0, 0.0):
			gaps.append(since)
			since = 0.0
	gaps.remove_at(0)
	var shortest: float = 99.0
	var longest: float = 0.0
	for g: float in gaps:
		shortest = minf(shortest, g)
		longest = maxf(longest, g)
	_check(shortest >= audio.wave_gap_min - 0.1 and longest <= audio.wave_gap_max + audio.wave_lull + 0.1 and longest > audio.wave_gap_max,
			"a wave rolls in every few seconds, with a lull after each set (%.1f to %.1f s)" % [shortest, longest])
	var day_waves: int = sea.waves
	var dark := SeaSounds.new(audio, 5)
	for tick: int in 60 * 300:
		dark.next_wave(1.0 / 60.0, 1.0)
	_check(dark.waves < day_waves, "the waves come slower at night (%d instead of %d in 5 minutes)" % [dark.waves, day_waves])
	_check(sea.wash_level(0.0) == 0.0 and sea.wash_level(0.5) < sea.wash_level(1.0) and is_equal_approx(sea.wash_level(1.0), 1.0),
			"water rushes along the hull only when you sail")
	_check(sea.wind_level(0.8) == 0.0 and sea.wind_level(audio.wind_full) == 1.0, "the breeze is only heard in strong gusts")
	var found: Dictionary[StringName, SoundDef] = {}
	for s: SoundDef in bank.sounds:
		if s.ambient:
			found[s.id] = s
	_check(found.size() == 4 and found.has(&"sea_wave") and found.has(&"sea_bed") and found.has(&"sea_wash") and found.has(&"sea_wind"),
			"the sea has its four sounds")
	if not found.has(&"sea_wave"):
		return
	var flat: PackedStringArray = []
	for i: int in found[&"sea_wave"].clips.size():
		var pcm: PackedFloat32Array = _listen(found[&"sea_wave"].clips[i], found[&"sea_wave"].clips[i].get_length())
		var part: int = floori(pcm.size() / 12.0)
		var middle: float = _loudest(pcm, part * 3, part * 9)
		if _loudest(pcm, 0, floori(part / 3.0)) > middle * 0.25 or _loudest(pcm, pcm.size() - floori(part / 3.0), pcm.size()) > middle * 0.25:
			flat.append("sea_wave_%d" % (i + 1))
	_check(flat.is_empty(), "every wave rolls in from nothing and runs out to nothing%s" % _list(flat))


var _band_peak: float = 0.0
var _band_nan: bool = false


func _band_rms(band: MusicEngine, buf: PackedVector2Array, seconds: float) -> float:
	var sum: float = 0.0
	var n: int = 0
	var chunks: int = int(seconds * 32000.0 / float(buf.size())) + 1
	for c: int in chunks:
		band.fill(buf)
		for v: Vector2 in buf:
			sum += v.x * v.x + v.y * v.y
			_band_peak = maxf(_band_peak, maxf(absf(v.x), absf(v.y)))
			_band_nan = _band_nan or is_nan(v.x) or is_nan(v.y)
		n += buf.size() * 2
	return sqrt(sum / float(maxi(n, 1)))


# -----------------------------------------------------------------------------
# Phase 8: streamer integration
# -----------------------------------------------------------------------------

func _test_stream_data() -> void:
	print("\n[Stream: event data]")
	var d := load("res://data/stream_events.tres") as StreamDef
	if d == null:
		_check(false, "stream_events.tres loads")
		return
	_check(d.help_events.size() == 5 and d.sabotage_events.size() == 5, "5 help + 5 sabotage events")
	var ids: Dictionary[StringName, bool] = {}
	var tiers_ok: bool = true
	for kind: StringName in [&"help", &"sabotage"]:
		var last_min: int = 0
		for k: int in 5:
			var e: StreamEventDef = d.event_for(kind, k + 1)
			if e == null or e.tier != k + 1 or e.min_amount <= last_min or e.pieces <= 0:
				tiers_ok = false
				continue
			last_min = e.min_amount
			ids[e.id] = true
	_check(tiers_ok and ids.size() == 10, "tiers 1-5 of each kind, bigger amounts for bigger tiers")
	var prices := ChatPrices.new(d)
	_check(prices.pick(&"help", {"twitch": 1}).tier == 1 and prices.pick(&"help", {"twitch": 1000000}).tier == 5
			and prices.pick(&"sabotage", {"kick": d.event_for(&"sabotage", 3).min_amount}).tier == 3, "an amount picks its tier")
	_check(is_equal_approx(d.help_payout, 0.5), "chat cleanups pay half the trash value (spec)")
	_check(d.safe_radius > 0.0 and d.min_escape_area > 0 and d.sabotage_per_minute > 0, "never-trapped numbers set")


func _test_chat_names() -> void:
	print("\n[Stream: name safety]")
	var blocked: PackedStringArray = ChatText.parse_word_list("badword, Rude ; meanie\nugh")
	_check(blocked.size() == 4 and blocked[1] == "Rude", "the blocked-words box splits on commas, ; and new lines")
	_check(ChatText.clean_name("  Sea   Pickle  ", 25, blocked, "a viewer") == "Sea Pickle", "spaces are tidied")
	_check(ChatText.clean_name("[b]Bold[/b]<i>", 25, blocked, "a viewer") == "bBold/bi", "markup characters are removed")
	_check(ChatText.clean_name("Zer\u200bo\u202eWidth\u0301\u0301", 25, blocked, "a viewer") == "ZeroWidth",
			"invisible, right-to-left and stacked-accent characters are removed")
	_check(ChatText.clean_name("x".repeat(60), 25, blocked, "a viewer").length() == 25, "long names are cut to 25")
	_check(ChatText.clean_name("B.4-D w0rd fan", 25, blocked, "a viewer") == "a viewer", "l33t-speak can't sneak a blocked word past")
	_check(ChatText.clean_name("RUDEdude", 25, blocked, "a viewer") == "a viewer", "blocked words ignore case")
	_check(ChatText.clean_name("\u200b\u200b", 25, blocked, "a viewer") == "a viewer", "an empty name becomes 'a viewer'")
	_check(ChatText.clean_name("Kelpie_92", 25, blocked, "a viewer") == "Kelpie_92", "normal names pass untouched")
	_check(ChatText.clean_name("海の友達", 25, blocked, "a viewer") == "海の友達", "non-English names are kept")


func _test_chat_rules() -> void:
	print("\n[Stream: Twitch chat, commands, bits, subs, gifts]")
	var d := load("res://data/stream_events.tres") as StreamDef
	var rules := ChatRules.new(d)
	rules.commands_enabled = true
	rules.command_cooldown = 30.0
	# Twitch IRC parsing.
	var line: String = "@badge-info=;bits=250;display-name=Cheery\\sOne;login=cheery :cheery!cheery@cheery.tmi.twitch.tv PRIVMSG #chan :Cheer250 dump it all"
	var msg: Dictionary = TwitchIrc.parse(line)
	_check(String(msg["command"]) == "PRIVMSG" and String(msg["text"]) == "Cheer250 dump it all"
			and String(msg["tags"]["display-name"]) == "Cheery One", "a tagged Twitch line parses (and unescapes tags)")
	var e: Dictionary = rules.from_twitch(msg, 0.0)
	_check(String(e.get("kind", "")) == "sabotage" and int(e.get("amount", 0)) == 250 and String(e.get("raw_type", "")) == "bits",
			"a 250-bit cheer saying 'dump' = sabotage worth 250")
	rules.default_kind = &"help"
	e = rules.from_twitch(TwitchIrc.parse("@bits=100;display-name=Pat :pat!pat@pat PRIVMSG #chan :Cheer100 hi"), 0.0)
	_check(String(e.get("kind", "")) == "help", "a cheer with neither word uses the default (help)")
	# Commands and cooldowns.
	var c1: Dictionary = rules.command("twitch", "ann", "Ann", "!clean please", 100.0)
	var c2: Dictionary = rules.command("twitch", "ann", "Ann", "!clean", 100.0 + d.command_window + 1.0)
	var c3: Dictionary = rules.command("twitch", "bob", "Bob", "!dump", 100.0 + d.command_window + 1.0)
	var c4: Dictionary = rules.command("twitch", "ann", "Ann", "!dump", 131.0 + d.command_window)
	_check(String(c1.get("kind", "")) == "help" and c2.is_empty() and String(c3.get("kind", "")) == "sabotage"
			and String(c4.get("kind", "")) == "sabotage", "!clean / !dump work, each viewer waits out their cooldown")
	_check(rules.command("twitch", "cat", "Cat", "hello !clean", 500.0).is_empty(), "only a message starting with the command counts")
	rules.commands_enabled = false
	_check(rules.command("twitch", "dan", "Dan", "!clean", 900.0).is_empty(), "commands can be switched off")
	rules.commands_enabled = true
	# Subs and gift bombs (one event for the bomb, the single gifts that follow are skipped).
	var sub: Dictionary = rules.from_twitch(TwitchIrc.parse("@msg-id=resub;display-name=Sam;login=sam :tmi.twitch.tv USERNOTICE #chan :keep cleaning"), 0.0)
	_check(String(sub.get("raw_type", "")) == "sub" and int(sub.get("amount", 0)) == d.sub_amount and String(sub.get("kind", "")) == "help",
			"a resub is an event worth sub_amount")
	var bomb: Dictionary = rules.from_twitch(TwitchIrc.parse("@msg-id=submysterygift;msg-param-mass-gift-count=5;display-name=Gus;login=gus :tmi.twitch.tv USERNOTICE #chan"), 0.0)
	var singles: int = 0
	for k: int in 6:
		var g: Dictionary = rules.from_twitch(TwitchIrc.parse("@msg-id=subgift;display-name=Gus;login=gus :tmi.twitch.tv USERNOTICE #chan"), 0.0)
		if not g.is_empty():
			singles += 1
	_check(int(bomb.get("amount", 0)) == d.sub_amount * 5 and singles == 1,
			"a 5-gift bomb is one big event, its 5 single gifts aren't counted twice")
	# JSON bridges (TikTok gifts).
	var tiktok: ChatRules.JsonMap = WebSocketAdapter.map_for(1, {}, PackedStringArray(["Skull"]))
	var rose: Dictionary = rules.from_json({"event": "gift", "data": {"nickname": "Rosa", "uniqueId": "rosa1",
			"diamondCount": 1, "repeatCount": 30, "giftName": "Rose", "giftType": 1, "repeatEnd": true}}, tiktok)
	var mid_streak: Dictionary = rules.from_json({"event": "gift", "data": {"nickname": "Rosa", "diamondCount": 1,
			"repeatCount": 12, "giftName": "Rose", "giftType": 1, "repeatEnd": false}}, tiktok)
	var skull: Dictionary = rules.from_json({"event": "gift", "data": {"uniqueId": "spooky", "diamondCount": 50,
			"repeatCount": 1, "giftName": "Skull", "giftType": 2}}, tiktok)
	var chat: Dictionary = rules.from_json({"event": "chat", "data": {"nickname": "x"}}, tiktok)
	_check(int(rose.get("amount", 0)) == 30 and String(rose.get("kind", "")) == "help" and mid_streak.is_empty(),
			"a TikTok gift streak counts once, when it ends (30 roses = 30)")
	_check(String(skull.get("kind", "")) == "sabotage" and String(skull.get("user", "")) == "spooky" and chat.is_empty(),
			"listed gifts sabotage; a missing nickname falls back to the id; non-gift messages are ignored")
	var custom: ChatRules.JsonMap = WebSocketAdapter.map_for(2, {"user": "who.name", "amount": "value", "kind": "side"}, PackedStringArray())
	var ce: Dictionary = rules.from_json({"who": {"name": "Deep"}, "value": "7", "side": "dump"}, custom)
	_check(String(ce.get("user", "")) == "Deep" and int(ce.get("amount", 0)) == 7 and String(ce.get("kind", "")) == "sabotage",
			"custom field paths with dots and text numbers")
	_check(TwitchAdapter.is_valid_channel("cool_streamer9") and not TwitchAdapter.is_valid_channel("no spaces")
			and not TwitchAdapter.is_valid_channel("ab"), "Twitch channel names are checked before connecting")


func _test_chat_platforms() -> void:
	print("\n[Stream: TikTok, YouTube, Kick, Facebook... and their tags]")
	var d := load("res://data/stream_events.tres") as StreamDef
	var rules := ChatRules.new(d)
	rules.commands_enabled = true
	rules.sabotage_gifts = PackedStringArray(["Skull", "Rose"])
	# TikTok bridge (TikTok-Live-Connector style), wrapped and bare.
	var t1: Dictionary = rules.from_tiktok({"event": "gift", "data": {"uniqueId": "reef1", "nickname": "Reef Rider",
			"giftName": "Galaxy", "diamondCount": 1000, "repeatCount": 1, "giftType": 2}}, 0.0)
	var t2: Dictionary = rules.from_tiktok({"giftName": "Rose", "diamondCount": 1, "repeatCount": 9, "repeatEnd": false,
			"giftType": 1, "uniqueId": "r"}, 0.0)
	var t3: Dictionary = rules.from_tiktok({"giftName": "Rose", "diamondCount": 1, "repeatCount": 9, "repeatEnd": true,
			"giftType": 1, "uniqueId": "r"}, 0.0)
	var t4: Dictionary = rules.from_tiktok({"event": "chat", "data": {"uniqueId": "tt_sailor", "nickname": "Sailor",
			"comment": "!clean"}}, 100.0)
	var t5: Dictionary = rules.from_tiktok({"event": "like", "data": {"uniqueId": "x", "likeCount": 15}}, 0.0)
	_check(String(t1.get("source", "")) == "tiktok" and int(t1.get("amount", 0)) == 1000 and String(t1.get("user", "")) == "Reef Rider"
			and String(t1.get("shown", "")) == "sent 1 Galaxy", "a TikTok gift: platform, value, name, 'sent 1 Galaxy'")
	_check(t2.is_empty() and int(t3.get("amount", 0)) == 9 and String(t3.get("kind", "")) == "sabotage",
			"bare TikTok messages work too; a streak counts when it ends; listed gifts sabotage")
	_check(String(t4.get("raw_type", "")) == "command" and String(t4.get("source", "")) == "tiktok" and t5.has("social") and not t5.has("amount"),
			"!clean typed in TikTok chat counts; likes are free, never a paid event (test_follows_likes.gd)")
	# Social Stream Ninja: one connection, every platform.
	var s1: Dictionary = rules.from_social_stream({"chatname": "Tide <b>Watcher</b>", "chatmessage": "keep it clean!",
			"type": "youtube", "event": "superchat", "hasDonation": "$5.00", "donoValue": 5}, 0.0)
	var s2: Dictionary = rules.from_social_stream({"chatname": "KickKid", "chatmessage": "dump it all", "type": "kick",
			"event": "gift", "hasDonation": "100 KICKs"}, 0.0)
	var s3: Dictionary = rules.from_social_stream({"chatname": "Marina", "chatmessage": "<i>!dump</i>", "type": "facebook",
			"userid": "fb77", "event": false}, 200.0)
	var s4: Dictionary = rules.from_social_stream({"chatname": "Rosa", "type": "tiktok", "event": "gift",
			"hasDonation": "12 roses", "meta": {"giftName": "Rose", "repeatEnd": false, "coinsPerGift": 1}}, 0.0)
	var s5: Dictionary = rules.from_social_stream({"chatname": "Rosa", "type": "tiktok", "event": "gift",
			"hasDonation": "30 roses", "meta": {"giftName": "Rose", "repeatEnd": true, "coinsPerGift": 1}}, 0.0)
	var s6: Dictionary = rules.from_social_stream({"chatname": "Lurker", "type": "tiktok", "event": "joined"}, 0.0)
	var s7: Dictionary = rules.from_social_stream({"chatname": "Member", "type": "youtube", "event": "sponsorship",
			"membership": "MEMBERSHIP"}, 0.0)
	var s8: Dictionary = rules.from_social_stream({"overlayNinja": {"chatname": "Wrapped", "type": "twitch",
			"event": "cheer", "hasDonation": "500 bits", "chatmessage": "clean"}}, 0.0)
	_check(String(s1.get("source", "")) == "youtube" and int(s1.get("amount", 0)) == roundi(5.0 * d.usd_amount)
			and String(s1.get("kind", "")) == "help" and String(s1.get("shown", "")) == "sent $5.00",
			"a $5 YouTube Super Chat = %d bits, help ('clean' in it), 'sent $5.00'" % roundi(5.0 * d.usd_amount))
	_check(String(s2.get("source", "")) == "kick" and int(s2.get("amount", 0)) == 100 and String(s2.get("kind", "")) == "sabotage",
			"100 KICKs = 100, 'dump' in the message sabotages")
	_check(String(s3.get("raw_type", "")) == "command" and String(s3.get("kind", "")) == "sabotage" and String(s3.get("source", "")) == "facebook",
			"a Facebook !dump (sent as web text) is a command")
	_check(s4.is_empty() and int(s5.get("amount", 0)) == 30 and String(s5.get("kind", "")) == "sabotage" and s6.is_empty(),
			"TikTok gifts through it count once per streak; joins are ignored")
	_check(int(s7.get("amount", 0)) == d.sub_amount and String(s7.get("raw_type", "")) == "sub"
			and String(s8.get("source", "")) == "twitch" and int(s8.get("amount", 0)) == 500,
			"a YouTube membership = a sub; a wrapped Twitch cheer = 500 bits")
	# Streamer.bot (YouTube and Kick).
	var b1: Dictionary = rules.from_streamerbot({"timestamp": "x", "event": {"source": "YouTube", "type": "SuperChat"},
			"data": {"user": {"name": "Deep Blue", "id": "yt1"}, "decimalAmount": 2.5, "amount": "$2.50", "message": "go"}}, 0.0)
	var b2: Dictionary = rules.from_streamerbot({"event": {"source": "Kick", "type": "ChatMessage"},
			"data": {"user": {"name": "KickKid", "id": "k9"}, "message": "!clean"}}, 300.0)
	var b3: Dictionary = rules.from_streamerbot({"event": {"source": "Kick", "type": "MassGiftSubscription"},
			"data": {"user": {"name": "Gifter", "id": "g1"}, "count": 3}}, 0.0)
	var singles: int = 0
	for k: int in 4:
		var one: Dictionary = rules.from_streamerbot({"event": {"source": "Kick", "type": "GiftSubscription"},
				"data": {"user": {"name": "Gifter", "id": "g1"}}}, 0.0)
		if not one.is_empty():
			singles += 1
	var b4: Dictionary = rules.from_streamerbot({"status": "ok", "id": "trash-tide", "events": {}}, 0.0)
	_check(String(b1.get("source", "")) == "youtube" and int(b1.get("amount", 0)) == roundi(2.5 * d.usd_amount)
			and String(b1.get("shown", "")) == "Super Chat $2.50", "a Streamer.bot Super Chat: YouTube, $2.50")
	_check(String(b2.get("source", "")) == "kick" and String(b2.get("raw_type", "")) == "command"
			and int(b3.get("amount", 0)) == d.sub_amount * 3 and singles == 1 and b4.is_empty(),
			"Kick !clean; a 3-gift bomb counts once (its singles skipped); the subscribe answer is ignored")
	var sub: Dictionary = JSON.parse_string(ChatRules.streamerbot_subscribe()) as Dictionary
	_check(String(sub.get("request", "")) == "Subscribe" and (sub.get("events", {}) as Dictionary).has("YouTube")
			and (sub.get("events", {}) as Dictionary).has("Kick") and (sub.get("events", {}) as Dictionary).get("Twitch", []) == ["Follow"],
			"asks Streamer.bot for YouTube and Kick, and only follows from Twitch (no double counting)")
	# Cooldowns are per platform; the same name on two platforms is two viewers.
	var r2 := ChatRules.new(d)
	r2.commands_enabled = true
	r2.command_cooldown = 30.0
	var c1: Dictionary = r2.command("twitch", "sam", "Sam", "!clean", 0.0)
	var c2: Dictionary = r2.command("tiktok", "sam", "Sam", "!clean", 2.0)
	var c3: Dictionary = r2.command("tiktok", "sam", "Sam", "!clean", 10.0)
	_check(not c1.is_empty() and not c2.is_empty() and c3.is_empty(), "each viewer's command cooldown is per platform")
	var q := StreamQueue.new(d)
	for k: int in d.merge_at + 1:
		var e: Dictionary = ChatRules.make_event("twitch" if k % 2 == 0 else "tiktok", "Sam", &"help", 100, "bits", "")
		q.push(e)
	var merged: Dictionary = q.waiting[0]
	_check(q.waiting.size() == 1 and (merged["users"] as Array).size() == 2 and int(merged.get("platforms", 0)) == 2,
			"a merged flood keeps Sam on Twitch and Sam on TikTok apart (2 platforms)")
	var stats := StreamStats.new()
	stats.credit(merged, 1000)
	var top: Array = stats.top(&"help", 5)
	_check(top.size() == 2 and String(top[0][0]) == "Sam" and String(top[0][2]) != String(top[1][2])
			and stats.by_platform.has("twitch") and stats.by_platform.has("tiktok"),
			"the leaderboard has a row per platform, each with its tag")
	_check(d.platform_name("tiktok") == "TikTok" and d.platform_tag("youtube") == "YT" and d.platform_name("instagram") == "Instagram"
			and d.platform_color("rumble") == d.platform_other_color, "platform names, tags and colours (unknown ones work too)")
	_check(ChatText.strip_tags("<b>hi</b> &amp; bye") == "hi & bye" and is_equal_approx(ChatText.first_number("1,000 KICKs", 0.0), 1000.0)
			and is_equal_approx(ChatText.first_number("$5.50", 0.0), 5.5), "web text is cleaned; amounts are read from text")


func _test_free_chat_commands() -> void:
	print("\n[Stream: every event is free in Twitch chat]")
	var d := load("res://data/stream_events.tres") as StreamDef
	var rules := ChatRules.new(d)
	var queue := StreamQueue.new(d)
	var commands := PackedStringArray(["!clean", "!bomb", "!whale", "!fleet", "!tsunami",
			"!dump", "!truck", "!meteor", "!spill", "!trashnado"])
	var now: float = 0.0
	for text: String in commands:
		var disabled: Dictionary = rules.from_twitch(TwitchIrc.parse(":ann!ann@test PRIVMSG #test :" + text), now)
		_check(disabled.is_empty(), "%s off before F2 opt-in" % text)
	var cheer: Dictionary = rules.from_twitch(TwitchIrc.parse("@bits=100 :ann!ann@test PRIVMSG #test :!whale Cheer100"), now)
	_check(cheer.get("raw_type") == "bits" and not cheer.has("forced_tier"), "opting out still respects paid tiers")
	rules.commands_enabled = true
	for k: int in commands.size():
		var line: String = ":ann!ann@ann.tmi.twitch.tv PRIVMSG #test :%s please" % commands[k].to_upper()
		var e: Dictionary = rules.from_twitch(TwitchIrc.parse(line), now)
		if not e.is_empty():
			queue.push(e)
		var expected: StreamEventDef = d.event_for(&"help" if k < 5 else &"sabotage", k % 5 + 1)
		var picked: Dictionary = queue.next(now, func(_e: Dictionary) -> bool: return true)
		_check(not picked.is_empty() and picked["raw_type"] == "command" and picked["amount"] == d.command_amount
				and picked["kind"] == String(expected.kind) and picked["tier"] == expected.tier
				and expected.chat_command == commands[k], "%s selects %s without Bits" % [commands[k], expected.display_name])
		now += rules.command_cooldown
	for bad: String in ["whale", "!whales", "!!whale", "please !whale", "!", ""]:
		_check(rules.command("twitch", "ann", "Ann", bad, now).is_empty(), "ignore non-command '%s'" % bad)
	_check(not rules.command("twitch", "ann", "Ann", "!trashnado", now).is_empty()
			and rules.command("twitch", "ann", "Ann", "!bomb", now).is_empty()
			and not rules.command("twitch", "bob", "Bob", "!tsunami", now).is_empty()
			and not rules.command("tiktok", "cat", "Cat", "!tsunami", now).is_empty(),
			"three viewers can start together; changing sides does not skip personal cooldowns")
	_check(rules.command("kick", "dan", "Dan", "!bomb", now).is_empty()
			and not rules.command("kick", "dan", "Dan", "!bomb", now + d.command_window).is_empty(),
			"all chats share the burst limit; declined requests don't start personal cooldowns")
	rules.commands_enabled = false
	_check(rules.command("twitch", "bob", "Bob", "!tsunami", now + rules.command_cooldown).is_empty(),
			"turning off chat commands also disables the strongest events")


func _test_stream_queue() -> void:
	print("\n[Stream: queue, merging, sabotage cap, leaderboards]")
	var d := load("res://data/stream_events.tres") as StreamDef
	var q := StreamQueue.new(d)
	var any := func(_e: Dictionary) -> bool: return true
	q.push(ChatRules.make_event("t", "Ann", &"help", 1, "command", ""))
	q.push(ChatRules.make_event("t", "Bob", &"sabotage", d.event_for(&"sabotage", 4).min_amount, "bits", ""))
	_check(int(q.waiting[0]["tier"]) == 1 and int(q.waiting[1]["tier"]) == 4, "each event gets its tier from its amount")
	var first: Dictionary = q.next(0.0, any)
	_check(String(first.get("user", "")) == "Ann", "events start in order")
	var busy := func(e: Dictionary) -> bool: return String(e["kind"]) == "help"
	_check(q.next(0.0, busy).is_empty() and q.waiting.size() == 1, "an event waits while the game can't show it")
	_check(q.next(0.0, any).get("user") == "Bob", "a second event can start in the same frame")
	# A flood melts together.
	var q2 := StreamQueue.new(d)
	for k: int in 30:
		q2.push(ChatRules.make_event("t", "Viewer%d" % (k % 3), &"help", 100, "bits", ""))
	_check(q2.waiting.size() <= d.merge_at and q2.merges > 0, "a flood of 30 merges into a few (%d waiting)" % q2.waiting.size())
	var merged: Dictionary = q2.waiting[0]
	var total: int = 0
	for pair: Array in merged["users"]:
		total += int(pair[1])
	_check(total == int(merged["amount"]) and float(merged["strength"]) > 1.0, "a merged event keeps every viewer's share and hits harder")
	# Sabotage per minute.
	var q3 := StreamQueue.new(d)
	var started: int = 0
	# A burst can spend, but never exceed, the rolling limit.
	for k_sent: int in d.sabotage_per_minute + 1:
		q3.push(ChatRules.make_event("t", "S%d" % k_sent, &"sabotage", 1, "command", ""))
		if not q3.next(0.0, any).is_empty():
			started += 1
	q3.push(ChatRules.make_event("t", "Rescue", &"help", 1, "command", ""))
	_check(q3.next(0.0, any).get("user") == "Rescue" and q3.next(59.9, any).is_empty()
			and q3.next(60.0, any).get("kind") == "sabotage", "help skips capped dumps; dumps resume after a minute")
	_check(started == d.sabotage_per_minute, "at most %d sabotage events a minute (%d started)" % [d.sabotage_per_minute, started])
	# Who helped most.
	var stats := StreamStats.new()
	stats.credit({"kind": "help", "users": [["Ann", 300], ["Bob", 100]], "user": "Ann"}, 400)
	stats.credit({"kind": "sabotage", "users": [["Cat", 1]], "user": "Cat"}, 50)
	var top: Array = stats.top(&"help", 5)
	_check(stats.helped == 400 and stats.dumped == 50 and top.size() == 2 and String(top[0][0]) == "Ann" and int(top[0][1]) == 300,
			"pieces are shared out by what each viewer gave; leaderboard sorted")
	_check(is_equal_approx(stats.help_share(), 400.0 / 450.0), "the tug-of-war share")


func _test_never_trapped() -> void:
	print("\n[Stream: never trapped]")
	var size: int = 64
	var counts := PackedByteArray()
	counts.resize(size * size)
	var start: int = 32 * size + 32
	# A ring of thick trash all round the boat (a dump that would wall you in).
	var ring := PackedInt32Array()
	var ring_adds := PackedInt32Array()
	var blob := PackedInt32Array()
	var blob_adds := PackedInt32Array()
	for z: int in size:
		for x: int in size:
			var r: float = Vector2(x - 32, z - 32).length()
			if r > 7.0 and r < 9.5:
				ring.append(z * size + x)
				ring_adds.append(30)
			if Vector2(x - 55, z - 55).length() < 4.0:
				blob.append(z * size + x)
				blob_adds.append(30)
	var r1: DumpPlanner.Result = DumpPlanner.check(counts, size, start, 8, 400, [ring], [ring_adds])
	_check(r1.choice == -1 and r1.after >= r1.before, "a dump that would trap you is trimmed (room %d -> %d)" % [r1.before, r1.after])
	# Either half alone is safe. Together they'd wall in the captain.
	var reserved: PackedByteArray = counts.duplicate()
	var split: int = ring.size() >> 1
	DumpPlanner.reserve(reserved, ring.slice(0, split), ring_adds.slice(0, split))
	var combined: DumpPlanner.Result = DumpPlanner.check(reserved, size, start, 8, 400,
			[ring.slice(split)], [ring_adds.slice(split)])
	_check(combined.before == 400 and combined.choice == -1 and combined.after == 400,
			"a simultaneous second dump leaves an exit through a pending ring")
	var r2: DumpPlanner.Result = DumpPlanner.check(counts, size, start, 8, 400, [ring, blob], [ring_adds, blob_adds])
	_check(r2.choice == 1 and r2.after >= 400, "the planner moves the dump to a spot that leaves you room")
	var job := DumpPlanner.Job.new()
	job.counts = counts
	job.size = size
	job.start_cell = start
	job.pass_limit = 8
	job.cap = 400
	job.plans_cells = [ring, blob]
	job.plans_adds = [ring_adds, blob_adds]
	job.start()
	var t0: int = Time.get_ticks_msec()
	while not job.done() and Time.get_ticks_msec() - t0 < 3000:
		OS.delay_msec(2)
	_check(job.done() and job.result != null and job.result.choice == 1, "the check also runs on a worker thread")
	# Adding trash really adds it, and % cleaned goes backwards.
	var b := load("res://data/balance.tres") as BalanceDef
	var f := TrashField.new()
	f.generate(b)
	f.clear_nearest(Vector2.ZERO, 5000, 40.0)
	var pct: float = f.percent_cleaned()
	var total: int = f.total_trash
	var j: int = f.index_of(f.world_to_cell(0.0, 0.0))
	var added: int = 0
	for k: int in 10:
		if f.add_piece(j, 2) >= 0:
			added += 1
	_check(added == 10 and f.total_trash == total + 10 and f.count[j] == 10 and f.percent_cleaned() < pct,
			"dumped trash adds to the ocean and %% cleaned ticks back (%.6f -> %.6f)" % [pct, f.percent_cleaned()])
	var full: int = 0
	for k: int in 40:
		if f.add_piece(j, 2) >= 0:
			full += 1
	_check(f.count[j] == TrashField.SLOTS and full == TrashField.SLOTS - 10, "a full cell takes no more")


## A tiny WebSocket server on this computer: the adapters talk to it like a
## real chat (no internet).
## Polls the adapter and the server until `until` is true (or 3 s).
func _pump(a: StreamAdapter, s: LocalChatServer, out: Array[Dictionary], until: Callable) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000:
		s.poll()
		a.poll(0.01, float(Time.get_ticks_msec()) / 1000.0, out)
		if until.call():
			return true
		OS.delay_msec(3)
	return false


func _test_stream_adapters() -> void:
	print("\n[Stream: chat connections (local fake server)]")
	var d := load("res://data/stream_events.tres") as StreamDef
	var s := LocalChatServer.new()
	if not s.listen():
		_check(false, "a local test server can listen")
		return
	var out: Array[Dictionary] = []
	# WebSocket bridge: TikTok-style gifts.
	var ws := WebSocketAdapter.new(d, ChatRules.new(d), "ws://127.0.0.1:%d/" % s.port,
			WebSocketAdapter.map_for(1, {}, PackedStringArray()))
	ws.start()
	var opened := func() -> bool: return s.is_open() and ws.status == StreamAdapter.Status.CONNECTED
	_check(_pump(ws, s, out, opened), "the WebSocket source connects")
	s.peer.send_text(JSON.stringify([{"event": "gift", "data": {"nickname": "Tik", "diamondCount": 5, "repeatCount": 2,
			"giftName": "Heart", "giftType": 2}}, {"event": "like", "data": {}}]))
	var one := func() -> bool: return out.size() >= 1
	_check(_pump(ws, s, out, one) and out.size() == 1 and int(out[0]["amount"]) == 10 and String(out[0]["user"]) == "Tik",
			"a gift message becomes one event (worth 5 x 2)")
	ws.poll(0.01, 0.0, out)
	s.peer.send_text("{not json")
	_pump_for(ws, s, out, 0.2)
	_check(out.size() == 1, "broken messages are ignored, no crash")
	# The bridge closes: retry with a growing wait, a "lost" flag for the toast.
	s.drop()
	var retrying := func() -> bool: return ws.status == StreamAdapter.Status.RETRYING
	_check(_pump(ws, s, out, retrying) and ws.lost_connection, "a lost connection is noticed (friendly toast flag)")
	ws.lost_connection = false
	ws.poll(d.reconnect_min + 0.1, 0.0, out)
	_check(_pump(ws, s, out, opened), "it reconnects by itself")
	ws.close()
	s.drop()
	# Twitch: anonymous login, JOIN, PING -> PONG, a cheer.
	var twitch_rules := ChatRules.new(d)
	twitch_rules.commands_enabled = true
	var tw := TwitchAdapter.new(d, twitch_rules, "#Test_Channel")
	tw.url = "ws://127.0.0.1:%d/" % s.port
	tw.start()
	var joined := func() -> bool: return s.got.size() >= 4
	_check(_pump(tw, s, out, joined), "the Twitch source connects and logs in")
	var said: String = "\n".join(s.got)
	_check(said.contains("JOIN #test_channel") and said.contains("NICK justinfan") and not said.to_lower().contains("oauth"),
			"read-only guest login (no password, no posting) and joins the channel")
	out.clear()
	s.got.clear()
	s.peer.send_text(":tmi.twitch.tv 366 justinfan1 #test_channel :End of /NAMES list\r\nPING :tmi.twitch.tv\r\n"
			+ "@bits=500;display-name=Big;login=big :big!big@big.tmi.twitch.tv PRIVMSG #test_channel :Cheer500 clean the sea\r\n")
	var pong := func() -> bool: return s.got.size() >= 1 and out.size() >= 1
	_check(_pump(tw, s, out, pong) and s.got[0].begins_with("PONG") and int(out[0]["amount"]) == 500
			and String(out[0]["kind"]) == "help" and tw.status_text.contains("#test_channel"),
			"answers PING, reads a 500-bit cheer, shows 'Reading #channel'")
	# Chat can be active without triggering any events. Count ordinary
	# messages too, but never show their contents in the Twitch status.
	out.clear()
	s.peer.send_text(":ann!ann@ann.tmi.twitch.tv PRIVMSG #test_channel :hello\r\n"
			+ ":ann!ann@ann.tmi.twitch.tv PRIVMSG #test_channel :!whale\r\n"
			+ ":ann!ann@ann.tmi.twitch.tv PRIVMSG #test_channel :!trashnado\r\n")
	var read_all := func() -> bool: return tw.messages_read == 4
	_check(_pump(tw, s, out, read_all) and tw.status_text.contains("4 msgs") and not tw.status_text.contains("hello")
			and out.size() == 1 and int(out[0].get("forced_tier", 0)) == 3,
			"Twitch counts ordinary chat and cooled-down commands but triggers only the free whale")
	var bad := TwitchAdapter.new(d, ChatRules.new(d), "")
	bad.start()
	_check(bad.status == StreamAdapter.Status.NEEDS_SETUP, "no channel typed = a friendly 'needs setup', no connection")
	tw.close()
	s.stop()
	# Several chats at once: TikTok, Social Stream Ninja and Streamer.bot.
	var srv: Array[LocalChatServer] = []
	for k: int in 3:
		var spare := LocalChatServer.new()
		if not spare.listen():
			_check(false, "three local test servers can listen")
			return
		srv.append(spare)
	var r3 := ChatRules.new(d)
	var srcs: Array[WebSocketAdapter] = [
		WebSocketAdapter.new(d, r3, srv[0].address(), null, WebSocketAdapter.Format.TIKTOK, "TikTok"),
		WebSocketAdapter.new(d, r3, srv[1].address(), null, WebSocketAdapter.Format.SOCIAL_STREAM, "Social Stream"),
		WebSocketAdapter.new(d, r3, srv[2].address(), null, WebSocketAdapter.Format.STREAMER_BOT, "Streamer.bot"),
	]
	for a: WebSocketAdapter in srcs:
		a.start()
	var many: Array[Dictionary] = []
	var t_end: int = Time.get_ticks_msec() + 3000
	var all_open: bool = false
	while Time.get_ticks_msec() < t_end and not all_open:
		all_open = true
		for k: int in 3:
			srv[k].poll()
			srcs[k].poll(0.01, 0.0, many)
			all_open = all_open and srv[k].is_open() and srcs[k].status == StreamAdapter.Status.CONNECTED
		OS.delay_msec(3)
	_check(all_open, "three chats connect at the same time")
	for k: int in 20:
		srv[2].poll()
		OS.delay_msec(2)
	_check(srv[2].got.size() >= 1 and srv[2].got[0].contains("\"Subscribe\""), "Streamer.bot gets its Subscribe request first")
	srv[0].send({"event": "gift", "data": {"uniqueId": "a", "nickname": "Ana", "giftName": "Lion", "diamondCount": 29999, "repeatCount": 1, "giftType": 2}})
	srv[1].send({"chatname": "Bea", "type": "kick", "event": "gift", "hasDonation": "500 KICKs"})
	srv[2].send({"event": {"source": "YouTube", "type": "SuperChat"}, "data": {"user": {"name": "Cy"}, "decimalAmount": 1.0}})
	t_end = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < t_end and many.size() < 3:
		for k: int in 3:
			srv[k].poll()
			srcs[k].poll(0.01, 0.0, many)
		OS.delay_msec(3)
	var seen: Dictionary[String, String] = {}
	for e: Dictionary in many:
		seen[String(e["user"])] = String(e["source"])
	_check(many.size() == 3 and seen.get("Ana", "") == "tiktok" and seen.get("Bea", "") == "kick" and seen.get("Cy", "") == "youtube",
			"one event from each, each tagged with its platform")
	var sn_status: String = srcs[1].status_text
	_check(not sn_status.contains(str(srv[1].port)) and srcs[0].label() == "TikTok",
			"the Social Stream pill never prints its address (it holds the private session ID)")
	for k: int in 3:
		srcs[k].close()
		srv[k].stop()
	var nothing := WebSocketAdapter.new(d, r3, "", null, WebSocketAdapter.Format.SOCIAL_STREAM, "Social Stream")
	nothing.setup_hint = "Paste your session ID"
	nothing.start()
	_check(nothing.status == StreamAdapter.Status.NEEDS_SETUP and nothing.status_text == "Paste your session ID",
			"no address yet = a friendly setup hint, no connection")


func _pump_for(a: StreamAdapter, s: LocalChatServer, out: Array[Dictionary], seconds: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0):
		s.poll()
		a.poll(0.01, 0.0, out)
		OS.delay_msec(3)


# =============================================================================
# Phase 9: saves, offline earnings, New Ocean+, credits, keys, speed test
# =============================================================================

func _test_save_codec() -> void:
	print("\n[saves]")
	# Run-length encoding: any grid comes back exactly, and a boring one gets tiny.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var grid := PackedInt32Array()
	for i: int in 384 * 384:
		grid.append(0 if floori(i / 700.0) % 3 == 1 else (rng.randi() & 0x7fffffff if i % 97 == 0 else 0xff))
	var rle: PackedInt32Array = SaveCodec.rle_encode(grid)
	_check(SaveCodec.rle_decode(rle, grid.size()) == grid, "RLE round trip: every cell comes back")
	var clean := PackedInt32Array()
	clean.resize(384 * 384)
	_check(SaveCodec.rle_encode(clean).size() == 2, "RLE: a clean ocean is one single run")
	_check(SaveCodec.rle_decode(PackedInt32Array(), 0).is_empty(), "RLE: empty in, empty out")
	_check(SaveCodec.rle_decode(PackedInt32Array([-5, 3, 2000000000, 1]), 100).size() in [0, 100], "RLE: nonsense can't blow up the memory")
	var types := PackedByteArray()
	types.resize(4096)
	types.fill(255)
	for k: int in 60:
		types[rng.randi_range(0, 4095)] = rng.randi_range(0, 20)
	_check(SaveCodec.sparse_decode(SaveCodec.sparse_encode(types, 255), 4096, 255) == types, "moved pieces keep their type")
	# The whole file: pack, unpack, and every way it can be damaged.
	var data: Dictionary = {"coins": 1234.5, "grid": rle, "levels": {"scoop_net": 3}}
	var bytes: PackedByteArray = SaveCodec.pack(data)
	var back: SaveCodec.Loaded = SaveCodec.unpack(bytes)
	_check(back.status == SaveCodec.Status.OK and back.data["coins"] == 1234.5 and back.data["grid"] == rle, "a save file comes back")
	var flipped: PackedByteArray = bytes.duplicate()
	flipped[bytes.size() - 20] ^= 0x41
	_check(SaveCodec.unpack(flipped).status == SaveCodec.Status.BROKEN, "one flipped byte is noticed")
	_check(SaveCodec.unpack(bytes.slice(0, bytes.size() >> 1)).status == SaveCodec.Status.BROKEN, "half a file is noticed")
	_check(SaveCodec.unpack("hello, I'm not a save".to_utf8_buffer()).status == SaveCodec.Status.BROKEN, "some other file is noticed")
	_check(SaveCodec.unpack(PackedByteArray()).status != SaveCodec.Status.OK, "an empty file is noticed")
	_check(SaveCodec.whole({"n": "text"}, "n", 7) == 7 and SaveCodec.num({"n": NAN}, "n", 2.0) == 2.0,
			"wrong kinds of values fall back to safe ones")
	# On disk: three rotating backups, newest first.
	var path: String = "user://test_save_rotation.dat"
	for k: int in 5:
		if k > 0:
			SaveCodec.rotate_backups(path, 3)
		SaveCodec.write_file(path, {"n": k})
	var found := PackedInt32Array([int(SaveCodec.read_file(path).data.get("n", -1))])
	for k: int in range(1, 5):
		var l: SaveCodec.Loaded = SaveCodec.read_file(SaveCodec.backup_path(path, k))
		found.append(int(l.data.get("n", -1)) if l.status == SaveCodec.Status.OK else -1)
	_check(found == PackedInt32Array([4, 3, 2, 1, -1]), "three rotating backups: %s" % str(found))
	_check(SaveCodec.read_file("user://no_such_file.dat").status == SaveCodec.Status.MISSING, "no file = a fresh start, no error")
	for k: int in range(0, 4):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path if k == 0 else SaveCodec.backup_path(path, k)))


func _test_field_save() -> void:
	print("\n[the ocean in a save]")
	var b := load("res://data/balance.tres").duplicate() as BalanceDef
	b.grid_size = 64
	b.total_trash = 20000
	var f := TrashField.new()
	f.generate(b)
	f.clear_nearest(Vector2(3.0, 4.0), 2500, 12.0)
	for k: int in 40:
		f.add_piece(20 * f.size + 10 + k, 2)
	var g := TrashField.new()
	g.generate(b)
	var kept: Dictionary = f.snapshot()
	kept["types"] = SaveCodec.sparse_encode(kept["types"], 255) # as SaveSystem writes it
	_check(g.restore(kept), "a small ocean goes into a save and back")
	_check(g.alive == f.alive and g.type_override == f.type_override, "every piece and its type are back")
	_check(g.remaining == f.remaining and g.removed == f.removed and g.count == f.count and g.chunk_counts == f.chunk_counts,
			"the counters match (%d left)" % g.remaining)


func _test_offline_and_new_ocean() -> void:
	print("\n[offline earnings and New Ocean+]")
	var d := load("res://data/save.tres") as SaveDef
	_check(OfflinePay.coins(d, 10.0, 0.25, 60.0) == 0.0, "a one-minute break pays nothing")
	_check(is_equal_approx(OfflinePay.coins(d, 10.0, 0.25, 3600.0), 9000.0), "an hour away = 25% of an hour's income")
	var most: float = OfflinePay.coins(d, 10.0, 0.25, 86400.0 * 30.0)
	_check(is_equal_approx(most, 10.0 * 0.25 * d.offline_max_hours * 3600.0), "a month away is capped at %.0f hours" % d.offline_max_hours)
	_check(OfflinePay.coins(d, 10.0, 0.0, 7200.0) == 0.0, "no Night Shift, no pay")
	_check(OfflinePay.coins(d, 10.0, 0.25, -500.0) == 0.0, "a clock set backwards pays nothing")
	var n := load("res://data/ocean_progression.tres") as OceanProgressionDef
	var base := load("res://data/balance.tres") as BalanceDef
	var layout: int = base.field_seed
	_check(n.for_ocean(base, 1, layout).total_trash == base.total_trash and n.multiplier(1) == 1.0, "ocean 1 is the normal game")
	var last: int = base.total_trash
	var ok: bool = true
	for ocean: int in [2, 3]:
		layout = n.next_seed(layout)
		var b: BalanceDef = n.for_ocean(base, ocean, layout)
		var thick: float = float(b.total_trash) / float(b.grid_size * b.grid_size)
		var thick_first: float = float(base.total_trash) / float(base.grid_size * base.grid_size)
		ok = ok and b.total_trash > last and absf(thick - thick_first) < 0.01 and b.field_seed != base.field_seed
		last = b.total_trash
	_check(ok, "each new ocean is bigger, just as thick, with its own layout (%d pieces in ocean 3)" % last)
	_check(n.multiplier(2) == 1.25 and n.multiplier(3) == 1.5, "coins are worth x1.25, then x1.5")


func _test_credits() -> void:
	print("\n[credits]")
	var c := load("res://data/credits.tres") as CreditsDef
	_check(c != null and c.people == PackedStringArray(["YanisYoplin", "Jaishun", "Bread Dorito"]), "made by YanisYoplin, Jaishun and Bread Dorito")
	var jobs := PackedStringArray()
	for s: CreditsSection in c.sections:
		jobs.append_array(s.jobs)
	var asked: PackedStringArray = ["Executive Producer", "Publisher", "CEO", "President", "COO", "Board Member", "Producer",
			"Senior Producer", "Associate Producer", "Game Director", "Project Manager", "Production Coordinator", "Game Designer",
			"Lead Designer", "Art Director", "Localization Producer", "Lead Programmer", "Systems Programmer", "Engineer",
			"Technical Artist", "QA Lead", "Test Manager", "Audio Director", "Sound Designer", "Marketing Director", "Legal",
			"Finance", "Sales"]
	var missing := PackedStringArray()
	for j: String in asked:
		if not jobs.has(j):
			missing.append(j)
	_check(missing.is_empty(), "all %d jobs asked for are there %s" % [asked.size(), "" if missing.is_empty() else str(missing)])
	var all: bool = true
	var fair: bool = true
	var longest: int = 0
	var fewest_orders: int = 6
	var pages: Dictionary[String, bool] = {}
	# Roll the credits 20 times. Everything must hold for every random mix.
	for _roll: int in 20:
		c.shuffle_again()
		var firsts: Dictionary[String, int] = {}
		var orders: Dictionary[String, bool] = {}
		var page: String = ""
		var streak: int = 0
		var before: String = ""
		for i: int in jobs.size() + 1: # + "A game by" at the very end
			var names: PackedStringArray = c.names_for(i)
			all = all and names.size() == c.people.size()
			for person: String in c.people:
				all = all and names.has(person)
			firsts[names[0]] = firsts.get(names[0], 0) + 1
			orders[c.names_line(i)] = true
			page += c.names_line(i) + "\n"
			streak = streak + 1 if names[0] == before else 1
			longest = maxi(longest, streak)
			before = names[0]
		for person: String in c.people:
			fair = fair and absi(firsts.get(person, 0) * c.people.size() - jobs.size()) <= 2 * c.people.size()
		fewest_orders = mini(fewest_orders, orders.size())
		pages[page] = true
	_check(all, "all %d names on every one of the %d jobs" % [c.people.size(), jobs.size()])
	_check(fair, "everybody goes first about equally often")
	_check(fewest_orders >= 5 and longest <= 4, "the order is mixed up (%d different orders, longest run %d)" % [fewest_orders, longest])
	_check(pages.size() >= 19, "and it's a new mix every time the credits roll (%d of 20)" % pages.size())


func _test_rebinding() -> void:
	print("\n[changing keys]")
	var binds: Dictionary = {}
	InputDefaults.apply(binds)
	binds = InputDefaults.rebind(binds, &"open_shop", "key:%d" % KEY_B)
	InputDefaults.apply(binds)
	_check(InputDefaults.code_of(InputDefaults.main_event(&"open_shop")) == "key:%d" % KEY_B, "the shop moves to B")
	binds = InputDefaults.rebind(binds, &"open_shop", "key:%d" % KEY_R)
	InputDefaults.apply(binds)
	_check(InputDefaults.code_of(InputDefaults.main_event(&"open_shop")) == "key:%d" % KEY_R \
			and InputDefaults.code_of(InputDefaults.main_event(&"sonar_ping")) == "key:%d" % KEY_B, "a taken key swaps with its owner")
	binds = InputDefaults.rebind(binds, &"jump", "mouse:%d" % MOUSE_BUTTON_XBUTTON1)
	InputDefaults.apply(binds)
	_check(InputDefaults.main_event(&"jump") is InputEventMouseButton, "mouse buttons work too")
	var seen: Dictionary[String, StringName] = {}
	var doubles: int = 0
	for a: StringName in InputDefaults.REBINDABLE:
		for e: InputEvent in InputMap.action_get_events(a):
			var code: String = InputDefaults.code_of(e)
			if code == "":
				continue
			doubles += 1 if seen.has(code) else 0
			seen[code] = a
	_check(doubles == 0, "no key does two jobs")
	_check(InputDefaults.rebind(binds, &"jump", "key:%d" % KEY_ESCAPE) == binds, "Esc can't be given away")
	InputDefaults.apply({"open_shop": "banana", "nonsense": "key:5", "jump": 12})
	_check(InputDefaults.code_of(InputDefaults.main_event(&"open_shop")) == "key:%d" % KEY_TAB, "a broken settings file just means normal keys")
	InputDefaults.apply({})
	_check(InputDefaults.words("Press {key:open_shop}, {key:move}!") == "Press Tab, W A S D!", "texts name the keys: " \
			+ InputDefaults.words("Press {key:open_shop}, {key:move}!"))
	InputDefaults.using_pad = true
	_check(InputDefaults.words("Press {key:open_shop}") == "Press " + PadGlyphs.button_text(JOY_BUTTON_Y), "...and the controller's buttons")
	InputDefaults.using_pad = false
	var pad: int = 0
	for a: StringName in InputDefaults.PAD_BUTTONS:
		for e: InputEvent in InputMap.action_get_events(a):
			pad += 1 if e is InputEventJoypadButton else 0
	_check(pad == InputDefaults.PAD_BUTTONS.size(), "every controller button is connected")


func _test_speed_test() -> void:
	print("\n[speed test]")
	var d := load("res://data/speed_test.tres") as SpeedTestDef
	_check(d.goal(60.0, 0) == 60.0 and d.goal(240.0, 0) == d.goal_max_fps and d.goal(144.0, 60) == 60.0, "aims for the monitor, within reason")
	# Pretend computers: how fast each preset runs -> what should be picked.
	for pc: Array in [
			["a monster", {&"potato": 900.0, &"low": 800.0, &"medium": 600.0, &"high": 400.0, &"ultra": 250.0}, 144.0, &"ultra"],
			["a good one", {&"potato": 500.0, &"low": 400.0, &"medium": 260.0, &"high": 150.0, &"ultra": 90.0}, 144.0, &"high"],
			["almost there", {&"potato": 500.0, &"low": 400.0, &"medium": 260.0, &"high": 215.0, &"ultra": 145.0}, 144.0, &"high"],
			["an older one", {&"potato": 200.0, &"low": 120.0, &"medium": 70.0, &"high": 35.0, &"ultra": 20.0}, 60.0, &"medium"],
			["a toaster", {&"potato": 12.0, &"low": 9.0, &"medium": 6.0, &"high": 4.0, &"ultra": 2.0}, 60.0, &"potato"]]:
		var measured: Dictionary[StringName, float] = {}
		var id: StringName = &"high"
		while id != &"":
			measured[id] = float((pc[1] as Dictionary)[id])
			id = d.next_to_try(PRESET_IDS, id, measured, float(pc[2]))
		var picked: StringName = d.choose(PRESET_IDS, measured, float(pc[2]), &"high")
		_check(picked == StringName(pc[3]) and measured.size() <= 4, "%s: %s after %d tries" % [pc[0], picked, measured.size()])


func _test_fireworks() -> void:
	print("\n[fireworks]")
	var d := load("res://data/ending.tres") as EndingDef
	var ok: bool = true
	for s: int in FireworkShapes.Shape.size():
		var dirs: PackedVector3Array = FireworkShapes.directions(s, d.sparks)
		ok = ok and dirs.size() == d.sparks
		for v: Vector3 in dirs:
			ok = ok and v.is_finite() and v.length() <= 1.3
	_check(ok, "every shape has all its sparks, inside the burst")
