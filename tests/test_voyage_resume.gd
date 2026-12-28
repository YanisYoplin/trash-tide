extends SceneTree
## godot --headless --path . --script res://tests/test_voyage_resume.gd
## Exercise the real World hooks without starting Main, a chat or a renderer.
## SaveSystem starts disabled. Substitute scratch storage *before* enabling it.

const Save = preload("res://scripts/resources/VoyageSave.gd")
var _checks: int = 0
var _failed: int = 0
var _state: Node
var _saves: Node
var _scene: PackedScene
var _files: Save


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _run() -> void:
	quit(1) # A failed scene or script load must not hang or report success.
	if DisplayServer.get_name() != "headless":
		printerr("Use --headless for the isolated save test.")
		return
	_state = root.get_node(^"GameState")
	_saves = root.get_node(^"SaveSystem")
	if not _saves.has_method(&"save_now") or _saves.get(&"_normal_game") != false:
		printerr("Save system unavailable or not isolated.")
		return
	var settings: Node = root.get_node(^"Settings")
	settings.set(&"persist", false)
	for key: StringName in [&"twitch_on", &"tiktok_on", &"social_on", &"streamerbot_on", &"custom_on"]:
		settings.set(key, false)
	if settings.call(&"any_chat_on"):
		printerr("Test requires chat sources to be disabled.")
		return
	_files = Save.new("user://test_resume_%d_%d.dat" % [OS.get_process_id(), Time.get_ticks_usec()])
	_saves.set(&"_files", _files)
	if _saves.get(&"_files") != _files:
		return
	_expect(not _saves.call(&"prepare_run") and not _saves.call(&"save_now") and not _saves.call(&"reset_save"),
			"headless scripts cannot read, create or erase voyages")
	_saves.set(&"_normal_game", true)
	_expect(not _saves.call(&"reset_save") and not _saves.call(&"prepare_run"), "Settings.persist=false guard")
	settings.set(&"persist", true)
	_scene = load("res://scenes/World.tscn") as PackedScene
	if not _test_voyage():
		_failed += 1
	_saves.call(&"_finish_write")
	_saves.set(&"_normal_game", false)
	settings.set(&"persist", false)
	_expect(_files.erase(), "scratch files removed")
	print("Voyage resume: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)


func _world(fresh: bool = false) -> Node:
	var world: Node = _scene.instantiate()
	world.set(&"fresh_ocean", fresh)
	root.add_child(world)
	_expect(_saves.call(&"_finish_write") and _saves.call(&"has_save"), "checkpoint at launch")
	return world


func _test_grab(world: Node) -> void:
	var field: TrashField = world.get(&"field")
	var lucky: Vector2i = field.lucky_duck()
	var ty: int = field.remove_piece(lucky.x, lucky.y)
	var hands: DeckhandHands = world.get(&"hands")
	_state.call(&"hold_push", ty)
	hands.start_grab(ty, 0.0, 0.5, 1.0, Vector3.FORWARD, Basis.IDENTITY)
	var data: Dictionary = _saves.call(&"_snapshot", world)
	_expect(data.golden_ducks == 1 and data.eco_points > 0 and _state.get(&"golden_ducks") == 0
			and data.hold == PackedInt32Array([ty]) and data.queue.is_empty(), "quit mid-reach awards duck only in save")
	world.get(&"player_control").call(&"deposit")
	data = _saves.call(&"_snapshot", world)
	_expect(data.hold.is_empty() and data.queue == PackedInt32Array([ty]), "early drop reaches hopper exactly once")
	for i: int in 4:
		hands.advance(1.0)
	data = _saves.call(&"_snapshot", world)
	_expect(data.queue == PackedInt32Array([ty]) and data.golden_ducks == 1 and _state.get(&"golden_ducks") == 1,
			"in-flight deposit keeps the duck without repeating its reward")


func _test_voyage() -> bool:
	var world: Node = _world()
	_expect(_state.call(&"has_feature", &"saves"), "save skills enabled")
	_test_grab(world)
	var p: Progress = _state.get(&"progress")
	for id: StringName in [&"ocean_ark", &"bigger_pockets", &"claw_crane", &"cleaner_drones", &"scoop_net", &"black_hole_recycler"]:
		p.apply(p.shop.find(id), 1)
	var hire: UpgradeDef = p.shop.find(&"hire_crew")
	var sentinel: UpgradeDef = p.shop.find(&"harbor_sentinel")
	var horizon: UpgradeDef = p.shop.find(&"horizon")
	_expect(not p.is_unlocked(hire, 100.0) and p.is_unlocked(sentinel, 0.0)
			and not p.is_unlocked(horizon, 100.0), "crew needs a post-Ark hull, even with a clean sea")
	_state.call(&"grant", hire, 4)
	_expect(p.level(hire.id) == 0, "free grants cannot create an unloadable voyage without crew stations")
	p.apply(sentinel, 1)
	_state.set(&"coins", 50000000.0)
	var cost: float = Progress.price(hire, 0, 2, _state.get(&"pace"))
	_expect(_state.call(&"buy", hire, Progress.BUY_MAX) == 2 and _state.get(&"coins") == 50000000.0 - cost
			and _state.call(&"buy", hire, 1) == 0, "Sentinel MAX bills only two stations")
	_expect(CrewDef.assign(p, 0, &"hands") and CrewDef.assign(p, 1, &"net")
			and not CrewDef.assign(p, 2, &"net"), "only hired Sentinel stations accept gear")
	p.apply(horizon, 1)
	_expect(_state.call(&"buy", hire, 10) == 2 and p.level(hire.id) == 4, "Horizon keeps both hires and opens two more")
	_state.set(&"coins", 0.0)
	p.apply(p.shop.find(&"crew_speed"), 8)
	p.apply(p.shop.find(&"crew_reach"), 5)
	p.apply(p.shop.find(&"net_size"), 8)
	p.equip(p.tool_of_kind(&"net"), 5)
	var skills: SkillTree = _state.get(&"skills")
	for node: SkillNodeDef in skills.def.nodes:
		skills.buy(node)
	_state.call(&"_apply_skills")
	var area: float = p.stat(Progress.AREA_MULT, 1.0)
	var price: int = CaptainMastery.RULES.first_cost
	_state.set(&"eco_points", price)
	_expect(_state.call(&"buy_mastery", &"sweep") and _state.get(&"eco_points") == 0
			and not _state.call(&"buy_mastery", &"sweep"), "mastery spends leaves exactly once")
	var improved: float = p.stat(Progress.AREA_MULT, 1.0)
	var net_radius: float = CleanupTool.create(CrewDef.equipment(p, 1), p).area_radius()
	_expect(improved > area, "mastery stacks on the completed Sea Chart")
	_state.set(&"lifetime_coins", 40000.0)
	_state.set(&"pieces_collected", 1000000)
	_state.set(&"golden_ducks", 13)
	_state.set(&"best_combo", 2.25)
	_state.set(&"play_time_seconds", 365.0)
	_state.get(&"tips_seen")[&"sea_chart"] = true
	world.free()
	# Skip ahead just as the summary button would, keeping the captain.
	_state.call(&"set_percent", 100.0)
	_expect(_state.call(&"start_new_ocean"), "start another voyage")
	world = _world(true)
	var field: TrashField = world.get(&"field")
	var before: Dictionary = Save.read(_files.primary)
	_expect(before.get("ocean_number") == 2 and before.get("size") == field.size and field.size > 384,
			"larger New Ocean+ immediately replaces completed map")
	var boat: Node3D = world.call(&"boat_node")
	boat.call(&"place", 2.5, -1.5, 0.75)
	field.clear_nearest(Vector2(40, 40), 5000, 30.0)
	root.get_node(^"EventBus").connect(&"milestone_reached", Callable(_saves, &"_milestone"))
	_state.call(&"set_percent", field.percent_cleaned())
	_saves.call(&"_process", 0.0)
	_expect(_saves.get(&"_task") >= 0 and _saves.call(&"_finish_write")
			and Save.read(_files.primary).get("eco_points") == _state.get(&"eco_points"), "milestone saves after awards")
	_state.set(&"coins", 200.0)
	_state.set(&"ocean_time_seconds", 55.0)
	_state.call(&"mark_milestone", &"first_sail")
	var milestones: Milestones = _state.get(&"milestones")
	var reached: int = milestones.reached
	var eco: int = _state.get(&"eco_points")
	_state.call(&"hold_push", 1)
	world.get(&"hold_pile").call(&"add_piece", 1, 0.0, 0.0, 1.0, 2.0)
	var recycler: Node = world.get(&"recycler")
	recycler.call(&"accept", 2, 1.25)
	recycler.call(&"accept_bulk", 77, 1250.0)
	recycler.set(&"_lump_pieces", 5)
	recycler.set(&"_lump_coins", 47.0)
	var claw: Node = world.get(&"cranes")[0]
	var cargo: Array[Vector4] = [Vector4(3, 0, 0.5, 1)]
	claw.call(&"load_pieces", cargo, 2.5)
	var drone: RefCounted = world.get(&"drones").get(&"_drones")[0]
	drone.set(&"load_types", PackedInt32Array([0, 1]))
	_expect(_saves.call(&"save_now"), "explicit quit saves latest state")
	_expect(recycler.call(&"waiting") == 78, "snapshot never deposits cargo in live game")
	var data: Dictionary = _saves.call(&"_snapshot", world)
	world.free()
	data.timestamp -= 3600.0
	# A damaged primary should recover from a good backup, not start over.
	# These are validly written files with impossible progression inside.
	var overcrowded: Dictionary = data.duplicate(true)
	overcrowded.levels.erase(&"horizon") # Sentinel only has two stations.
	_expect(Save.unpack_progress(overcrowded, p.shop) == null, "reject four hires on a two-station hull")
	var preferences: Dictionary = data.duplicate(true)
	preferences.erase("crew_tools")
	var defaults: Progress = Save.unpack_progress(preferences, p.shop)
	_expect(defaults.crew_tools.is_empty() and CrewDef.equipment(defaults, 0).kind == &"net",
			"old voyages automatically keep station specialties")
	preferences.crew_tools = {0: &"vacuum", 1: &"crane", 2: 123, 3: &"net", 4: &"net"}
	var checked: Progress = Save.unpack_progress(preferences, p.shop)
	_expect(checked.crew_tools.size() == 1 and checked.crew_tools[3] == &"net",
			"ignore unowned, deck-mounted, malformed and extra preferences independently")
	var bad_ranks: Dictionary = data.duplicate(true)
	bad_ranks.mastery = {"sweep": 10, "drones": -1}
	_files.write(data)
	_files.write(bad_ranks)
	world = _world()
	var restored: TrashField = world.get(&"field")
	var next: Progress = _state.get(&"progress")
	var next_skills: SkillTree = _state.get(&"skills")
	var next_milestones: Milestones = _state.get(&"milestones")
	_expect(_state.get(&"ocean_number") == 2 and field.alive == restored.alive and field.field_seed == restored.field_seed,
			"backup recovery restores enlarged ocean, seed and progress")
	_expect(next.boat.tier == 10 and next.level(&"hire_crew") == 4 and _state.get(&"mastery").rank(&"sweep") == 1
			and is_equal_approx(next.stat(Progress.AREA_MULT, 1.0), improved), "crew and mastery survive New Ocean+ and recovery")
	_expect(next.crew_tools.size() == 2 and CrewDef.equipment(next, 0).kind == &"hands"
			and CrewDef.equipment(next, 1).kind == &"net", "crew selections survive ship swaps, New Ocean+ and backup recovery")
	var restored_net: CleanupTool = CleanupTool.create(CrewDef.equipment(next, 1), next)
	_expect(next.perk(Progress.PERK_NET_MAGNET) and next.level(&"net_size") == 8
			and is_equal_approx(restored_net.area_radius(), net_radius), "crew keeps the captain's net upgrades and Magnetic Mesh")
	_expect(next.levels == p.levels and next.active_slot == 5 and next.slots == p.slots and next_skills.owned == skills.owned,
			"retained upgrades, selected tool and skills")
	_expect(_state.get(&"ocean_start_coins") == 40000.0 and _state.get(&"ocean_start_pieces") == 1000000
			and _state.get(&"golden_ducks") == 13 and _state.get(&"best_combo") == 2.25
			and _state.get(&"play_time_seconds") == 365.0 and _state.get(&"ocean_time_seconds") == 55.0,
			"voyage baselines and lifetime counters")
	_expect(reached > 0 and next_milestones.reached == reached and _state.get(&"eco_points") == eco
			and _state.get(&"tips_seen").has(&"sea_chart") and _state.get(&"milestone_times").has(&"first_sail"),
			"earned milestones, tips, times and Eco Points")
	boat = world.call(&"boat_node")
	_expect(boat.get(&"boat_def") == p.boat and boat.global_position.x == 2.5 and boat.global_position.z == -1.5
			and is_equal_approx(boat.get(&"heading"), 0.75), "ship, position and heading")
	var pile: HoldPile = world.get(&"hold_pile")
	recycler = world.get(&"recycler")
	_expect(pile.count() == 1 and pile.piece_combo(0) == 2.0 and _state.get(&"hold") == PackedInt32Array([1]),
			"visible deck cargo and grab-time combo")
	_expect(recycler.get(&"def") == p.recycler and recycler.get(&"queue") == PackedInt32Array([2, 3])
			and recycler.get(&"queue_combo") == PackedFloat32Array([1.25, 2.5]), "Recycler and loaded crane cargo")
	_expect(recycler.get(&"bulk_pieces") == 79 and recycler.get(&"_lump_coins") == 47.0, "bulk cargo and pending payout")
	_expect(_state.get(&"pieces_collected") == data.pieces_collected + 2, "drone cargo counted on delivery only")
	var purse: float = _state.get(&"coins")
	_expect(purse > 200.0 and Save.read(_files.primary).get("coins") == purse, "offline wage paid and checkpointed")
	_saves.call(&"attach_world", world)
	_expect(_saves.call(&"_finish_write") and _state.get(&"coins") == purse and pile.count() == 1,
			"receipt and cargo cannot be applied twice")
	_saves.set(&"_next_save", 0)
	_saves.call(&"_process", 0.0)
	_expect(_saves.get(&"_task") >= 0 and _saves.get(&"_next_save") > Time.get_ticks_msec()
			and _saves.call(&"_finish_write"), "timed autosave resets deadline")
	_state.set(&"coins", 400.0)
	_saves.call(&"_notification", Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_expect(Save.read(_files.primary).get("coins") == 400.0, "window close waits for latest save")
	_saves.call(&"_notification", Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_saves.call(&"_process", 0.0)
	_expect(_saves.get(&"_task") >= 0, "focus loss schedules autosave")
	_expect(_saves.call(&"reset_save") and not _saves.call(&"save_now") and not _saves.call(&"has_save"),
			"reset waits for worker, deletes all generations and prevents resurrection")
	world.free()
	_files.write({"alive": PackedInt32Array([0])})
	_expect(not _saves.call(&"prepare_run") and _saves.get(&"_protected") and not _saves.call(&"save_now"),
			"unreadable save without backups is never overwritten")
	return true
