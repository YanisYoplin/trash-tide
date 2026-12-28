extends Node
## Developer helper: automatic screenshots + benchmark. Never active in normal
## play; Main only adds it when the game is launched with these flags:
##
##   godot --path . -- --capture=C:/some/folder --shots=20:-17,0:50:12 --bench=10
##
##   --capture=DIR      save shot_00.png, shot_01.png ... into DIR
##   --shots=...        comma-separated camera views:
##                        Y:P    first person: yaw degrees : pitch degrees
##                        Y:P:D  third-person overview: yaw : pitch : distance (m)
##   --bench=SECONDS    afterwards, run uncapped (VSync off) from the first view
##                      and print FPS stats
##   --bench-sailing    ...while sailing in circles in a cleared bay (wake, spray
##                      and trash rocking all running)
##   --preset=ID        force a quality preset (potato/low/medium/high/ultra)
##   --overlay          show the F1 overlay in the screenshots
##   --menu             open the Esc pause/settings menu before the screenshots
##   --prices=ID,ID     open the event price menu on these platforms (--first-time: as it pops up)
##   --menu-tab=N       ...on tab N (0 = Game, 1 = Display, 2 = Graphics, 3 = Audio, 4 = Controls, 5 = Stream)
##   --look-prompt      keep the "Click to look around" note in the screenshots
##   --cheats           show the F3 cheat panel in the screenshots
##   --tweak=FIELD:VAL  change one field of the active quality preset (e.g. msaa:0)
##   --autoplay         play a scripted look -> grab -> carry -> drop -> coins
##                      sequence and save auto_00.png ... (needs --capture)
##   --record=FILE.wav  record what the speakers get during the run (SoundShow)
##   --sound-show=DIR   play and record the satisfying sounds, one .wav each
##                      (--show-only=1,3_eating_4 = just those moments)
##   --third-person     run --autoplay with the camera behind the boat instead
##   --sail             clear a lane, sail down it (first person, then V to the
##                      camera behind), turn, bump the end, show a flapping sail;
##                      saves sail_00.png ... and prints what happened
##   --coins=N          start with N coins (Phase 3)
##   --buy=ID[:LV],...  get shop upgrades for free first (e.g. scoop_net,conveyor_belt,
##                      bigger_pockets:5); tools land on the hotbar, boats swap in
##                      (the NEW BOAT! show is skipped)
##   --shop             open the shop before the screenshots (--shop-tab=N: 0 = Tools
##                      ... 4 = Automation, 5 = Crew, 6 = Ocean+, 7 = Fleet)
##   --fleet-demo       Ocean 10 with all six support ships at sea
##   --fleet-map        unfold the big chart so the patrol routes are visible
##   --showcase         play the NEW BOAT! show for the next boat and save show_00.png ...
##   --tools            use every owned tool for real, first person (net, magnet, crane,
##                      vacuum...), then let the conveyor work; saves tool_NN_*.png and
##                      prints what each one took (combine with --buy=...)
##   --eco=N            start with N Eco Points (Phase 4)
##   --skills=all|ID,.. get sea-chart stops for free first
##   --clean=PCT        clean the PCT% of the trash nearest the boat first
##   --skill-tree       open the sea chart before the screenshots (--mastery for its second page)
##   --queue-demo       with --chat-panel: mix two simulator floods into the waiting line
##   --chat-trio        two whales and a Trashnado starting together (F2 Trio)
##   --team-room        gifts, likes and follows from 165 simulated TikTok viewers, no chat messages
##   --crew-photos      after --buy=...: full ship and each hired sailor at their station
##   --milestone=N      play milestone number N (0 = 0.1%) and save milestone_NN.png
##   --wildlife         clean a big bay, bring every animal, photograph each one
##   --deckhand         photograph the Deckhand doing every move
##   --perks            set off the sea chart's tricks one by one and photograph them
##   --late             Boats 4-10, Recyclers, drones, whirlpool, laser, booms,
##                      Sonar, map, light pillars; saves late_*.png
##   --walk             Phase 5.5: tiller, walking, rail reach, overboard, stairs,
##                      Cruise Control, Trash Seeker; saves walk_*.png
##   --navigation       corner by day/night, both maps, then F to watch Trash Seeker
##                      turn and sweep (use --buy=ocean_ark,sweeper_booms,autopilot:2)
##   --plough           sail straight into thick trash and watch the hull shove it
##   --bench-plough     run --bench while ploughing straight ahead
##   --charges          watch the Depth Charge Racks (buy depth_charges + a Trawler+)
##   --win-dance        play the 100% show and the animals' dance; saves dance_*.png
##   --rough=X          every wave X times taller (deck-water checks)
##   --crane-reach      send a deck crane near, middle and as far as it reaches and
##                      photograph its arm each time (buy a Trawler + claw_crane)
##   --earn-test        uses every tool for real on the slowest Recycler and
##                      checks that each one pays (pieces, coins, how soon)
##   --busy             the late game at full tilt from the deck (booms, drones,
##                      charges, cranes, the vacuum); saves busy_*.png every 2 s
## The game quits by itself when done. Dev runs never grab the mouse.

const WARMUP_FRAMES: int = 150
const SETTLE_FRAMES: int = 40
## --busy: shots, seconds between them, sail setting, how far to look for trash (m).
const BUSY_SHOTS: int = 8
const BUSY_GAP: float = 2.0
const BUSY_THROTTLE: float = 0.4
const BUSY_VACUUM_RANGE: float = 9.0

var _out_dir: String = ""
## x = yaw, y = pitch, z = distance (negative = a first-person view).
var _shots: Array[Vector3] = []
var _bench_seconds: float = 0.0
var _show_overlay: bool = false
var _show_menu: bool = false
var _menu_tab: int = 0
## --menu-scroll=PX: scrolls the open settings page down (long pages).
var _menu_scroll: int = 0
## --chats-on: switches every chat on (Twitch without a channel and Social
## Stream without a session ID, so nothing connects outside this computer).
var _chats_on: bool = false
## --record=FILE.wav and --sound-show=FOLDER: see SoundShow.
var _record: String = ""
var _sound_show: String = ""
var _sounds: SoundShow
var _look_prompt: bool = false
var _autoplay: bool = false
var _third_person: bool = false
var _sail: bool = false
var _bench_sailing: bool = false
## --bench-plough: the bench sails straight ahead into the trash, shoving it.
var _bench_plough: bool = false
var _show_cheats: bool = false
var _coins: float = 0.0
var _buys: PackedStringArray = []
var _show_shop: bool = false
var _shop_tab: int = 0
var _showcase: bool = false
var _tools: bool = false
var _eco: int = 0
var _skills: PackedStringArray = []
var _clean: float = 0.0
var _show_chart: bool = false
var _milestone: int = -1
var _wildlife: bool = false
var _deckhand: bool = false
var _perks: bool = false
var _crane_reach: bool = false
var _busy: bool = false
var _earn_test: bool = false
## --earn-test: coins paid since the tool was used, and when the first came (ms).
var _earned: float = 0.0
var _first_pay: int = -1
var _late: bool = false
## --walk: walk the deck for real (keys), jump, fall overboard, Autopilot.
## --plough: sail the current boat straight into the trash and watch it shove.
var _plough: bool = false
## --charges: watch the Depth Charge Racks work (buy them with --buy).
var _charges: bool = false
var _win_dance: bool = false
var _fx: bool = false
## --splash (Phase 6): photograph the boot splash and time the shader warm-up.
var _splash: bool = false
## --list-draws: prints every visible 3D object (for hunting extra draw calls).
var _list_draws: bool = false
var _walk: bool = false
var _navigation: bool = false
## --rough=X: every wave X times taller (checks water against low decks).
var _rough: float = 1.0
## --time=X (Phase 6): hold the time of day (0 = sunrise, 0.62 = sunset, 0.8 = night).
## Without it, dev runs hold noon so screenshots stay comparable.
var _time_of_day: float = -1.0
var _auto_index: int = 0
var _world: World
## Phase 8 flags.
var _stream_events: bool = false
var _only_events: PackedStringArray = []
var _chaos_seconds: float = 0.0
var _chaos_rate: float = 0.0
var _streamer_mode: bool = false
var _webcam: int = -1
var _chat_panel: bool = false
## --sim-platform=ID|mixed: pretend chat events come from this platform.
var _sim_platform: String = ""
## --fake-chats: connects Twitch-free fake chats (local test servers for
## TikTok, Social Stream Ninja and Streamer.bot) and sends a few events.
var _fake_chats: bool = false
## --save-test (Phase 9): see DevShip.
var _save_test: bool = false
var _title: bool = false
var _ending: bool = false
var _credits: bool = false
var _settings_run: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	_run.call_deferred()


func _parse_args() -> void:
	# Never let a dev run change the player's saved settings.
	Settings.persist = false
	var tweaks: PackedStringArray = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_out_dir = arg.trim_prefix("--capture=")
		elif arg.begins_with("--shots="):
			for part: String in arg.trim_prefix("--shots=").split(","):
				var v: PackedStringArray = part.split(":")
				if v.size() == 3:
					_shots.append(Vector3(v[0].to_float(), v[1].to_float(), v[2].to_float()))
				elif v.size() == 2:
					_shots.append(Vector3(v[0].to_float(), v[1].to_float(), -1.0))
		elif arg.begins_with("--bench="):
			_bench_seconds = arg.trim_prefix("--bench=").to_float()
		elif arg.begins_with("--preset="):
			Settings.apply_preset(StringName(arg.trim_prefix("--preset=")))
		elif arg == "--overlay":
			_show_overlay = true
		elif arg == "--menu":
			_show_menu = true
		elif arg.begins_with("--menu-tab="):
			_show_menu = true
			_menu_tab = arg.trim_prefix("--menu-tab=").to_int()
		elif arg.begins_with("--menu-scroll="):
			_menu_scroll = arg.trim_prefix("--menu-scroll=").to_int()
		elif arg == "--chats-on":
			_chats_on = true
		elif arg.begins_with("--record="):
			_record = arg.trim_prefix("--record=")
		elif arg.begins_with("--sound-show="):
			_sound_show = arg.trim_prefix("--sound-show=")
		elif arg == "--look-prompt":
			_look_prompt = true
		elif arg == "--autoplay":
			_autoplay = true
		elif arg == "--third-person":
			_third_person = true
		elif arg == "--sail":
			_sail = true
		elif arg == "--bench-sailing":
			_bench_sailing = true
		elif arg == "--bench-plough":
			_bench_plough = true
		elif arg == "--cheats":
			_show_cheats = true
		elif arg.begins_with("--coins="):
			_coins = arg.trim_prefix("--coins=").to_float()
		elif arg.begins_with("--buy="):
			_buys = arg.trim_prefix("--buy=").split(",", false)
		elif arg == "--shop":
			_show_shop = true
		elif arg.begins_with("--shop-tab="):
			_show_shop = true
			_shop_tab = arg.trim_prefix("--shop-tab=").to_int()
		elif arg == "--showcase":
			_showcase = true
		elif arg == "--tools":
			_tools = true
		elif arg.begins_with("--eco="):
			_eco = arg.trim_prefix("--eco=").to_int()
		elif arg.begins_with("--skills="):
			_skills = arg.trim_prefix("--skills=").split(",", false)
		elif arg.begins_with("--clean="):
			_clean = arg.trim_prefix("--clean=").to_float()
		elif arg == "--skill-tree":
			_show_chart = true
		elif arg.begins_with("--milestone="):
			_milestone = arg.trim_prefix("--milestone=").to_int()
		elif arg == "--wildlife":
			_wildlife = true
		elif arg == "--deckhand":
			_deckhand = true
		elif arg == "--perks":
			_perks = true
		elif arg == "--crane-reach":
			_crane_reach = true
		elif arg == "--earn-test":
			_earn_test = true
		elif arg == "--busy":
			_busy = true
		elif arg == "--late":
			_late = true
		elif arg == "--walk":
			_walk = true
		elif arg == "--navigation":
			_navigation = true
		elif arg == "--plough":
			_plough = true
		elif arg == "--charges":
			_charges = true
		elif arg == "--win-dance":
			_win_dance = true
		elif arg == "--splash":
			_splash = true
		elif arg == "--list-draws":
			_list_draws = true
		elif arg == "--fx":
			_fx = true
		elif arg.begins_with("--time="):
			_time_of_day = clampf(arg.trim_prefix("--time=").to_float(), 0.0, 1.0)
		elif arg.begins_with("--rough="):
			_rough = maxf(arg.trim_prefix("--rough=").to_float(), 0.0)
		elif arg == "--stream-events":
			_stream_events = true
		elif arg.begins_with("--only-events="):
			_only_events = arg.trim_prefix("--only-events=").split(",", false)
		elif arg.begins_with("--chaos="):
			_chaos_seconds = maxf(arg.trim_prefix("--chaos=").to_float(), 1.0)
		elif arg.begins_with("--chaos-rate="):
			_chaos_rate = arg.trim_prefix("--chaos-rate=").to_float()
		elif arg == "--streamer-mode":
			_streamer_mode = true
		elif arg.begins_with("--webcam="):
			_webcam = clampi(arg.trim_prefix("--webcam=").to_int(), 0, 4)
		elif arg.begins_with("--chat-panel"):
			_chat_panel = true
		elif arg.begins_with("--sim-platform="):
			_sim_platform = arg.trim_prefix("--sim-platform=")
		elif arg == "--fake-chats":
			_fake_chats = true
		elif arg == "--save-test":
			_save_test = true
		elif arg == "--title":
			_title = true
		elif arg == "--ending":
			_ending = true
		elif arg == "--credits":
			_credits = true
		elif arg == "--settings":
			_settings_run = true
		elif arg.begins_with("--tweak="):
			tweaks.append(arg.trim_prefix("--tweak="))
	if _navigation:
		_chats_on = false # Keep the navigation test offline (see Settings).
	_apply_tweaks(tweaks)


