class_name ChatRules
extends RefCounted
## Turns things that happen in chat into the game's normalized events
## (spec section 13.1):
##   { "source": "twitch", "user": "Bob", "kind": "help", "amount": 100,
##     "raw_type": "bits", "message": "clean it up!" }
## "source" is the platform ("twitch", "tiktok", "youtube", "kick",
## "facebook", "sim"...): every alert and leaderboard row shows it. An
## optional "shown" text says what the viewer gave ("sent 3 Roses").
## Readers for each kind of chat: Twitch IRC, TikTok bridges, Social Stream
## Ninja, Streamer.bot and custom JSON (from_twitch, from_tiktok...).
## Follows and likes are free, so they come out differently (make_social) and
## go to ChatSocial instead of the queue.
## "amount" is in the platform's own currency: Bits, coins, KICKs, Stars, or
## cents where viewers pay real money. ChatPrices says what it buys.
## It knows the free event commands and their cooldowns, which
## words make a cheer help or sabotage, and what subs are worth.
## Pure: no nodes, no autoloads (the adapters and the tests share it).

var def: StreamDef
## What events cost and what a sub counts as (StreamManager shares its own).
var prices: ChatPrices
## Settings (copied in by StreamManager when they change).
var commands_enabled: bool = false
## Voting is opt-in, independent of permission to start a free event.
var votes_enabled: bool = false
## Seconds before the same viewer's next command counts.
var command_cooldown: float = 30.0
## What a cheer, sub or gift without "clean" or "dump" in it counts as.
var default_kind: StringName = &"help"
## Gift names that always sabotage / help (Settings; matched by how they start,
## so "Rose" also catches "roses").
var sabotage_gifts := PackedStringArray()
var help_gifts := PackedStringArray()

var _last_command: Dictionary[String, float] = {}
var _recent_commands := PackedFloat64Array()
## "Gift bombs" (keyed "platform:viewer"): a viewer gifting 10 subs sends one
## big notice and then ten small ones. We pay the big one and skip the rest.
var _gifts_to_skip: Dictionary[String, int] = {}
## Build the lookup once. Only the first word of a message can match.
var _commands: Dictionary[String, StreamEventDef] = {}


func _init(stream_def: StreamDef) -> void:
	def = stream_def
	prices = ChatPrices.new(def)
	for event: StreamEventDef in def.help_events + def.sabotage_events:
		if event.chat_command.begins_with("!"):
			_commands[event.chat_command.to_lower()] = event


## A normalized event (see the top of this file).
static func make_event(source: String, user: String, kind: StringName, amount: int, raw_type: String,
		message: String) -> Dictionary:
	return {"source": source, "user": user, "kind": String(kind), "amount": maxi(amount, 1),
			"raw_type": raw_type, "message": message}


## A follow ("follow") or likes ("like"). `count` = how many; `key` = who it is
## (an id that stays the same if they rename). `total` = the stream's running
## like total, if the message has it: ChatSocial never counts a like twice.
static func make_social(what: String, source: String, user: String, key: String, count: int,
		total: int = -1) -> Dictionary:
	var e: Dictionary = {"social": what, "source": source, "user": user, "key": key, "count": count}
	if total >= 0:
		e["total"] = total
	return e


## "help" if the text says clean, "sabotage" if it says dump, else `fallback`.
func kind_from_text(text: String, fallback: StringName) -> StringName:
	var low: String = text.to_lower()
	var helps: bool = not def.help_word.is_empty() and low.contains(def.help_word.to_lower())
	var dumps: bool = not def.sabotage_word.is_empty() and low.contains(def.sabotage_word.to_lower())
	if helps and not dumps:
		return &"help"
	if dumps and not helps:
		return &"sabotage"
	return fallback


