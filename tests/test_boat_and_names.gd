extends SceneTree
## godot --headless --path . --script res://tests/test_boat_and_names.gd
## 1. The hull shoves thin trash aside whichever way it moves: ahead, backing
##    up and turning. No piece gets lost and nothing ends up under the hull.
## 2. The camera behind the boat can tilt up at the sky.
## 3. A viewer's name waits at the edge of the screen when it's out of sight.
## Everything here is made up on this PC: no real chat, no real save.

const STEP: float = 1.0 / 60.0
const BOATS: PackedStringArray = ["leaky_dinghy", "fishing_skiff", "trawler", "cleanup_barge", "ocean_ark", "horizon"]
var _failed: int = 0
var _checks: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	_test_boat()
	_test_spreading()
	_test_spots()
	await _test_world()
	print("%d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


# --- The boat ---------------------------------------------------------------

func _empty_sea() -> TrashField:
	var b := (load("res://data/balance.tres") as BalanceDef).duplicate() as BalanceDef
	b.grid_size = 384 # full size: the big ships would reach the edge of a small one
	b.total_trash = 0
	b.min_per_cell = 0
	var f := TrashField.new()
	f.generate(b)
	return f


func _wipe(f: TrashField) -> void:
	f.clear_nearest(Vector2.ZERO, 1 << 30, 500.0)
	f.clear_dirty()


func _put(f: TrashField, at: Vector2, pieces: int) -> void:
	var i: int = f.index_of(f.world_to_cell(at.x, at.y))
	for _k: int in pieces:
		f.add_piece(i, 0)


func _drive(boat: Node3D, seconds: float, throttle: float, steer: float) -> void:
	boat.call(&"place", 0.0, 0.0, 0.0)
	boat.set(&"velocity", Vector2.ZERO)
	boat.set(&"turn_rate", 0.0)
	boat.set(&"throttle", throttle)
	boat.set(&"steer", steer)
	for _i: int in int(seconds / STEP):
		boat.call(&"sail_step", STEP)


func _test_boat() -> void:
	var f: TrashField = _empty_sea()
	var boat := (load("res://scripts/entities/Boat.gd") as GDScript).new() as Node3D
	boat.set(&"read_input", false)
	boat.set(&"boat_def", load("res://data/boats/leaky_dinghy.tres"))
	boat.set(&"field", f)
	get_root().add_child(boat)
	boat.set_physics_process(false)
	for id: String in BOATS:
		var d := load("res://data/boats/%s.tres" % id) as BoatDef
		boat.call(&"change_def", d)
		var bow: float = d.waterline_center_offset - d.waterline_half_length
		var stern: float = d.waterline_center_offset + d.waterline_half_length
		# Turning on the spot, with one piece beside the bow.
		_wipe(f)
		_drive(boat, 4.0, 0.0, -1.0)
		var free_turn: float = absf(float(boat.get(&"heading")))
		_put(f, Vector2(-(d.waterline_half_width + 0.9), bow * 0.7), 1)
		_drive(boat, 4.0, 0.0, -1.0)
		var turned: float = absf(float(boat.get(&"heading")))
		_check(turned > free_turn * 0.9, "%s: one piece beside it doesn't stop a turn (%.0f of %.0f degrees)" % [
				id, rad_to_deg(turned), rad_to_deg(free_turn)])
		# Backing up into one piece.
		_wipe(f)
		_drive(boat, 4.0, -1.0, 0.0)
		var free_back: float = boat.global_position.z
		_put(f, Vector2(0.0, stern + 1.5), 1)
		var bumps: int = int(boat.get(&"bumps"))
		_drive(boat, 4.0, -1.0, 0.0)
		_check(boat.global_position.z > free_back * 0.8 and int(boat.get(&"bumps")) == bumps,
				"%s: backs up through one piece (%.1f of %.1f m)" % [id, boat.global_position.z, free_back])
		_check(f.remaining == 1, "%s: the piece is still in the sea, only moved" % id)
		# A pile that's too thick still stops it, like before.
		if d.plough_max_cell < TrashField.SLOTS:
			_wipe(f)
			for x: int in range(-12, 13):
				_put(f, Vector2(float(x) + 0.5, stern + 2.5), d.plough_max_cell + 1)
			_drive(boat, 6.0, -1.0, 0.0)
			_check(boat.global_position.z < 3.5, "%s: a pile too thick for it still stops it (%.1f m)" % [id, boat.global_position.z])
		_wander(boat, f, id)
	boat.free()


## Half a minute of random driving through thin trash.
func _wander(boat: Node3D, f: TrashField, id: String) -> void:
	_wipe(f)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for z: int in range(-100, 100):
		for x: int in range(-100, 100):
			if rng.randi() % 3 == 0 and Vector2(x, z).length() > 22.0:
				_put(f, Vector2(float(x) + 0.5, float(z) + 0.5), 1 + rng.randi() % 4)
	var pieces: int = f.remaining
	var bumps: int = int(boat.get(&"bumps"))
	boat.call(&"place", 0.0, 0.0, 0.0)
	boat.set(&"velocity", Vector2.ZERO)
	var steering: int = 0
	var stopped: int = 0
	var clear: bool = true
	for t: int in 1800:
		# The fast ships reach the edge of the map, which does stop them.
		if maxf(absf(boat.global_position.x), absf(boat.global_position.z)) > 150.0:
			break
		if t % 90 == 0:
			boat.set(&"throttle", -1.0 if rng.randi() % 4 == 0 else 1.0)
			boat.set(&"steer", float(rng.randi() % 3 - 1))
		boat.call(&"sail_step", STEP)
		if float(boat.get(&"steer")) != 0.0:
			steering += 1
			stopped += int(is_zero_approx(float(boat.get(&"turn_rate"))))
		if t % 30 == 0:
			clear = clear and bool(boat.call(&"fits", boat.global_position.x, boat.global_position.z, boat.get(&"heading")))
	_check(int(boat.get(&"bumps")) == bumps and stopped * 50 < steering,
			"%s: thin trash never stops it (%d bumps, turn stopped %d of %d)" % [id, int(boat.get(&"bumps")) - bumps, stopped, steering])
	_check(clear, "%s: no trash under the hull" % id)
	_check(f.remaining == pieces, "%s: every piece is still there (%d)" % [id, pieces])


func _test_spreading() -> void:
	var f: TrashField = _empty_sea()
	var hull := Vector4(0.0, -2.0, 0.0, 2.0)
	var from: int = f.index_of(f.world_to_cell(0.5, 0.5))
	_put(f, Vector2(0.5, 0.5), 12)
	_check(f.shove_cell(from, Vector2.RIGHT, hull, 1.2, 8, 5) == 12, "all 12 pieces move")
	var most: int = 0
	for n: int in f.count:
		most = maxi(most, n)
	_check(most == 5, "spread thinly: at most 5 to a cell (%d)" % most)
	# No room to spread them: then they pile up rather than stay in the way.
	_wipe(f)
	_put(f, Vector2(0.5, 0.5), 12)
	_check(f.shove_cell(from, Vector2.RIGHT, hull, 1.2, 2, 5) == 12, "with little room they pile up instead of staying")


# --- Where names go ---------------------------------------------------------

func _test_spots() -> void:
	var d := load("res://data/stream_events.tres") as StreamDef
	var view := Vector2(1600.0, 900.0)
	var half := Vector2(150.0, 20.0)
	var area: Rect2 = NameSpots.clear_area(view, 0.0, 780.0, d)
	_check(Rect2(Vector2.ZERO, view).encloses(area) and area.size.x > 1200.0, "the clear area is on the screen")
	_check(NameSpots.clear_area(view, 340.0, 780.0, d).position.y == 340.0, "with big text it starts under the % plaque")
	_check(NameSpots.clear_area(view, 520.0, 680.0, d).end.y == 680.0, "...and goes on down to the hotbar when little is left")
	_check(area.end.y < 680.0, "...but not otherwise")
	var room: Rect2 = NameSpots.room_for(half, area)
	_check(area.encloses(Rect2(room.position - half, half * 2.0)) and area.encloses(Rect2(room.end - half, half * 2.0)),
			"a whole name fits in the area")
	_check(NameSpots.room_for(Vector2(5000.0, 20.0), area).size.x >= 0.0, "a huge name doesn't break it")
	_check(NameSpots.turn_side(Vector3(3.0, 0.0, 10.0), 0.0) == 1.0 and NameSpots.turn_side(Vector3(-3.0, 0.0, 10.0), 0.0) == -1.0,
			"behind you: turn to the nearer side")
	_check(NameSpots.turn_side(Vector3(-0.5, 0.0, 10.0), 1.0) == 1.0 and NameSpots.turn_side(Vector3(-5.0, 0.0, 10.0), 1.0) == -1.0,
			"...and it only changes sides when it's clearly on the other one")
	# Stepping aside for an alert card.
	var card: Array[Rect2] = [Rect2(1110.0, 297.0, 470.0, 130.0)]
	var at: Vector2 = NameSpots.nearest_clear(Vector2(1380.0, 390.0), half, card, 1, room)
	_check(not Rect2(at - half, half * 2.0).intersects(card[0]) and room.grow(0.5).has_point(at), "names step aside for an alert card")
	_check(NameSpots.nearest_clear(Vector2(400.0, 390.0), half, card, 1, room) == Vector2(400.0, 390.0), "...and stay put when it isn't in the way")
	# A webcam corner on either side: never covered, whatever the height.
	for x: float in [0.0, 1216.0]:
		var cam: Array[Rect2] = [Rect2(x, 0.0, 384.0, 270.0)]
		var free: bool = true
		for y: int in range(int(room.position.y), int(room.end.y), 7):
			var spot: Vector2 = NameSpots.nearest_clear(Vector2(room.position.x if x == 0.0 else room.end.x, y), half, cam, 1, room)
			free = free and not Rect2(spot - half, half * 2.0).intersects(cam[0]) and room.grow(0.5).has_point(spot)
		_check(free, "names never cover a webcam at x = %.0f" % x)
	# Names are placed one after the other, each around the earlier ones.
	for y: float in [room.position.y, room.end.y]:
		var placed: Array[Rect2] = []
		var apart: bool = true
		for k: int in 4:
			var spot: Vector2 = NameSpots.nearest_clear(Vector2(800.0, y), half, placed, k, room)
			var box := Rect2(spot - half, half * 2.0)
			apart = apart and area.grow(0.6).encloses(box)
			for other: Rect2 in placed:
				apart = apart and not other.intersects(box)
			placed.append(box)
		_check(apart, "four names in one spot spread out (from y = %.0f)" % y)
	# Between two boxes: dodging one must not end on the other.
	var pair: Array[Rect2] = [Rect2(700.0, 300.0, 300.0, 120.0), Rect2(1000.0, 260.0, 500.0, 200.0)]
	at = NameSpots.nearest_clear(Vector2(980.0, 380.0), half, pair, 2, room)
	var clear_of_both: bool = at.is_finite()
	for box: Rect2 in pair:
		clear_of_both = clear_of_both and not Rect2(at - half, half * 2.0).intersects(box)
	_check(clear_of_both, "dodging one box doesn't end on the next")
	var full: Array[Rect2] = [Rect2(Vector2.ZERO, view)]
	_check(not NameSpots.nearest_clear(Vector2(800.0, 400.0), half, full, 1, room).is_finite(), "no room at all: it says so")


# --- In the real game world --------------------------------------------------

func _test_world() -> void:
	get_root().size = Vector2i(1600, 900)
	var settings: Node = get_root().get_node(^"Settings")
	settings.set(&"pause_on_focus_loss", false)
	# Names float (and wait at the edge) only with all pop-up text on.
	var was_popups: int = settings.get(&"popups")
	settings.set(&"popups", 0)
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	get_root().add_child(world)
	world.call(&"start_playing")
	world.call(&"set_first_person", false)
	var rig: Node = world.get_node(^"CameraRig")
	var def := rig.get(&"rig_def") as CameraRigDef
	var cam := rig.get(&"camera") as Camera3D
	# Dragging a long way up ends looking at the sky, above the water.
	rig.call(&"snap_to", 0.0, 24.0, 12.0)
	for _k: int in 40:
		rig.call(&"look_by", Vector2(0.0, -0.1))
		rig.call(&"_process", STEP)
	for _k: int in 60:
		rig.call(&"_process", STEP)
	var tilt: float = rad_to_deg(asin(clampf(-cam.global_transform.basis.z.y, -1.0, 1.0)))
	_check(tilt > 45.0 and absf(tilt - (def.look_up_max - def.pitch_min)) < 1.0, "the camera tilts up at the sky (%.0f degrees)" % tilt)
	_check(cam.global_position.y > 1.0, "...and stays above the water (%.1f m)" % cam.global_position.y)
	# The same drag back down ends where it used to: high above the boat.
	for _k: int in 60:
		rig.call(&"look_by", Vector2(0.0, 0.1))
	for _k: int in 60:
		rig.call(&"_process", STEP)
	tilt = rad_to_deg(asin(clampf(-cam.global_transform.basis.z.y, -1.0, 1.0)))
	_check(absf(tilt + def.pitch_max) < 1.0, "dragging down still looks down from above (%.0f degrees)" % tilt)
	# A pretend Trashnado: its name is up in the sky, so it waits at the edge.
	rig.call(&"snap_to", 0.0, 24.0, 12.0)
	var stream: Node = world.get(&"stream")
	var events: Node = world.get(&"chat_events")
	(stream.get(&"simulator") as RefCounted).call(&"send", "SkyHigh", &"sabotage", 5)
	var until: int = Time.get_ticks_msec() + 15000
	while int(events.call(&"running")) == 0 and Time.get_ticks_msec() < until:
		await process_frame
	var hud: Node = world.get(&"stream_hud")
	var names := hud.get(&"_names") as Control
	for _k: int in 30:
		await process_frame
	var tags: Array[Label3D] = []
	events.call(&"name_tags", tags)
	_check(tags.size() == 1 and tags[0].text == "SkyHigh", "the Trashnado carries its viewer's name")
	if tags.size() == 1:
		_check(int(names.call(&"waiting")) == 1 and tags[0].layers == 0, "out of sight, the name waits at the edge")
		# Look straight at it: the name floats over it again.
		var free_cam := Camera3D.new()
		world.add_child(free_cam)
		free_cam.make_current()
		for _k: int in 5:
			free_cam.look_at_from_position(tags[0].global_position + Vector3(0.0, 0.0, 60.0), tags[0].global_position)
			await process_frame
		_check(int(names.call(&"waiting")) == 0 and tags[0].layers == 1, "in sight, it floats over the Trashnado")
		# Behind you: it waits at a side, inside the screen.
		for _k: int in 5:
			free_cam.look_at_from_position(tags[0].global_position + Vector3(5.0, 0.0, 60.0), tags[0].global_position + Vector3(0.0, 0.0, 200.0))
			await process_frame
		_check(int(names.call(&"waiting")) == 1, "behind you, it waits at the edge")
		var screen := Rect2(Vector2.ZERO, (world.get(&"hud") as Node).call(&"hud_size") as Vector2)
		if int(names.call(&"waiting")) == 1:
			_check(screen.has_point(names.call(&"spot", 0) as Vector2), "...on the screen")
		# A follower's balloon keeps to its alert card.
		(events.get(&"_acts") as Array)[0].e["social"] = &"follow"
		events.call(&"name_tags", tags)
		_check(tags.is_empty(), "followers' balloons don't wait at the edge")
		(events.get(&"_acts") as Array)[0].e.erase("social")
		# The steering sign takes its place under the % plaque: names stay below it.
		var pilot := ((world.get(&"walker") as Node).get(&"boat") as Node).get(&"autopilot") as Autopilot
		pilot.level = 2
		for _k: int in 5:
			await process_frame
		var sign_box := (world.get(&"hud") as Node).get(&"_steering_pill") as Control
		_check(sign_box.is_visible_in_tree() and float(names.get(&"ceiling")) >= sign_box.get_global_rect().end.y,
				"names stay under the steering sign")
		# Quiet text modes: the alert card says who it was, no floating names.
		var bus: Node = get_root().get_node(^"EventBus")
		settings.set(&"popups", 1)
		bus.emit_signal(&"settings_changed", &"gameplay", &"popups")
		events.call(&"name_tags", tags)
		await process_frame
		_check(tags.is_empty() and int(names.call(&"waiting")) == 0, "no names in the quiet text modes")
		settings.set(&"popups", 0)
		bus.emit_signal(&"settings_changed", &"gameplay", &"popups")
		events.call(&"name_tags", tags)
		_check(tags.size() == 1, "...and back again with all text on")
	settings.set(&"popups", was_popups)
	world.queue_free()
	await process_frame
