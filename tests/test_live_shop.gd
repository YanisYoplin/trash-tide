extends SceneTree
## godot --headless --fixed-fps 60 --path . --script res://tests/test_live_shop.gd
## Run a real voyage with the shop open, without loading a save or any chat.

var _failed: int = 0
var _checks: int = 0
var _state: Node
var _world: Node
var _boat: Node3D
var _shop: Node
var _gear: ShopDef
var _field: TrashField
var _hauls: Dictionary[StringName, int] = {}
var _clamps: int = 0
var _whirlpools: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	# A broken script or scene must not leave a headless run hanging.
	create_timer(60.0, true, false, true).timeout.connect(func() -> void: quit(1))


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _action(action: StringName, pressed: bool = true) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	root.push_input(event)


func _position() -> Vector2:
	return Vector2(_boat.global_position.x, _boat.global_position.z)


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.get(&"persist") or settings.call(&"any_chat_on"):
		printerr("Run this isolated test with --headless.")
		quit(1)
		return
	_state = root.get_node_or_null(^"GameState")
	if _state == null or not _state.has_method(&"simulation_running"):
		quit(1)
		return
	_world = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	if not _world.has_method(&"start_playing"):
		_world.free()
		quit(1)
		return
	root.add_child(_world)
	var menu: Node = load("res://scripts/ui/SettingsMenu.gd").new()
	root.add_child(menu)
	_world.call(&"start_playing")
	_gear = _world.get(&"shop")
	_boat = _world.call(&"boat_node")
	_shop = _world.get(&"shop_screen")
	_field = _world.get(&"field")
	_state.call(&"grant", _gear.find(&"horizon"), 1)
	_world.get(&"showcase").call(&"skip")
	await _test_inputs_and_belt()
	await _test_automation(menu)
	print("Live shop: %d passed, %d failed. Hauls: %s; crane grabs: %d" % [
			_checks - _failed, _failed, _hauls, _clamps])
	quit(1 if _failed > 0 else 0)


func _test_inputs_and_belt() -> void:
	var player: Node = _world.get(&"player_control")
	var skills: SkillTree = _state.get(&"skills")
	_state.call(&"grant_skill", skills.def.find(&"nitro_gust"))
	_state.call(&"grant", _gear.find(&"vacuum_hose"), 1)
	_state.call(&"equip_tool", _gear.find(&"vacuum_hose").grants_tool, 0)
	_world.call(&"set_first_person", false)
	var rig: Node = _world.get_node(^"CameraRig")
	_action(&"grab")
	_action(&"camera_orbit")
	_expect(player.get(&"_grab_held") and rig.get(&"_orbiting"), "gameplay accepts a held grab and camera drag")
	_action(&"open_shop")
	_expect(_shop.call(&"is_open") and not paused and not _state.call(&"is_playing"), "shop opens without pausing")
	_expect(not player.get(&"_grab_held") and not rig.get(&"_orbiting"), "opening shop cancels both held buttons")
	_action(&"grab", false)
	_action(&"camera_orbit", false)
	_state.call(&"hold_push", 0)
	var pile: HoldPile = _world.get(&"hold_pile")
	pile.add_piece(0, 0.0, 0.0, 1.0, 1.0)
	var start: Vector2 = _position()
	var zoom: float = rig.get(&"_distance_goal")
	Input.action_press(&"sail_forward")
	Input.action_press(&"sail_right")
	for action: StringName in [&"toggle_view", &"zoom_in", &"deposit", &"grab", &"dash"]:
		_action(action)
	await create_timer(0.2).timeout
	Input.action_release(&"sail_forward")
	Input.action_release(&"sail_right")
	_expect(_position() == start and _boat.get(&"heading") == 0.0 and not _boat.call(&"is_boosting"),
			"held keys and boost do not steer from the shop")
	_expect(not _world.call(&"is_first_person") and not rig.get(&"_orbiting") and rig.get(&"_distance_goal") == zoom,
			"menu input neither moves nor switches the chase camera")
	_expect(not player.get(&"_grab_held") and pile.count() == 1, "shop ignores fresh grab and deposit presses")
	var belt: UpgradeDef = _gear.find(&"conveyor_belt")
	_state.call(&"add_coins", Progress.price(belt, 0, 1, _state.get(&"pace")))
	_expect(_state.call(&"buy", belt, 1) == 1, "a belt bought with the shop open starts immediately")
	var paid: int = _state.get(&"pieces_recycled")
	var coins: float = _state.get(&"coins")
	var elapsed: float = _state.get(&"play_time_seconds")
	var voyage: float = _state.get(&"ocean_time_seconds")
	await create_timer(4.0).timeout
	_expect(pile.count() == 0 and _state.get(&"pieces_recycled") == paid + 1 and _state.get(&"coins") > coins,
			"belt delivers the deck piece and the Recycler pays exactly once while shopping")
	var wallet: Label = _shop.get(&"_coins_label")
	_expect(_shop.call(&"is_open") and wallet.text == Economy.format_big(_state.get(&"coins")), "open shop shows the payout")
	_expect(_state.get(&"play_time_seconds") > elapsed and _state.get(&"ocean_time_seconds") > voyage,
			"lifetime and current voyage clocks count shopping time")
	# Queue two Maelstrom Hands activations. The second must start without
	# a trip back to the deck. Keep the target search reproducible.
	var perks: Node = _world.get(&"perks")
	var rng: RandomNumberGenerator = perks.get(&"_rng")
	rng.seed = 1234
	root.get_node(^"EventBus").connect(&"perk_triggered", _record_perk)
	perks.call(&"open_whirlpool")
	perks.call(&"open_whirlpool")
	var rules: PerksDef = _world.get(&"perks_def")
	await create_timer(rules.whirlpool_seconds * 2.0 + 0.2).timeout
	_expect(_whirlpools == 2, "queued perk runs without closing the shop")
	_action(&"pause")
	_expect(not _shop.call(&"is_open") and _state.call(&"is_playing") and not paused, "first Escape only closes the shop")
	_world.call(&"set_first_person", true)


