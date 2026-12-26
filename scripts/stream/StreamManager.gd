class_name StreamManager
extends Node
## The heart of streamer integration (spec section 13.1).
##   1. Chat sources (StreamAdapter) hand it normalized events: the F2
##      simulator always, plus every chat switched on in Settings > Stream
##      (Twitch, TikTok, Social Stream Ninja, Streamer.bot, another bridge),
##      all at once if you like. Each event names its platform.
##   2. Every name is cleaned (ChatText) before anything shows it.
##   3. Events wait in a StreamQueue (tiers, flood merging, sabotage cap).
##   4. Ready events start together: ChatEvents shows them in the world. A Chat
##      Shield (Streamer skill) softens a sabotage without cancelling it.
##   Follows and likes take their own way (ChatSocial): they are free, so
##      they never use a paid event's place, the sabotage limit or the shield.
##   5. When one is over, StreamStats credits the viewers (tug-of-war,
##      leaderboards).
## Lives under World with process mode ALWAYS, so connections stay alive in
## menus; events only start while you're playing (or shopping).

var def: StreamDef
var rules: ChatRules
## The streamer's prices (Settings.event_prices), shared by the rules and queue.
var prices: ChatPrices
var queue: StreamQueue
## New followers and stream likes.
var social: ChatSocial
var stats := StreamStats.new()
var simulator: SimulatorAdapter
## The real chats switched on (empty = simulator only).
var sources: Array[StreamAdapter] = []
## Each source's settings when it was made (a change rebuilds only that one).
var _source_keys := PackedStringArray()
var events: ChatEvents
## Steady clock (s) the queue runs on.
var clock: float = 0.0
## Events received so far (the F2 panel).
var received: int = 0
## Gifts under the cheapest price still get a shout-out, not a paid act.
var too_small: int = 0
var teams: TeamTides
var _last_start: float = -INF
var _thanks: int = 0
var _last_giver: String = ""
var _thanks_wait: float = 0.0
signal gift_thanks(viewer: String, count: int)

var _blocked_words := PackedStringArray()
var _shield_wait: float = 0.0
var _shield_was_ready: bool = false
var _incoming: Array[Dictionary] = []
var _can_run := Callable()
var _changing_oceans: bool = false


## Chat belongs to the whole play session. Move it between worlds without
## dropping connections, pending gifts, leaderboards or viewer cooldowns.
func leave_ocean() -> void:
	_changing_oceans = true
	events.finished.disconnect(_on_event_finished)
	events = null
	_can_run = Callable()
	get_parent().remove_child(self)


func setup(stream_def: StreamDef, chat_events: ChatEvents) -> void:
	def = stream_def
	events = chat_events
	_can_run = events.can_run
	events.finished.connect(_on_event_finished)
	if _changing_oceans:
		_changing_oceans = false
		return
	name = "StreamManager"
	process_mode = Node.PROCESS_MODE_ALWAYS
	rules = ChatRules.new(def)
	queue = StreamQueue.new(def)
	social = ChatSocial.new(def)
	prices = ChatPrices.new(def)
	rules.prices = prices
	queue.prices = prices
	simulator = SimulatorAdapter.new(def, rules)
	EventBus.settings_changed.connect(_on_settings_changed)
	# The Settings menu's Stream page finds us here (status, Reconnect).
	add_to_group(&"stream_manager")
	_apply_settings(true)


func _exit_tree() -> void:
	if _changing_oceans:
		return
	for a: StreamAdapter in sources:
		a.close()


## A chat event from anywhere (adapters, tests): cleaned up and queued.
func push(e: Dictionary) -> void:
	if e.has("social"):
		_push_social(e)
		return
	_prepare_gift(e)
	_queue_gift(e)


func _prepare_gift(e: Dictionary) -> void:
	received += 1
	e["user"] = ChatText.clean_name(String(e.get("user", "")), def.name_max_length, _blocked_words,
			def.anonymous_name)
	# Messages are only read for "clean"/"dump"; never shown, but kept tidy.
	e["message"] = String(e.get("message", "")).substr(0, 200)
	# What the viewer gave ("sent 3 Roses") is shown: it gets the name rules.
	if e.has("shown"):
		e["shown"] = ChatText.clean_name(String(e["shown"]), def.shown_max_length, _blocked_words, "")
	var platform: String = String(e.get("source", "")).to_lower().strip_edges()
	e["source"] = platform if not platform.is_empty() else "chat"
	# Count the gift before a queue merge can change its name or side.
	if teams != null and not (e.has("forced_tier") and e.get("raw_type") == "command"):
		teams.contribute(StringName(e["kind"]), String(e["source"]), String(e["user"]), def.gift_points)


func _queue_gift(e: Dictionary) -> void:
	if not queue.push(e):
		too_small += 1
		_thanks += 1
		_last_giver = String(e["user"])


## A follow or some likes. A name we don't know stays empty here.
func _push_social(e: Dictionary) -> void:
	e["user"] = ChatText.clean_name(String(e.get("user", "")), def.name_max_length, _blocked_words, "")
	var platform: String = String(e.get("source", "")).to_lower().strip_edges()
	e["source"] = platform if not platform.is_empty() else "chat"
	social.add(e, teams)


