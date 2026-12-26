class_name StreamStats
extends RefCounted
## What chat did this session (spec section 13.4): the tug-of-war totals
## ("CHAT HELPED: 42,100" vs "CHAT DUMPED: 38,900", in pieces of trash) and
## the Top Helpers / Top Saboteurs leaderboards. A merged event's pieces are
## shared out by how much each viewer gave. Viewers are counted per platform:
## "Sam" on TikTok and "Sam" on Twitch are two rows, each with its tag.
## Pure: no nodes, no autoloads.

var helped: int = 0
var dumped: int = 0
var help_events: int = 0
var sabotage_events: int = 0
## Shield activations. Keep the original save key for earlier voyages.
var blocked: int = 0
## Pieces per viewer, keyed "platform<tab>name".
var _help_by_user: Dictionary[String, int] = {}
var _dump_by_user: Dictionary[String, int] = {}
## Pieces per platform (help + dump), for the F1 overlay and the report.
var by_platform: Dictionary[String, int] = {}


## An event finished: `pieces` were cleaned (help) or dumped (sabotage).
func credit(e: Dictionary, pieces: int) -> void:
	var help: bool = String(e.get("kind", "help")) == "help"
	if help:
		helped += pieces
		help_events += 1
	else:
		dumped += pieces
		if not e.has("social"): # follows and likes are trash, not attacks
			sabotage_events += 1
	var board: Dictionary[String, int] = _help_by_user if help else _dump_by_user
	var users: Array = e.get("users", [[String(e.get("user", "")), 1, String(e.get("source", "chat"))]])
	var total: int = 0
	for pair: Array in users:
		total += maxi(int(pair[1]), 1)
	# Round cumulative shares so the last viewer in a busy room doesn't
	# receive everyone else's rounding remainders.
	var given: int = 0
	var weight: int = 0
	for pair: Array in users:
		weight += maxi(int(pair[1]), 1)
		var share: int = roundi(float(pieces) * float(weight) / float(maxi(total, 1))) - given
		given += share
		var platform: String = String(pair[2]) if pair.size() > 2 else String(e.get("source", "chat"))
		# Likes can come without a name: they count, but not on the board.
		if not String(pair[0]).is_empty():
			var who: String = platform + "\t" + String(pair[0])
			board[who] = board.get(who, 0) + share
		by_platform[platform] = by_platform.get(platform, 0) + share


## The top `n` viewers of one kind as [[name, pieces, platform], ...], most first.
func top(kind: StringName, n: int) -> Array:
	var board: Dictionary[String, int] = _help_by_user if kind == &"help" else _dump_by_user
	var rows: Array = []
	for who: String in board:
		rows.append([who.get_slice("\t", 1), board[who], who.get_slice("\t", 0)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	return rows.slice(0, n)


## For the save file: the totals and each board's best `keep` viewers.
func save_state(keep: int) -> Dictionary:
	return {
		"helped": helped, "dumped": dumped, "help_events": help_events,
		"sabotage_events": sabotage_events, "blocked": blocked,
		"helpers": _best(_help_by_user, keep), "saboteurs": _best(_dump_by_user, keep),
	}


func load_state(d: Dictionary) -> void:
	helped = maxi(SaveCodec.whole(d, "helped", 0), 0)
	dumped = maxi(SaveCodec.whole(d, "dumped", 0), 0)
	help_events = maxi(SaveCodec.whole(d, "help_events", 0), 0)
	sabotage_events = maxi(SaveCodec.whole(d, "sabotage_events", 0), 0)
	blocked = maxi(SaveCodec.whole(d, "blocked", 0), 0)
	_load_board(_help_by_user, SaveCodec.part(d, "helpers"))
	_load_board(_dump_by_user, SaveCodec.part(d, "saboteurs"))


static func _best(board: Dictionary[String, int], keep: int) -> Dictionary:
	var names: Array = board.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return board[a] > board[b])
	var out: Dictionary = {}
	for who: String in names.slice(0, keep):
		out[who] = board[who]
	return out


static func _load_board(board: Dictionary[String, int], saved: Dictionary) -> void:
	board.clear()
	for who: Variant in saved:
		if who is String and saved[who] is int:
			board[who] = saved[who]


## 0..1: how far the tug-of-war rope leans toward help (0.5 = even).
func help_share() -> float:
	var total: int = helped + dumped
	return 0.5 if total == 0 else float(helped) / float(total)