## A free event command on platform `source` from viewer
## `user_key` (their login: the same person always has the same key), at
## clock time `now` (s). Each viewer cools down per platform. Across all
## chats, accept a burst big enough to fill the stage, then limit spam.
## Returns the event, or {} if it isn't a command or is still cooling down.
func command(source: String, user_key: String, display_name: String, text: String, now: float) -> Dictionary:
	if not commands_enabled and not votes_enabled:
		return {}
	var first: String = text.strip_edges().get_slice(" ", 0).to_lower()
	if votes_enabled and first in ["!boost", "!storm"] and not user_key.is_empty():
		return {"vote": first, "key": source + ":" + user_key.to_lower()}
	if not commands_enabled:
		return {}
	var event: StreamEventDef = _commands.get(first)
	if event == null:
		return {}
	while not _recent_commands.is_empty() and now - _recent_commands[0] >= def.command_window:
		_recent_commands.remove_at(0)
	if _recent_commands.size() >= def.max_running:
		return {}
	var who: String = source + ":" + user_key
	if _last_command.has(who) and now - _last_command[who] < command_cooldown:
		return {}
	_last_command[who] = now
	_recent_commands.append(now)
	# Request the chosen tier through the regular queue. The shield, spam
	# limits and flood merging still apply, just as they do for other events.
	var result: Dictionary = make_event(source, display_name, event.kind, def.command_amount, "command", text)
	result["forced_tier"] = event.tier
	return result


## Twitch: one parsed chat line (TwitchIrc.parse) -> an event, or {}.
func from_twitch(msg: Dictionary, now: float) -> Dictionary:
	var tags: Dictionary = msg.get("tags", {})
	var login: String = TwitchIrc.login_of(String(msg.get("prefix", "")))
	if tags.has("login"):
		login = String(tags["login"])
	var shown: String = String(tags.get("display-name", ""))
	if shown.is_empty():
		shown = login
	var text: String = String(msg.get("text", ""))
	match String(msg.get("command", "")):
		"PRIVMSG":
			var bits: int = String(tags.get("bits", "0")).to_int()
			if bits > 0:
				return make_event("twitch", shown, kind_from_text(text, default_kind), bits, "bits", text)
			return command("twitch", login, shown, text, now)
		"USERNOTICE":
			var kind: StringName = kind_from_text(text, default_kind)
			match String(tags.get("msg-id", "")):
				"sub", "resub":
					return make_event("twitch", shown, kind, prices.sub_value("twitch"), "sub", text)
				"submysterygift":
					var n: int = maxi(String(tags.get("msg-param-mass-gift-count", "1")).to_int(), 1)
					_bomb("twitch", login, n)
					return make_event("twitch", shown, kind, prices.sub_value("twitch") * n, "gift", text)
				"subgift":
					if _skip_single_gift("twitch", login):
						return {}
					return make_event("twitch", shown, kind, prices.sub_value("twitch"), "gift", text)
	return {}


# =============================================================================
# Gifts (any platform)
# =============================================================================

## Help or sabotage for a gift: the gift lists in Settings first (a "Skull"
## always sabotages), then "clean" / "dump" in its message, then the default.
func gift_kind(gift: String, message: String) -> StringName:
	var low: String = gift.to_lower()
	if not low.is_empty():
		for g: String in sabotage_gifts:
			if low.begins_with(g.to_lower()):
				return &"sabotage"
		for g: String in help_gifts:
			if low.begins_with(g.to_lower()):
				return &"help"
	return kind_from_text(message, default_kind)


## Gift bombs on any platform: a viewer gifting `n` subs at once is paid once,
## and the `n` single "gifted a sub" messages that follow are skipped.
func _bomb(platform: String, user_key: String, n: int) -> void:
	var k: String = platform + ":" + user_key
	_gifts_to_skip[k] = _gifts_to_skip.get(k, 0) + n


func _skip_single_gift(platform: String, user_key: String) -> bool:
	var k: String = platform + ":" + user_key
	var left: int = _gifts_to_skip.get(k, 0)
	if left <= 0:
		return false
	_gifts_to_skip[k] = left - 1
	return true