## Applies --tweak=field:value overrides to the active preset (in memory only).
func _apply_tweaks(tweaks: PackedStringArray) -> void:
	if tweaks.is_empty():
		return
	var preset: QualityPreset = Settings.get_active_preset()
	for t: String in tweaks:
		var kv: PackedStringArray = t.split(":")
		if kv.size() != 2 or not (kv[0] in preset):
			push_warning("[DevCapture] unknown tweak %s" % t)
			continue
		var old: Variant = preset.get(kv[0])
		var value: Variant = kv[1]
		if old is bool:
			value = kv[1] == "true"
		elif old is int:
			value = kv[1].to_int()
		elif old is float:
			value = kv[1].to_float()
		preset.set(kv[0], value)
		print("[DevCapture] tweak %s = %s" % [kv[0], value])
	Settings.apply_preset(Settings.preset_id)


func _run() -> void:
	_world = get_tree().root.find_child("World", true, false) as World
	if _world == null:
		push_warning("[DevCapture] no World found.")
		get_tree().quit()
		return
	_world.view.capture_allowed = false
	# Boot and showcase shots can be taken before the regular photo loop.
	if _out_dir != "":
		DirAccess.make_dir_recursive_absolute(_out_dir)
	if _save_test:
		await _run_save_test()
		return
	if _list_draws:
		await _seconds(1.0)
		_print_draws(_world, "")
	if _splash and _out_dir != "":
		await _run_splash()
	_world.day_cycle.hold_at = _time_of_day if _time_of_day >= 0.0 else DayCycle.NOON
	_world.day_cycle.repaint()
	if not is_equal_approx(_rough, 1.0):
		# In memory only: the wave list is shared, but dev runs never save it.
		for w: WaveDef in _world.ocean_def.waves:
			if w != null:
				w.amplitude *= _rough
		WaveMath.configure(_world.ocean_def)
	_world.hud.look_prompt_enabled = _look_prompt
	_world.hud.set_first_person(true)
	if _show_cheats:
		var cheats := get_tree().root.find_child("CheatPanel", true, false) as CanvasLayer
		if cheats != null:
			cheats.visible = true
	if OS.get_cmdline_user_args().has("--fleet-map"):
		_world.minimap.toggle()
	if _show_overlay:
		var overlay := get_tree().root.find_child("DebugOverlay", true, false) as CanvasLayer
		if overlay != null:
			overlay.visible = true
	if _streamer_mode:
		Settings.set_value(&"stream", &"streamer_mode", true)
	if _webcam >= 0:
		Settings.set_value(&"stream", &"webcam_corner", _webcam)
	if _chat_panel:
		_world.stream_panel.visible = true
	if not _sim_platform.is_empty() and _world.stream != null:
		_world.stream_panel.select_platform(_sim_platform)
	await _frames(WARMUP_FRAMES)
	await _apply_buys()
	_grant_coins()
	if _eco > 0:
		GameState.add_eco_points(_eco)
	for n: SkillNodeDef in GameState.skills.def.nodes:
		if _skills.has("all") or _skills.has(String(n.id)):
			GameState.grant_skill(n)
	if _clean > 0.0:
		await _clean_to(_clean)
	if _show_chart or OS.get_cmdline_user_args().has("--mastery"):
		_world.skill_screen.open()
		if OS.get_cmdline_user_args().has("--mastery"):
			_world.skill_screen._show_page(true)
	if OS.get_cmdline_user_args().has("--team-room"):
		Settings.set_value(&"stream", &"team_tides", true)
		_world.stream.simulator.team_room()
		await _seconds(0.8)
		print("[DevCapture] Simulated TikTok room: %d gifts, %d live acts, %d waiting" % [
				_world.stream.received, _world.chat_events.running(), _world.stream.queue.waiting.size()])
	if OS.get_cmdline_user_args().has("--chat-trio"):
		_world.stream_panel._trio()
	if _chat_panel and OS.get_cmdline_user_args().has("--queue-demo"):
		_world.stream_panel._flood(&"help")
		_world.stream_panel._flood(&"sabotage")
	if _showcase and _out_dir != "":
		await _run_showcase()
	if _show_shop:
		_world.shop_screen.show_tab(_shop_tab)
		_world.shop_screen.open()
	if _chats_on:
		Settings.set_value(&"stream", &"twitch_channel", "")
		Settings.set_value(&"stream", &"social_session", "")
		for key: StringName in [&"twitch_on", &"tiktok_on", &"social_on", &"streamerbot_on", &"custom_on"]:
			Settings.set_value(&"stream", key, true)
	if _show_menu:
		var menu: Node = get_tree().root.find_child("SettingsMenu", true, false)
		if menu != null and menu.has_method(&"open"):
			menu.call(&"open")
			var found: Array[Node] = menu.find_children("*", "TabContainer", true, false)
			if not found.is_empty():
				var tabs := found[0] as TabContainer
				tabs.current_tab = clampi(_menu_tab, 0, tabs.get_tab_count() - 1)
				if _menu_scroll > 0:
					await _frames(3)
					var page: Control = tabs.get_current_tab_control()
					var scroll := page as ScrollContainer
					if scroll == null:
						var inner: Array[Node] = page.find_children("*", "ScrollContainer", true, false)
						scroll = inner[0] as ScrollContainer if not inner.is_empty() else null
					if scroll != null:
						scroll.scroll_vertical = _menu_scroll
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--prices="):
			var price_menu := get_tree().get_first_node_in_group(&"price_menu") as PriceMenu
			price_menu.open(arg.trim_prefix("--prices=").split(",", false), OS.get_cmdline_user_args().has("--first-time"))
	if (_title or _ending or _credits or _settings_run) and _out_dir != "":
		var ship := DevShip.new()
		ship.world = _world
		ship.out_dir = _out_dir
		add_child(ship)
		if _credits:
			await ship.credits_shots()
		if _ending:
			await ship.ending_shots()
		if _settings_run:
			await ship.settings_shots()
		if _title:
			await ship.title_shots()
		get_tree().quit()
		return
	if _shots.is_empty() and (not _navigation or _bench_seconds > 0.0):
		var d: FirstPersonDef = _world.first_person_def
		_shots.append(Vector3(d.yaw_default, d.pitch_default, -1.0))
	if _out_dir != "":
		for i: int in _shots.size():
			_view(_shots[i])
			await _frames(SETTLE_FRAMES)
			_save("shot_%02d.png" % i)
	if _out_dir != "" and OS.get_cmdline_user_args().has("--team-room") and _bench_seconds <= 0.0 and not _chat_panel:
		# Photograph an actual result, not just the opening cards.
		await _seconds(5.0)
		_save("team_result.png")
	if _out_dir != "" and OS.get_cmdline_user_args().has("--crew-photos"):
		await _run_crew_photos()
	if _record != "" or _sound_show != "":
		while not AudioBus.is_ready():
			await get_tree().process_frame
		_sounds = SoundShow.new()
		add_child(_sounds)
		_sounds.setup(_world, _record)
		if _sound_show != "":
			await _sounds.run(_sound_show)
	if _autoplay and _out_dir != "":
		if _third_person:
			await _run_autoplay_overview()
		else:
			await _run_autoplay()
	if _tools and _out_dir != "":
		await _run_tools()
	if _milestone >= 0 and _out_dir != "":
		await _run_milestone()
	if _wildlife and _out_dir != "":
		await _run_wildlife()
	if _deckhand and _out_dir != "":
		await _run_deckhand()
	if _perks and _out_dir != "":
		await _run_perks()
	if _crane_reach and _out_dir != "":
		await _run_crane_reach()
	if _earn_test:
		await _run_earn_test()
	if _busy and _out_dir != "":
		await _run_busy()
	if _late and _out_dir != "":
		await _run_late()
	if _walk and _out_dir != "":
		await _run_walk()
	if _navigation and _out_dir != "":
		await _run_navigation()
	if _plough and _out_dir != "":
		await _run_plough()
	if _charges and _out_dir != "":
		await _run_charges()
	if _win_dance and _out_dir != "":
		await _run_win_dance()
	if _fx and _out_dir != "":
		await _run_fx()
	if _sail and _out_dir != "":
		await _run_sail()
	if _fake_chats and _out_dir != "":
		await _run_fake_chats()
	if _stream_events and _out_dir != "":
		await _run_stream_events()
	if _chaos_seconds > 0.0 and _out_dir != "":
		await _run_chaos()
	if _bench_seconds > 0.0:
		_view(_shots[0])
		if _bench_plough:
			var pb: Boat = _world.player_control.boat
			pb.read_input = false
			pb.throttle = 1.0
		elif _bench_sailing:
			_start_circling()
		elif _navigation:
			# Benchmark the real pilot, not a parked boat after the photo run.
			_world.walker.take_tiller(true)
			_world.walker.toggle_tiller()
		await _bench()
	if _sounds != null:
		_sounds.finish()
	if GameState.fleet.count() > 0:
		print("[DevCapture] Fleet pieces by ship: ", _world.fleet.landed)
	print("[DevCapture] sounds played: ", AudioBus.played_summary())
	get_tree().quit()


## --save-test: DevShip round-trips a scratch save without enabling autosaves.
func _run_save_test() -> void:
	await _frames(20)
	await _apply_buys()
	_grant_coins()
	for n: SkillNodeDef in GameState.skills.def.nodes:
		if _skills.has("all") or _skills.has(String(n.id)):
			GameState.grant_skill(n)
	await _clean_to(maxf(_clean, 2.0))
	var ship := DevShip.new()
	ship.world = _world
	add_child(ship)
	var passed: bool = await ship.save_test()
	get_tree().quit(0 if passed else 1)


## --coins grants spending money, not lifetime earnings or live income.
func _grant_coins() -> void:
	if _coins > 0.0:
		GameState.coins += _coins
		EventBus.coins_changed.emit(GameState.coins, _coins)


## --buy: free upgrades. Boats swap straight in (no show) so screenshots are calm.
func _apply_buys() -> void:
	for item: String in _buys:
		var bits: PackedStringArray = item.split(":")
		var u: UpgradeDef = _world.shop.find(StringName(bits[0]))
		if u == null:
			push_warning("[DevCapture] no upgrade '%s'" % bits[0])
			continue
		GameState.grant(u, bits[1].to_int() if bits.size() > 1 else 1)
		if u.grants_boat != null:
			await _frames(2)
			_world.showcase.skip()
	await _frames(SETTLE_FRAMES)
	# A bigger hull clears the trash under it, which can pass the first
	# milestone: skip its banner so it doesn't cover the screenshots.
	if not _buys.is_empty() and _milestone < 0:
		_world.milestone_show.skip_all()


## --tools: every tool you own, used for real through the same buttons a player
## presses (first person), then the conveyor gets a few seconds to work.
func _run_tools() -> void:
	var w: World = _world
	var shown: int = 0
	_view(Vector3(w.first_person_def.yaw_default, w.first_person_def.pitch_default, -1.0))
	for t: ToolDef in GameState.progress.owned_tools.duplicate():
		if t.kind == &"hands" or t.passive:
			continue # (drones and booms work on their own: see --late)
		GameState.equip_tool(t, 0)
		await _seconds(0.9)
		var used := CleanupTool.create(t, GameState.progress)
		# (The vacuum has no arm reach: it sucks from a cone in front of the nozzle.)
		var reach: float = maxf(used.reach(), used.area_radius() * 0.6)
		var target: Vector2i = _nearest_piece(reach * 0.8, 0.0)
		if t.metal_only:
			target = _nearest_metal(reach * 0.8)
		if target.x < 0:
			print("[DevCapture] tools: %s: nothing in reach" % t.display_name)
			continue
		await _look_at_piece(target)
		var removed: int = w.field.removed
		var hold_before: int = GameState.hold.size()
		_save("tool_%02d_%s_aim.png" % [shown, t.id])
		if t.hold_to_use:
			var press := InputEventAction.new()
			press.action = &"grab"
			press.pressed = true
			Input.parse_input_event(press)
			await _seconds(0.6)
			_save("tool_%02d_%s_use.png" % [shown, t.id])
			await _seconds(0.9)
			var release := InputEventAction.new()
			release.action = &"grab"
			release.pressed = false
			Input.parse_input_event(release)
		else:
			await _tap(&"grab")
			await _seconds(t.strike_time * 0.8)
			_save("tool_%02d_%s_use.png" % [shown, t.id])
			await _seconds(t.strike_time * 0.4 + t.recover_time * 0.6)
			_save("tool_%02d_%s_after.png" % [shown, t.id])
			await _seconds(t.recover_time * 0.6)
		print("[DevCapture] tools: %s took %d pieces (hold %d -> %d, combo x%.1f)" % [
				t.display_name, w.field.removed - removed, hold_before, GameState.hold.size(),
				GameState.combo.multiplier()])
		shown += 1
	# The conveyor carries the deck pile into the Recycler by itself.
	var held: int = GameState.hold.size()
	var coins: float = GameState.coins
	await _seconds(3.0)
	_save("tool_%02d_conveyor.png" % shown)
	print("[DevCapture] tools: conveyor: hold %d -> %d in 3 s, coins %.0f -> %.0f" % [
			held, GameState.hold.size(), coins, GameState.coins])


