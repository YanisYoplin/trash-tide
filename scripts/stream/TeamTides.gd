class_name TeamTides
extends RefCounted
## One session's shared goals. StreamManager ticks these only in live play.
## Points aren't money: they can never buy a tier in the streamer's price list.

class TeamMeter:
	var kind: StringName
	var points: int = 0
	var rest: float = 0.0
	var _shares: Dictionary[String, Array] = {}
	var _platforms: Dictionary[String, bool] = {}
	var _best: int = 0
	var _act: Dictionary = {}

	func _init(which: StringName) -> void:
		kind = which

	## The queue holds this same dictionary. Late arrivals can upgrade the
	## waiting show and get credit without rebuilding the whole crowd.
	func add(platform: String, viewer: String, count: int, d: StreamDef) -> void:
		if count <= 0:
			return
		if _act.is_empty():
			_act = {"kind": String(kind), "raw_type": "team", "team": true,
					"user": d.anonymous_name, "source": platform, "users": [],
					"merged": 1, "strength": 1.0, "paid": {}}
		var key: String = platform + "\t" + viewer
		if not _shares.has(key):
			_shares[key] = [viewer, 0, platform]
			_act["users"].append(_shares[key])
			_platforms[platform] = true
			_act["platforms"] = _platforms.size()
		var row: Array = _shares[key]
		row[1] = int(row[1]) + count
		if not viewer.is_empty() and int(row[1]) > _best:
			_best = int(row[1])
			_act["user"] = viewer
			_act["source"] = platform
		points += count
		_act["amount"] = points
		_act["tier"] = d.team_tier + int(points >= d.team_goal * 2)

	func advance(delta: float, d: StreamDef, queue: StreamQueue) -> void:
		rest = maxf(rest - delta, 0.0)
		if rest <= 0.0 and points >= d.team_goal:
			queue.append_act(_act)

	## Leave the launched act's list intact for its eventual leaderboard credit.
	func dispatched(d: StreamDef) -> void:
		_act = {}
		points = 0
		_best = 0
		_shares.clear()
		_platforms.clear()
		rest = d.team_rest


var help := TeamMeter.new(&"help")
var sabotage := TeamMeter.new(&"sabotage")
var _def: StreamDef


func _init(stream_def: StreamDef) -> void:
	_def = stream_def


func contribute(kind: StringName, source: String, user: String, points: int) -> void:
	var side: TeamMeter = help if kind == &"help" else sabotage
	side.add(source, user, points, _def)


func advance(delta: float, queue: StreamQueue) -> void:
	help.advance(delta, _def, queue)
	sabotage.advance(delta, _def, queue)


func dispatched(kind: StringName) -> void:
	var side: TeamMeter = help if kind == &"help" else sabotage
	side.dispatched(_def)
