extends SceneTree
## Local checks for the shared queue readout. No chat connections or game world.
## godot --headless --path . --script res://tests/test_queue_status.gd

var _failed: bool = false


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		printerr("FAIL: ", message)
	else:
		print("PASS: ", message)


func _run() -> void:
	# Fail instead of hanging if a script error interrupts the checks.
	quit(1)
	var d := StreamDef.new()
	d.merge_at = 4
	var q := StreamQueue.new(d)
	_check(q.waiting_by_platform().is_empty(), "empty queue has no platform entries")
	q.push(ChatRules.make_event("twitch", "Ann", &"help", 1, "simulated", ""))
	q.push(ChatRules.make_event("twitch", "Ann", &"help", 1, "simulated", ""))
	q.push(ChatRules.make_event("twitch", "Bob", &"help", 1, "simulated", ""))
	q.push(ChatRules.make_event("tiktok", "Ann", &"help", 5, "simulated", ""))
	_check(q.waiting_by_platform() == {"twitch": 3, "tiktok": 1}, "separate requests from one viewer count separately before merging")
	q.push(ChatRules.make_event("twitch", "Ann", &"sabotage", 1, "simulated", ""))
	var before: Array = q.waiting.duplicate(true)
	_check(q.waiting_by_platform() == {"twitch": 2, "tiktok": 1} and q.waiting.size() == 2,
			"one shared help counts once per platform, plus a separate Twitch sabotage")
	_check(q.waiting == before and q.merges == 1, "reading counts leaves the queue and credits untouched")
	var sabotage_only := func(e: Dictionary) -> bool: return String(e["kind"]) == "sabotage"
	q.next(0.0, sabotage_only)
	_check(q.waiting_by_platform() == {"twitch": 1, "tiktok": 1}, "started events leave the counts even when earlier events wait")
	_check(q.sabotage_last_minute(59.9) == 1 and q.sabotage_last_minute(60.0) == 0,
			"sabotage counter expires during a pause without dispatching")
	for id: String in ["custom", "another", "sim"]:
		q.push(ChatRules.make_event(id, "Ann", &"help", 1, "simulated", ""))
	q.merge()
	_check(q.waiting_by_platform() == {"twitch": 1, "tiktok": 1, "sim": 1, "": 1},
			"repeated merges preserve all platforms and count Other once per event")
	quit(1 if _failed else 0)