## --busy: the late game at full tilt, seen from the deck. The boat cruises
## (booms plough), drones, depth charges and cranes all work, and you hose the
## nearest trash with the vacuum (if you own one). Every BUSY_GAP seconds it
## saves busy_NN.png, turning between the Recycler (coins popping out) and the
## trash, to check how calm the screen stays. Prints pieces and coins per second.
func _run_busy() -> void:
	var w: World = _world
	var boat: Boat = w.player_control.boat
	_view(Vector3(w.first_person_def.yaw_default, w.first_person_def.pitch_default, -1.0))
	boat.read_input = false
	boat.throttle = BUSY_THROTTLE
	var vac: ToolDef = GameState.progress.tool_of_kind(&"vacuum")
	if vac != null:
		GameState.equip_tool(vac, 0)
	await _seconds(1.0)
	var removed0: int = w.field.removed
	var coins0: float = GameState.coins
	var started: int = Time.get_ticks_msec()
	var holding: bool = false
	for shot: int in BUSY_SHOTS:
		# Even shots: look at the Recycler. Odd shots: hose the nearest trash.
		var want_vacuum: bool = shot % 2 == 1 and vac != null
		var target: Vector2i = _nearest_piece(BUSY_VACUUM_RANGE, 0.0) if want_vacuum else Vector2i(-1, -1)
		if target.x >= 0:
			await _look_at_piece(target)
			if not holding:
				_grab_button(true)
				holding = true
		else:
			if holding:
				_grab_button(false)
				holding = false
			w.view.look_at_point(w.recycler.hopper_world_position())
		while float(Time.get_ticks_msec() - started) / 1000.0 < BUSY_GAP * float(shot + 1):
			await get_tree().process_frame
		_save("busy_%02d.png" % shot)
	if holding:
		_grab_button(false)
	boat.throttle = 0.0
	var secs: float = float(Time.get_ticks_msec() - started) / 1000.0
	print("[DevCapture] busy: %.0f pieces/s, %s coins/s over %.0f s (%.2f%% clean)" % [
			float(w.field.removed - removed0) / secs, Economy.format_big((GameState.coins - coins0) / secs),
			secs, w.field.percent_cleaned()])


## --earn-test: does every tool really make money? Uses each one for real on
## the slowest Recycler (the Rusty Compactor) and prints the pieces it took,
## the coins they paid and how soon. Every piece taken must be paid.
func _run_earn_test() -> void:
	var w: World = _world
	var boat: Boat = w.player_control.boat
	boat.read_input = false
	EventBus.piece_recycled.connect(func(_t: int, coins: float, _w: Vector3, _c: float) -> void: _note_pay(coins))
	EventBus.bulk_recycled.connect(func(_p: int, coins: float, _w: Vector3) -> void: _note_pay(coins))
	var good: int = 0
	var plan: Array[StringName] = [&"hands", &"grabber_stick", &"scoop_net", &"claw_crane", &"magnet_pulse",
			&"vacuum_hose", &"whirlpool_generator", &"orbital_laser", &"depth_charges", &"cleaner_drones",
			&"sweeper_booms"]
	for id: StringName in plan:
		# The first three work from the dinghy; the rest get the boat they need.
		if id == &"claw_crane":
			await _grant_quietly(&"trawler")
		elif id == &"whirlpool_generator":
			await _grant_quietly(&"mothership")
		if id != &"hands":
			await _grant_quietly(id)
		w.milestone_show.skip_all()
		w.set_first_person(true)
		await _seconds(0.8)
		var removed: int = w.field.removed
		var paid: int = GameState.pieces_recycled
		_earned = 0.0
		_first_pay = -1
		var started: int = Time.get_ticks_msec()
		var gear: Node = null
		if id == &"depth_charges":
			gear = w.charges
		elif id == &"cleaner_drones":
			gear = w.drones
		elif id == &"sweeper_booms":
			gear = w.booms
		if gear != null:
			boat.throttle = 0.6 if id == &"sweeper_booms" else 0.0
			await _seconds(7.0)
			boat.throttle = 0.0
			gear.process_mode = Node.PROCESS_MODE_DISABLED
		else:
			await _earn_with_hand_tool(id)
		# Everything it took has to come out as coins (flights land first).
		while GameState.pieces_recycled - paid < w.field.removed - removed and Time.get_ticks_msec() - started < 20000:
			await get_tree().process_frame
		var secs: float = float(Time.get_ticks_msec() - started) / 1000.0
		await _seconds(0.5)
		var took: int = w.field.removed - removed
		var ok: bool = took > 0 and GameState.pieces_recycled - paid == took and _earned > 0.0
		good += 1 if ok else 0
		print("[Earn test] %s %-20s took %5d, paid %5d, +%s coins, first after %.1f s, all after %.1f s" % [
				"ok   " if ok else "WRONG", id, took, GameState.pieces_recycled - paid, Economy.format_big(_earned),
				float(_first_pay - started) / 1000.0, secs])
	print("[Earn test] %d of %d tools earn money" % [good, plan.size()])


func _note_pay(coins: float) -> void:
	_earned += coins
	if _first_pay < 0:
		_first_pay = Time.get_ticks_msec()


## One use of a tool you aim yourself; hands, stick and net also carry their
## catch to the Recycler.
func _earn_with_hand_tool(id: StringName) -> void:
	var t: ToolDef = null
	for owned: ToolDef in GameState.progress.owned_tools:
		if owned.id == id or (id == &"hands" and owned.kind == &"hands"):
			t = owned
	GameState.equip_tool(t, 0)
	await _seconds(0.9)
	var used := CleanupTool.create(t, GameState.progress)
	var big: bool = t.kind == &"whirlpool" or t.kind == &"laser"
	var reach: float = maxf(used.reach(), used.area_radius() * 0.6) * 0.8
	var target: Vector2i = _nearest_piece(minf(reach, 45.0), 12.0 if big else 0.0)
	if t.metal_only:
		target = _nearest_metal(reach)
	if target.x < 0:
		print("[Earn test] %s: nothing in reach" % id)
		return
	await _look_at_piece(target)
	if t.hold_to_use:
		_grab_button(true)
		await _seconds(2.0)
		if _out_dir != "":
			_save("earn_%s.png" % id)
			await _seconds(0.3)
		_grab_button(false)
		return
	await _tap(&"grab")
	await _seconds(5.0 if big or t.auto_deposit else 1.5)
	if not t.auto_deposit:
		_world.view.look_at_point(_world.recycler.hopper_world_position())
		await _frames(8)
		await _tap(&"grab")


