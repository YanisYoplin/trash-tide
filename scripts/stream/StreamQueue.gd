class_name StreamQueue
extends RefCounted
## The waiting line for chat events (spec section 13.1):
##   - each event gets its tier from what was paid and the streamer's prices
##     (ChatPrices.pick); a gift under the cheapest price is turned away
##   - the first eligible events fill all free places, even on the same frame
##   - team goals wait separately, at most one per side
##   - when chat floods (more than `merge_at` waiting), ordinary events of
##     each kind melt into one bigger event: every viewer still gets credit,
##     and the merged event is stronger ("strength" grows with each one)
##   - at most `sabotage_per_minute` sabotage events start in any minute;
##     the rest wait (and merge)
## Pure: no nodes, no autoloads (StreamManager owns one; the tests too).

## How much stronger a merged event gets for each extra event in it, and the most.
const MERGE_STRENGTH_STEP: float = 0.3
const MERGE_STRENGTH_MAX: float = 3.0

var def: StreamDef
## StreamManager shares its own, with the streamer's prices in it.
var prices: ChatPrices
var waiting: Array[Dictionary] = []
## How many times a flood was merged (the F2 panel shows it).
var merges: int = 0
var _sabotage_starts := PackedFloat64Array()


func _init(stream_def: StreamDef) -> void:
	def = stream_def
	prices = ChatPrices.new(def)


## Adds a normalized event (ChatRules.make_event; the name already cleaned).
## False = turned away: the gift is under the cheapest price.
func push(e: Dictionary) -> bool:
	var kind: StringName = &"sabotage" if String(e.get("kind", "help")) == "sabotage" else &"help"
	var amount: int = maxi(int(e.get("amount", 1)), 1)
	e["kind"] = String(kind)
	e["amount"] = amount
	var source: String = String(e.get("source", "chat"))
	var forced: int = clampi(int(e.get("forced_tier", 0)), 0, 5)
	e["forced_tier"] = forced
	# What was paid where (a free command paid nothing). Merging adds these up.
	var free: bool = forced > 0 and String(e.get("raw_type", "")) == "command"
	e["paid"] = {} if free else {source: amount}
	if forced > 0:
		e["tier"] = forced
	else:
		var bought: StreamEventDef = prices.pick(kind, e["paid"])
		if bought == null and not def.events_of(kind).is_empty():
			return false
		e["tier"] = bought.tier if bought != null else 1
	# Every viewer in an event: [name, amount, platform] (a merge keeps them all).
	e["users"] = [[String(e.get("user", "")), amount, source]]
	e["merged"] = 1
	e["strength"] = 1.0
	append_act(e)
	return true


## Turning goals off must never remove a waiting gift.
func clear_teams() -> void:
	for k: int in range(waiting.size() - 1, -1, -1):
		if waiting[k].get("team", false):
			waiting.remove_at(k)


## The meter owns its act until dispatch. If the queue is full it can try
## again next frame without losing points or adding a second copy.
func append_act(e: Dictionary) -> void:
	if e.get("team", false):
		if waiting.size() >= def.max_waiting:
			return
		for other: Dictionary in waiting:
			if other.get("team", false) and other["kind"] == e["kind"]:
				return
	waiting.append(e)
	if waiting.size() > def.merge_at or waiting.size() > def.max_waiting:
		merge()
	# With a very small limit, even one gift per side plus the two goals
	# might not fit. Give the newest team slot back to its meter, never lose a gift.
	if waiting.size() > def.max_waiting:
		for k: int in range(waiting.size() - 1, -1, -1):
			if waiting[k].get("team", false):
				waiting.remove_at(k)
				break


## Points aren't currency: only ordinary acts of the same kind can combine.
func merge() -> void:
	var before: int = waiting.size()
	for kind: String in ["help", "sabotage"]:
		var first: int = -1
		var k: int = 0
		while k < waiting.size():
			var e: Dictionary = waiting[k]
			if e.get("team", false) or String(e["kind"]) != kind:
				k += 1
				continue
			if first < 0:
				first = k
				k += 1
				continue
			_absorb(waiting[first], e)
			waiting.remove_at(k)
	if waiting.size() < before:
		merges += 1


