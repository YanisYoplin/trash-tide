extends SceneTree
## Exercise the same menu routes as a player, including settings rebuilds,
## a swapped gameplay mapping and a cursor click. No real saves or chat.

var _checks: int = 0
var _failed: int = 0
var _photos: String = ""


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)
	create_timer(55.0, true, false, true).timeout.connect(func() -> void: quit(1))


func _button(key: JoyButton, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = key
	event.pressed = down
	root.push_input(event)


func _tap(key: JoyButton) -> void:
	_button(key, true)
	_button(key, false)


func _tilt(value: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = JOY_AXIS_LEFT_Y
	motion.axis_value = value
	root.push_input(motion)


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		printerr("FAIL: ", message)


func _photo(label: String) -> void:
	if _photos.is_empty():
		return
	# Let the delayed rows of the captain's log appear before taking its picture.
	await create_timer(2.6 if label == "results" else 0.5, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	_check(img.save_png(_photos.path_join(label + ".png")) == OK, "save %s" % label)


func _run() -> void:
	var settings: Node = root.get_node(^"Settings")
	var state: Node = root.get_node(^"GameState")
	if settings.persist or settings.any_chat_on() or root.get_node(^"SaveSystem").enabled():
		printerr("Use a dev run without saves or chat.")
		quit(1)
		return
	if DisplayServer.get_name() != "headless":
		for arg: String in OS.get_cmdline_user_args():
			if arg.begins_with("--pad-photos="):
				_photos = arg.trim_prefix("--pad-photos=")
		if _photos.is_empty():
			quit(1)
			return
		settings.apply_preset(&"potato")
		Engine.max_fps = 60
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	var world: Node = main.get_node(^"World")
	world.view.capture_allowed = false
	var menu: Node = main._menu
	var pad: Node = main._pad
	if not _photos.is_empty():
		while main._splash != null:
			await process_frame
		settings.set_value(&"gameplay", &"pad_glyphs", 2)
		_tap(JOY_BUTTON_DPAD_UP)
		await create_timer(1.0).timeout
		await _photo("title")
		_tap(JOY_BUTTON_A)
		settings.set_value(&"gameplay", &"pad_glyphs", 0)
	await process_frame
	_tap(JOY_BUTTON_START)
	await process_frame
	_check(menu.is_open() and paused, "Start opens pause")
	var first: Control = root.gui_get_focus_owner()
	_check(first is CheckBox and first.has_focus(true), "first usable setting is highlighted")
	_tap(JOY_BUTTON_DPAD_UP)
	_check(root.gui_get_focus_owner() == menu._buttons.get_child(0), "up goes to Resume, not Quit")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(root.gui_get_focus_owner() == menu._buttons.get_child(1), "right selects Credits")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() == first, "return to settings from footer")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	await process_frame
	await process_frame
	_check(root.gui_get_focus_owner() is OptionButton, "focus survives rebuilding the whole page")
	for i: int in 4:
		_tap(JOY_BUTTON_RIGHT_SHOULDER)
	await process_frame
	_check(menu._tabs.current_tab == 4 and root.gui_get_focus_owner() is OptionButton, "bumpers switch pages and focus button style")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(settings.pad_glyphs == 2 and InputDefaults.hint(&"open_shop").contains("△"), "PlayStation triangle prompt")
	await _photo("controls")
	# A held stick repeats movement, never confirmation; let go to stop.
	_tilt(0.9)
	pad._repeat = 0.0
	pad._process(0.01)
	_tilt(0.0)
	_check(pad._direction < 0 and pad._rows._row == 2, "holding repeats and releasing stops")
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_UP)
	_tilt(0.82)
	_tilt(0.95)
	_tilt(0.0)
	var old_speed: float = settings.pad_cursor_speed
	var old_look: float = settings.pad_look_speed
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_check(is_equal_approx(settings.pad_cursor_speed, old_speed + 0.05) and settings.pad_look_speed == old_look,
			"one tilt steps one row and the speed setting applies independently")
	_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_DOWN)
	var inverted: bool = settings.pad_invert_y
	_tap(JOY_BUTTON_A)
	await process_frame
	await process_frame
	_check(settings.pad_invert_y != inverted and root.gui_get_focus_owner() is CheckBox, "toggle applies and focus survives a page rebuild")
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(pad._cursor.visible and root.gui_get_focus_owner() == null, "R3 switches to the cursor")
	await _photo("cursor")
	_tap(JOY_BUTTON_A)
	await process_frame
	await process_frame
	_check(InputDefaults.using_pad and settings.pad_invert_y == inverted, "cursor click toggles without switching to keyboard")
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(not pad._cursor.visible and root.gui_get_focus_owner() is CheckBox, "R3 returns to the row")
	for i: int in range(InputDefaults.PAD_REBINDABLE.find(&"open_shop") + 1):
		_tap(JOY_BUTTON_DPAD_DOWN)
	await process_frame
	var page := menu._tabs.get_current_tab_control() as ScrollContainer
	_check(root.gui_get_focus_owner() == menu._pad_rows[&"open_shop"] and page.scroll_vertical > 0,
			"scroll follows the selected binding")
	_tap(JOY_BUTTON_A)
	_check(menu.is_binding_pad(), "confirm starts capture without binding itself")
	await process_frame
	await _photo("capture")
	var selected: Control = menu._pad_rows[&"open_shop"]
	_check(page.get_global_rect().encloses(selected.get_global_rect()), "binding stays inside the scroll window")
	_tap(JOY_BUTTON_START)
	_check(menu.is_open() and not menu.is_binding_pad() and settings.pad_binds.is_empty(), "Options cancels capture without closing Settings")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_B)
	_check(menu.is_open() and InputDefaults.pad_button(&"open_shop") == JOY_BUTTON_B and InputDefaults.pad_button(&"toggle_view") == JOY_BUTTON_Y,
			"Circle can be assigned even though it normally closes the menu")
	_tap(JOY_BUTTON_B)
	_check(not paused and state.is_playing(), "Circle still goes back")
	var badges: Node = world.hud._shortcuts
	_check(badges.get_node(^"open_shop").accessibility_name == "Shop: ○" and badges.get_node(^"toggle_view").accessibility_name.ends_with("△"),
			"on-deck reminders follow the swap")
	await _photo("hud")
	_check(PadGlyphs.detect_family("DualSense Edge") == PadGlyphs.PLAYSTATION and PadGlyphs.detect_family("Wireless Controller", 0x054c) == PadGlyphs.PLAYSTATION, "recognize PS5 by name and USB ID")
	_check(PadGlyphs.detect_family("Switch Pro") == PadGlyphs.NINTENDO and PadGlyphs.detect_family("Xbox") == PadGlyphs.XBOX, "other controller families")
	_tap(JOY_BUTTON_B)
	await process_frame
	_check(world.shop_screen.is_open() and world.is_first_person(), "the rebound button opens the shop, not the camera")
	var shop: Node = world.shop_screen
	var p: Progress = state.progress
	var ring: Control = shop._pad_ring
	_tap(JOY_BUTTON_A)
	_check(not p.owns_tool(&"grabber_stick"), "unaffordable item can't be purchased")
	state.add_coins(1000000.0)
	shop._refresh_all()
	await _photo("shop")
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(15, 0)
	root.push_input(mouse)
	_check(not ring.visible and not InputDefaults.using_pad, "the mouse releases shop selection")
	_tap(JOY_BUTTON_A)
	_check(state.coins == 1000000.0 and ring.visible, "waking the shop with confirm never spends coins")
	await process_frame
	_check(ring.is_visible_in_tree() and ring.size.x > 0 and ring.size == shop._pad_target.size, "gold ring surrounds the selected price")
	_tap(JOY_BUTTON_A)
	var paid: float = state.coins
	_check(p.owns_tool(&"grabber_stick") and paid < 1000000.0 and shop._cards[0].equip_row.is_ancestor_of(shop._pad_target),
			"buying a tool moves focus to its own slot row")
	_tap(JOY_BUTTON_A)
	_check(state.coins == paid, "another confirm doesn't buy a neighboring tool")
	_tap(JOY_BUTTON_X)
	_check(shop._want == 10, "Square changes buy quantity")
	var hidden: bool = settings.hide_finished
	_tap(JOY_BUTTON_Y)
	_check(settings.hide_finished != hidden and world.is_first_person(), "Triangle toggles Hide finished, not the remapped camera")
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(world.shop_screen._tab == 1, "shoulder switches shop tabs")
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(pad._cursor.visible, "free cursor in the shop")
	var item: Control = shop._pad_target
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(not pad._cursor.visible and ring.visible and shop._pad_target == item, "cursor handoff stays on the same shop item")
	await process_frame
	await process_frame
	_tap(JOY_BUTTON_RIGHT_STICK)
	var pointer: Vector2 = pad._cursor.position
	_check(shop._foot.text.contains("□ amount"), "cursor hints include Square for quantity")
	_tap(JOY_BUTTON_X)
	_check(shop._want == Progress.BUY_MAX and shop._amount_buttons[2].button_pressed, "cursor cycles x10 to MAX")
	_tap(JOY_BUTTON_X)
	var single: String = shop._cards[0].price.text
	_check(shop._want == 1 and shop._amount_buttons[0].button_pressed, "cursor wraps MAX to x1")
	_tap(JOY_BUTTON_X)
	_check(shop._want == 10 and shop._amount_buttons[1].button_pressed and shop._cards[0].price.text != single,
			"cursor switches to x10 and reprices the card immediately")
	_check(state.coins == paid and pad._cursor.position == pointer and pad._cursor.visible and not ring.visible,
			"changing quantity leaves the wallet, cursor and selection mode alone")
	await _photo("shop_cursor")
	var upgrade: UpgradeDef = shop._cards[0].upgrade
	# Compare the exact bill, not the lower precision Vector2 shop preview.
	var price: float = Progress.price(upgrade, p.level(upgrade.id), 10, state.pace)
	_check(shop._cards[0].price.text == Economy.format_big(price), "the ten-level price matches the order")
	pad._cursor.move_by(shop._cards[0].buy.get_global_rect().get_center() - pointer)
	_button(JOY_BUTTON_A, true)
	_tap(JOY_BUTTON_X)
	_check(shop._want == 10, "a held click cannot change its own order")
	_button(JOY_BUTTON_A, false)
	_check(p.level(upgrade.id) == 10 and state.coins == paid - price, "one cursor click buys exactly ten levels at the displayed rate")
	_tap(JOY_BUTTON_Y)
	_check(settings.hide_finished == hidden and world.is_first_person() and shop._foot.text.contains("△ hide finished" if not hidden else "△ show finished"),
			"cursor filter updates its hint and ignores the gameplay remap")
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	_check(shop._tab == 0 and pad._cursor.visible and not ring.visible, "left bumper changes tabs under the cursor")
	_tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(shop._tab == 1 and shop._want == 10 and pad._cursor.visible and not ring.visible, "right bumper keeps quantity and cursor mode")
	_tap(JOY_BUTTON_RIGHT_STICK)
	_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_DPAD_UP)
	_check(shop._pad_target == shop._amount_buttons[1], "selection starts on the current amount in the header")
	_tap(JOY_BUTTON_RIGHT_STICK)
	settings.set_value(&"gameplay", &"pad_glyphs", PadGlyphs.XBOX)
	_tap(JOY_BUTTON_X)
	_check(shop._foot.text.contains("X amount") and shop._want == Progress.BUY_MAX and not ring.visible,
			"Xbox X cycles from the header without bringing back the focus ring")
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(ring.visible and shop._pad_target == shop._amount_buttons[2], "switching back selects the new amount")
	settings.set_value(&"gameplay", &"pad_glyphs", PadGlyphs.PLAYSTATION)
	_tap(JOY_BUTTON_RIGHT_STICK)
	_tap(JOY_BUTTON_B)
	_check(not pad._cursor.visible and state.is_playing(), "Back from the cursor closes only the shop")
	_tap(JOY_BUTTON_DPAD_UP)
	await process_frame
	_tap(JOY_BUTTON_DPAD_UP)
	_check(world.skill_screen.is_open(), "D-pad up navigates instead of closing the chart")
	await _photo("chart")
	var stop: SkillNodeDef = world.skill_screen._selected
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(pad._cursor.visible and world.skill_screen._tip_node == stop, "chart cursor starts over the highlighted stop")
	_tap(JOY_BUTTON_RIGHT_STICK)
	_tap(JOY_BUTTON_Y)
	_check(world.skill_screen._mastery.visible, "Mastery opens without changing the camera")
	await _photo("mastery")
	_tap(JOY_BUTTON_B)
	_check(state.is_playing() and world.is_first_person(), "Back from Mastery doesn't activate any gameplay mapping")
	var prices: Node = pad._prices
	prices.open(PackedStringArray(["tiktok"]))
	# After a screenshot we're between frames. process_frame fires before
	# GamepadInput._process, so allow one full frame to assign focus.
	await process_frame
	await process_frame
	var plus: Control = prices._rows[0].box.get_parent().get_child(prices._rows[0].box.get_index() + 1)
	_check(prices._reset.disabled and root.gui_get_focus_owner() == prices._done, "prices start on Done")
	for i: int in pad._rows._items.size():
		if root.gui_get_focus_owner() == plus:
			break
		_tap(JOY_BUTTON_DPAD_UP)
	_tap(JOY_BUTTON_A)
	_check(not prices._reset.disabled and root.gui_get_focus_owner() == plus, "editing a price keeps focus and enables Reset")
	for i: int in pad._rows._items.size():
		if root.gui_get_focus_owner() == prices._reset:
			break
		_tap(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() == prices._reset, "newly enabled price reset is reachable")
	_tap(JOY_BUTTON_A)
	_check(prices._reset.disabled and root.gui_get_focus_owner() == prices._done, "resetting returns to Done")
	_tap(JOY_BUTTON_B)
	await process_frame
	_tap(JOY_BUTTON_START)
	await process_frame
	for i: int in 4 + InputDefaults.PAD_REBINDABLE.size():
		_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_A)
	var keep := root.gui_get_focus_owner() as Button
	_check(keep != null and keep.text == "Keep mine", "reset starts on the safe choice")
	_tap(JOY_BUTTON_A)
	await process_frame
	await process_frame
	_check(InputDefaults.pad_button(&"open_shop") == JOY_BUTTON_B, "safe answer keeps remaps")
	_tap(JOY_BUTTON_A)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	await process_frame
	await process_frame
	_check(settings.pad_binds.is_empty() and settings.pad_glyphs == 2, "confirmed reset only changes gameplay buttons")
	_tap(JOY_BUTTON_B)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_CTRL
	key.pressed = true
	root.push_input(key)
	_check(not InputDefaults.using_pad and InputDefaults.hint(&"open_shop") == "Tab", "keyboard takes over")
	_check(badges.get_node(^"open_shop").accessibility_name == "Shop: Tab", "keyboard reminders replace controller ones")
	await _photo("keyboard")
	settings.rebind(&"open_shop", "key:%d" % KEY_J)
	_check(badges.get_node(^"open_shop").accessibility_name == "Shop: J", "keyboard rebinding updates the HUD immediately")
	world.skill_screen.open()
	state.add_eco_points(10)
	var before: int = state.eco_points
	_tap(JOY_BUTTON_A)
	_check(state.eco_points == before and world.skill_screen._pad_active, "a wake-up press shows the selection without buying")
	_tap(JOY_BUTTON_B)
	# Stage the results without marking a real ocean as clean.
	world.win.start()
	world.wildlife.stop_dance()
	await process_frame
	var results: Node = world.win.screen
	_check(results.can_choose() and root.gui_get_focus_owner() == results._book.stay, "results default to Keep Sailing")
	_tap(JOY_BUTTON_DPAD_LEFT)
	_check(root.gui_get_focus_owner() == results._book.credits, "results selection moves to Credits")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	await _photo("results")
	_tap(JOY_BUTTON_A)
	_check(state.is_playing() and not results.is_open(), "confirm Keep Sailing returns to play")
	# Stage a bigger hotbar and a hire without starting a boat cinematic.
	p.apply(p.shop.find(&"horizon"), 1)
	p.apply(p.shop.find(&"hire_crew"), 1)
	shop.show_tab(0)
	_tap(JOY_BUTTON_Y)
	await process_frame
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	_check(p.slot_of(&"grabber_stick") == 1 and p.active_slot == 1, "selecting another slot actually equips the tool")
	await _photo("slots")
	_tap(JOY_BUTTON_LEFT_SHOULDER)
	await process_frame
	_check(shop._roster.visible, "left shoulder wraps to Crew")
	for i: int in shop._cards.size():
		if shop._roster.is_ancestor_of(shop._pad_target):
			break
		_tap(JOY_BUTTON_DPAD_DOWN)
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	_check(CrewDef.equipment(p, 0).kind == &"stick", "crew can equip an owned tool")
	_tap(JOY_BUTTON_DPAD_RIGHT)
	_tap(JOY_BUTTON_A)
	_check(CrewDef.equipment(p, 0).kind == &"stick", "a locked crew tool cannot replace the selected tool")
	await _photo("crew")
	_tap(JOY_BUTTON_B)
	settings.rebind_pad(&"next_tool", JOY_BUTTON_RIGHT_STICK)
	_tap(JOY_BUTTON_RIGHT_STICK)
	_check(p.active_slot == 0 and not pad._cursor.visible, "remapped tool stepping skips empty slots, no menu cursor at sea")
	main.queue_free()
	await process_frame
	print("Controller menus: %d passed, %d failed" % [_checks - _failed, _failed])
	quit(int(_failed > 0))
