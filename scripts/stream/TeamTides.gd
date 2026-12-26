class_name TeamTides
extends RefCounted
## One session's shared goals. StreamManager ticks these only in live play.
## Points aren't money: they can never buy a tier in the streamer's price list.

class TeamMeter:
	var kind: StringName
	var points: int = 0
	var rest: float = 0.0
	var _shares: Dictionary[String, int] = {}

	func _init(which: StringName) -> void:
		kind = which

	func add(platform: String, viewer: String, count: int) -> void:
		if count <= 0:
			return
		var key: String = platform + "\t" + viewer
		_shares[key] = _shares.get(key, 0) + count
		points += count

	## One launch for the whole crowd, not hundreds of simultaneous acts.
	## A second full meter before launch upgrades the act by one tier.
	func advance(delta: float, d: StreamDef, queue: StreamQueue) -> void:
		rest = maxf(rest - delta, 0.0)
		if rest > 0.0 or points < d.team_goal:
			return
		var users: Array = []
		var best: int = 0
		var lead: String = d.anonymous_name
		var source: String = ""
		var platforms: Dictionary[String, bool] = {}
		for key: String in _shares:
			var platform: String = key.get_slice("\t", 0)
			var viewer: String = key.get_slice("\t", 1)
			platforms[platform] = true
			users.append([viewer, _shares[key], platform])
			if not viewer.is_empty() and _shares[key] > best:
				lead = viewer
				source = platform
				best = _shares[key]
		var tier: int = d.team_tier + int(points >= d.team_goal * 2)
		queue.append_act({"kind": String(kind), "raw_type": "team", "tier": tier,
				"source": source if best > 0 else users[0][2], "user": lead, "users": users,
				"amount": points, "merged": 1, "platforms": platforms.size(),
				"strength": 1.0, "paid": {}, "team": true})
		points = 0
		_shares.clear()
		rest = d.team_rest


var help := TeamMeter.new(&"help")
var sabotage := TeamMeter.new(&"sabotage")
var vote_left: float = 0.0
var challenge_left: float = 0.0
var winner: StringName = &""
var boosts: int = 0
var storms: int = 0
var _voters: Dictionary[String, bool] = {}
var _def: StreamDef


func _init(stream_def: StreamDef) -> void:
	_def = stream_def


func contribute(kind: StringName, source: String, user: String, points: int) -> void:
	var side: TeamMeter = help if kind == &"help" else sabotage
	side.add(source, user, points * (_def.challenge_factor if winner == kind else 1))


## The streamer opens one poll at a time. A tie (including silence) is calm.
func open_vote() -> void:
	if vote_left > 0.0 or challenge_left > 0.0:
		return
	boosts = 0
	storms = 0
	vote_left = _def.vote_seconds


func vote(key: String, choice: String) -> void:
	if vote_left <= 0.0 or key.is_empty() or _voters.has(key):
		return
	if choice == "!boost":
		boosts += 1
	elif choice == "!storm":
		storms += 1
	else:
		return
	_voters[key] = true


func advance(delta: float, queue: StreamQueue) -> void:
	help.advance(delta, _def, queue)
	sabotage.advance(delta, _def, queue)
	if vote_left > 0.0:
		vote_left = maxf(vote_left - delta, 0.0)
		if vote_left <= 0.0:
			_voters.clear()
			if boosts != storms:
				winner = &"help" if boosts > storms else &"sabotage"
				challenge_left = _def.challenge_seconds
	elif challenge_left > 0.0:
		challenge_left = maxf(challenge_left - delta, 0.0)
		if challenge_left <= 0.0:
			winner = &""
