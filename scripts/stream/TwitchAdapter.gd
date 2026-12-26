class_name TwitchAdapter
extends StreamAdapter
## Reads a Twitch channel's chat (spec section 13.1): anonymously and
## read-only, so it needs nothing but the channel name: no login, no
## password, no Twitch app. It listens for
##   cheers (bits)        amount = bits; "clean"/"dump" in the message picks
##                        help or sabotage, otherwise Settings' default
##   subs and gift subs   each worth what the price menu says (500 Bits)
##   ! commands           all ten events, with per-viewer cooldowns
## Twitch speaks IRC over a WebSocket; TwitchIrc reads the lines.

var channel: String = ""
## Counts chat messages, even when a command is still cooling down.
## Keep the count, not the chat text. A new connection starts at zero.
var messages_read: int = 0
var _joined: bool = false


func _init(stream_def: StreamDef, chat_rules: ChatRules, channel_name: String) -> void:
	super(stream_def, chat_rules)
	url = def.twitch_url
	platform = "twitch"
	channel = channel_name.strip_edges().trim_prefix("#").to_lower()


func label() -> String:
	return "Twitch"


func start() -> void:
	if not is_valid_channel(channel):
		status = Status.NEEDS_SETUP
		status_text = "Type your Twitch channel name in Settings > Stream."
		return
	super()


## Twitch names are 3-25 letters, digits or underscores.
static func is_valid_channel(name_text: String) -> bool:
	if name_text.length() < 3 or name_text.length() > 25:
		return false
	for i: int in name_text.length():
		var c: int = name_text.unicode_at(i)
		if not ((c >= 97 and c <= 122) or (c >= 48 and c <= 57) or c == 95):
			return false
	return true


func _on_open() -> void:
	_joined = false
	messages_read = 0
	status_text = "Joining #%s..." % channel
	send_text("CAP REQ :twitch.tv/tags twitch.tv/commands")
	# "justinfan" + any number is Twitch's read-only guest login.
	send_text("PASS SCHMOOPIIE")
	send_text("NICK justinfan%d" % randi_range(10000, 99999))
	send_text("JOIN #%s" % channel)


func _on_text(text: String, now: float, out: Array[Dictionary]) -> void:
	for line: String in text.split("\n", false):
		var msg: Dictionary = TwitchIrc.parse(line)
		var action: String = String(msg["command"])
		if action in ["JOIN", "ROOMSTATE", "366", "PRIVMSG"]:
			var params: PackedStringArray = msg["params"]
			if not params.has("#" + channel):
				continue
			if action == "PRIVMSG":
				messages_read += 1
			if not _joined or action == "PRIVMSG":
				_joined = true
				status_text = "Reading #%s · %d %s" % [channel, messages_read, "msg" if messages_read == 1 else "msgs"]
		match action:
			"PING":
				send_text("PONG :%s" % String(msg["text"]))
			"RECONNECT":
				_retry("Twitch asked us to reconnect")
				return
			"NOTICE":
				var t: String = String(msg["text"])
				if not t.is_empty():
					status_text = "Twitch says: %s" % t
			_:
				var e: Dictionary = rules.from_twitch(msg, now)
				if not e.is_empty():
					out.append(e)