## Holds (or lets go of) the grab button, like a player would.
func _grab_button(down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = &"grab"
	ev.pressed = down
	Input.parse_input_event(ev)


func _nearest_metal(max_dist: float) -> Vector2i:
	var f: TrashField = _world.field
	var found: Array[Vector2i] = []
	var seg: Vector4 = _world.player_control.reach_segment()
	var hull_r: float = _world.player_control.boat.boat_def.waterline_half_width
	f.gather_capsule(seg, hull_r + max_dist, 1, f.metal_mask(), found)
	return found[0] if not found.is_empty() else Vector2i(-1, -1)


# =============================================================================
# Phase 4: milestones, wildlife, the Deckhand, the sea chart's tricks
# =============================================================================

## --clean: removes the nearest trash until `percent` of it is gone, and skips
## the banners that would pile up.
func _clean_to(percent: float) -> void:
	var f: TrashField = _world.field
	var here: Vector3 = (_world.get_node(^"Boat") as Boat).global_position
	var want: int = int(ceil(float(f.total_trash) * percent / 100.0)) - f.removed
	if want > 0:
		f.clear_nearest(Vector2(here.x, here.z), want, 1000.0)
	_world.hud.refresh_progress()
	await _frames(3)
	_world.milestone_show.skip_all()
	print("[DevCapture] cleaned to %.2f%%, %d Eco Points, %d milestones passed" % [
			GameState.percent_cleaned, GameState.eco_points, GameState.milestones.reached])


## --milestone=N: the banner, a few frames saved (real seconds after it starts).
func _run_milestone() -> void:
	_world.preview_milestone(_milestone)
	while not _world.milestone_show.is_playing():
		await get_tree().process_frame
	var marks: Array[float] = [0.08, 0.3, 0.75, 1.6, 2.8]
	var started: int = Time.get_ticks_msec()
	for i: int in marks.size():
		while float(Time.get_ticks_msec() - started) / 1000.0 < marks[i]:
			await get_tree().process_frame
		_save("milestone_%02d.png" % i)
		if i == 0:
			print("[DevCapture] milestone: time scale during the slam = %.2f" % Engine.time_scale)
	while _world.milestone_show.is_playing():
		await get_tree().process_frame
	print("[DevCapture] milestone: time scale afterwards = %.2f" % Engine.time_scale)


## A free camera for close-ups. Returns it already switched on.
func _closeup_camera() -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 45.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_world.add_child(cam)
	cam.make_current()
	return cam


## --crew-photos: let the boat swap smoke clear before the portraits.
func _run_crew_photos() -> void:
	var boat: Boat = _world.boat_node()
	_world.hud.visible = false
	_view(Vector3(38.0, 22.0, 52.0))
	await _seconds(2.5)
	_world.milestone_show.skip_all()
	_save("crew_ship.png")
	var cam: Camera3D = _closeup_camera()
	for i: int in _world.crew.count():
		var feet: Vector3 = boat.boat_def.crew_stations[i]
		var at: Vector3 = feet + Vector3.UP * 0.8
		var offset := Vector3(signf(feet.x) * 2.5, 1.65, 2.0)
		cam.global_position = boat.to_global(at + offset)
		cam.look_at(boat.to_global(at))
		await _seconds(0.25)
		_save("crew_%d.png" % i)
	print("[DevCapture] %d workers collected %d pieces" % [_world.crew.count(), _world.crew.pieces_collected])
	cam.queue_free()
	_world.hud.visible = true
	if not _shots.is_empty():
		_view(_shots[0])


## --wildlife: every animal in a clean bay, each photographed close by.
func _run_wildlife() -> void:
	var w: World = _world
	w.field.clear_nearest(Vector2.ZERO, 1 << 30, 60.0)
	w.hud.refresh_progress()
	w.set_first_person(false)
	await _frames(3)
	w.milestone_show.skip_all()
	for r: StringName in [&"fish", &"gulls", &"turtles", &"dolphins", &"orcas", &"whale"]:
		w.wildlife.preview(r)
		w.wildlife.welcome(r)
	w.hud.visible = false
	var cam: Camera3D = _closeup_camera()
	var dist: Dictionary[StringName, float] = {&"fish": 3.5, &"gulls": 4.5, &"turtles": 3.0,
			&"dolphins": 9.0, &"orcas": 11.0, &"whale": 22.0}
	for r: StringName in dist:
		if r == &"whale":
			w.wildlife.breach_now()
		for shot: int in 4:
			var end: int = Time.get_ticks_msec() + (700 if r == &"whale" else 450)
			while Time.get_ticks_msec() < end:
				var p: Vector3 = w.wildlife.where_is(r)
				if p != Vector3.INF:
					cam.global_position = p + Vector3(0.55, 0.42, 0.72).normalized() * dist[r]
					cam.look_at(p + Vector3.UP * (2.0 if r == &"whale" else 0.1))
				await get_tree().process_frame
			_save("life_%s_%d.png" % [r, shot])
		print("[DevCapture] wildlife: %s at %s" % [r, w.wildlife.where_is(r)])
	cam.queue_free()
	_view(Vector3(25.0, 22.0, 16.0))
	await _seconds(1.0)
	_save("life_zoo.png")
	w.hud.visible = true


## --deckhand: every move, from in front and behind.
func _run_deckhand() -> void:
	var w: World = _world
	w.set_first_person(false)
	w.hud.visible = false
	var boat := w.get_node(^"Boat") as Boat
	var cam: Camera3D = _closeup_camera()
	var moves: Array[Deckhand.Move] = [Deckhand.Move.IDLE, Deckhand.Move.REACH, Deckhand.Move.TOSS, Deckhand.Move.WIPE,
			Deckhand.Move.CHEER, Deckhand.Move.FLINCH, Deckhand.Move.PANIC, Deckhand.Move.DANCE]
	var names: PackedStringArray = ["idle", "reach", "toss", "wipe", "cheer", "flinch", "panic", "dance"]
	for i: int in moves.size():
		if moves[i] == Deckhand.Move.REACH:
			w.deckhand.reach_for(boat.global_transform * Vector3(-2.4, 0.0, -0.6))
		else:
			w.deckhand.play(moves[i])
		for shot: int in 2:
			var end: int = Time.get_ticks_msec() + (220 if moves[i] == Deckhand.Move.REACH else 420)
			while Time.get_ticks_msec() < end:
				var bt: Transform3D = boat.get_global_transform_interpolated()
				var at: Vector3 = bt * (boat.boat_def.stand_position + Vector3(0.0, 0.62, 0.0))
				cam.global_position = bt * (boat.boat_def.stand_position + Vector3(-1.3, 1.25, 2.2))
				cam.look_at(at)
				await get_tree().process_frame
			_save("hand_%02d_%s_%d.png" % [i, names[i], shot])
	cam.queue_free()
	_view(Vector3(150.0, 18.0, 5.0))
	w.deckhand.play(Deckhand.Move.IDLE)
	await _seconds(0.8)
	_save("hand_front.png")
	_view(Vector3(20.0, 30.0, 8.0))
	await _seconds(0.8)
	_save("hand_chase.png")
	w.hud.visible = true


## --perks: sets off the sea chart's tricks (combine with --skills=all and --buy=...).
## --crane-reach: sends the first deck crane to a near, a middle and the
## farthest spot it can reach, and photographs the arm from the side each time
## (the telescope must stay in one piece).
func _run_crane_reach() -> void:
	var w: World = _world
	if w.cranes.is_empty():
		print("[DevCapture] crane-reach: no crane (buy a Trawler and claw_crane)")
		return
	var crane: DeckCrane = w.cranes[0]
	var boat := w.get_node(^"Boat") as Boat
	var cam: Camera3D = _closeup_camera()
	var side: float = 1.0 if crane.position.x >= 0.0 else -1.0
	var reaches: Array[float] = [1.6, 3.3, 4.9]
	for i: int in reaches.size():
		var out: float = reaches[i] * crane.scale.y
		var where: Vector3 = boat.global_transform * (crane.position + Vector3(side * out, 0.0, -0.4))
		where.y = 0.0
		crane.grab_at(where)
		# Fully swung out and lowering: the arm is at its longest.
		await _seconds(crane.tool.strike_time * 0.6)
		var mid: Vector3 = boat.global_transform * (crane.position + Vector3(side * out * 0.5, 1.8, 0.0))
		cam.global_position = boat.global_transform * (crane.position + Vector3(side * out * 0.5, 3.0, 6.5))
		cam.look_at(mid, Vector3.UP)
		await _frames(2)
		_save("crane_%d.png" % i)
		while crane.is_busy():
			await get_tree().process_frame
		await _seconds(0.8)
	print("[DevCapture] crane-reach: 3 reaches photographed")
	cam.queue_free()


func _run_perks() -> void:
	var w: World = _world
	var boat := w.get_node(^"Boat") as Boat
	_view(Vector3(w.first_person_def.yaw_default, -24.0, -1.0))
	await _seconds(0.3)
	var before: int = w.field.removed
	w.perks.open_whirlpool()
	_view(Vector3(40.0, 48.0, 13.0))
	for i: int in 4:
		await _seconds(0.5)
		_save("perk_whirl_%d.png" % i)
	await _seconds(1.6)
	print("[DevCapture] perks: whirlpool swallowed %d pieces" % (w.field.removed - before))
	# Nitro down a clean lane that ends in trash: gust, then ram scoop.
	w.field.clear_nearest(Vector2(0.0, -8.0), 1 << 30, 9.0)
	w.hud.refresh_progress()
	boat.read_input = false
	boat.throttle = 1.0
	_view(Vector3(w.first_person_def.yaw_default, -10.0, -1.0))
	await _seconds(1.0)
	var cruise: float = boat.forward_speed()
	await _tap(&"dash")
	await _seconds(0.5)
	_save("perk_nitro.png")
	print("[DevCapture] perks: cruising %.2f m/s, nitro %.2f m/s" % [cruise, boat.forward_speed()])
	before = w.field.removed
	var bumps: int = boat.bumps
	var end: int = Time.get_ticks_msec() + 9000
	while boat.bumps == bumps and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	await _seconds(0.25)
	_save("perk_ram.png")
	await _seconds(1.5)
	print("[DevCapture] perks: ram scoop + sticky hull took %d pieces in %d bumps" % [
			w.field.removed - before, boat.bumps - bumps])
	boat.throttle = 0.0
	if not w.cranes.is_empty():
		before = w.field.removed
		_view(Vector3(40.0, 35.0, 12.0))
		await _seconds(6.0)
		_save("perk_autocrane.png")
		print("[DevCapture] perks: crane autopilot took %d pieces in 6 s" % (w.field.removed - before))
	boat.read_input = true


## --showcase: the NEW BOAT! show for the next boat, a few frames saved.
func _run_showcase() -> void:
	var next: UpgradeDef = null
	for u: UpgradeDef in _world.shop.upgrades:
		if u.grants_boat != null and u.grants_boat.tier == GameState.progress.boat_tier() + 1:
			next = u
	if next == null:
		return
	GameState.grant(next, 1)
	var marks: Array[float] = [0.12, 0.45, 0.9, 1.5, 2.05]
	var started: int = Time.get_ticks_msec()
	for i: int in marks.size():
		while float(Time.get_ticks_msec() - started) / 1000.0 < marks[i]:
			await get_tree().process_frame
		_save("show_%02d.png" % i)
	while _world.showcase.is_playing():
		await get_tree().process_frame
	await _frames(SETTLE_FRAMES)
	print("[DevCapture] showcase: boat is now %s, %d tool slots" % [
			(_world.get_node(^"Boat") as Boat).boat_def.display_name, GameState.progress.slots.size()])


## Switch to a view from --shots.
func _view(s: Vector3) -> void:
	var first: bool = s.z < 0.0
	_world.set_first_person(first)
	if first:
		_world.view.snap_to(s.x, s.y)
	else:
		(_world.get_node(^"CameraRig") as CameraRig).snap_to(s.x, s.y, s.z)


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


## Wait real time (the game may run at 144+ frames per second).
func _seconds(s: float) -> void:
	var end: int = Time.get_ticks_msec() + int(s * 1000.0)
	await get_tree().process_frame
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


func _bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await _frames(90)
	var times := PackedFloat32Array()
	times.resize(200000)
	var count: int = 0
	var start: int = Time.get_ticks_usec()
	var last: int = start
	var limit: int = int(_bench_seconds * 1_000_000.0)
	var gpu_total: float = 0.0
	var rid: RID = get_viewport().get_viewport_rid()
	while Time.get_ticks_usec() - start < limit and count < times.size():
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		times[count] = float(now - last) / 1000.0
		gpu_total += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		count += 1
		last = now
	times.resize(count)
	var total: float = 0.0
	for t: float in times:
		total += t
	times.sort()
	var avg_ms: float = total / float(maxi(count, 1))
	var p99_ms: float = times[clampi(int(float(count) * 0.99), 0, count - 1)]
	print("[DevCapture] BENCH preset=%s frames=%d avg_fps=%.1f one_percent_low_fps=%.1f avg_ms=%.3f p99_ms=%.3f gpu_ms=%.3f draw_calls=%d primitives=%d" % [
		Settings.preset_id, count, 1000.0 / avg_ms, 1000.0 / p99_ms, avg_ms, p99_ms,
		gpu_total / float(maxi(count, 1)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])


# =============================================================================
# Autoplay (first person): a scripted little play session, photographed at
# the key moments. It "presses" the real buttons, so it tests what you'd do.
# =============================================================================

func _run_autoplay() -> void:
	var w: World = _world
	var pc: PlayerControl = w.player_control
	var hd: HandsDef = w.hands_def
	_view(Vector3(w.first_person_def.yaw_default, w.first_person_def.pitch_default, -1.0))
	await _frames(SETTLE_FRAMES)
	# 1. Look at the nearest piece: it lifts and glows, the crosshair snaps on.
	var target: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0)
	if target.x < 0:
		push_warning("[DevCapture] autoplay: nothing within reach.")
		return
	await _look_at_piece(target)
	_save_auto("hover")
	print("[DevCapture] autoplay: hovered=%s aim=%s" % [pc.hovered(), pc.aim()])
	# 2. Click: the hand shoots out, grabs, and pulls it aboard.
	await _tap(&"grab")
	await _seconds(hd.reach_time * 0.7)
	_save_auto("reach")
	await _seconds(hd.reach_time * 0.5 + hd.close_time + hd.pull_time * 0.35)
	_save_auto("pull")
	await _seconds(hd.pull_time * 0.8 + 0.3)
	_save_auto("carry")
	print("[DevCapture] autoplay: carrying=%s hold=%d" % [w.hands.is_carrying(), GameState.hold.size()])
	# 3. Try to grab another one: your hands are full.
	var other: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0)
	if other.x >= 0:
		await _look_at_piece(other)
		await _tap(&"grab")
		await _frames(12)
		_save_auto("hands_full")
	# 4. Turn to the Recycler (first glance away: the green arrow shows the way).
	w.view.snap_to(w.first_person_def.yaw_default + 40.0, 0.0)
	await _frames(20)
	_save_auto("arrow")
	w.view.look_at_point(w.recycler.hopper_world_position())
	await _frames(20)
	_save_auto("aim_recycler")
	print("[DevCapture] autoplay: aim at recycler = %s" % pc.aim())
	# 5. Click: drop it in, crunch, coins.
	await _tap(&"grab")
	await _seconds(hd.drop_move_time * 0.7)
	_save_auto("drop")
	await _seconds(hd.drop_move_time * 0.3 + w.feel.drop_fall_time + 0.25)
	_save_auto("crunch")
	await _seconds(0.5)
	_save_auto("coins")
	# 6. Something big: both hands hug it aboard, then into the funnel it goes.
	var big: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.95, 0.0, 1)
	if big.x >= 0:
		await _wait_hands_free()
		await _look_at_piece(big)
		var big_name: String = w.field.types[w.field.slot_type(big.x, big.y)].display_name
		await _tap(&"grab")
		await _seconds(hd.reach_time + hd.close_time + hd.pull_time + 0.4)
		_save_auto("hug")
		print("[DevCapture] autoplay: hugging a %s, carrying=%s" % [big_name, w.hands.is_carrying()])
		w.view.look_at_point(w.recycler.hopper_world_position())
		await _frames(10)
		await _tap(&"grab")
		await _seconds(hd.drop_move_time * 0.8)
		_save_auto("hug_drop")
		await _seconds(1.0)
	else:
		print("[DevCapture] autoplay: no big piece within reach")
	# 7. Too far: click a piece outside the circle; the arm falls short.
	var far: Vector2i = _nearest_piece(9.0, w.shop.starting_tool.reach + 1.0)
	if far.x >= 0:
		await _look_at_piece(far)
		await _tap(&"grab")
		await _seconds(w.hands_def.fall_short_time * 0.4)
		_save_auto("too_far")
		await _seconds(1.0)
	# 8. A busy minute: grab, turn, drop, again and again.
	var cycles: int = 0
	for i: int in 14:
		var t: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.95, 0.0)
		if t.x < 0:
			break
		await _wait_hands_free()
		await _look_at_piece(t)
		await _tap(&"grab")
		await _seconds(0.25)
		w.view.look_at_point(w.recycler.hopper_world_position())
		await _frames(4)
		await _tap(&"grab")
		cycles += 1
	await _seconds(1.5)
	_view(Vector3(w.first_person_def.yaw_default, w.first_person_def.pitch_default, -1.0))
	await _frames(SETTLE_FRAMES)
	_save_auto("after_cleaning")
	_view(Vector3(0.0, 50.0, 12.0))
	await _frames(SETTLE_FRAMES)
	_save_auto("overview")
	print("[DevCapture] autoplay: %d cycles, %d removed, %.0f coins, %s cleaned" % [
			cycles, w.field.removed, GameState.coins,
			Economy.format_percent(w.field.removed, w.field.total_trash)])


## Wait (up to 2 s) until a hand is free to grab again.
func _wait_hands_free() -> void:
	var end: int = Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < end:
		if _world.hands.can_take():
			return
		await get_tree().process_frame


## Turn the first-person view toward a piece and give the aim a moment.
func _look_at_piece(t: Vector2i) -> void:
	var p: Vector2 = _world.field.slot_position(t.x, t.y)
	var d: Vector3 = WaveMath.displacement(p.x, p.y, WaveMath.shader_time)
	_world.view.look_at_point(Vector3(p.x + d.x, d.y, p.y + d.z))
	await _frames(6)


## Press and release a button, just like a player would.
func _tap(action: StringName) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(2)
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(1)


# =============================================================================
# Autoplay (third person, --third-person): grabbed trash flies onto the deck.
# =============================================================================

func _run_autoplay_overview() -> void:
	var w: World = _world
	var pc: PlayerControl = w.player_control
	_view(Vector3(25.0, 38.0, 6.5))
	await _frames(SETTLE_FRAMES)
	var target: Vector2i = _nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0)
	w.trash_renderer.set_hover(target.x, target.y)
	await _frames(20)
	_save_auto("hover")
	w.trash_renderer.set_hover(-1, -1)
	pc.grab(target)
	await _frames(int(w.feel.grab_flight_time * 60.0 * 0.45))
	_save_auto("grab_midflight")
	await _frames(60)
	_save_auto("grab_landed")
	pc.grab(_nearest_piece(w.shop.starting_tool.reach * 0.9, 0.0))
	await _frames(10)
	_save_auto("hold_full")
	pc.deposit()
	await _frames(int(w.feel.deposit_flight_time * 60.0 * 0.5))
	_save_auto("deposit_hop")
	await _frames(int(w.feel.deposit_flight_time * 60.0 * 0.5) + 22)
	_save_auto("coins_flying")
	await _frames(70)
	_save_auto("coins_landed")
	print("[DevCapture] autoplay: %d removed, %.0f coins" % [w.field.removed, GameState.coins])


## The piece closest to where you stand among those between `min_dist` and
## `max_dist` meters from the boat's edge, as (cell, slot).
## `size_filter`: -1 = any, 0 = small only, 1 = big only.
func _nearest_piece(max_dist: float, min_dist: float, size_filter: int = -1) -> Vector2i:
	var f: TrashField = _world.field
	var c: Vector3 = _world.view.feet_position()
	var seg: Vector4 = _world.player_control.reach_segment()
	var hull_r: float = _world.player_control.boat.boat_def.waterline_half_width
	var center: Vector2i = f.world_to_cell(c.x, c.z)
	var r: int = int(ceil(max_dist)) + 4
	var best := Vector2i(-1, -1)
	var best_d: float = INF
	for dz: int in range(-r, r + 1):
		for dx: int in range(-r, r + 1):
			var cell := Vector2i(center.x + dx, center.y + dz)
			if not f.in_bounds(cell):
				continue
			var ci: int = f.index_of(cell)
			for s: int in TrashField.SLOTS:
				if not f.is_slot_alive(ci, s):
					continue
				if size_filter >= 0:
					var small: bool = f.types[f.slot_type(ci, s)].is_small
					if small != (size_filter == 0):
						continue
				var p: Vector2 = f.slot_position(ci, s)
				var from_hull: float = HullShape.distance_to_segment(p, seg) - hull_r
				if from_hull > max_dist or from_hull < min_dist:
					continue
				var d: float = p.distance_to(Vector2(c.x, c.z))
				if d < best_d:
					best_d = d
					best = Vector2i(ci, s)
	return best


