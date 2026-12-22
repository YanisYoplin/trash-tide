class_name LocalChatServer
extends RefCounted
## A pretend chat bridge on this computer (127.0.0.1 only), for tests and dev
## runs: it listens on a free port, accepts one WebSocket connection, records
## what the game sends (Twitch logins, Streamer.bot "Subscribe" requests) and
## can send messages back. It never talks to the internet.
## Pure: no nodes, no autoloads (the tests use it too).

## Ports tried, in order (the first free one is used).
const FIRST_PORT: int = 47231
const LAST_PORT: int = 47259

var tcp := TCPServer.new()
var port: int = 0
var peer: WebSocketPeer
## Every text message the game sent us.
var got := PackedStringArray()


## Listens again on the port it had (after stop()); false if that failed.
func listen_again() -> bool:
	return port > 0 and tcp.listen(port, "127.0.0.1") == OK


## Starts listening; false if no port in the range was free.
func listen() -> bool:
	for p: int in range(FIRST_PORT, LAST_PORT + 1):
		if tcp.listen(p, "127.0.0.1") == OK:
			port = p
			return true
	return false


## "ws://127.0.0.1:47231/" (what to type into Settings > Stream).
func address() -> String:
	return "ws://127.0.0.1:%d/" % port


## Call often: accepts the connection and collects what the game sent. Like
## a real bridge, a newer connection (the game reconnecting) takes over.
func poll() -> void:
	if tcp.is_connection_available():
		if peer != null:
			peer.close()
		peer = WebSocketPeer.new()
		peer.accept_stream(tcp.take_connection())
	if peer != null:
		peer.poll()
		while peer.get_available_packet_count() > 0:
			got.append(peer.get_packet().get_string_from_utf8())


func is_open() -> bool:
	return peer != null and peer.get_ready_state() == WebSocketPeer.STATE_OPEN


## Sends one message (a Dictionary or Array is sent as JSON).
func send(message: Variant) -> void:
	if is_open():
		peer.send_text(message if message is String else JSON.stringify(message))


## Hangs up on the game (it should notice and reconnect by itself).
func drop() -> void:
	if peer != null:
		peer.close()
		for k: int in 20:
			peer.poll()
			OS.delay_msec(2)
		peer = null


func stop() -> void:
	drop()
	tcp.stop()
