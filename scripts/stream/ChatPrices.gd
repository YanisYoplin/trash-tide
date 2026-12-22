class_name ChatPrices
extends RefCounted
## What each chat event costs, in each platform's own currency: Bits on
## Twitch, coins on TikTok, dollars on YouTube, KICKs on Kick, Stars on
## Facebook. The game's own prices are StreamEventDef.min_amount (and
## StreamDef.sub_amount for a sub); this class only remembers the ones the
## streamer changed in the price menu (Settings.event_prices).
##
## The one rule: a gift buys the PRICIEST event it can pay for. Less than the
## cheapest price buys nothing.
##
## Prices are whole numbers of the platform's currency. Dollars are counted in
## cents, so $5.00 is 500, the same size as 500 Bits.
## Pure: no nodes, no autoloads (StreamManager, the price menu and the tests use it).

## The key for "what a sub or membership counts as", next to the event ids.
const SUB: String = "sub"
## The price list for any platform the game doesn't know by name.
const OTHER: String = "other"
const LOWEST: int = 1
const HIGHEST: int = 1_000_000

## The platforms each chat switch in Settings > Stream can bring in.
## Social Stream Ninja reads them all; Streamer.bot sends YouTube and Kick.
const PLATFORMS_OF: Dictionary = {
	&"twitch_on": ["twitch"],
	&"tiktok_on": ["tiktok"],
	&"social_on": ["youtube", "kick", "facebook", "tiktok", "twitch", OTHER],
	&"streamerbot_on": ["youtube", "kick"],
}

## The round numbers the menu's - and + buttons step through (then x10, x100...).
const STEPS: PackedInt32Array = [10, 15, 20, 25, 30, 40, 50, 60, 75]

var def: StreamDef
## Only the changed prices: platform -> {event id or SUB: price}.
var _changed: Dictionary[String, Dictionary] = {}


func _init(stream_def: StreamDef, saved: Dictionary = {}) -> void:
	def = stream_def
	load_saved(saved)


# =============================================================================
# Reading prices
# =============================================================================

## Which price list a platform uses ("twitch", "tiktok"... or OTHER).
func list_id(platform: String) -> String:
	var id: String = platform.to_lower().strip_edges()
	return id if id != "sim" and def.platform_ids.has(id) else OTHER


## What one event costs viewers on `platform`.
func price(platform: String, event: StreamEventDef) -> int:
	return _amount(platform, String(event.id), event.min_amount)


## What a sub, membership or one gifted sub counts as on `platform`.
func sub_value(platform: String) -> int:
	return _amount(platform, SUB, def.sub_amount)


func _amount(platform: String, key: String, normal: int) -> int:
	var mine: Dictionary = _changed.get(list_id(platform), {})
	return clampi(int(mine.get(key, normal)), LOWEST, HIGHEST)


## The game's own price for an event id or SUB (0 = no such thing).
func default_of(key: String) -> int:
	if key == SUB:
		return clampi(def.sub_amount, LOWEST, HIGHEST)
	for event: StreamEventDef in def.help_events + def.sabotage_events:
		if String(event.id) == key:
			return clampi(event.min_amount, LOWEST, HIGHEST)
	return 0


## The event a gift buys, or null if it's under the cheapest price. `paid` is
## what was given on each platform ({"twitch": 300}).
##
## A merged event can hold gifts from several platforms with different prices.
## So we count shares: half a price in Bits plus half a price in coins buys
## one event. The share closest to 1 belongs to the priciest event.
func pick(kind: StringName, paid: Dictionary) -> StreamEventDef:
	var best: StreamEventDef = null
	var best_share: float = INF
	for event: StreamEventDef in def.events_of(kind):
		var share: float = 0.0
		for platform: String in paid:
			share += float(paid[platform]) / float(price(platform, event))
		# Same price? Then the bigger event wins (the list goes small to big).
		if share >= 1.0 - 1.0e-9 and share <= best_share:
			best = event
			best_share = share
	return best


## Two events of a kind with the same price: gifts always get the bigger one,
## so the smaller one never happens. Returns the bigger one, or null.
func hidden_by(platform: String, event: StreamEventDef) -> StreamEventDef:
	var winner: StreamEventDef = pick(event.kind, {platform: price(platform, event)})
	return winner if winner != event else null


# =============================================================================
# Changing prices
# =============================================================================

