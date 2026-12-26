extends SceneTree
## godot --headless --path . --script res://tests/test_deck_comfort.gd
## Check the actual meshes and walking surfaces, without a window or a save.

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
	var deck := load("res://data/deck.tres") as DeckDef
	var camera := load("res://data/first_person.tres") as FirstPersonDef
	var ids: Array[StringName] = [&"leaky_dinghy", &"fishing_skiff", &"trawler"]
	ids.append_array(ShipModels.IDS)
	_check(ids.size() == 10, "every hull is covered")
	var shop := load("res://data/shop.tres") as ShopDef
	var p := Progress.new(shop)
	p.apply(shop.find(&"bigger_pockets"), 3)
	var base: int = int(p.stat(Progress.HOLD_CAPACITY, 1.0))
	for u: UpgradeDef in shop.upgrades:
		if u.grants_boat == null:
			continue
		p.apply(u, 1)
		_check(int(p.stat(Progress.HOLD_CAPACITY, 1.0)) == base + (p.boat.tier - 1) * shop.hold_per_tier,
				"%s includes its own hold space and keeps purchased pockets" % u.display_name)
	for id: StringName in ids:
		var boat := load("res://data/boats/%s.tres" % id) as BoatDef
		_check(boat != null and boat.model_builder == id, "%s: loads with its own builder" % id)
		if boat == null:
			continue
		var parts: BoatModels.Parts = BoatModels.build(id)
		var map: DeckMap = BoatModels.deck_map(id)
		# The boom turns only around Y. Its lowest point clears the horizon
		# at every wind angle if it clears the resting eye here.
		var eye: float = boat.stand_position.y + camera.eye_height + camera.breathe_amount
		_check(parts.boom_pivot.y + parts.boom.get_aabb().position.y > eye, "%s: clear helm view" % id)
		for i: int in parts.extra_booms.size():
			var bottom: float = parts.extra_boom_pivots[i].y + parts.extra_booms[i].get_aabb().position.y
			_check(bottom > eye, "%s: wing %d clears helm view" % [id, i + 2])
		match id:
			&"leaky_dinghy":
				_check_lane(map, deck, id, -0.62)
				_check_lane(map, deck, id, -0.3)
			&"fishing_skiff":
				_check_lane(map, deck, id, -0.4)
				_check_lane(map, deck, id, -1.0)
			&"trawler":
				_check_lane(map, deck, id, 0.75)
			_:
				var layout: Dictionary = ShipModels.layout(id)
				for key: String in layout:
					_check(boat.get(key) == layout[key], "%s: saved %s matches ship plan" % [id, key])
				for point: Vector3 in map.guard_starts:
					_check(map.rail_at(point.x, point.z, deck.body_radius) >= point.y, "%s: guard at %s" % [id, point])
		if id != &"trawler": # The Trawler's mast stands on the cabin roof.
			var mast: Vector3 = parts.boom_pivot
			_check(map.solid_at(mast.x, mast.z, deck.body_radius) > eye, "%s: mast stays solid" % id)
	print("Deck comfort: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


## Before fitting optional gear, there should be level planks all the way
## across the former bench / cooler / fish boxes, but still a rail at each end.
func _check_lane(map: DeckMap, deck: DeckDef, id: StringName, z: float) -> void:
	var edge: float = map.deck_half_width(z)
	var walk: float = edge - deck.body_radius
	var steps: int = ceili(walk * 2.0 / deck.body_radius)
	for i: int in steps + 1:
		var x: float = lerpf(-walk, walk, float(i) / float(steps))
		var floor_y: float = map.surface_at(x, z, deck.body_radius)
		_check(is_equal_approx(floor_y, map.floor_y), "%s: clear planks at %s" % [id, Vector2(x, z)])
	for side: float in [-1.0, 1.0]:
		_check(map.rail_at(side * edge, z, deck.body_radius) > map.floor_y + deck.step_height,
				"%s: rail still stops walking at %s" % [id, Vector2(side * edge, z)])