# =============================================================================
# TikTok LIVE (a bridge app forwarding TikTok-Live-Connector style events)
# =============================================================================

## One TikTok message -> an event, or {}. Understands
##   {"event": "gift", "data": {"nickname": "Bob", "uniqueId": "bob1",
##    "giftName": "Rose", "diamondCount": 1, "repeatCount": 5,
##    "repeatEnd": true, "giftType": 1}}
##   {"event": "chat", "data": {"uniqueId": "bob1", "comment": "!clean"}}
##   {"event": "subscribe", "data": {...}}
## and the same fields without the {"event", "data"} wrapper.
## A gift streak (giftType 1) is counted once, when it ends.
func from_tiktok(data: Variant, now: float) -> Dictionary:
	if not (data is Dictionary):
		return {}
	var d: Dictionary = data
	var p: Dictionary = d
	if d.get("data") is Dictionary:
		p = d["data"]
	var ev: String = _text(d.get("event")).to_lower()
	if ev.is_empty():
		if p.has("giftName") or p.has("giftId"):
			ev = "gift"
		elif p.has("comment"):
			ev = "chat"
	var user: String = _first_text(p, ["nickname", "uniqueId", "user.nickname", "user.uniqueId"])
	var key: String = _first_text(p, ["uniqueId", "userId", "user.uniqueId", "user.userId"])
	if key.is_empty():
		key = user.to_lower()
	match ev:
		"gift":
			var streaky: bool = not p.has("giftType") or _text(p.get("giftType")) == "1"
			if streaky and p.has("repeatEnd") and not _truthy(p.get("repeatEnd")):
				return {}
			var gift: String = _first_text(p, ["giftName", "extendedGiftInfo.name", "giftDetails.giftName"])
			var each: float = _first_number(p, ["diamondCount", "extendedGiftInfo.diamond_count", "giftDetails.diamondCount"], 1.0)
			var count: float = maxf(_first_number(p, ["repeatCount"], 1.0), 1.0)
			var e: Dictionary = make_event("tiktok", user, gift_kind(gift, ""), roundi(each * count),
					gift if not gift.is_empty() else "gift", "")
			e["shown"] = ("sent %d %s" % [int(count), gift]) if not gift.is_empty() else ""
			return e
		"chat":
			return command("tiktok", key, user, _text(p.get("comment")), now)
		"follow":
			return make_social("follow", "tiktok", user, key, 1)
		"like":
			# likeCount = this viewer's new likes; totalLikeCount = the whole stream's.
			var total: int = roundi(_first_number(p, ["totalLikeCount"], -1.0))
			return make_social("like", "tiktok", user, key, roundi(_first_number(p, ["likeCount"], 1.0 if total < 0 else 0.0)), total)
		"subscribe":
			return make_event("tiktok", user, default_kind, prices.sub_value("tiktok"), "sub", "")
	return {}


# =============================================================================
# Social Stream Ninja (one app reading TikTok, YouTube, Kick, Facebook...)
# =============================================================================

## Its `event`s that never cost the viewer anything (ignored).
const SOCIAL_IGNORED: PackedStringArray = ["joined", "follower_update", "subscriber_update", "shared", "viewer_update", "user_banned", "stream_online", "stream_offline", "redirect", "raid",
		"hype_train", "watch_streak", "reward", "giftredemption", "envelope", "powerup"]
const SOCIAL_SUBS: PackedStringArray = ["new_subscriber", "resub", "sponsorship", "subscribe", "membermilestone"]
const SOCIAL_GIFTED_SUBS: PackedStringArray = ["subscription_gift", "giftpurchase"]
## New followers (on YouTube: new free subscribers).
const SOCIAL_FOLLOWS: PackedStringArray = ["followed", "new_follower"]