## `key` = an event id or SUB. Setting the game's own price forgets the change,
## so a later version of the game can still improve its defaults.
func set_price(platform: String, key: String, amount: int) -> void:
	var normal: int = default_of(key)
	if normal == 0:
		return
	var id: String = list_id(platform)
	var mine: Dictionary = _changed.get(id, {})
	var wanted: int = clampi(amount, LOWEST, HIGHEST)
	if wanted == normal:
		mine.erase(key)
	else:
		mine[key] = wanted
	if mine.is_empty():
		_changed.erase(id)
	else:
		_changed[id] = mine


## Back to the game's own prices on one platform.
func reset(platform: String) -> void:
	_changed.erase(list_id(platform))


func is_changed(platform: String) -> bool:
	return _changed.has(list_id(platform))


## For Settings.event_prices (a copy: changing it changes nothing here).
func to_save() -> Dictionary:
	var out: Dictionary = {}
	for id: String in _changed:
		out[id] = _changed[id].duplicate()
	return out


## Reads Settings.event_prices. Anything that makes no sense (a hand-edited
## file, an event that no longer exists) is skipped and keeps its normal price.
func load_saved(saved: Dictionary) -> void:
	_changed.clear()
	for platform: Variant in saved:
		if not (platform is String) or not (saved[platform] is Dictionary):
			continue
		if platform != OTHER and list_id(platform) == OTHER:
			continue
		var mine: Dictionary = saved[platform]
		for key: Variant in mine:
			if key is String and (mine[key] is int or mine[key] is float):
				set_price(platform, key, int(clampf(float(mine[key]), LOWEST, HIGHEST)))


## Older versions had one "Gift coins x" number instead of prices. Coins worth
## twice as much is the same as prices half as big.
static func from_gift_scale(stream_def: StreamDef, scale: float, platforms: PackedStringArray) -> Dictionary:
	var p := ChatPrices.new(stream_def)
	for platform: String in platforms:
		for event: StreamEventDef in stream_def.help_events + stream_def.sabotage_events:
			p.set_price(platform, String(event.id), roundi(minf(float(event.min_amount) / scale, HIGHEST)))
		p.set_price(platform, SUB, roundi(minf(float(stream_def.sub_amount) / scale, HIGHEST)))
	return p.to_save()


# =============================================================================
# The price menu's boxes
# =============================================================================

## What goes in the box: "1,000", or "10.00" for dollars.
func box_text(platform: String, amount: int) -> String:
	if def.uses_money(platform):
		return "%.2f" % (float(amount) / def.usd_amount)
	return Economy.group_digits(amount)


## What the streamer typed -> a price, or 0 if it isn't a number. "1,000",
## "$2.50" and "2,50" all work.
func read_box(platform: String, text: String) -> int:
	var money: bool = def.uses_money(platform)
	var t: String = text.strip_edges().replace("$", "").replace(" ", "")
	var comma: int = t.rfind(",")
	if money and comma >= 0 and not t.contains(".") and t.length() - comma <= 3:
		t[comma] = "." # 2,50 is how half the world writes 2.50
	t = t.replace(",", "")
	if not t.is_valid_float() or t.to_float() <= 0.0:
		return 0
	var amount: float = t.to_float() * (def.usd_amount if money else 1.0)
	return clampi(roundi(minf(amount, HIGHEST)), LOWEST, HIGHEST)


## The next round number up (or down) from a price: 1, 2, 3... 10, 15, 20, 25,
## 30, 40, 50, 60, 75, 100, 150...
static func step(amount: int, up: bool) -> int:
	if amount < 10 or (amount == 10 and not up):
		return clampi(amount + (1 if up else -1), LOWEST, HIGHEST)
	var size: int = 1
	while amount >= size * 100:
		size *= 10
	if up:
		for s: int in STEPS:
			if s * size > amount:
				return mini(s * size, HIGHEST)
		return mini(100 * size, HIGHEST)
	var below: int = 75 * maxi(floori(float(size) / 10.0), 1)
	for s: int in STEPS:
		if s * size < amount:
			below = s * size
	return below


## The platforms whose prices matter for one chat switch. The other bridge
## (&"custom_on") uses the platform name typed for it.
func platforms_of(switch: StringName, custom_platform: String = "") -> PackedStringArray:
	if switch == &"custom_on":
		return PackedStringArray([list_id(custom_platform)])
	return PackedStringArray(PLATFORMS_OF.get(switch, []))
