extends SceneTree
## godot --headless --path . --script res://tests/test_crew_ships.gd
## No saves or chat. Use the real deck plans and the real New Ocean+ grid.

var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(30.0, true, false, true).timeout.connect(quit.bind(1))


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	var base := load("res://data/balance.tres") as BalanceDef
	var rules := load("res://data/ocean_progression.tres") as OceanProgressionDef
	var field := TrashField.new()
	field.generate(rules.for_ocean(base, 2, rules.next_seed(base.field_seed)))
	var deck := load("res://data/deck.tres") as DeckDef
	var previous := load("res://data/boats/ocean_ark.tres") as BoatDef
	_check(previous.crew_stations.is_empty() and BoatDef.new().crew_stations.is_empty(), "older ships have no stations")
	for id: StringName in [&"harbor_sentinel", &"horizon"]:
		var d := load("res://data/boats/%s.tres" % id) as BoatDef
		_check(d != null and ShipModels.is_ship(id), "%s loads and has its own builder" % id)
		if d == null:
			continue
		var generated: BoatDef = ShipModels.crew_boat(id)
		for property: Dictionary in generated.get_property_list():
			if (int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
				var key: StringName = property.name
				_check(d.get(key) == generated.get(key), "%s: factory matches saved %s" % [id, key])
		_check(d.tier == previous.tier + 1 and d.tool_slots == 8 and d.hull_half_length > previous.hull_half_length
				and d.hull_half_width > previous.hull_half_width and d.max_speed > previous.max_speed
				and d.camera_zoom > previous.camera_zoom, "%s grows without adding a ninth hotbar key" % id)
		_check(d.crew_stations.size() == (2 if d.tier == 9 else 4), "%s station count" % id)
		_check(d.has_boom_mounts and d.has_uplink and d.crane_mounts.size() == 4 and d.charge_mounts.size() == 4
				and d.drone_pads.size() >= previous.drone_pads.size(), "%s keeps all late gear" % id)
		_check(_can_turn(field, d), "%s turns all the way round in the starting bay" % id)
		_test_deck(d, deck)
		previous = d
	print("Crew ships: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _can_turn(field: TrashField, d: BoatDef) -> bool:
	var footprint: PackedVector2Array = HullShape.footprint(d)
	for degree: int in 360:
		for point: Vector2 in footprint:
			var p: Vector2 = HullShape.to_world(point, 0.0, 0.0, deg_to_rad(float(degree)))
			if not field.is_navigable(field.world_to_cell(p.x, p.y)):
				return false
	return true


func _test_deck(d: BoatDef, deck: DeckDef) -> void:
	var parts: BoatModels.Parts = BoatModels.build(d.model_builder)
	var map: DeckMap = BoatModels.deck_map(d.model_builder)
	var label: String = d.display_name
	_check(parts.hull.get_aabb().size.z >= d.hull_half_length * 2.0 - 0.01 and parts.spinners.size() >= 2
			and parts.spinner_pivots.has(d.uplink_mount), "%s full hull, moving landmark and laser dish" % label)
	var masts: PackedVector3Array = parts.extra_boom_pivots.duplicate()
	masts.append(parts.boom_pivot)
	_check(masts.size() == d.crew_stations.size(), "%s wing count" % label)
	for mast: Vector3 in masts:
		_check(map.surface_at(mast.x, mast.z) > map.bridge_y, "%s mast has a solid base" % label)
	for feet: Vector3 in [d.stand_position, map.center, map.waypoints[0], map.waypoints[1]]:
		_check(is_equal_approx(feet.y, map.surface_at(feet.x, feet.z, deck.body_radius)), "%s open route at %s" % [label, feet])
	for gear: Vector3 in d.drone_pads + d.crane_mounts + d.charge_mounts:
		_check(is_equal_approx(gear.y, map.surface_at(gear.x, gear.z, deck.body_radius)), "%s gear on deck at %s" % [label, gear])
	for feet: Vector3 in d.crew_stations:
		var free: bool = is_equal_approx(map.surface_at(feet.x, feet.z, 0.45), feet.y)
		for gear: Vector3 in d.drone_pads + d.crane_mounts + d.charge_mounts:
			var nearest: Vector3 = Vector3(absf(gear.x), gear.y, gear.z)
			free = free and nearest.distance_to(Vector3(absf(feet.x), feet.y, feet.z)) > 1.1
		_check(free, "%s crew clear of walls, masts and gear at %s" % [label, feet])
		# Reach the station by walking down the center aisle and across to the rail.
		var corner := Vector3(0.0, feet.y, feet.z)
		_check(_walkable(map, deck, map.center, corner) and _walkable(map, deck, corner, feet),
				"%s can walk to crew at %s" % [label, feet])
	_check(_walkable(map, deck, map.center, map.waypoints[0]) and _walkable(map, deck, map.waypoints[0], map.waypoints[1])
			and _walkable(map, deck, map.waypoints[1], d.stand_position), "%s walk back up to the helm" % label)
	print("%s: %d crew, %d drone pads, %d hull vertices" % [label, d.crew_stations.size(), d.drone_pads.size(),
			parts.hull.surface_get_array_len(0)])


func _walkable(map: DeckMap, deck: DeckDef, a: Vector3, b: Vector3) -> bool:
	var steps: int = maxi(1, ceili(a.distance_to(b) / deck.body_radius))
	var height: float = a.y
	for i: int in steps + 1:
		var point: Vector3 = a.lerp(b, float(i) / float(steps))
		var floor_y: float = map.surface_at(point.x, point.z, deck.body_radius)
		if absf(floor_y - height) > deck.step_height:
			return false
		height = floor_y
	return is_equal_approx(height, b.y)
