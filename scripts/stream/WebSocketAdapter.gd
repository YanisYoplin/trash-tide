class_name WebSocketAdapter
extends StreamAdapter
## Listens to a chat "bridge" (spec section 13.1): an app that reads a
## platform's live chat and passes it on as WebSocket messages. We never run
## a server of our own: we connect to theirs. Every text message is read as
## JSON (a list of messages in one packet works too) by the reader for its
## format:
##   TIKTOK         TikTok LIVE gifts, chat and subs from a TikTok bridge app
##                  (TikTok-Live-Connector style: {"event": "gift", "data": {...}})
##   SOCIAL_STREAM  Social Stream Ninja: TikTok, YouTube, Kick, Facebook and
##                  more through one connection, each message names its platform
##   STREAMER_BOT   Streamer.bot's local server: YouTube and Kick (we send a
##                  "Subscribe" request first, it sends nothing until asked)
##   SIMPLE         {"user": "Bob", "kind": "help", "amount": 100, "platform": "kick"}
##   CUSTOM         your own field names (Settings > Stream), dots go deeper
## Several of these can be connected at once (StreamManager keeps a list).

enum Format { SIMPLE, TIKTOK, CUSTOM, SOCIAL_STREAM, STREAMER_BOT }

var format: int = Format.SIMPLE
## Field names for SIMPLE / CUSTOM (ChatRules.from_json).
var map := ChatRules.JsonMap.new()
## The name in the status pill and toasts ("TikTok", "Social Stream Ninja"...).
var name_text: String = "WebSocket"
## What Settings > Stream should ask for when the address is missing.
var setup_hint: String = "Type the bridge's address in Settings > Stream (ws://...)"


func _init(stream_def: StreamDef, chat_rules: ChatRules, address: String, json_map: ChatRules.JsonMap = null,
		bridge_format: int = Format.SIMPLE, shown_name: String = "WebSocket") -> void:
	super(stream_def, chat_rules)
	url = address.strip_edges()
	if json_map != null:
		map = json_map
	format = bridge_format
	name_text = shown_name
	match format:
		Format.TIKTOK:
			platform = "tiktok"
		Format.SIMPLE, Format.CUSTOM:
			platform = map.platform


func label() -> String:
	return name_text


func start() -> void:
	if not (url.begins_with("ws://") or url.begins_with("wss://")):
		status = Status.NEEDS_SETUP
		status_text = setup_hint
		return
	super()


func _on_open() -> void:
	# Just "Connected": the address is on the Settings page, and a Social
	# Stream Ninja address holds the private session ID (the HUD is on stream).
	status_text = "Connected"
	if format == Format.STREAMER_BOT:
		send_text(ChatRules.streamerbot_subscribe())


func _on_text(text: String, now: float, out: Array[Dictionary]) -> void:
	# JSON.parse (not parse_string) so a broken message is skipped quietly.
	var json := JSON.new()
	if json.parse(text) != OK:
		return
	var data: Variant = json.data
	if data is Array:
		for item: Variant in data:
			_add(item, now, out)
	else:
		_add(data, now, out)


func _add(item: Variant, now: float, out: Array[Dictionary]) -> void:
	var e: Dictionary = {}
	match format:
		Format.TIKTOK:
			e = rules.from_tiktok(item, now)
		Format.SOCIAL_STREAM:
			e = rules.from_social_stream(item, now)
		Format.STREAMER_BOT:
			e = rules.from_streamerbot(item, now)
		_:
			e = rules.from_json(item, map)
	if not e.is_empty():
		out.append(e)


## The field names for one of Settings' custom-bridge formats (0 simple,
## 1 TikTok-style fields, 2 custom). `platform_id` = what to call messages
## that don't name their platform ("facebook", "chat"...).
static func map_for(format_id: int, custom: Dictionary, sabotage_gift_list: PackedStringArray,
		scale: float, platform_id: String = "chat") -> ChatRules.JsonMap:
	var m := ChatRules.JsonMap.new()
	match format_id:
		1:
			m.event_field = "event"
			m.event_value = "gift"
			m.user_field = "data.nickname"
			m.user_backup_field = "data.uniqueId"
			m.amount_field = "data.diamondCount"
			m.count_field = "data.repeatCount"
			m.kind_field = ""
			m.type_field = "data.giftName"
			m.message_field = ""
			m.streak_end_field = "data.repeatEnd"
			m.streak_type_field = "data.giftType"
		2:
			m.user_field = String(custom.get("user", "user"))
			m.amount_field = String(custom.get("amount", "amount"))
			m.count_field = String(custom.get("count", ""))
			m.kind_field = String(custom.get("kind", "kind"))
			m.type_field = String(custom.get("type", "type"))
			m.message_field = String(custom.get("message", "message"))
			m.platform_field = String(custom.get("platform", ""))
		_:
			m.platform_field = "platform"
	var p: String = platform_id.to_lower().strip_edges()
	m.platform = p if not p.is_empty() else "chat"
	m.amount_scale = scale
	for g: String in sabotage_gift_list:
		m.sabotage_gifts.append(g.to_lower())
	return m
