extends SceneTree
## godot --headless --path . --script res://tests/test_combo_bonus.gd
## Receipts must explain real payments, never create them.

var _failed: bool = false
var _bonus: float = 0.0
var _receipts: int = 0


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		printerr("FAIL: ", message)


func _on_paid(coins: float) -> void:
	_bonus += coins
	_receipts += 1


func _run() -> void:
	quit(1) # An unexpected script error must fail, not hang the test.
	var state: Node = root.get_node(^"GameState")
	var bus: Node = root.get_node(^"EventBus")
	var feel := load("res://data/feel.tres") as FeelDef
	var balance := BalanceDef.new()
	balance.combo_step = 0.25
	state.call(&"reset_progress", balance, load("res://data/shop.tres"))
	var combo: Combo = state.get(&"combo")
	var progress: Progress = state.get(&"progress")
	var field := TrashField.new()
	field.types = [TrashType.new()]
	var model := RecyclerDef.new()
	model.process_speed = 2.0
	var late := LateGameDef.new()
	var machine: Node = load("res://scripts/entities/Recycler.gd").new()
	root.add_child(machine)
	machine.call(&"setup", model, feel, field.types, null, late)
	var tools: Node = load("res://scripts/systems/BigTools.gd").new()
	tools.set(&"field", field)
	tools.set(&"recycler", machine)
	var meter: Control = load("res://scripts/ui/widgets/ComboMeter.gd").new()
	root.add_child(meter)
	meter.call(&"setup", feel)
	bus.connect(&"combo_bonus_paid", _on_paid)

	# Grab at x1.25 and wait until the combo has ended before depositing.
	var first: float = combo.add(1.0)
	combo.tick(combo.window)
	machine.call(&"accept", 0, first)
	machine.call(&"accept", 0, 1.0)
	machine.call(&"_crunch", 1.0)
	meter.call(&"_process", 0.1)
	var label := meter.get(&"_bonus") as Label
	_check(_bonus == 0.25 and _receipts == 1 and state.get(&"coins") == 2.25,
			"only the grab-time bonus, not the plain piece, appears on the receipt")
	_check(label.text == "Combo: +0.25 gold" and label.modulate.a > 0.0 and meter.self_modulate.a == 0.0,
			"a delayed payout is readable without restarting the fuse")
	meter.call(&"_process", 10.0)
	_check(label.modulate.a == 0.0 and Economy.format_bonus(1234567.5) == "1,234,567.50",
			"receipt fades and large rewards aren't abbreviated")

	# x1.25 combo x3 CRIT x3 Coin Fountain. With no combo this would pay 9.
	var adds: Dictionary[StringName, float] = {Progress.BONUS_COIN_CHANCE: 1.0}
	progress.set_skill_mods(adds, {})
	bus.emit_signal(&"combo_changed", combo.add(1.0))
	bus.emit_signal(&"perk_triggered", &"crit", Vector3.ZERO)
	bus.emit_signal(&"trash_collected", Vector2i.ZERO, 0, 1)
	machine.call(&"accept", 0, 3.75)
	machine.call(&"_crunch", 0.5)
	meter.call(&"_process", 0.1)
	_check(_bonus == 2.5 and state.get(&"coins") == 13.5 and label.text == "Combo: +2.25 gold",
			"preserve the CRIT and the same lucky roll in the no-combo comparison")
	adds.clear()
	combo.reset()

	# Mix two manual hauls with chat and crew. Split the lane across a model
	# upgrade. Two hands pieces also go into the fast machine's second lump.
	var pair := PackedInt32Array([0, 0])
	tools.call(&"haul", pair, Vector3.ZERO, &"vacuum", 1.0) # pays 3, bonus 1
	tools.call(&"haul", pair, Vector3.ZERO, &"magnet", 1.0) # pays 4, bonus 2
	tools.call(&"haul", pair, Vector3.ZERO, &"chat", 0.0, 0.5) # pays 1
	tools.call(&"haul", pair, Vector3.ZERO, &"crew", 0.0, 1.0) # pays 2
	machine.call(&"_crunch", 2.0)
	_check(_receipts == 2 and state.get(&"coins") == 13.5, "no receipt before bulk payment")
	machine.call(&"_pay_lumps", late.payout_seconds)
	_check(_bonus == 4.0 and state.get(&"coins") == 18.5, "first half of the blended haul")
	model.value_multiplier = 2.0
	model.process_speed = late.lump_above_per_second + 1.0
	machine.call(&"accept", 0, 1.5)
	machine.call(&"accept", 0, 2.0)
	machine.call(&"_crunch", 1.0)
	machine.call(&"_pay_lumps", late.payout_seconds)
	machine.call(&"_pay_lumps", late.payout_seconds)
	_check(_bonus == 10.0 and _receipts == 4, "lumped hands and bulk bonuses at the new rate, once")
	_check(state.get(&"coins") == 35.5 and state.get(&"lifetime_coins") == 35.5
			and state.get(&"pieces_recycled") == 13, "unchanged purse, lifetime income and piece count")
	machine.call(&"accept_bulk", 1, 12.0)
	machine.call(&"_crunch", 1.0)
	machine.call(&"_pay_lumps", late.payout_seconds)
	_check(_receipts == 4 and state.get(&"coins") == 59.5, "no invented bonus for an unsplit save total")
	meter.call(&"_process", 0.1)
	_check(label.text == "Combo: +9.75 gold", "coalesce rapid payments without losing fractions")
	meter.free()
	tools.free()
	machine.free()
	if not _failed:
		print("PASS: combo receipts, delayed drops, lucky grabs, mixed hauls and lump payments.")
	quit(1 if _failed else 0)