## The Chat Shield (Streamer skill): owned, and charged?
func shield_owned() -> bool:
	return GameState.progress != null and GameState.progress.perk(&"perk_chat_shield")


func shield_ready() -> bool:
	return shield_owned() and _shield_wait <= 0.0


## 0..1 how charged the shield is (the HUD badge).
func shield_charge() -> float:
	if not shield_owned():
		return 0.0
	return 1.0 - clampf(_shield_wait / maxf(def.shield_recharge, 0.01), 0.0, 1.0)


## The chats to show in the HUD pills and Settings: the real ones switched
## on, or just the simulator.
func status_adapters() -> Array[StreamAdapter]:
	if sources.is_empty():
		var only: Array[StreamAdapter] = [simulator]
		return only
	return sources


func _process(delta: float) -> void:
	clock += delta
	_incoming.clear()
	simulator.poll(delta, clock, _incoming)
	for a: StreamAdapter in sources:
		a.poll(delta, clock, _incoming)
		if a.lost_connection:
			a.lost_connection = false
			EventBus.toast_requested.emit("Lost the %s chat connection. Reconnecting..." % a.label(), &"warning")
	# The shield recharges while you play.
	if GameState.simulation_running():
		_shield_wait = maxf(_shield_wait - delta, 0.0)
	var charged: bool = shield_ready()
	if charged != _shield_was_ready:
		_shield_was_ready = charged
		EventBus.chat_shield_changed.emit(charged)
	# Tick existing rests before dispatch so a new launch gets the full rest.
	# A pending goal can still upgrade from this frame's entire bridge batch.
	if teams != null and _may_start():
		teams.advance(delta, queue)
	for e: Dictionary in _incoming:
		if e.has("social"):
			_push_social(e)
		else:
			_prepare_gift(e)
	# Only gifts that really have to wait should combine. Newly earned goals
	# join behind the gifts that earned them, not in place of those gifts.
	_dispatch()
	for e: Dictionary in _incoming:
		if not e.has("social"):
			_queue_gift(e)
			_dispatch()
	if _may_start():
		if teams != null:
			teams.advance(0.0, queue)
			_dispatch()
		_thanks_wait = maxf(_thanks_wait - delta, 0.0)
		if _thanks > 0 and _thanks_wait <= 0.0:
			gift_thanks.emit(_last_giver, _thanks)
			_thanks = 0
			_thanks_wait = def.alert_seconds
	_drop_social(delta)


## Starts the next follower's and the next likes' balloon, one of each at a time.
func _drop_social(delta: float) -> void:
	social.tick(delta)
	if not _may_start():
		return
	for what: StringName in [ChatSocial.FOLLOW, ChatSocial.LIKE]:
		if events.social_running(what):
			continue
		var e: Dictionary = social.next(what)
		if not e.is_empty():
			events.run(e)
			EventBus.stream_event.emit(e)


func _dispatch() -> void:
	while not queue.waiting.is_empty() and events.running() < def.max_running and _may_start():
		if clock - _last_start < Settings.event_gap:
			break
		var e: Dictionary = queue.next(clock, _can_run)
		if e.is_empty():
			break
		_start(e)


func _may_start() -> bool:
	if Settings.chat_paused or get_tree().paused:
		return false
	return GameState.simulation_running()


func _start(e: Dictionary) -> void:
	var kind: StringName = StringName(String(e["kind"]))
	if e.get("team", false):
		teams.dispatched(kind)
	e["def"] = def.event_for(kind, int(e["tier"]))
	_last_start = clock
	var power: float = float(e["strength"]) * Settings.event_power
	if kind == &"sabotage":
		power *= Settings.dump_power
		if shield_ready():
			e["shielded"] = true
			power *= def.shield_share
			_shield_wait = def.shield_recharge
			stats.blocked += 1
			events.deflect()
	# Keep the viewer, tier, sound and models. Only the load gets lighter.
	e["strength"] = power
	events.run(e)
	EventBus.stream_event.emit(e)


func _on_event_finished(e: Dictionary, pieces: int) -> void:
	if e.has("social"):
		social.landed(e, pieces)
	stats.credit(e, pieces)
	EventBus.stream_event_finished.emit(e, pieces)
	EventBus.stream_stats_changed.emit()


# =============================================================================
# Settings > Stream
# =============================================================================

func _on_settings_changed(section: StringName, key: StringName) -> void:
	if section == &"stream":
		var reconnect: bool = key in [&"twitch_on", &"twitch_channel", &"tiktok_on", &"tiktok_url", &"social_on",
				&"social_session", &"streamerbot_on", &"streamerbot_url", &"custom_on", &"custom_platform",
				&"websocket_url", &"websocket_format", &"ws_user_field", &"ws_amount_field", &"ws_count_field",
				&"ws_kind_field", &"ws_type_field", &"ws_message_field", &"ws_platform_field", &"sabotage_gifts"]
		_apply_settings(reconnect)


