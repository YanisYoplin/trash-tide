class_name ChatSocial
extends RefCounted
## Follows and stream likes. They cost viewers nothing, so they don't use the
## price list or the queue for paid events (StreamQueue):
##   FOLLOW  each new follower drops a small pile of trash with their name on
##           it. Once per viewer, so unfollowing and refollowing does nothing.
##   LIKE    every like adds trash. Likes are added up and dropped together
##           every few seconds, however many there are: none are lost.
## They skip the sabotage-per-minute limit and leave the Chat Shield alone, but
## each drop still goes through the never-trapped check (ChatEvents).
##
## ChatRules makes the messages: {"social": "follow" or "like", "source",
## "user", "key" (who it is, for once-per-viewer), "count", "total"}.
## Pure: no nodes, no autoloads (StreamManager owns one; the tests too).

const FOLLOW: StringName = &"follow"
const LIKE: StringName = &"like"
## Nobody taps this often: a bigger number in one message is a mistake.
const MOST_PER_MESSAGE: int = 100_000

var def: StreamDef
## Settings (copied in by StreamManager when they change).
var follows_on: bool = true
var likes_on: bool = true
var follow_pieces: int = 25
var like_pieces: int = 1

## Counted so far, and follows ignored because that viewer already followed (F2).
var follows: int = 0
var likes: int = 0
var repeats: int = 0

## Viewers who followed since the game started ("platform:key").
var _followed: Dictionary[String, bool] = {}
## Waiting follow drops: [name, followers, platform].
var _new: Array[Array] = []
## Waiting likes: "platform<tab>name" -> likes (an empty name = we don't know who).
var _liked: Dictionary[String, int] = {}
var _like_wait: float = 0.0
## Pieces that found no safe spot. They come along with the next drop.
var _owed: int = 0
## Per platform: the highest running total seen, and the likes we counted by
## name that the total hasn't caught up with yet (see _missed).
var _highest: Dictionary[String, int] = {}
var _ahead: Dictionary[String, int] = {}


func _init(stream_def: StreamDef) -> void:
	def = stream_def


## A follow or like arrived (the name already cleaned, "" = unknown).
func add(e: Dictionary, teams: TeamTides = null) -> void:
	var platform: String = String(e.get("source", "chat"))
	var user: String = String(e.get("user", ""))
	var count: int = clampi(int(e.get("count", 1)), 0, MOST_PER_MESSAGE)
	if String(e.get("social", "")) == String(FOLLOW):
		_add_follow(platform, user, String(e.get("key", "")), count, teams)
		return
	# Totals are followed even while likes are switched off, so switching them
	# on later doesn't drop the whole evening's likes at once.
	var missed: int = 0
	if count > 0 and _highest.has(platform):
		_ahead[platform] = _ahead.get(platform, 0) + count
	if e.has("total"):
		missed = _missed(platform, int(e["total"]))
	# F2 counts each accepted interaction once, even if it feeds both modes.
	if likes_on or teams != null:
		likes += count + missed
	if teams != null:
		teams.contribute(&"help", platform, user, count)
		teams.contribute(&"help", platform, "", missed)
	if likes_on:
		_add_likes(platform, user, count)
		_add_likes(platform, "", missed)


func _add_follow(platform: String, user: String, key: String, count: int, teams: TeamTides) -> void:
	if (not follows_on and teams == null) or count < 1:
		return
	var id: String = "%s:%s" % [platform, key if not key.is_empty() else user.to_lower()]
	if _followed.has(id):
		repeats += 1
		return
	_followed[id] = true
	follows += count
	if teams != null:
		teams.contribute(&"sabotage", platform, user, count * def.follow_points)
	if follows_on:
		_new.append([user if not user.is_empty() else def.anonymous_name, count, platform])


func _add_likes(platform: String, user: String, count: int) -> void:
	if count < 1:
		return
	var who: String = platform + "\t" + user
	_liked[who] = _liked.get(who, 0) + count