func _save(file_name: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(file_name)
	var err: Error = img.save_png(path)
	print("[DevCapture] saved %s (%s)" % [path, error_string(err)])


func _save_auto(label: String) -> void:
	_save("auto_%02d_%s.png" % [_auto_index, label])
	_auto_index += 1


# =============================================================================
# Sailing run (--sail): clears a lane, then sails it with the real boat code
# (only the "keys" are pressed by this script).
# =============================================================================

## Lane: this long (m) straight ahead (-Z) from the start, this wide (radius, m).
const LANE_LENGTH: float = 34.0
const LANE_RADIUS: float = 3.2
const LANE_STEP: float = 1.5


func _run_sail() -> void:
	var w: World = _world
	var boat: Boat = w.player_control.boat
	var f: TrashField = w.field
	boat.read_input = false
	# 1. Clean a lane ahead (the water fades from murky to blue, stars pop).
	var z: float = 0.0
	while z > -LANE_LENGTH:
		f.clear_nearest(Vector2(0.0, z), TrashField.SLOTS * 64, LANE_RADIUS)
		z -= LANE_STEP
	# ...with a pocket off to the right at the far end, for the turn.
	f.clear_nearest(Vector2(4.0, -LANE_LENGTH + 4.0), TrashField.SLOTS * 64, LANE_RADIUS)
	w.hud.refresh_progress()
	_view(Vector3(25.0, 52.0, 16.0))
	await _seconds(0.3)
	_save_sail("fresh_clean")
	await _seconds(1.6)
	_save_sail("shoreline")
	# 2. First person: full sail ahead.
	_view(Vector3(w.first_person_def.yaw_default, -8.0, -1.0))
	boat.throttle = 1.0
	await _seconds(3.0)
	_save_sail("fp_sailing")
	print("[DevCapture] sail: speed after 3 s = %.2f m/s, z = %.1f" % [boat.forward_speed(), boat.global_position.z])
	# 3. V: glide out to the camera behind the boat.
	w.set_first_person(false, true)
	await _seconds(0.25)
	_save_sail("glide")
	await _seconds(1.4)
	_save_sail("chase_wake")
	# 4. A little turn (the boat leans into it), then straight again.
	boat.steer = 0.6
	await _seconds(0.9)
	_save_sail("turn_bank")
	boat.steer = -0.6
	await _seconds(0.9)
	boat.steer = 0.0
	# 5. Keep going until the trash at the end of the lane stops the boat.
	var bumps0: int = boat.bumps
	var end: int = Time.get_ticks_msec() + 15000
	while boat.bumps == bumps0 and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	await _seconds(0.05)
	_save_sail("bump")
	await _seconds(0.35)
	_save_sail("wobble")
	print("[DevCapture] sail: bumped=%s at z = %.1f (lane ends at %.1f), speed now %.2f" % [
			boat.bumps > bumps0, boat.global_position.z, -LANE_LENGTH, boat.forward_speed()])
	boat.throttle = 0.0
	# 6. Pointed straight into the wind: the sail can't fill and flaps.
	var into: Vector2 = -w.wind.direction_at(WaveMath.sim_time)
	boat.place(0.0, -LANE_LENGTH * 0.5, atan2(-into.x, -into.y))
	_view(Vector3(70.0, 14.0, 7.0))
	await _seconds(1.2)
	_save_sail("sail_flapping")
	print("[DevCapture] sail: luff into the wind = %.2f, bumps total %d" % [boat.sail_luff, boat.bumps])
	boat.read_input = true


func _save_sail(label: String) -> void:
	_save("sail_%02d_%s.png" % [_auto_index, label])
	_auto_index += 1


## Bay radius (m) and tiller for --bench-sailing.
const BENCH_BAY_RADIUS: float = 18.0
const BENCH_STEER: float = 0.35


func _start_circling() -> void:
	var boat: Boat = _world.player_control.boat
	_world.field.clear_nearest(Vector2.ZERO, 1 << 30, BENCH_BAY_RADIUS)
	_world.hud.refresh_progress()
	boat.read_input = false
	boat.throttle = 1.0
	boat.steer = BENCH_STEER


# =============================================================================
# Phase 5: --late (the late game, photographed: boats 4-6, every Recycler,
# drones, booms, whirlpool, laser, Sonar Ping, light pillars, the big map)
# =============================================================================

func _run_late() -> void:
	var w: World = _world
	var boat := w.get_node(^"Boat") as Boat
	w.set_first_person(false)
	# Boats 4-10, from behind and from the side.
	var dist: Dictionary[StringName, float] = {&"cleanup_barge": 22.0, &"eco_clipper": 27.0, &"mothership": 34.0,
			&"tidebreaker": 40.0, &"ocean_ark": 47.0, &"harbor_sentinel": 51.0, &"horizon": 55.0}
	for id: StringName in dist:
		await _grant_quietly(id)
		w.milestone_show.skip_all()
		_view(Vector3(35.0, 22.0, dist[id]))
		await _seconds(1.2)
		_save("late_boat_%s_0.png" % id)
		_view(Vector3(115.0, 14.0, dist[id] * 0.8))
		await _seconds(1.0)
		_save("late_boat_%s_1.png" % id)
		print("[DevCapture] late: %s, %d tool slots, %d drone pads" % [boat.boat_def.display_name,
				GameState.progress.slots.size(), boat.boat_def.drone_pads.size()])
	# Every Recycler, close up on the Mothership's bridge.
	w.hud.visible = false
	var cam: Camera3D = _closeup_camera()
	for id: StringName in [&"shredder", &"steam_recycler", &"plasma_recycler", &"black_hole_recycler"]:
		await _grant_quietly(id)
		var end: int = Time.get_ticks_msec() + 1500
		while Time.get_ticks_msec() < end:
			var bt: Transform3D = boat.get_global_transform_interpolated()
			var at: Vector3 = w.recycler.global_position + Vector3.UP * 0.55
			cam.global_position = at + bt.basis * Vector3(1.7, 0.75, -1.9)
			cam.look_at(at)
			await get_tree().process_frame
		_save("late_recycler_%s.png" % id)
	cam.queue_free()
	w.hud.visible = true
	# The Black Hole gets a haul to swallow (spaghetti!).
	var hole_before: int = GameState.pieces_recycled
	var bp: Vector3 = boat.global_position
	var near := PackedInt32Array()
	var types := PackedInt32Array()
	var keys := PackedInt32Array()
	w.field.cells_in_circle(Vector2(bp.x, bp.z), 30.0, near)
	for i: int in near:
		if types.size() >= 40:
			break
		w.field.take_from_cell(i, Vector2(bp.x, bp.z), INF, 40 - types.size(), types, keys)
	w.big_tools.haul(types, bp, &"drones", 0.0)
	for k: int in mini(types.size(), 16):
		w.big_tools.show_flight(keys[k], types[k], 0.05 * float(k), 0.9, 2.0, 0.0)
	_view(Vector3(160.0, 26.0, 9.0))
	await _seconds(0.55)
	_save("late_spaghetti.png")
	await _seconds(1.5)
	print("[DevCapture] late: the Black Hole recycled %d pieces" % (GameState.pieces_recycled - hole_before))
	# Drones.
	await _grant_quietly(&"cleaner_drones")
	await _grant_quietly(&"drone_count", 3)
	var removed: int = w.field.removed
	_view(Vector3(30.0, 32.0, 40.0))
	await _seconds(2.5)
	_save("late_drones_0.png")
	await _seconds(2.5)
	_save("late_drones_1.png")
	print("[DevCapture] late: %d drones (%d busy) took %d pieces in 5 s" % [w.drones.count(), w.drones.busy_count(),
			w.field.removed - removed])
	# The whirlpool and the laser, through the hotbar (the player's buttons).
	await _grant_quietly(&"whirlpool_generator")
	await _grant_quietly(&"orbital_laser")
	for kind: StringName in [&"whirlpool", &"laser"]:
		var t: ToolDef = GameState.progress.tool_of_kind(kind)
		GameState.equip_tool(t, 0)
		var used := CleanupTool.create(t, GameState.progress)
		var target: Vector2i = _nearest_piece(minf(used.reach() * 0.7, 45.0), 12.0)
		if target.x < 0:
			print("[DevCapture] late: %s: nothing in reach" % kind)
			continue
		var spot: Vector2 = w.field.slot_position(target.x, target.y)
		removed = w.field.removed
		w.set_first_person(true)
		await _seconds(0.6)
		await _look_at_piece(target)
		await _tap(&"grab")
		w.hud.visible = false
		cam = _closeup_camera()
		var hit := Vector3(spot.x, 0.0, spot.y)
		var from: Vector3 = boat.global_position
		cam.global_position = hit + (from - hit).normalized() * 22.0 + Vector3.UP * (16.0 if kind == &"whirlpool" else 24.0)
		cam.look_at(hit + Vector3.UP * (0.0 if kind == &"whirlpool" else 6.0))
		var marks: Array[float] = []
		marks.assign([0.25, 0.6, 1.0, 1.6, 2.4, 3.4] if kind == &"whirlpool" else [0.2, 0.45, 0.7, 1.0, 1.4])
		var started: int = Time.get_ticks_msec()
		for i: int in marks.size():
			while float(Time.get_ticks_msec() - started) / 1000.0 < marks[i]:
				await get_tree().process_frame
			_save("late_%s_%d.png" % [kind, i])
		await _seconds(1.0)
		cam.queue_free()
		w.hud.visible = true
		print("[DevCapture] late: %s took %d pieces" % [kind, w.field.removed - removed])
	# Sweeper Booms, sailing into the trash.
	await _grant_quietly(&"sweeper_booms")
	w.set_first_person(false)
	boat.read_input = false
	boat.throttle = 1.0
	removed = w.field.removed
	_view(Vector3(25.0, 28.0, 30.0))
	await _seconds(3.0)
	_save("late_booms_0.png")
	_view(Vector3(-150.0, 30.0, 26.0))
	await _seconds(2.5)
	_save("late_booms_1.png")
	boat.throttle = 0.0
	boat.read_input = true
	print("[DevCapture] late: booms took %d pieces in 5.5 s at %.1f m/s" % [w.field.removed - removed, boat.forward_speed()])
	# The end game: Sonar Ping at 98.5%, then the light pillars.
	await _clean_to(98.5)
	_view(Vector3(0.0, 55.0, 90.0))
	await _seconds(0.5)
	var pinged: bool = w.sonar.ping()
	await _seconds(0.5)
	_save("late_sonar_0.png")
	await _seconds(1.5)
	_save("late_sonar_1.png")
	var marks2 := PackedVector3Array()
	w.sonar.beacons(marks2)
	print("[DevCapture] late: Sonar ping %s, %d beacons" % ["sent" if pinged else "REFUSED", marks2.size()])
	w.minimap.toggle()
	await _seconds(0.6)
	_save("late_map_big.png")
	w.minimap.toggle()
	var f: TrashField = w.field
	var here: Vector3 = boat.global_position
	f.clear_nearest(Vector2(here.x, here.z), f.remaining - 900, 1000.0)
	w.hud.refresh_progress()
	await _frames(3)
	w.milestone_show.skip_all()
	_view(Vector3(0.0, 40.0, 120.0))
	await _seconds(2.0)
	_save("late_pillars.png")
	print("[DevCapture] late: %d pieces left, %d light pillars (one per spot)" % [f.remaining, w.sonar.pillar_count()])
	# A real pillar, seen from far away and from close by (they never shrink to a hairline).
	var last: Vector2i = _nearest_piece(1000.0, 0.0)
	if last.x >= 0:
		var spot2: Vector2 = f.slot_position(last.x, last.y)
		var at := Vector3(spot2.x, 12.0, spot2.y)
		var away: Vector3 = (Vector3(here.x, 0.0, here.z) - Vector3(spot2.x, 0.0, spot2.y)).normalized()
		w.hud.visible = false
		cam = _closeup_camera()
		for d: float in [180.0, 60.0]:
			cam.global_position = at + away * d + Vector3.UP * d * 0.35
			cam.look_at(at)
			await _seconds(0.4)
			_save("late_pillars_%dm.png" % int(d))
		cam.queue_free()
		w.hud.visible = true


# =============================================================================
# Walking the deck (--walk, Phase 5.5): real key presses all the way.
# =============================================================================

func _run_walk() -> void:
	var w: World = _world
	var wk: DeckWalker = w.walker
	_view(Vector3(10.0, -14.0, -1.0))
	await _seconds(0.4)
	_save("walk_00_tiller.png")
	var rb: AABB = w.recycler.deck_box()
	print("[DevCapture] walk: Recycler box %s .. %s, tiller %s, surface there %.2f" % [rb.position, rb.end,
			wk.tiller_spot(), wk.map.surface_at(wk.tiller_spot().x, wk.tiller_spot().z, wk.def.body_radius)])
	# Try the upper side rails and both front corners before taking the
	# stairs. Reset between sides just as switching to chase view would.
	if ShipModels.is_ship(wk.boat.boat_def.model_builder):
		for side: float in [-1.0, 1.0]:
			var label: String = "port" if side < 0.0 else "starboard"
			await _tap(&"tiller")
			_world.view.snap_to(-90.0 * side, -48.0)
			await _hold(&"sail_forward", (wk.map.bridge_widths[0] + 1.0) / wk.def.walk_speed)
			var edge: Vector3 = wk.pos
			_world.view.snap_to(0.0, -44.0)
			await _hold(&"sail_forward", (edge.z - wk.map.bridge_front + 1.0) / wk.def.walk_speed)
			_save("walk_00_bridge_%s.png" % label)
			print("[DevCapture] bridge %s: edge %s, corner %s, deck %.2f" % [label, edge, wk.pos, wk.map.bridge_y])
			wk.take_tiller(true)
	# Let go of the tiller and walk toward the bow.
	await _tap(&"tiller")
	_world.view.snap_to(0.0, -24.0)
	await _hold(&"sail_forward", 0.8)
	_save("walk_01_walking.png")
	print("[DevCapture] walk: let go = %s, walked to %s" % [not wk.at_tiller, wk.pos])
	# Squeeze past the Recycler along the side and on to the bow.
	_world.view.snap_to(-25.0, -24.0)
	await _hold(&"sail_forward", 0.6)
	_world.view.snap_to(0.0, -24.0)
	await _hold(&"sail_forward", 1.0)
	print("[DevCapture] walk: past the Recycler to %s" % wk.pos)
	_save("walk_01b_bow.png")
	# Walk into the starboard rail: it stops you.
	_world.view.snap_to(-90.0, -30.0)
	await _hold(&"sail_forward", 1.2)
	print("[DevCapture] walk: at the rail x = %.2f (deck edge %.2f)" % [wk.pos.x, wk.map.deck_half_width(wk.pos.z)])
	_world.view.snap_to(-90.0, -48.0)
	await _seconds(0.3)
	_save("walk_02_rail_reach.png")
	# Jump over the rail: splash!
	var splashes: Array[int] = [0]
	var count_splash := func(_where: Vector3) -> void: splashes[0] += 1
	wk.fell_overboard.connect(count_splash)
	Input.action_press(&"sail_forward")
	await _tap(&"jump")
	var wait_left: float = 2.0
	while splashes[0] == 0 and wait_left > 0.0:
		await _seconds(0.02)
		wait_left -= 0.02
	Input.action_release(&"sail_forward")
	await _seconds(0.15)
	_save("walk_03_overboard.png")
	await _seconds(0.9)
	_save("walk_04_back_on_deck.png")
	print("[DevCapture] walk: overboard %d time(s), back at %s (centre %s)" % [splashes[0], wk.pos, wk.map.center])
	wk.fell_overboard.disconnect(count_splash)
	# Back to the tiller (up the stair on a ship): face the next spot on the
	# way and walk until the tiller is in reach, then take it.
	var t: float = 0.0
	var route: PackedVector3Array = wk.map.waypoints.duplicate()
	route.append(wk.tiller_spot())
	var leg: int = 0
	var stair_saved: bool = route.size() < 3
	Input.action_press(&"sail_forward")
	while not wk.near_tiller() and t < 12.0:
		var to: Vector3 = route[leg] - wk.pos
		if leg < route.size() - 1 and Vector2(to.x, to.z).length() < 0.2:
			leg += 1
			to = route[leg] - wk.pos
		_world.view.snap_to(rad_to_deg(atan2(-to.x, -to.z)), -20.0 if leg < route.size() - 1 else -8.0)
		await _seconds(0.05)
		t += 0.05
		if not stair_saved and leg == route.size() - 2 and wk.pos.y > route[0].y + 0.5:
			stair_saved = true
			_save("walk_04b_stair.png")
	Input.action_release(&"sail_forward")
	await _tap(&"tiller")
	await _seconds(0.4)
	print("[DevCapture] walk: back at the tiller = %s after %.1f s" % [wk.at_tiller, t])
	# Clear a bay so the boat has room to sail.
	var boat: Boat = w.player_control.boat
	var here := Vector2(boat.global_position.x, boat.global_position.z)
	w.field.clear_nearest(here, TrashField.SLOTS * 4000, WALK_BAY + boat.boat_def.hull_half_length * 2.0)
	w.hud.refresh_progress()
	await _seconds(0.3)
	# Autopilot 1, Cruise Control: sail, let go, the boat keeps going.
	await _grant_quietly(&"autopilot", 1)
	Input.action_press(&"sail_forward")
	await _seconds(1.5)
	await _tap(&"tiller")
	Input.action_release(&"sail_forward")
	var held: float = boat.forward_speed()
	await _seconds(1.5)
	print("[DevCapture] walk: Cruise Control: speed %.2f when you let go, %.2f 1.5 s later" % [held, boat.forward_speed()])
	_world.view.snap_to(150.0, -12.0)
	await _seconds(0.1)
	_save("walk_05_cruise.png")
	await _tap(&"tiller")
	# Autopilot 2, Trash Seeker: sails to the nearest trash and stops beside it.
	await _grant_quietly(&"autopilot", 1)
	_world.view.snap_to(0.0, -14.0)
	await _tap(&"tiller")
	var start: Vector3 = boat.global_position
	# Wait until it has sailed off, arrived and stopped (big ships take longer).
	var waited: float = 0.0
	while waited < 25.0 and (waited < 2.0 or absf(boat.forward_speed()) > 0.05):
		await _seconds(0.1)
		waited += 0.1
	await _seconds(0.2)
	print("[DevCapture] walk: Trash Seeker took %.1f s" % waited)
	_save("walk_06_seeker.png")
	var gap: float = 0.0
	if boat.autopilot.target != Vector2.INF:
		var seg: Vector4 = HullShape.hull_segment(boat.boat_def, boat.global_position, boat.heading)
		gap = HullShape.distance_to_segment(boat.autopilot.target, seg) - boat.boat_def.waterline_half_width
	print("[DevCapture] walk: Trash Seeker moved the boat %.1f m, speed now %.2f, trash %.2f m from the hull" % [
			boat.global_position.distance_to(start), boat.forward_speed(), gap])
	await _tap(&"tiller")


## --navigation: pose the ship near the north-west corner. Clear at least
## 45 m beyond the hull, so even the closest piece is outside a local search.
const NAV_EDGE_INSET: float = 20.0
const NAV_OPEN_WATER: float = 45.0
## Real seconds after F. The Ark needs time to turn around, cross the bay and sweep.
const NAV_SHOTS: Array[float] = [0.5, 1.2, 4.0, 8.0, 12.0, 16.0, 20.0, 23.0, 26.0]


func _run_navigation() -> void:
	var w: World = _world
	var boat: Boat = w.player_control.boat
	if not boat.sailing_ok() or boat.autopilot.level < 2 or not w.booms.is_working():
		print("[DevCapture] navigation: needs open gameplay and --buy=ocean_ark,sweeper_booms,autopilot:2")
		return
	# In Streamer Mode, reserve space for a real leaderboard without
	# starting a chat event that would change the bay under test.
	if _streamer_mode:
		w.stream.stats.credit({"user": "Deckhand", "source": "sim", "kind": "help"}, 100)
		EventBus.stream_stats_changed.emit()
	# Keep the rewards, but don't let the bay clear or a later sweep start a
	# slow-motion banner. Skip queued shows before turning them back on.
	w.milestone_show.skip_all()
	w.milestone_show.set_process(false)
	var start: Vector2 = w.field.origin + Vector2.ONE * NAV_EDGE_INSET
	var radius: float = NAV_OPEN_WATER + boat.boat_def.hull_half_length + w.field.cell_size
	# Center the clear on the corner, not the ship. The nearest part of the
	# curved shoreline is then back toward open sea, not along the boundary.
	w.field.clear_nearest(w.field.origin, w.field.remaining, radius + start.distance_to(w.field.origin))
	w.hud.refresh_progress()
	boat.read_input = true # The real steering loop also runs the Autopilot.
	w.walker.take_tiller(true)
	boat.place(start.x, start.y, deg_to_rad(8.0))
	boat.reset_physics_interpolation()
	w.sailing_fx.reset_wake()
	# Look just to port of the Ark's tall sails so the two stripes meet in view.
	_view(Vector3(32.0, -12.0, -1.0))
	if w.minimap.big:
		await _tap(&"toggle_map")
	var old_time: float = w.day_cycle.hold_at
	w.day_cycle.hold_at = DayCycle.NOON
	w.day_cycle.repaint()
	await _seconds(2.0)
	_save("navigation_00_corner_day.png")
	w.day_cycle.hold_at = (w.day_def.night_from + w.day_def.night_until) * 0.5
	w.day_cycle.repaint()
	await _seconds(0.4)
	_save("navigation_01_corner_night.png")
	w.day_cycle.hold_at = DayCycle.NOON
	w.day_cycle.repaint()
	# Combine with --clean=98.5 to check the endgame map and Sonar dots.
	if w.sonar.is_unlocked() and w.sonar.ping():
		await _seconds(w.late_game.sonar_range / w.late_game.sonar_ring_speed)
	await _tap(&"toggle_map")
	await _seconds(0.4)
	_save("navigation_02_corner_big.png")
	await _tap(&"toggle_map")

	# Only count pieces actually collected during the run, never the bay itself.
	var removed0: int = w.field.removed
	var started: int = Time.get_ticks_msec()
	await _tap(&"tiller")
	print("[DevCapture] navigation: F released tiller = %s, level %d, clear radius from ship %.1f m, start %s" % [
			not w.walker.at_tiller, boat.autopilot.level, radius, start])
	for i: int in NAV_SHOTS.size():
		if i == 1 or i == 2:
			await _tap(&"toggle_map") # Same destination on the whole map, then back.
		if i == 2:
			w.view.snap_to(15.0, -12.0)
		if i == NAV_SHOTS.size() - 2:
			# Borrow just the chase camera to see the booms clear a path. Switching
			# with V would grab the tiller and cancel the very trip we're testing.
			var rig := w.get_node(^"CameraRig") as CameraRig
			rig.set_active(true)
			rig.snap_to(0.0, 52.0, 48.0)
			w.hands.visible = false
			w.tool_hands.visible = false
			w.hud.set_first_person(false)
		while Time.get_ticks_msec() - started < int(NAV_SHOTS[i] * 1000.0):
			await get_tree().process_frame
		var here := Vector2(boat.global_position.x, boat.global_position.z)
		var target: Vector2 = boat.autopilot.target
		var destination: String = "none" if target == Vector2.INF else "%s (%.1f m)" % [target, here.distance_to(target)]
		var elapsed: float = float(Time.get_ticks_msec() - started) * 0.001
		print("[DevCapture] navigation %.1f s: %.1f m from start, heading %.1f deg, target %s, removed %d pieces" % [
				elapsed, start.distance_to(here), fposmod(-rad_to_deg(boat.heading), 360.0), destination, w.field.removed - removed0])
		var label: String = "big" if w.minimap.big else "small"
		_save("navigation_%02d_%s_%.1fs.png" % [i + 3, label, NAV_SHOTS[i]])
	w.set_first_person(true)
	w.walker.take_tiller(true)
	w.day_cycle.hold_at = old_time
	w.day_cycle.repaint()
	w.milestone_show.skip_all()
	w.milestone_show.set_process(true)


## --plough: full sail into the trash for this long (s), with a few photos.
const PLOUGH_SECONDS: float = 9.0


func _run_plough() -> void:
	var w: World = _world
	var boat: Boat = w.player_control.boat
	boat.read_input = false
	_view(Vector3(0.0, 22.0, 9.0 + boat.boat_def.waterline_half_length * 1.5))
	var start: Vector3 = boat.global_position
	var bumps0: int = boat.bumps
	boat.throttle = 1.0
	var frames: int = 0
	var worst: float = 0.0
	var t0: int = Time.get_ticks_usec()
	var last: int = t0
	var shot: int = 0
	while Time.get_ticks_usec() - t0 < int(PLOUGH_SECONDS * 1e6):
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		worst = maxf(worst, float(now - last) / 1000.0)
		last = now
		frames += 1
		var u: float = float(now - t0) / (PLOUGH_SECONDS * 1e6)
		if shot == 0 and u > 0.45:
			_save("plough_00_chase.png")
			shot += 1
		elif shot == 1 and u > 0.7:
			_world.view.snap_to(30.0, -14.0)
			w.set_first_person(true)
			shot += 1
		elif shot == 2 and u > 0.75:
			_save("plough_01_first_person.png")
			w.set_first_person(false)
			_view(Vector3(160.0, 55.0, 14.0 + boat.boat_def.waterline_half_length * 2.0))
			shot += 1
		elif shot == 3 and u > 0.95:
			_save("plough_02_lane.png")
			shot += 1
	boat.throttle = 0.0
	var secs: float = float(Time.get_ticks_usec() - t0) / 1e6
	print("[DevCapture] plough: %s sailed %.1f m in %.0f s, shoved %d pieces, %d bumps, %.1f fps avg, worst frame %.1f ms, %d%% cleaned" % [
			boat.boat_def.display_name, boat.global_position.distance_to(start), PLOUGH_SECONDS, boat.ploughed,
			boat.bumps - bumps0, float(frames) / secs, worst, int(w.field.percent_cleaned())])
	boat.read_input = true


## --charges: how long to watch (s).
const CHARGES_SECONDS: float = 16.0


## --win-dance: a big clean bay, every animal, then the 100% show: the whole
## win dance, photographed at its big moments (dance_NN_*.png).
func _run_win_dance() -> void:
	var w: World = _world
	var boat: Boat = w.player_control.boat
	w.field.clear_nearest(Vector2(boat.global_position.x, boat.global_position.z), 1 << 30, WIN_DANCE_BAY)
	w.hud.refresh_progress()
	await _frames(3)
	w.milestone_show.skip_all()
	for r: StringName in [&"fish", &"gulls", &"turtles", &"dolphins", &"orcas", &"whale", &"glow", &"rainbow"]:
		w.wildlife.preview(r)
	await _seconds(0.5)
	var was_first_person: bool = w.view.is_active()
	var started: int = Time.get_ticks_msec()
	w.preview_milestone(GameState.milestones.count() - 1)
	var shots: Array[float] = [2.6, 6.5, 9.0, 15.0, 17.6, 24.5, 25.0, 30.0, 30.9]
	var names: PackedStringArray = ["rise", "bounce", "dolphins", "conga", "conga_wave", "spin_hop",
			"corkscrew", "everyone_jumps", "whale"]
	for i: int in shots.size():
		var guard: float = 0.0
		while (not w.wildlife.is_dancing() or w.wildlife.dance_beat() < shots[i]) and guard < 30.0:
			await _seconds(0.005)
			guard += 0.005
		_save("dance_%02d_%s.png" % [i, names[i]])
	var guard2: float = 0.0
	while w.wildlife.is_dancing() and guard2 < 20.0:
		await _seconds(0.05)
		guard2 += 0.05
	await _seconds(1.0)
	_save("dance_%02d_after.png" % shots.size())
	print("[DevCapture] win dance: %.1f s (expected %.1f), %d bpm, first person before %s / after %s, deckhand %s" % [
			float(Time.get_ticks_msec() - started) * 0.001, w.wildlife.dance_seconds(), int(w.wildlife_def.dance_bpm),
			was_first_person, w.view.is_active(), Deckhand.Move.keys()[w.deckhand.move]])


const WIN_DANCE_BAY: float = 48.0


## --fx (Phase 6): every effect in the toon kit, fired beside the boat and
## photographed as it plays: smoke kinds, a boom, flashes, wind streaks.
func _print_draws(n: Node, indent: String) -> void:
	if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
		var g := n as GeometryInstance3D
		var passes: int = 0
		var m: Material = g.material_override
		while m != null:
			passes += 1
			m = m.next_pass
		var count: String = ""
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
			count = " instances=%d/%d" % [mm.visible_instance_count, mm.instance_count]
		print("[draws] %s (%s) passes=%d%s" % [g.get_path(), g.get_class(), passes, count])
	for c: Node in n.get_children():
		_print_draws(c, indent)


func _run_splash() -> void:
	var t0: int = Time.get_ticks_msec()
	for k: int in 3:
		await _seconds(0.35 + 0.5 * float(k))
		_save("splash_%02d.png" % k)
	while GameState.state == GameState.State.BOOT:
		await get_tree().process_frame
	print("[DevCapture] splash: playing after %.2f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await _seconds(0.2)
	_save("splash_03_after.png")


func _run_fx() -> void:
	var w: World = _world
	var fx: ToonFx = w.fx
	var boat: Boat = w.player_control.boat
	var here := Vector2(boat.global_position.x, boat.global_position.z)
	w.field.clear_nearest(here, 1 << 30, 30.0)
	await _frames(3)
	w.milestone_show.skip_all()
	_view(Vector3(25.0, 10.0, 13.0))
	await _seconds(0.5)
	var right: Vector3 = boat.global_transform.basis.x
	var fwd: Vector3 = -boat.global_transform.basis.z
	var base: Vector3 = boat.global_position + fwd * 6.0 + Vector3.UP * 0.6
	for k: int in 5:
		fx.smoke(base + right * (float(k) - 2.0) * 3.0, k, 6, 0.55, 2.4, 0.7, 0.6, 0.3)
	await _seconds(0.45)
	_save("fx_00_smoke_kinds.png")
	await _seconds(0.7)
	_save("fx_01_smoke_later.png")
	await _seconds(1.6)
	var boom_at: Vector3 = boat.global_position + fwd * 9.0 + right * 3.0
	fx.boom(boom_at, 1.0)
	await _seconds(0.06)
	_save("fx_02_boom_flash.png")
	await _seconds(0.25)
	_save("fx_03_boom_fire.png")
	await _seconds(0.6)
	_save("fx_04_boom_smoke.png")
	await _seconds(1.5)
	fx.boom(boat.global_position + fwd * 8.0 - right * 4.0, 1.6, ToonFx.Smoke.STEAM)
	await _seconds(0.3)
	_save("fx_05_water_blast.png")
	await _seconds(1.8)
	for i: int in 3:
		fx.flash(boat.global_position + fwd * (5.0 + float(i) * 2.0) + right * (float(i) - 1.0) * 3.0 + Vector3.UP, 1.0 + float(i) * 0.5)
	await _seconds(0.05)
	_save("fx_06_flashes.png")
	for i: int in 4:
		fx.event_streaks(boat.global_position + fwd * 6.0 + Vector3.UP)
	await _seconds(0.35)
	_save("fx_07_streaks.png")
	fx.speed_lines(1.0, 0.5)
	await _seconds(0.1)
	_save("fx_08_speed_lines.png")
	print("[DevCapture] fx: %d puffs alive at the end" % fx.puffs_alive())
	# A big clear all at once (the ring from 30 to 50 m): the blue should roll
	# across in waves with a foam edge, not flash white.
	_view(Vector3(0.0, 58.0, 46.0))
	await _seconds(1.0)
	_save("fx_09_before_big_clear.png")
	var took: int = w.field.clear_nearest(Vector2(boat.global_position.x, boat.global_position.z), 1 << 30, 50.0)
	var times: Array[float] = [0.12, 0.25, 0.25, 0.25, 0.4, 0.8]
	for k: int in times.size():
		await _seconds(times[k])
		_save("fx_%02d_big_clear_%d.png" % [10 + k, k])
	print("[DevCapture] fx: big clear took %d pieces" % took)


func _run_charges() -> void:
	var w: World = _world
	var dc: DepthCharges = w.charges
	if not dc.is_working():
		push_warning("[DevCapture] --charges: no racks (buy depth_charges and a Trawler or bigger)")
		return
	var boat: Boat = w.player_control.boat
	var dist: float = 10.0 + boat.boat_def.waterline_half_length * 2.0
	_view(Vector3(20.0, 30.0, dist))
	await _seconds(0.3)
	_save("charge_00_racks.png")
	var cleaned0: float = w.field.percent_cleaned()
	var t0: int = Time.get_ticks_usec()
	var frames: int = 0
	var shots: int = 0
	var booms_seen: int = dc.booms
	var boom_at: int = -1
	while Time.get_ticks_usec() - t0 < int(CHARGES_SECONDS * 1e6):
		await get_tree().process_frame
		frames += 1
		var now: int = Time.get_ticks_usec()
		if shots == 0 and _charge_flying(dc):
			await _seconds(0.35)
			_save("charge_01_lob.png")
			shots += 1
		elif dc.booms > booms_seen and boom_at < 0:
			boom_at = now
			booms_seen = dc.booms
		elif boom_at >= 0 and shots == 1 and now - boom_at > 120000:
			_save("charge_02_boom.png")
			shots += 1
		elif boom_at >= 0 and shots == 2 and now - boom_at > 450000:
			_save("charge_03_geyser.png")
			shots += 1
		elif shots == 3 and now - t0 > int(CHARGES_SECONDS * 0.6 * 1e6):
			w.set_first_person(true)
			_world.view.snap_to(-70.0, -12.0)
			shots += 1
		elif shots == 4 and dc.booms > booms_seen:
			booms_seen = dc.booms
			await _seconds(0.2)
			_save("charge_04_first_person.png")
			shots += 1
	w.set_first_person(false)
	_view(Vector3(0.0, 70.0, dist * 1.6))
	await _seconds(0.5)
	_save("charge_05_holes.png")
	var secs: float = float(Time.get_ticks_usec() - t0) / 1e6
	print("[DevCapture] charges: %d booms, %d pieces blasted in %.0f s (%.1f/s), %.4f%% cleaned, %.0f fps, blast %.1f m, %d barrels a side" % [
			dc.booms, dc.blasted, secs, float(dc.blasted) / secs, w.field.percent_cleaned() - cleaned0,
			float(frames) / secs, dc.blast_radius(), dc.barrels_per_side()])


func _charge_flying(dc: DepthCharges) -> bool:
	for b: Node in dc.get_children():
		if b is MeshInstance3D and b.name.begins_with("Barrel") and (b as MeshInstance3D).visible:
			return true
	return false


## --walk: radius (m) of the bay cleared for the Autopilot test.


const WALK_BAY: float = 16.0


## Hold a button down for `seconds` (real time), then let go.
func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)
	await _frames(2)


func _grant_quietly(id: StringName, levels: int = 1) -> void:

	var u: UpgradeDef = _world.shop.find(id)
	if u == null:
		push_warning("[DevCapture] no upgrade '%s'" % id)
		return
	GameState.grant(u, levels)
	if u.grants_boat != null:
		await _frames(2)
		_world.showcase.skip()
	await _frames(SETTLE_FRAMES)


# =============================================================================
# Phase 8: chat events
# =============================================================================

## --stream-events: seconds after each chat event starts when it's photographed.
const CHAT_SHOTS: Array[float] = [0.9, 2.6, 5.5]
## Most seconds to wait for one event to finish.
const CHAT_EVENT_MAX: float = 45.0
## Pretend viewers for the screenshots.
const CHAT_NAMES: PackedStringArray = ["SeaPickle", "TideTurner", "KelpMeKelpYou", "BuoyOhBuoy", "CoralQueen",
		"BilgeRat9000", "FlotsamFred", "SaltyPretzel", "OctoPal", "DinghyDan"]
## --chaos: seconds between progress lines and screenshots, and the steering
## changes of the wandering boat.
const CHAOS_REPORT: float = 60.0
## The bay cleared round the boat first (m), how it circles in it, and how
## often its open water is measured (s).
const CHAOS_BAY: float = 30.0
const CHAOS_THROTTLE: float = 0.55
const CHAOS_STEER: float = 0.6
const CHAOS_ROOM_CHECK: float = 1.0

var _chat_results: PackedStringArray = []


func _on_chat_finished(e: Dictionary, pieces: int) -> void:
	var d: StreamEventDef = e.get("def")
	_chat_results.append("%s by %s: %s pieces" % [String(d.id) if d != null else "?", String(e.get("user", "")),
			Economy.group_digits(pieces)])


## --fake-chats: the whole multi-platform path in the real game, offline.
## Three pretend bridges start on this computer (TikTok, Social Stream Ninja,
## Streamer.bot), Settings > Stream is pointed at them, and they send gifts,
## Super Chats, KICKs and typed commands from five platforms. Saves the HUD
## (one pill per chat, platform tags on alerts and leaderboard), then hangs up
## on TikTok to show the friendly "reconnecting" pill and toast.
func _run_fake_chats() -> void:
	var m: StreamManager = _world.stream
	var servers: Array[LocalChatServer] = []
	for k: int in 3:
		var s := LocalChatServer.new()
		if not s.listen():
			print("[DevCapture] fake chats: no free local port")
			return
		servers.append(s)
	# Dev runs never save settings (Settings.persist is false), and Twitch stays
	# off: nothing here leaves this computer.
	Settings.set_value(&"stream", &"free_chat_commands", true)
	Settings.set_value(&"stream", &"tiktok_url", servers[0].address())
	Settings.set_value(&"stream", &"social_session", servers[1].address())
	Settings.set_value(&"stream", &"streamerbot_url", servers[2].address())
	Settings.set_value(&"stream", &"sabotage_gifts", "Skull")
	Settings.set_value(&"stream", &"tiktok_on", true)
	Settings.set_value(&"stream", &"social_on", true)
	Settings.set_value(&"stream", &"streamerbot_on", true)
	var pump := func() -> void:
		for s: LocalChatServer in servers:
			s.poll()
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		pump.call()
		var ready_count: int = 0
		for a: StreamAdapter in m.sources:
			if a.status == StreamAdapter.Status.CONNECTED:
				ready_count += 1
		if ready_count == servers.size() and servers[2].got.size() > 0:
			break
		await get_tree().process_frame
	print("[DevCapture] fake chats: %d of 3 connected, Streamer.bot was asked: %s" % [
			m.sources.filter(func(a: StreamAdapter) -> bool: return a.status == StreamAdapter.Status.CONNECTED).size(),
			servers[2].got[0].substr(0, 60) if servers[2].got.size() > 0 else "(nothing)"])
	var received0: int = m.received
	# Made-up viewers, one or two messages each.
	var messages: Array = [
		[0, {"event": "gift", "data": {"uniqueId": "reefrider", "nickname": "ReefRider", "giftName": "Galaxy",
				"diamondCount": 1000, "repeatCount": 1, "giftType": 2}}],
		[1, {"chatname": "TideWatcher", "chatmessage": "keep it clean!", "type": "youtube", "event": "superchat",
				"hasDonation": "$5.00", "donoValue": 5}],
		[1, {"chatname": "KickKid", "chatmessage": "dump it all", "type": "kick", "event": "gift", "hasDonation": "100 KICKs"}],
		[2, {"event": {"source": "YouTube", "type": "SuperChat"}, "data": {"user": {"name": "Deep Blue"},
				"decimalAmount": 10.0, "amount": "$10.00", "message": "clean please"}}],
		[1, {"chatname": "MarinaFB", "chatmessage": "!clean", "type": "facebook", "userid": "fb1", "event": false}],
		[0, {"event": "gift", "data": {"uniqueId": "spooky", "nickname": "SpookyFin", "giftName": "Skull",
				"diamondCount": 600, "repeatCount": 1, "giftType": 2}}],
		[2, {"event": {"source": "Kick", "type": "ChatMessage"}, "data": {"user": {"name": "KickKid"}, "message": "!dump"}}],
		[1, {"chatname": "PixelPirate", "type": "twitch", "event": "cheer", "hasDonation": "500 bits", "chatmessage": "clean"}],
	]
	var shot: int = 0
	for k: int in messages.size():
		var row: Array = messages[k]
		servers[int(row[0])].send(row[1])
		var wait_end: int = Time.get_ticks_msec() + 2600
		while Time.get_ticks_msec() < wait_end:
			pump.call()
			await get_tree().process_frame
		if k % 2 == 1:
			_save("fake_%02d.png" % shot)
			shot += 1
	var end_wait: int = Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < end_wait:
		pump.call()
		await get_tree().process_frame
	_save("fake_%02d_board.png" % shot)
	shot += 1
	# Free for viewers: follows and likes, the way each bridge sends them. The
	# second Reef follow and the lagging totals must not count again.
	var free: Array = [
		[0, {"event": "follow", "data": {"uniqueId": "reefrider", "nickname": "ReefRider"}}],
		[0, {"event": "like", "data": {"uniqueId": "taptap", "nickname": "TapTap", "likeCount": 15, "totalLikeCount": 5015}}],
		[0, {"event": "like", "data": {"uniqueId": "kelpy", "nickname": "Kelpy", "likeCount": 12, "totalLikeCount": 5142}}],
		[0, {"event": "follow", "data": {"uniqueId": "reefrider", "nickname": "ReefRider"}}],
		[1, {"type": "youtube", "event": "likes_update", "meta": 300}],
		[1, {"type": "youtube", "event": "likes_update", "meta": 308}],
		[2, {"event": {"source": "YouTube", "type": "StatisticsUpdated"}, "data": {"likeCount": 306}}],
		[2, {"event": {"source": "Kick", "type": "Follow"}, "data": {"user": {"id": "44", "name": "KickKid"}}}],
	]
	for row: Array in free:
		servers[int(row[0])].send(row[1])
	for wait_ms: int in [1500, 2500, 8000]:
		var free_end: int = Time.get_ticks_msec() + wait_ms
		while Time.get_ticks_msec() < free_end:
			pump.call()
			await get_tree().process_frame
		_save("fake_%02d_free.png" % shot)
		shot += 1
	print("[DevCapture] fake chats: %d follows (want 2), %d repeats (want 1), %d likes (want 150), %d + %d still waiting" % [
			m.social.follows, m.social.repeats, m.social.likes, m.social.waiting_follows(), m.social.waiting_likes()])
	# The TikTok bridge goes away: its pill turns yellow ("reconnecting") and a
	# toast says so. Then it comes back and the game reconnects by itself.
	servers[0].stop()
	var drop_end: int = Time.get_ticks_msec() + 1800
	while Time.get_ticks_msec() < drop_end:
		pump.call()
		await get_tree().process_frame
	_save("fake_%02d_dropped.png" % shot)
	print("[DevCapture] fake chats: TikTok bridge gone, its pill says: %s" % m.sources[0].status_text)
	servers[0].listen_again()
	var back_end: int = Time.get_ticks_msec() + 8000
	while Time.get_ticks_msec() < back_end and m.sources[0].status != StreamAdapter.Status.CONNECTED:
		pump.call()
		await get_tree().process_frame
	print("[DevCapture] fake chats: TikTok bridge back after %.1f s: %s" % [
			float(Time.get_ticks_msec() - drop_end + 1800) / 1000.0, m.sources[0].status_text])
	var per := PackedStringArray()
	for platform: String in m.stats.by_platform:
		per.append("%s %d" % [platform, m.stats.by_platform[platform]])
	var pills := PackedStringArray()
	for a: StreamAdapter in m.status_adapters():
		pills.append("%s: %s" % [a.label(), a.status_text])
	print("[DevCapture] fake chats: %d events received (sent %d), pieces by platform: %s" % [m.received - received0,
			messages.size(), ", ".join(per)])
	print("[DevCapture] fake chats pills: %s" % " | ".join(pills))
	for s: LocalChatServer in servers:
		s.stop()


func _run_stream_events() -> void:
	var m: StreamManager = _world.stream
	var ev: ChatEvents = _world.chat_events
	EventBus.stream_event_finished.connect(_on_chat_finished)
	_view(Vector3(0.0, 38.0, 46.0))
	await _seconds(0.3)
	# A camera of its own that follows each event from behind your boat.
	var cam: Camera3D = _closeup_camera()
	var boat: Boat = _world.player_control.boat
	var n: int = 0
	for kind: StringName in [&"help", &"sabotage"]:
		for d: StreamEventDef in m.def.events_of(kind):
			if _only_events.size() > 0 and not _only_events.has(String(d.id)):
				continue
			var percent0: float = _world.field.percent_cleaned()
			m.simulator.send(CHAT_NAMES[n % CHAT_NAMES.size()], kind, d.tier)
			var t0: int = Time.get_ticks_msec()
			while ev.running() == 0 and Time.get_ticks_msec() - t0 < 6000:
				await get_tree().process_frame
			var start: int = Time.get_ticks_msec()
			var shot: int = 0
			var big: bool = d.tier >= 4
			var back: float = 52.0 if big else 26.0
			var up: float = 30.0 if big else 13.0
			var aim: Vector3 = ev.focus()
			while (ev.running() > 0 or shot < CHAT_SHOTS.size()) and Time.get_ticks_msec() - start < int(CHAT_EVENT_MAX * 1000.0):
				aim = aim.lerp(ev.focus(), 0.08)
				var flat := Vector3(aim.x - boat.global_position.x, 0.0, aim.z - boat.global_position.z)
				var away: Vector3 = flat.normalized() if flat.length() > 1.0 else Vector3.BACK
				cam.global_position = aim - away * back + Vector3.UP * up
				cam.look_at(aim + Vector3.DOWN * 3.0, Vector3.UP)
				await get_tree().process_frame
				if shot < CHAT_SHOTS.size() and Time.get_ticks_msec() - start >= int(CHAT_SHOTS[shot] * 1000.0):
					_save("chat_%02d_%s_%d.png" % [n, d.id, shot])
					shot += 1
			print("[DevCapture] chat %s took %.1f s, %% cleaned %.4f -> %.4f" % [d.id,
					float(Time.get_ticks_msec() - start) / 1000.0, percent0, _world.field.percent_cleaned()])
			n += 1
			await _seconds(2.5)
	cam.queue_free()
	_view(Vector3(0.0, 38.0, 46.0))
	for line: String in _chat_results:
		print("[DevCapture] chat result: ", line)
	print("[DevCapture] chat checks %d (slowest %.1f ms), moved %d, trimmed %d, sea parted %d" % [ev.checks,
			ev.check_ms_max, ev.moved, ev.trimmed, ev.rescues])


## --chaos=SECONDS: Chaos Mode (spec: "10 minutes of Chaos Mode with no
## softlocks, crashes, or frame drops below target"). The boat circles in a
## cleared bay, so any squeeze on its open water comes from the chat. Prints a
## line and saves a screenshot every minute.
func _run_chaos() -> void:
	var m: StreamManager = _world.stream
	var ev: ChatEvents = _world.chat_events
	var boat: Boat = _world.player_control.boat
	var field: TrashField = _world.field
	var renderer: TrashRenderer = _world.trash_renderer
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	field.clear_nearest(Vector2(boat.global_position.x, boat.global_position.z), 1 << 30, CHAOS_BAY)
	_view(Vector3(0.0, 40.0, 50.0))
	boat.read_input = false
	boat.throttle = CHAOS_THROTTLE
	boat.steer = CHAOS_STEER
	await _seconds(2.0)
	var pass_limit: int = maxi(field.navigable_threshold, boat.boat_def.plough_max_cell)
	var visited := PackedByteArray()
	var start_room: int = _room(field, boat, pass_limit, m.def.min_escape_area, visited)
	# Half a minute without chat first, to compare frame times against.
	var base_ms: PackedFloat32Array = await _sail_for(30.0)
	m.simulator.chaos = true
	if _chaos_rate > 0.0:
		m.simulator.chaos_per_minute = _chaos_rate
	var all_ms := PackedFloat32Array()
	var minute_ms := PackedFloat32Array()
	var t0: int = Time.get_ticks_msec()
	var next_report: float = CHAOS_REPORT
	var min_room: int = 1 << 30
	var squeezed: float = 0.0
	var room_wait: float = 0.0
	var last := Time.get_ticks_usec()
	var report: int = 0
	var percent_low: float = 100.0
	var percent_high: float = 0.0
	var peak_instances: int = 0
	var rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var cpu_sum: float = 0.0
	var cpu_max: float = 0.0
	var phys_sum: float = 0.0
	var gpu_sum: float = 0.0
	var gpu_max: float = 0.0
	var skip_frames: int = 0
	while float(Time.get_ticks_msec() - t0) / 1000.0 < _chaos_seconds:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt: float = float(now - last) / 1e6
		last = now
		if skip_frames > 0:
			# Saving the minute's screenshot stalls this test tool for a moment
			# (reading the picture back and writing the file): not the game's
			# time. The timing monitors lag a frame, so two frames are left out.
			skip_frames -= 1
			continue
		all_ms.append(dt * 1000.0)
		minute_ms.append(dt * 1000.0)
		var cpu: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu_sum += cpu
		cpu_max = maxf(cpu_max, cpu)
		phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		gpu_sum += gpu
		gpu_max = maxf(gpu_max, gpu)
		peak_instances = maxi(peak_instances, renderer.stat_instances)
		room_wait -= dt
		if room_wait <= 0.0:
			room_wait = CHAOS_ROOM_CHECK
			var room: int = _room(field, boat, pass_limit, m.def.min_escape_area, visited)
			min_room = mini(min_room, room)
			if room < mini(start_room, m.def.min_escape_area):
				squeezed += CHAOS_ROOM_CHECK
		var pct: float = field.percent_cleaned()
		percent_low = minf(percent_low, pct)
		percent_high = maxf(percent_high, pct)
		var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
		if secs >= next_report:
			next_report += CHAOS_REPORT
			_save("chaos_%02d.png" % report)
			skip_frames = 2
			report += 1
			print("[DevCapture] chaos %3.0f s: got %d, merged %d, helped %s, dumped %s, shield hits %d, running %d, waiting %d, sea parted %d, least room %d, drawn %s (peak %s), tidied %d, scripts %.1f ms (worst %.0f), physics %.1f ms, GPU %.1f ms (worst %.0f), this minute %s" % [
					secs, m.received, m.queue.merges, Economy.group_digits(m.stats.helped),
					Economy.group_digits(m.stats.dumped), m.stats.blocked, ev.running(), m.queue.waiting.size(), ev.rescues,
					min_room, Economy.group_digits(renderer.stat_instances), Economy.group_digits(peak_instances),
					renderer.stat_compactions, cpu_sum / float(maxi(minute_ms.size(), 1)), cpu_max,
					phys_sum / float(maxi(minute_ms.size(), 1)), gpu_sum / float(maxi(minute_ms.size(), 1)), gpu_max,
					_fps_text(minute_ms)])
			print("[DevCapture] chaos counts: nodes %d, objects in view %d, draw calls %d, triangles %s" % [
					get_tree().get_node_count(), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
					int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
					Economy.group_digits(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))])
			minute_ms.clear()
			cpu_sum = 0.0
			cpu_max = 0.0
			phys_sum = 0.0
			gpu_sum = 0.0
			gpu_max = 0.0
	m.simulator.chaos = false
	boat.throttle = 0.0
	boat.steer = 0.0
	print("[DevCapture] chaos baseline (no chat): %s; event models built at load in %.0f ms" % [_fps_text(base_ms), ev.prebuild_ms])
	print("[DevCapture] chaos done: %.0f s, %d events (%d sent), %d merges, %d help / %d sabotage / %d shield hits, room at start %d, least room %d (goal %d), squeezed %.0f s, sea parted %d, trap checks %d (slowest %.1f ms), moved %d, trimmed %d, cleaned %.4f..%.4f%%, chunks tidied %d, whole run %s" % [
			_chaos_seconds, m.received, m.simulator.chaos_sent, m.queue.merges, m.stats.help_events,
			m.stats.sabotage_events, m.stats.blocked, start_room, min_room, mini(start_room, m.def.min_escape_area),
			squeezed, ev.rescues, ev.checks, ev.check_ms_max, ev.moved, ev.trimmed, percent_low, percent_high,
			renderer.stat_compactions, _fps_text(all_ms)])