## One Social Stream Ninja message -> an event, or {}. Every message names
## its platform in "type" ("tiktok", "youtube", "kick", "facebook"...):
##   {"chatname": "Bob", "chatmessage": "hi", "type": "youtube",
##    "event": "superchat", "hasDonation": "$5.00", "donoValue": 5}
## If the gift says how many Bits, coins, KICKs or Stars it was, that number
## counts. Otherwise donoValue (dollars), else the number in hasDonation.
## Plain chat can type any free event command.
func from_social_stream(data: Variant, now: float) -> Dictionary:
	if not (data is Dictionary):
		return {}
	var d: Dictionary = data
	if not _is_social_message(d):
		# Some setups wrap the message once ({"overlayNinja": {...}}).
		for wrap_key: String in ["overlayNinja", "contents", "content", "data"]:
			if d.get(wrap_key) is Dictionary and _is_social_message(d[wrap_key]):
				return from_social_stream(d[wrap_key], now)
		return {}
	var platform: String = _text(d.get("type")).to_lower().strip_edges()
	if platform.is_empty():
		platform = "chat"
	var user: String = ChatText.strip_tags(_text(d.get("chatname")))
	var key: String = _text(d.get("userid"))
	if key.is_empty():
		key = user.to_lower()
	var message: String = ChatText.strip_tags(_text(d.get("chatmessage")))
	var ev_value: Variant = d.get("event")
	var ev: String = _text(ev_value).to_lower() if ev_value is String else ""
	if SOCIAL_IGNORED.has(ev):
		return {}
	var meta: Dictionary = d["meta"] if d.get("meta") is Dictionary else {}
	if SOCIAL_FOLLOWS.has(ev):
		# A burst of new followers can arrive as one message with a count.
		return make_social("follow", platform, user, key, maxi(roundi(_first_number(meta, ["count"], 1.0)), 1))
	if ev == "liked":
		return make_social("like", platform, user, key, roundi(_first_number(meta, ["likeCount"], 1.0)))
	if ev == "likes_update": # `meta` is the platform's running total
		return make_social("like", platform, "", "", 0, maxi(roundi(_number(d.get("meta"), 0.0)), 0))
	if ev == "gift" and meta.has("repeatEnd") and not _truthy(meta["repeatEnd"]):
		return {}
	var shown: String = ChatText.strip_tags(_text(d.get("hasDonation")))
	var usd: float = _number(d.get("donoValue"), 0.0)
	var gift: String = _text(meta.get("giftName"))
	var amount: float = 0.0
	var raw: String = "gift"
	if SOCIAL_SUBS.has(ev):
		amount = prices.sub_value(platform)
		raw = "sub"
	elif SOCIAL_GIFTED_SUBS.has(ev):
		amount = prices.sub_value(platform) * maxf(_first_number(meta, ["totalGifted", "count", "amount"], 1.0), 1.0)
		raw = "gift"
	elif _own_currency(platform, shown, meta) > 0.0:
		amount = _own_currency(platform, shown, meta)
	elif usd > 0.0:
		amount = usd * def.usd_amount
	elif not shown.is_empty():
		amount = _amount_from_text(shown, meta)
	elif ev.is_empty():
		return command(platform, key, user, message, now)
	else:
		return {}
	# The gift's name decides help or sabotage ("3 roses" -> "roses").
	var gift_word: String = gift if not gift.is_empty() else _after_number(shown)
	if not shown.is_empty() and raw != "sub":
		shown = "sent %s" % shown
	var e: Dictionary = make_event(platform, user, gift_kind(gift_word, message), roundi(amount), raw, message)
	e["shown"] = shown if raw != "sub" else ""
	return e


## Every message has a "chatname", except the running like total.
static func _is_social_message(d: Dictionary) -> bool:
	return d.has("chatname") or _text(d.get("event")) == "likes_update"


