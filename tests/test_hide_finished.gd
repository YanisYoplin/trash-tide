extends SceneTree
## godot --headless --path . --script res://tests/test_hide_finished.gd
## The shop's "Hide finished" button: which cards go, which stay, and that
## the choice is remembered.

const TEST_FILE: String = "user://test_hide_finished.cfg"

var _failed: int = 0
var _checks: int = 0
var _state: Node
var _shop: Node
var _gear: ShopDef


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	# A broken script or scene must not leave a headless run hanging.
	create_timer(60.0, true, false, true).timeout.connect(func() -> void: quit(1))


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


## Is this upgrade's card on screen (on the tab that is open)?
func _shown(id: StringName) -> bool:
	for c: Object in _shop.get(&"_cards"):
		if (c.get(&"upgrade") as UpgradeDef).id == id:
			return (c.get(&"root") as Control).visible
	return false


func _tab(category: UpgradeDef.Category) -> void:
	_shop.call(&"show_tab", int(category))


func _grant_all(id: StringName) -> void:
	_state.call(&"grant", _gear.find(id), _gear.find(id).max_level)


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	if DisplayServer.get_name() != "headless" or settings.get(&"persist"):
		printerr("Run this isolated test with --headless.")
		quit(1)
		return
	_state = root.get_node(^"GameState")
	var world: Node = (load("res://scenes/World.tscn") as PackedScene).instantiate()
	root.add_child(world)
	world.call(&"start_playing")
	_gear = world.get(&"shop")
	_shop = world.get(&"shop_screen")
	for id: StringName in [&"scoop_net", &"bigger_pockets", &"trawler", &"shredder", &"steam_recycler"]:
		_grant_all(id)
	world.get(&"showcase").call(&"skip")
	settings.set(&"hide_finished", false)
	_shop.call(&"open")
	var button: Button = _shop.get(&"_finished_button")
	var all_done: Label = _shop.get(&"_all_done")

	_tab(UpgradeDef.Category.BOAT)
	_expect(_shown(&"trawler") and _shown(&"fishing_skiff"), "everything shows until you press the button")
	_expect(button.text.begins_with("Hide finished ("), "the button counts finished cards: %s" % button.text)
	button.pressed.emit()
	_expect(settings.get(&"hide_finished"), "the button changes the setting")
	_expect(not _shown(&"trawler"), "your own boat is hidden")
	_expect(not _shown(&"fishing_skiff"), "an older boat you can't buy is hidden")
	_expect(_shown(&"cleanup_barge") and _shown(&"bigger_sails"), "boats and upgrades still to buy stay")
	_expect(button.text.begins_with("Show finished ("), "the button now offers to show them: %s" % button.text)

	_tab(UpgradeDef.Category.RECYCLER)
	_expect(not _shown(&"shredder") and not _shown(&"steam_recycler"), "bought Recyclers are hidden")
	_expect(_shown(&"plasma_recycler"), "the next Recycler stays")

	_tab(UpgradeDef.Category.TOOLS)
	_expect(_shown(&"scoop_net"), "a tool you own stays, so you can still move it on the hotbar")

	_tab(UpgradeDef.Category.HOLD)
	_expect(not _shown(&"bigger_pockets") and all_done.visible, "an empty page says everything is done")
	button.pressed.emit()
	_expect(_shown(&"bigger_pockets") and not all_done.visible, "pressing again brings the cards back")

	# A card you max out while hiding stays until you change page.
	button.pressed.emit()
	_tab(UpgradeDef.Category.AUTOMATION)
	var belt: UpgradeDef = _gear.find(&"conveyor_belt")
	_state.call(&"add_coins", Progress.price(belt, 0, 1, _state.get(&"pace")))
	for c: Object in _shop.get(&"_cards"):
		if c.get(&"upgrade") == belt:
			_shop.call(&"_on_buy", c)
			break
	_expect(_state.get(&"progress").call(&"is_maxed", belt) and _shown(&"conveyor_belt"), "a card you just finished stays put")
	_tab(UpgradeDef.Category.TOOLS)
	_tab(UpgradeDef.Category.AUTOMATION)
	_expect(not _shown(&"conveyor_belt"), "it's gone the next time you open the page")

	# The choice is saved with the other settings.
	_expect(settings.call(&"save_to", TEST_FILE) == OK, "settings save")
	settings.set(&"hide_finished", false)
	_expect(settings.call(&"load_from", TEST_FILE) and settings.get(&"hide_finished"), "the choice is remembered")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	settings.set(&"hide_finished", false)
	print("Hide finished: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(1 if _failed > 0 else 0)
