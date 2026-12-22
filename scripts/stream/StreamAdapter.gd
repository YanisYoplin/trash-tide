class_name StreamAdapter
extends RefCounted
## Where chat events come from (spec section 13.1). Every source looks the
## same to StreamManager: it calls poll() every frame and the source adds
## normalized events (ChatRules.make_event) to `out`.
##   SimulatorAdapter  the F2 panel's buttons and Chaos Mode (always there)
##   TwitchAdapter     Twitch chat: cheers, subs, free event commands
##   WebSocketAdapter  a bridge app: TikTok, Social Stream Ninja (YouTube,
##                     Kick, Facebook...), Streamer.bot, or your own
## Any number can run at once. The network ones share the connecting,
## reconnecting and status code below (a WebSocketPeer with retries that
## wait longer each time).

enum Status { OFF, CONNECTING, CONNECTED, RETRYING, NEEDS_SETUP }

var status: int = Status.OFF
## A short line for the status pill and the Settings page.
var status_text: String = ""
var rules: ChatRules
var def: StreamDef
## The platform this source is for ("twitch", "tiktok"...; "" = it carries
## several, and each event names its own). Colours the status pill's tag.
var platform: String = ""

var url: String = ""
var _ws: WebSocketPeer
var _wait: float = 0.0
var _backoff: float = 1.0
var _connect_time: float = 0.0
var _was_connected: bool = false
## Set when a connection that was working drops: StreamManager shows a toast.
var lost_connection: bool = false


func _init(stream_def: StreamDef, chat_rules: ChatRules) -> void:
	def = stream_def
	rules = chat_rules
	_backoff = def.reconnect_min


## The name in the status pill ("Twitch", "WebSocket", "Simulator").
func label() -> String:
	return "Chat"


## Starts connecting (network sources).
func start() -> void:
	_open()


func close() -> void:
	if _ws != null:
		_ws.close()
		_ws = null
	status = Status.OFF


## Called every frame with the frame time and a steady clock (s).
func poll(delta: float, now: float, out: Array[Dictionary]) -> void:
	if status == Status.RETRYING:
		_wait -= delta
		status_text = "Reconnecting in %d s..." % ceili(maxf(_wait, 0.0))
		if _wait <= 0.0:
			_open()
		return
	if _ws == null:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			_connect_time += delta
			if _connect_time > def.connect_timeout:
				_retry("No answer")
		WebSocketPeer.STATE_OPEN:
			if status == Status.CONNECTING:
				status = Status.CONNECTED
				_was_connected = true
				_backoff = def.reconnect_min
				_on_open()
			while _ws != null and _ws.get_available_packet_count() > 0:
				var packet: PackedByteArray = _ws.get_packet()
				if _ws.was_string_packet():
					_on_text(packet.get_string_from_utf8(), now, out)
		WebSocketPeer.STATE_CLOSED:
			var code: int = _ws.get_close_code()
			_retry("Disconnected" if code < 0 else "Closed (%d)" % code)


func send_text(text: String) -> void:
	if _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(text)


# --- For the network sources to fill in -------------------------------------------

func _on_open() -> void:
	pass


func _on_text(_text: String, _now: float, _out: Array[Dictionary]) -> void:
	pass


# --- Connecting -----------------------------------------------------------------

func _open() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_connect_time = 0.0
	var err: Error = _ws.connect_to_url(url)
	if err != OK:
		_retry("Can't open %s" % url)
		return
	status = Status.CONNECTING
	status_text = "Connecting..."


## Waits, then tries again (1 s, 2 s, 4 s... up to reconnect_max).
func _retry(why: String) -> void:
	if _ws != null:
		_ws.close()
		_ws = null
	if _was_connected:
		lost_connection = true
		_was_connected = false
	status = Status.RETRYING
	_wait = _backoff
	_backoff = minf(_backoff * 2.0, def.reconnect_max)
	status_text = "%s. Reconnecting in %d s..." % [why, ceili(_wait)]
