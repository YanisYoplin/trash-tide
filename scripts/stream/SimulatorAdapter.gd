class_name SimulatorAdapter
extends StreamAdapter
## The pretend chat (spec section 13.1, the default): the F2 panel's buttons
## send any tier as any name, and Chaos Mode spams random events from made-up
## viewers so you can see how the game copes with a wild chat. It can
## pretend to be any platform (or a mix), to try the platform tags.

## `pretend` value: every event from a random real platform.
const MIXED: String = "mixed"

## Made-up viewers for Chaos Mode (original names, nobody real).
const FAKE_NAMES: PackedStringArray = [
	"BarnacleBob", "Captain_Crumbs", "SeaPickle", "TideTurner", "GullFriend42", "KelpMeKelpYou",
	"DinghyDan", "SaltyPretzel", "BuoyOhBuoy", "PlanktonPal", "WaveyDavey", "ShellShocked",
	"AnchorAnnie", "FlotsamFred", "JetsamJen", "SquidKid", "CoralQueen", "MrMackerel",
	"PortSideSam", "StarboardSue", "BilgeRat9000", "NauticalNelly", "OctoPal", "DeepBlueDot",
]

var chaos: bool = false
var chaos_per_minute: float = 24.0
var chaos_sent: int = 0
## The platform pretend events say they come from ("sim", "tiktok"... or MIXED).
var pretend: String = "sim"
var _chaos_wait: float = 1.0
var _fans: int = 0
var _rng := RandomNumberGenerator.new()
var _pending: Array[Dictionary] = []


func _init(stream_def: StreamDef, chat_rules: ChatRules) -> void:
	super(stream_def, chat_rules)
	chaos_per_minute = def.chaos_per_minute
	status = Status.CONNECTED
	status_text = "Simulator"
	_rng.randomize()


func label() -> String:
	return "Simulator"


func start() -> void:
	status = Status.CONNECTED


## Sends one pretend event of a given tier (1..5) from `user`.
func send(user: String, kind: StringName, tier: int) -> void:
	var e: StreamEventDef = def.event_for(kind, tier)
	var from: String = _platform()
	var amount: int = rules.prices.price(from, e) if e != null else 1
	var ev: Dictionary = ChatRules.make_event(from, user, kind, amount, "simulated", "")
	ev["forced_tier"] = tier
	_pending.append(ev)


## A pretend new follower. Each press is somebody new, whatever the name says.
func follow(user: String) -> void:
	_fans += 1
	_pending.append(ChatRules.make_social("follow", _platform(), user, "pretend%d" % _fans, 1))


## Pretend likes.
func like(user: String, count: int) -> void:
	_pending.append(ChatRules.make_social("like", _platform(), user, user.to_lower(), count))


## Offline load test. Feed a burst through the same parser as the TikTok
## bridge, without opening a connection or touching a real channel.
func team_room() -> void:
	for i: int in 165:
		var viewer: String = "Sailor%d" % i
		var vote: String = "!storm" if i % 3 == 0 else "!boost"
		var ballot: Dictionary = rules.from_tiktok({"event": "chat", "data": {
				"uniqueId": viewer, "comment": vote}}, 0.0)
		if not ballot.is_empty():
			_pending.append(ballot)
		_pending.append(rules.from_tiktok({"event": "like", "data": {
				"uniqueId": viewer, "likeCount": 7}}, 0.0))
		if i % 15 == 0:
			_pending.append(rules.from_tiktok({"event": "follow", "data": {"uniqueId": viewer}}, 0.0))
		if i % 10 == 0:
			_pending.append(rules.from_tiktok({"event": "gift", "data": {
					"uniqueId": viewer, "giftName": "Rose", "diamondCount": 1, "repeatEnd": true}}, 0.0))


## The platform for the next pretend event.
func _platform() -> String:
	if pretend != MIXED:
		return pretend
	var k: int = _rng.randi_range(0, def.platform_ids.size() - 1)
	if def.platform_ids[k] == "sim":
		k = (k + 1) % def.platform_ids.size()
	return def.platform_ids[k]


func poll(delta: float, _now: float, out: Array[Dictionary]) -> void:
	for e: Dictionary in _pending:
		out.append(e)
	_pending.clear()
	if not chaos or chaos_per_minute <= 0.0:
		return
	_chaos_wait -= delta
	while _chaos_wait <= 0.0:
		# Random gaps, about chaos_per_minute a minute on average.
		_chaos_wait += _rng.randf_range(0.2, 1.8) * 60.0 / chaos_per_minute
		var kind: StringName = &"sabotage" if _rng.randf() < def.chaos_sabotage_share else &"help"
		var tier: int = 1 + _rng.rand_weighted(def.chaos_tier_weights)
		var user: String = FAKE_NAMES[_rng.randi_range(0, FAKE_NAMES.size() - 1)]
		var e: StreamEventDef = def.event_for(kind, tier)
		var from: String = _platform()
		var amount: int = rules.prices.price(from, e) if e != null else 1
		out.append(ChatRules.make_event(from, user, kind, amount + _rng.randi_range(0, amount), "chaos", ""))
		chaos_sent += 1