## A gift that says what it cost in the platform's own currency: "500 bits" on
## Twitch -> 500, "30 roses" at 5 coins each on TikTok -> 150. That is exactly
## what the price menu is written in, so it beats a rounded dollar value.
## 0 = it doesn't say.
func _own_currency(platform: String, text: String, meta: Dictionary) -> float:
	if text.is_empty() or def.uses_money(platform) or _is_money(text):
		return 0.0
	var n: float = ChatText.first_number(text, 1.0)
	var each: float = _first_number(meta, ["coinsPerGift", "diamondsPerGift"], 0.0)
	if each > 0.0:
		return n * each
	var low: String = text.to_lower()
	var unit: String = def.currency(platform).to_lower().trim_suffix("s")
	if low.contains(unit) or (unit == "coin" and low.contains("diamond")):
		return n
	return 0.0


static func _is_money(text: String) -> bool:
	return text.contains("$") or text.to_lower().contains("usd") or text.contains("€") or text.contains("£")


## "$5.00" -> 500 (cents), "3 roses" -> 3, "7 coins" -> 7: most chat currencies
## are worth about a cent each.
func _amount_from_text(text: String, meta: Dictionary) -> float:
	var n: float = ChatText.first_number(text, 1.0)
	if _is_money(text):
		return n * def.usd_amount
	return n * maxf(_first_number(meta, ["coinsPerGift", "diamondsPerGift"], 1.0), 1.0)


# =============================================================================
# Streamer.bot (its local WebSocket server: YouTube and Kick)
# =============================================================================

## What we ask Streamer.bot for when we connect (it sends nothing until asked).
## Twitch comes straight from the Twitch option instead (no double counting).
const STREAMERBOT_EVENTS: Dictionary = {
	"YouTube": ["Message", "SuperChat", "SuperSticker", "NewSponsor", "MembershipGift", "MemberMileStone",
			"NewSubscriber", "StatisticsUpdated"],
	"Kick": ["ChatMessage", "Subscription", "Resubscription", "GiftSubscription", "MassGiftSubscription", "KicksGifted",
			"Follow"],
	# Only follows: Twitch chat, Bits and subs come straight from Twitch.
	"Twitch": ["Follow"],
}


## The "Subscribe" request sent right after connecting.
static func streamerbot_subscribe() -> String:
	return JSON.stringify({"request": "Subscribe", "id": "trash-tide", "events": STREAMERBOT_EVENTS})