## Some chats only say "this stream has 5,120 likes so far", and TikTok skips
## some viewers' like messages on a busy stream but its total is right. So the
## total fills in only the likes nobody told us about:
##   - the first total is just the starting point (those likes came before)
##   - a total can lag or wobble (someone un-likes): only a new high counts
##   - 0, or less than half the old high, means a new stream: start again
func _missed(platform: String, total: int) -> int:
	if total <= 0:
		_highest.erase(platform)
		_ahead.erase(platform)
		return 0
	var high: int = _highest.get(platform, 0)
	if high == 0 or total * 2 < high:
		_highest[platform] = total
		_ahead[platform] = 0
		return 0
	if total <= high:
		return 0
	_highest[platform] = total
	var fresh: int = total - high
	var known: int = mini(_ahead.get(platform, 0), fresh)
	_ahead[platform] = _ahead.get(platform, 0) - known
	return mini(fresh - known, MOST_PER_MESSAGE)


# =============================================================================
# Drops
# =============================================================================

func tick(delta: float) -> void:
	_like_wait = maxf(_like_wait - delta, 0.0)


## Settings changed: something switched off drops nothing more.
func forget_switched_off() -> void:
	if not follows_on:
		_new.clear()
	if not likes_on:
		_liked.clear()


func waiting_follows() -> int:
	return _new.size()


func waiting_likes() -> int:
	var n: int = 0
	for who: String in _liked:
		n += _liked[who]
	return n


## The next drop of one sort, or {} (nothing waiting, or likes are still
## adding up). It looks like any other chat event, plus "social" and "pieces".
func next(what: StringName) -> Dictionary:
	return _next_follow() if what == FOLLOW else _next_likes()


func _next_follow() -> Dictionary:
	if _new.is_empty():
		return {}
	# A crowd arriving at once shares one pile.
	var take: int = _new.size() if _new.size() > def.follow_merge_at else 1
	var users: Array = _new.slice(0, take)
	_new = _new.slice(take)
	return _event(FOLLOW, users, follow_pieces, def.follow_event)


func _next_likes() -> Dictionary:
	if _liked.is_empty() or _like_wait > 0.0:
		return {}
	_like_wait = def.like_batch_seconds
	# A huge wave of likes is spread over several drops.
	@warning_ignore("integer_division")
	var room: int = maxi(def.like_batch_pieces / maxi(like_pieces, 1), 1)
	var users: Array = []
	for who: String in _liked.keys():
		var n: int = mini(_liked[who], room)
		users.append([who.get_slice("\t", 1), n, who.get_slice("\t", 0)])
		room -= n
		if n == _liked[who]:
			_liked.erase(who)
		else:
			_liked[who] -= n
		if room <= 0:
			break
	if not _liked.is_empty():
		_like_wait = 0.0 # more left: go on as soon as this drop is over
	return _event(LIKE, users, like_pieces, def.like_event)


func _event(what: StringName, users: Array, each: int, d: StreamEventDef) -> Dictionary:
	var amount: int = 0
	var best: Array = []
	var seen: Dictionary[String, bool] = {}
	for u: Array in users:
		amount += int(u[1])
		seen[String(u[2])] = true
		if not String(u[0]).is_empty() and (best.is_empty() or int(u[1]) > int(best[1])):
			best = u
	var pieces: int = mini(amount * each + _owed, def.like_batch_pieces)
	_owed = mini(amount * each + _owed - pieces, MOST_PER_MESSAGE)
	return {"social": what, "kind": "sabotage", "raw_type": String(what), "amount": amount,
			"user": String(best[0]) if not best.is_empty() else "",
			"source": String(best[2]) if not best.is_empty() else String(users[0][2]),
			"users": users, "platforms": seen.size(), "merged": users.size(), "strength": 1.0, "tier": 1,
			"pieces": pieces, "def": d, "blocked": false}


## A drop is over: whatever didn't fit anywhere safe is kept for the next one.
func landed(e: Dictionary, pieces: int) -> void:
	_owed = mini(_owed + maxi(int(e.get("pieces", 0)) - pieces, 0), MOST_PER_MESSAGE)