## How much open water the boat can reach (cells, counting up to `cap`).
static func _room(field: TrashField, boat: Boat, pass_limit: int, cap: int, visited: PackedByteArray) -> int:
	var bc: Vector2i = field.world_to_cell(boat.global_position.x, boat.global_position.z)
	var start: int = field.index_of(bc.clamp(Vector2i.ZERO, Vector2i(field.size - 1, field.size - 1)))
	return DumpPlanner.reach(field.count, field.size, start, pass_limit, cap, visited)


## Lets `seconds` go by, returning every frame's time (ms).
func _sail_for(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var t0: int = Time.get_ticks_msec()
	var last := Time.get_ticks_usec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < seconds:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		out.append(float(now - last) / 1000.0)
		last = now
	return out


## "avg 84 fps, 1% low 61 fps, worst 25 ms, 0.3% slower than 60 fps".
static func _fps_text(ms: PackedFloat32Array) -> String:
	if ms.size() < 10:
		return "-"
	var sorted: PackedFloat32Array = ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	var slow: int = 0
	for v: float in ms:
		total += v
		if v > 1000.0 / 60.0:
			slow += 1
	var low_ms: float = sorted[mini(int(float(sorted.size()) * 0.99), sorted.size() - 1)]
	return "avg %.0f fps, 1%% low %.0f fps, worst %.1f ms, %.2f%% of frames slower than 60 fps" % [
			1000.0 * float(ms.size()) / total, 1000.0 / low_ms, sorted[sorted.size() - 1],
			100.0 * float(slow) / float(ms.size())]