## One Streamer.bot message -> an event, or {}:
##   {"event": {"source": "YouTube", "type": "SuperChat"},
##    "data": {"user": {"name": "Bob"}, "decimalAmount": 5.0, "message": "..."}}
## Field names differ between platforms, so a few common ones are tried.
func from_streamerbot(data: Variant, now: float) -> Dictionary:
	if not (data is Dictionary):
		return {}
	var d: Dictionary = data
	if not (d.get("event") is Dictionary):
		return {}
	var info: Dictionary = d["event"]
	var platform: String = _text(info.get("source")).to_lower()
	var type: String = _text(info.get("type"))
	var p: Dictionary = d["data"] if d.get("data") is Dictionary else {}
	var gifting: bool = type in ["MembershipGift", "MassGiftSubscription", "GiftSubscription", "GiftBomb", "GiftSub"]
	var user_paths: Array = ["user.name", "user.display", "user.displayName", "user.login", "userName",
			"displayName", "username", "user", "sender.username", "sender.name"]
	if gifting:
		user_paths = ["gifter.name", "gifter.username", "gifter.displayName"] + user_paths
	var user: String = _first_text(p, user_paths)
	var key: String = _first_text(p, ["gifter.id", "user.id", "user.login", "userId", "sender.id"] if gifting
			else ["user.id", "user.login", "userId", "sender.id"])
	if key.is_empty():
		key = user.to_lower()
	var message: String = _first_text(p, ["message", "text", "message.message", "message.text", "content"])
	match type:
		"Follow", "NewSubscriber":
			# Twitch calls the follower "targetUser".
			var fan: String = _first_text(p, ["targetUser.name", "targetUser.login"] + user_paths)
			var fan_key: String = _first_text(p, ["targetUser.id", "user.id", "user.login", "userId"])
			return make_social("follow", platform, fan, fan_key if not fan_key.is_empty() else fan.to_lower(), 1)
		"StatisticsUpdated": # YouTube's running like total
			return make_social("like", platform, "", "", 0, maxi(roundi(_first_number(p, ["likeCount"], 0.0)), 0))
		"Message", "ChatMessage":
			return command(platform, key, user, message, now)
		"SuperChat", "SuperSticker":
			var usd: float = _first_number(p, ["decimalAmount"], -1.0)
			if usd < 0.0:
				usd = _first_number(p, ["microAmount"], 0.0) / 1000000.0
			var e: Dictionary = make_event(platform, user, kind_from_text(message, default_kind),
					roundi(usd * def.usd_amount), "money", message)
			var shown: String = _first_text(p, ["amount"])
			e["shown"] = ("Super Chat %s" % shown) if not shown.is_empty() else ("Super Chat $%.2f" % usd)
			return e
		"KicksGifted":
			var kicks: float = maxf(_first_number(p, ["kicks", "amount", "gift.amount", "count", "quantity"], 1.0), 1.0)
			var e: Dictionary = make_event(platform, user, gift_kind(_first_text(p, ["gift.name", "giftName"]), message),
					roundi(kicks), "gift", message)
			e["shown"] = "sent %d KICKs" % int(kicks)
			return e
		"Subscription", "Resubscription", "NewSponsor", "MemberMileStone", "Sub", "ReSub":
			return make_event(platform, user, kind_from_text(message, default_kind), prices.sub_value(platform), "sub", message)
		"MassGiftSubscription", "MembershipGift", "GiftBomb":
			var n: int = maxi(roundi(_first_number(p, ["count", "gifts", "total", "quantity", "amount"], 1.0)), 1)
			_bomb(platform, key, n)
			return make_event(platform, user, kind_from_text(message, default_kind), prices.sub_value(platform) * n, "gift", message)
		"GiftSubscription", "GiftSub":
			if _skip_single_gift(platform, key):
				return {}
			return make_event(platform, user, kind_from_text(message, default_kind), prices.sub_value(platform), "gift", message)
	return {}


# =============================================================================
# Field helpers
# =============================================================================

## The first of `paths` that holds a plain value (text or number), as text.
static func _first_text(data: Variant, paths: Array) -> String:
	for path: String in paths:
		var v: Variant = path_get(data, path)
		if v is String or v is int or v is float:
			var s: String = str(v).strip_edges()
			if not s.is_empty():
				return s
	return ""


## The first of `paths` that holds a number (or text that is one).
static func _first_number(data: Variant, paths: Array, fallback: float) -> float:
	for path: String in paths:
		var v: Variant = path_get(data, path)
		if v is int or v is float:
			return float(v)
		if v is String and String(v).is_valid_float():
			return String(v).to_float()
	return fallback


## "3 roses" -> "roses", "$5.00" -> "" (what follows the first number).
static func _after_number(text: String) -> String:
	var i: int = 0
	while i < text.length() and "0123456789.,$ ".contains(text[i]):
		i += 1
	return text.substr(i).strip_edges()


## JSON true / 1 / "true" -> true.
static func _truthy(v: Variant) -> bool:
	if v is bool:
		return v
	if v is int or v is float:
		return float(v) != 0.0
	return _text(v).to_lower() == "true"




# =============================================================================
# Local WebSocket bridges (TikTok gifts and friends)
# =============================================================================