## The next event allowed to start now (`now` = seconds on any steady clock),
## or {} if none. `ready` (event -> bool) says whether the game can show that
## event right now. Several calls at the same time can fill several slots.
func next(now: float, ready: Callable) -> Dictionary:
	while not _sabotage_starts.is_empty() and now - _sabotage_starts[0] >= 60.0:
		_sabotage_starts.remove_at(0)
	for k: int in waiting.size():
		var e: Dictionary = waiting[k]
		var sabotage: bool = String(e["kind"]) == "sabotage"
		if sabotage and _sabotage_starts.size() >= def.sabotage_per_minute:
			continue
		if not ready.call(e):
			continue
		waiting.remove_at(k)
		if sabotage:
			_sabotage_starts.append(now)
		return e
	return {}


## F2 counts waiting events, not viewers or messages. A merged event belongs
## to every platform in its credits, not just the one on its banner. Group
## unfamiliar bridge ids under "Other" (the empty key) without displaying them.
func waiting_by_platform() -> Dictionary[String, int]:
	var counts: Dictionary[String, int] = {}
	var seen: Dictionary[String, bool] = {}
	for e: Dictionary in waiting:
		seen.clear()
		for viewer: Array in e["users"]:
			var id: String = String(viewer[2])
			if not def.platform_ids.has(id):
				id = ""
			if not seen.has(id):
				seen[id] = true
				counts[id] = counts.get(id, 0) + 1
	return counts


## Chat can be paused for longer than a minute. Ignore expired starts even
## while next() isn't running, without changing the queue from the panel.
func sabotage_last_minute(now: float = -INF) -> int:
	var count: int = 0
	for started: float in _sabotage_starts:
		if now - started < 60.0:
			count += 1
	return count


## `into` swallows `e`: amounts add up, each viewer keeps their share. The
## same name on two platforms is two different viewers.
func _absorb(into: Dictionary, e: Dictionary) -> void:
	var users: Array = into["users"]
	# Look up each existing viewer once rather than scanning every row.
	var index: Dictionary[String, Array] = {}
	for mine: Array in users:
		index[String(mine[2]) + "\t" + String(mine[0])] = mine
	for pair: Array in e["users"]:
		var key: String = String(pair[2]) + "\t" + String(pair[0])
		if index.has(key):
			index[key][1] = int(index[key][1]) + int(pair[1])
		else:
			users.append([String(pair[0]), int(pair[1]), String(pair[2])])
			index[key] = users.back()
	into["amount"] = int(into["amount"]) + int(e["amount"])
	into["merged"] = int(into["merged"]) + int(e["merged"])
	into["strength"] = minf(1.0 + MERGE_STRENGTH_STEP * float(int(into["merged"]) - 1), MERGE_STRENGTH_MAX)
	var kind: StringName = StringName(String(into["kind"]))
	# Together they may afford something bigger, but never lose what they had.
	var paid: Dictionary = into["paid"]
	for platform: String in e["paid"]:
		paid[platform] = int(paid.get(platform, 0)) + int(e["paid"][platform])
	var bought: StreamEventDef = prices.pick(kind, paid)
	into["tier"] = maxi(bought.tier if bought != null else 1, maxi(int(into["tier"]), int(e["tier"])))
	into["raw_type"] = "merged"
	into.erase("shown")
	# The biggest giver's name (and platform) goes on the banner.
	var best: int = 0
	for k: int in users.size():
		if not String(users[k][0]).is_empty() and (String(users[best][0]).is_empty()
				or int(users[k][1]) > int(users[best][1])):
			best = k
	into["user"] = String(users[best][0]) if not String(users[best][0]).is_empty() else def.anonymous_name
	into["source"] = String(users[best][2])
	# How many platforms joined in ("3 viewers from 2 platforms").
	var seen: Dictionary[String, bool] = {}
	for pair: Array in users:
		seen[String(pair[2])] = true
	into["platforms"] = seen.size()