func _record_perk(perk: StringName, _where: Vector3) -> void:
	if perk == &"whirlpool":
		_whirlpools += 1


func _record_haul(_where: Vector3, pieces: int, source: StringName) -> void:
	_hauls[source] = _hauls.get(source, 0) + pieces


func _test_automation(menu: Node) -> void:
	root.get_node(^"EventBus").connect(&"bulk_collected", _record_haul)
	for id: StringName in [&"sweeper_booms", &"cleaner_drones", &"depth_charges", &"claw_crane"]:
		_state.call(&"grant", _gear.find(id), 1)
	_state.call(&"grant", _gear.find(&"autopilot"), 2)
	var skills: SkillTree = _state.get(&"skills")
	_state.call(&"grant_skill", skills.def.find(&"crane_autopilot"))
	var crane: Node = _world.get(&"cranes")[0]
	crane.connect(&"clamped", func(_where: Vector3) -> void: _clamps += 1)
	_action(&"tiller")
	_action(&"toggle_view")
	_expect(not _world.call(&"is_first_person") and not _boat.get(&"at_helm"),
			"switching to chase view leaves Trash Seeker in charge of the booms")
	_action(&"open_shop")
	_action(&"tiller")
	for id: StringName in [&"scoop_net", &"grabber_stick", &"magnet_pulse"]:
		_state.call(&"grant", _gear.find(id), 1)
	_state.call(&"add_coins", 10000000.0)
	_expect(_state.call(&"buy", _gear.find(&"hire_crew"), Progress.BUY_MAX) == 4,
			"hire all four Horizon deckhands from the live shop")
	_shop.call(&"_on_tab", UpgradeDef.Category.CREW)
	var roster: Node = _shop.get(&"_roster")
	var racks: Array = roster.get(&"_racks")
	var p: Progress = _state.get(&"progress")
	var slots: PackedStringArray = p.saved_slots()
	# Let the tab finish opening, then hit the actual icons through the GUI.
	await create_timer(0.35).timeout
	# The fourth worker already had a hose and keeps their count.
	var retired: int = _hauls.get(&"crew", 0) - _world.crew.station_catches(3)
	for rack: HBoxContainer in racks:
		var vacuum: Button = rack.get_node(^"vacuum")
		_expect(vacuum.is_visible_in_tree() and not vacuum.disabled, "vacuum available on a hired station")
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = vacuum.get_global_rect().get_center()
			click.pressed = down
			root.push_input(click, true)
	_expect(p.crew_tools.size() == 4 and p.saved_slots() == slots, "four shared hoses leave the captain's hotbar alone")
	for i: int in racks.size():
		var label: Label = roster.get(&"_stations")[i]
		_expect(label.text.contains("Vacuum Hose") and racks[i].get_node(^"vacuum").button_pressed,
				"each tool rack shows the chosen hose")
	var start: Vector2 = _position()
	var coins: float = _state.get(&"coins")
	var removed: int = _field.removed
	var pilot: Autopilot = _boat.get(&"autopilot")
	await create_timer(1.0).timeout
	_expect(not _boat.get(&"at_helm") and pilot.target != Vector2.INF and _position() != start,
			"Trash Seeker steers while shopping and the menu cannot retake the tiller")
	# Losing focus can put Settings over a live shop. Escape belongs to Settings first.
	menu.call(&"open")
	_action(&"pause")
	_expect(not paused and _shop.call(&"is_open") and _state.call(&"simulation_running"),
			"return from a focus pause to a visible, live shop")
	for i: int in 3:
		_action(&"open_shop") # back to the deck
		_action(&"pause")
		var before: Array = _snapshot()
		await create_timer(0.4).timeout
		_expect(menu.call(&"is_open") and paused and before == _snapshot(), "settings freeze voyage and income #%d" % i)
		_action(&"pause")
		_action(&"open_shop")
		await create_timer(0.5).timeout
		_expect(_shop.call(&"is_open") and not paused and _position() != before[0] and _state.get(&"play_time_seconds") > before[1],
				"shopping resumes travel and clocks #%d" % i)
	await create_timer(10.0).timeout
	_expect(_shop.call(&"is_open") and _field.removed > removed and _state.get(&"coins") > coins,
			"automated catches pay while shopping")
	for source: StringName in [&"booms", &"charges", &"drones", &"crew"]:
		_expect(_hauls.get(source, 0) > 0, "%s delivered real pieces" % source)
	var total: int = 0
	for i: int in racks.size():
		total += _world.crew.station_catches(i)
		var tally: Label = roster.get(&"_tallies")[i]
		_expect(tally.is_visible_in_tree() and tally.text.contains("/s"), "each worker reports a live tally")
	_expect(total + retired == _hauls.get(&"crew", 0), "station totals equal the actual crew haul")
	_expect(_clamps > 0, "Crane Autopilot sent the claw out while shopping")
	_expect(not _hauls.has(&"vacuum"), "shop clicks do not restart manual suction")


func _snapshot() -> Array:
	return [_position(), _state.get(&"play_time_seconds"), _state.get(&"ocean_time_seconds"), _field.removed,
			_state.get(&"coins"), _state.get(&"pieces_recycled"), _world.get(&"recycler").call(&"waiting"), _clamps]