## Where to find each thing in a bridge's JSON message. Paths use dots:
## "data.nickname" = message["data"]["nickname"]. Empty = not used.
class JsonMap:
	var user_field: String = "user"
	## Used when user_field is missing or empty.
	var user_backup_field: String = ""
	var amount_field: String = "amount"
	## Multiplies the amount (a gift sent 5 times in a row).
	var count_field: String = ""
	## "help"/"sabotage" (or "clean"/"dump") straight from the bridge.
	var kind_field: String = "kind"
	## The gift's name (and the event's raw_type).
	var type_field: String = "type"
	var message_field: String = "message"
	## Only messages whose event_field equals event_value count ("gift").
	var event_field: String = ""
	var event_value: String = ""
	## TikTok gift streaks: skip the in-between messages, count the last one.
	var streak_end_field: String = ""
	var streak_type_field: String = ""
	## Gift names that count as help / sabotage (lower case).
	var help_gifts := PackedStringArray()
	var sabotage_gifts := PackedStringArray()
	## The platform each message names (e.g. "platform"), and the one to use
	## when it names none (Settings: what the bridge is for, e.g. "facebook").
	var platform_field: String = ""
	var platform: String = "chat"


## The value at a dotted path inside parsed JSON (null if it isn't there).
static func path_get(data: Variant, path: String) -> Variant:
	if path.is_empty():
		return null
	var cur: Variant = data
	for key: String in path.split(".", false):
		if cur is Dictionary:
			var d: Dictionary = cur
			if not d.has(key):
				return null
			cur = d[key]
		elif cur is Array and key.is_valid_int():
			var a: Array = cur
			var k: int = key.to_int()
			if k < 0 or k >= a.size():
				return null
			cur = a[k]
		else:
			return null
	return cur


## One message from a local bridge (already JSON-parsed) -> an event, or {}.
func from_json(data: Variant, map: JsonMap) -> Dictionary:
	if not (data is Dictionary):
		return {}
	if not map.event_field.is_empty():
		var ev: Variant = path_get(data, map.event_field)
		if ev == null or str(ev).to_lower() != map.event_value.to_lower():
			return {}
	if not map.streak_end_field.is_empty():
		var ended: Variant = path_get(data, map.streak_end_field)
		var streaky: bool = true
		if not map.streak_type_field.is_empty():
			streaky = str(path_get(data, map.streak_type_field)) == "1"
		if streaky and ended != null and not bool(ended):
			return {}
	var user: String = _text(path_get(data, map.user_field))
	if user.is_empty():
		user = _text(path_get(data, map.user_backup_field))
	var amount: float = _number(path_get(data, map.amount_field), 1.0)
	if not map.count_field.is_empty():
		amount *= maxf(_number(path_get(data, map.count_field), 1.0), 1.0)
	var message: String = _text(path_get(data, map.message_field))
	var gift: String = _text(path_get(data, map.type_field))
	var kind: StringName = &""
	var said: String = _text(path_get(data, map.kind_field)).to_lower()
	if said == "help" or said == def.help_word.to_lower():
		kind = &"help"
	elif said == "sabotage" or said == def.sabotage_word.to_lower():
		kind = &"sabotage"
	elif map.sabotage_gifts.has(gift.to_lower()):
		kind = &"sabotage"
	elif map.help_gifts.has(gift.to_lower()):
		kind = &"help"
	else:
		kind = kind_from_text(message, default_kind)
	var from: String = _text(path_get(data, map.platform_field)).to_lower().strip_edges()
	if from.is_empty():
		from = map.platform if not map.platform.is_empty() else "chat"
	if gift.to_lower() in ["follow", "like"]:
		return make_social(gift.to_lower(), from, user, user.to_lower(), roundi(amount) if gift.to_lower() == "like" else 1)
	if def.uses_money(from):
		amount *= def.usd_amount # a bridge sends 5 for $5.00; we count cents
	return make_event(from, user, kind, roundi(amount), gift if not gift.is_empty() else "gift", message)


static func _text(v: Variant) -> String:
	return "" if v == null else str(v)


static func _number(v: Variant, fallback: float) -> float:
	if v is int or v is float:
		return float(v)
	if v is String and String(v).is_valid_float():
		return String(v).to_float()
	return fallback
