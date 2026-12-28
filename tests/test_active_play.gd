extends SceneTree
## Same starting patch, same ship, six seconds in each run. Do the rails
## still earn their keep while the captain hoses down the stern?

const STEP: float = 1.0 / 60.0
const TICKS: int = 360


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	quit(1)
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.persist or settings.any_chat_on():
		return
	var manual: Vector2 = _sample(true, false)
	var crew: Vector2 = _sample(false, true)
	var both: Vector2 = _sample(true, true)
	print("Six seconds (pieces, gold): hose ", manual, ", crew ", crew, ", together ", both)
	if manual.x <= 0 or crew.x <= 0 or both.x <= maxf(manual.x, crew.x) or both.y <= maxf(manual.y, crew.y):
		printerr("FAIL: combining active and automatic tools should win on both counts")
		return
	quit(0)


func _sample(manual: bool, automatic: bool) -> Vector2:
	var state: Node = root.get_node(^"GameState")
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.start_playing()
	var shop: ShopDef = world.shop
	state.grant(shop.find(&"horizon"), 1)
	world.showcase.skip()
	for id: StringName in [&"grabber_stick", &"scoop_net", &"magnet_pulse", &"vacuum_hose"]:
		state.grant(shop.find(id), 1)
	state.grant(shop.find(&"vacuum_power"), 12)
	state.equip_tool(shop.find(&"vacuum_hose").grants_tool, 0)
	if automatic:
		state.grant(shop.find(&"hire_crew"), 4)
	var player: Node = world.player_control
	var field: TrashField = world.field
	var start: int = field.removed
	var money: float = state.coins
	# Use the same rail position and sweep for both hose trials. No idle
	# frames between samples: only these tools and the Recycler run.
	player._apex = Vector2(4.5, 8.0)
	player._area_ok = true
	for i: int in TICKS:
		field.clear_dirty() # Simulate the renderer acknowledging last frame's catches.
		if manual:
			player._facing = Vector2.RIGHT.rotated(PI * float(i) / TICKS)
			player._suck(STEP)
		world.crew._physics_process(STEP)
		world.recycler._physics_process(STEP)
		state.combo.tick(STEP)
	# Finish paying only what was caught inside the sample window.
	for i: int in 600:
		world.recycler._physics_process(STEP)
	var result := Vector2(field.removed - start, state.coins - money)
	world.free()
	return result