## Copies the chat rules in, and (re)connects the chosen chat if needed.
func _apply_settings(reconnect: bool) -> void:
	rules.commands_enabled = Settings.free_chat_commands
	if Settings.team_tides and teams == null:
		teams = TeamTides.new(def)
	elif not Settings.team_tides and teams != null:
		queue.clear_teams()
		teams = null
	rules.command_cooldown = Settings.command_cooldown
	rules.default_kind = &"sabotage" if Settings.default_kind == 1 else &"help"
	rules.sabotage_gifts = ChatText.parse_word_list(Settings.sabotage_gifts)
	prices.load_saved(Settings.event_prices)
	social.follows_on = Settings.follow_trash
	social.likes_on = Settings.like_trash
	social.follow_pieces = Settings.follow_pieces
	social.like_pieces = Settings.like_pieces
	social.forget_switched_off()
	_blocked_words = ChatText.parse_word_list(Settings.blocked_words)
	# The Streamer branch of the Sea Chart opens with Streamer Mode or a real chat.
	GameState.features[&"streamer"] = Settings.streamer_mode or Settings.any_chat_on()
	if not reconnect:
		return
	_sync_sources(false)


## The Reconnect button: drops every chat and connects again.
func reconnect_now() -> void:
	_sync_sources(true)


## Makes `sources` match Settings: a chat switched off is closed, a new one
## starts, and one whose settings changed is rebuilt. The others keep their
## connection (changing TikTok's address never blips your Twitch chat).
## `force` rebuilds them all.
func _sync_sources(force: bool) -> void:
	var wanted := PackedStringArray()
	if Settings.twitch_on:
		wanted.append("twitch|" + Settings.twitch_channel)
	if Settings.tiktok_on:
		wanted.append("tiktok|" + Settings.tiktok_url)
	if Settings.social_on:
		wanted.append("social|" + Settings.social_session)
	if Settings.streamerbot_on:
		wanted.append("streamerbot|" + Settings.streamerbot_url)
	if Settings.custom_on:
		wanted.append("|".join(PackedStringArray(["custom", Settings.websocket_url, str(Settings.websocket_format),
				Settings.custom_platform, Settings.ws_user_field, Settings.ws_amount_field, Settings.ws_count_field,
				Settings.ws_kind_field, Settings.ws_type_field, Settings.ws_message_field, Settings.ws_platform_field,
				Settings.sabotage_gifts])))
	var kept: Array[StreamAdapter] = []
	var kept_keys := PackedStringArray()
	for k: int in sources.size():
		if not force and wanted.has(_source_keys[k]):
			kept.append(sources[k])
			kept_keys.append(_source_keys[k])
		else:
			sources[k].close()
	sources.clear()
	_source_keys.clear()
	for key: String in wanted:
		var at: int = kept_keys.find(key)
		var a: StreamAdapter = kept[at] if at >= 0 else _make_source(key.get_slice("|", 0))
		if at < 0:
			a.start()
		sources.append(a)
		_source_keys.append(key)
	EventBus.stream_connection_changed.emit(&"chat", not sources.is_empty())


## A new chat source of one kind, set up from Settings.
func _make_source(kind: String) -> StreamAdapter:
	match kind:
		"twitch":
			return TwitchAdapter.new(def, rules, Settings.twitch_channel)
		"tiktok":
			var tt := WebSocketAdapter.new(def, rules, Settings.tiktok_url, null, WebSocketAdapter.Format.TIKTOK, "TikTok")
			tt.setup_hint = "Type your TikTok bridge app's address in Settings > Stream."
			return tt
		"social":
			var sn := WebSocketAdapter.new(def, rules, social_stream_address(Settings.social_session), null,
					WebSocketAdapter.Format.SOCIAL_STREAM, "Social Stream")
			sn.setup_hint = "Paste your Social Stream Ninja session ID in Settings > Stream."
			return sn
		"streamerbot":
			var sb := WebSocketAdapter.new(def, rules, Settings.streamerbot_url, null,
					WebSocketAdapter.Format.STREAMER_BOT, "Streamer.bot")
			sb.setup_hint = "Type Streamer.bot's WebSocket address in Settings > Stream."
			return sb
	var custom: Dictionary = {"user": Settings.ws_user_field, "amount": Settings.ws_amount_field,
			"count": Settings.ws_count_field, "kind": Settings.ws_kind_field,
			"type": Settings.ws_type_field, "message": Settings.ws_message_field,
			"platform": Settings.ws_platform_field}
	var map: ChatRules.JsonMap = WebSocketAdapter.map_for(Settings.websocket_format, custom,
			ChatText.parse_word_list(Settings.sabotage_gifts), Settings.custom_platform)
	var name_text: String = def.platform_name(map.platform) if map.platform != "chat" else "Bridge"
	return WebSocketAdapter.new(def, rules, Settings.websocket_url, map, Settings.websocket_format, name_text)


## Social Stream Ninja: a session ID becomes its relay address; a full
## ws:// or wss:// address is used as typed.
func social_stream_address(session: String) -> String:
	var s: String = session.strip_edges()
	if s.is_empty() or s.contains("://"):
		return s
	return def.social_stream_url % s.uri_encode()
