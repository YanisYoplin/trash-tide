class_name StreamDef
extends Resource
## Every number behind chat events (spec section 13): the ten event tiers,
## the queue, the anti-trap rules, chat commands, alerts and Chaos Mode.
## Lives in data/stream_events.tres. Things a streamer sets for their own
## channel (which chat to read, prices, cooldowns, Streamer Mode) are in Settings.

@export_group("Events")
## The five HELP tiers, cheapest first (chat cleans).
@export var help_events: Array[StreamEventDef] = []
## The five SABOTAGE tiers, cheapest first (chat dumps).
@export var sabotage_events: Array[StreamEventDef] = []
## Help events pay this share of the cleaned trash's coin value (spec: 0.5).
@export_range(0.0, 2.0, 0.05) var help_payout: float = 0.5
## Most pieces of one help event that visibly fly into the Recycler.
@export var help_flights: int = 70

@export_group("Follows and likes")
## A new follower's balloon and the balloon for likes (ChatSocial, ActBalloon).
## How many pieces they drop is the streamer's choice (Settings).
@export var follow_event: StreamEventDef
@export var like_event: StreamEventDef
## When more than this many new followers wait, they share one pile.
@export var follow_merge_at: int = 3
## Likes are added up this long (s) and then dropped together.
@export var like_batch_seconds: float = 5.0
## Most pieces in one of these drops. The rest follow in the next one.
@export var like_batch_pieces: int = 6000
## Their alerts and name tags.
@export var follow_color: Color = Color("c98a00")
@export var like_color: Color = Color("e0467f")

@export_group("Queue")
## Number of live acts, including repeated requests for the same event.
@export_range(1, 10) var max_running: int = 3
## When more than this many events wait, the waiting ones of each kind are
## merged into one bigger event ("10 small dumps become one bigger dump").
@export var merge_at: int = 4
## Most sabotage events that may start in any 60 seconds; the rest wait.
@export var sabotage_per_minute: int = 6
## Most events that may wait at once (the smallest are merged first).
@export var max_waiting: int = 40

@export_group("Never trapped")
## Dumped trash never lands within this many metres of your boat's hull.
@export var safe_radius: float = 6.0
## Open water (1 m cells) the boat must still reach after a dump, unless it
## had less than that before. A dump that would take more is moved farther
## away, and failing that, kept out of the water you can reach.
@export var min_escape_area: int = 400
## Tries at moving a dump farther away, and how far each try moves it (m).
@export var relocate_tries: int = 3
@export var relocate_step: float = 18.0
## After a dump lands, the game checks again this many seconds later (you
## might have sailed into it): if you lost too much room, a wave pushes the
## trash back from your boat ("The sea parts!").
@export var rescue_check_seconds: float = 1.0
## Pieces added to the sea per frame while a dump lands (keeps it smooth).
@export_range(20, 400) var dump_per_frame: int = 220

@export_group("Chat commands and cheers")
## Each free command has the same weight when sharing leaderboard credit.
## The event itself picks the tier, not a pretend donation.
@export var command_amount: int = 1
## Rolling window (seconds) for a burst of max_running free commands across
## all chats. Each viewer also has their own cooldown in Settings.
@export var command_window: float = 1.5
## Words that turn a cheer or gift into help or sabotage.
@export var help_word: String = "clean"
@export var sabotage_word: String = "dump"
## A sub, membership or each gifted sub counts as this much (500 Bits, 500
## coins, $5.00...) until the streamer changes it in the price menu.
@export var sub_amount: int = 500
## Dollars are counted in cents, so $1 is this much (a Bit is about a cent).
@export var usd_amount: float = 100.0

@export_group("Connection")
## Twitch chat over WebSocket (read-only, anonymous login).
@export var twitch_url: String = "wss://irc-ws.chat.twitch.tv:443"
## Seconds to wait before reconnecting: doubles each try, between these.
@export var reconnect_min: float = 1.0
@export var reconnect_max: float = 60.0
## Give up on a connection attempt after this many seconds.
@export var connect_timeout: float = 12.0
## Social Stream Ninja's relay: %s = your session ID (channel 4 = chat out).
@export var social_stream_url: String = "wss://io.socialstream.ninja/join/%s/4"

@export_group("Platforms")
## Every chat platform the game knows by name: its id (as bridges send it),
## the name on alerts, a short tag for the leaderboard and its colour. Any
## other platform a bridge names still works, with a plain grey tag.
@export var platform_ids: PackedStringArray = ["twitch", "tiktok", "youtube", "kick", "facebook", "sim"]
@export var platform_names: PackedStringArray = ["Twitch", "TikTok", "YouTube", "Kick", "Facebook", "Test"]
@export var platform_tags: PackedStringArray = ["TW", "TT", "YT", "KI", "FB", "SIM"]
@export var platform_colors: PackedColorArray = [Color("8c4bff"), Color("f0306a"), Color("e8322b"),
		Color("2fb52a"), Color("2f6fe8"), Color("8e6a48")]
## What viewers pay with on each platform. "$" = real money (Super Chats).
@export var platform_currencies: PackedStringArray = ["Bits", "coins", "$", "KICKs", "Stars", "points"]
## The tag colour and currency for a platform not in the list.
@export var platform_other_color: Color = Color("6c6c6c")
@export var platform_other_currency: String = "points"

@export_group("Names")
@export var name_max_length: int = 25
## Longest "what they gave" text on an alert ("sent 3 Roses").
@export var shown_max_length: int = 40
## Shown instead of a name that is empty or has a blocked word in it.
@export var anonymous_name: String = "a viewer"

@export_group("Alerts")
## Seconds an alert banner stays up (it slides in and out around this).
@export var alert_seconds: float = 3.6
@export var alert_slide_seconds: float = 0.35
## Help = teal, sabotage = toxic orange (spec 13.4). The colorblind palette
## (Settings) uses blue and yellow, plus a + or ! on every banner.
@export var help_color: Color = Color("1fb5a8")
@export var sabotage_color: Color = Color("ff7a1a")
@export var help_color_colorblind: Color = Color("2f6fe0")
@export var sabotage_color_colorblind: Color = Color("f2c12e")
## How many names each leaderboard shows.
@export var leaderboard_size: int = 5

@export_group("Names at the edge of the screen")
## A viewer's name floats over what they sent. When that is out of sight, the
## name waits at the edge of the clear part of the screen, with an arrow. How
## much of the screen isn't clear: at the top (the % plaque), at the bottom
## (tools, hints) and at the sides (room for the arrow). Names also step aside
## for the alert cards, the minimap, the leaderboard, the webcam corner and
## the coin, cargo and hint boxes.
@export_range(0.0, 0.45, 0.01) var name_edge_top: float = 0.24
@export_range(0.0, 0.45, 0.01) var name_edge_bottom: float = 0.3
@export_range(0.0, 0.45, 0.01) var name_edge_side: float = 0.04
## Less height left than this share (very big text)? Then down to the hotbar.
@export_range(0.0, 0.5, 0.01) var name_edge_tight: float = 0.2
## Smallest text size (HUD units), and how fast a name glides to its place.
@export var name_edge_text_min: int = 28
@export var name_edge_glide: float = 14.0

@export_group("Chaos Mode (F2)")
## Fake events per minute when Chaos Mode is on (the slider starts here).
@export var chaos_per_minute: float = 24.0
## Share of Chaos Mode events that are sabotage.
@export_range(0.0, 1.0, 0.05) var chaos_sabotage_share: float = 0.5
## How often each amount size comes up (tiers 1..5).
@export var chaos_tier_weights: PackedFloat32Array = [50.0, 24.0, 13.0, 8.0, 5.0]

@export_group("Team Tides")
## Fill a side to send a shared act. More points before launch can earn a bigger tier.
@export_range(1, 100000) var team_goal: int = 1000
@export_range(1, 10000) var follow_points: int = 100
@export_range(1, 10000) var gift_points: int = 100
@export_range(1, 4) var team_tier: int = 3
## Seconds between team launches on the same side, even during a flood.
@export_range(1, 600) var team_rest: float = 45.0

@export_group("Streamer skills")
## Fraction of a sabotage that still comes through the shield.
@export_range(0.05, 0.95, 0.05) var shield_share: float = 0.5
## Chat Shield: seconds to recharge after softening a sabotage.
@export var shield_recharge: float = 120.0
## Main Character: the whirlpool every chat cleanup also spins up.
@export var main_character_radius: float = 9.0
@export var main_character_pieces: int = 2500


## The name shown for a platform id ("tiktok" -> "TikTok"; unknown ids are
## capitalized: "instagram" -> "Instagram").
func platform_name(id: String) -> String:
	var k: int = platform_ids.find(id.to_lower())
	if k >= 0 and k < platform_names.size():
		return platform_names[k]
	return id.capitalize() if not id.is_empty() else "Chat"


## The leaderboard tag for a platform id ("TT"; unknown: first 3 letters).
func platform_tag(id: String) -> String:
	var k: int = platform_ids.find(id.to_lower())
	if k >= 0 and k < platform_tags.size():
		return platform_tags[k]
	return id.substr(0, 3).to_upper() if not id.is_empty() else "?"


func platform_color(id: String) -> Color:
	var k: int = platform_ids.find(id.to_lower())
	if k >= 0 and k < platform_colors.size():
		return platform_colors[k]
	return platform_other_color


## What viewers pay with there ("Bits", "coins", "$"...).
func currency(id: String) -> String:
	var k: int = platform_ids.find(id.to_lower())
	if k >= 0 and k < platform_currencies.size():
		return platform_currencies[k]
	return platform_other_currency


func uses_money(id: String) -> bool:
	return currency(id) == "$"


## An amount the way that platform says it: "500 Bits", "1 coin", "$5.00".
func amount_text(id: String, amount: int) -> String:
	if uses_money(id):
		return "$%.2f" % (float(amount) / usd_amount)
	var unit: String = currency(id)
	return "%s %s" % [Economy.group_digits(amount), unit.trim_suffix("s") if amount == 1 else unit]


## The tier list of one kind (&"help" or &"sabotage").
func events_of(kind: StringName) -> Array[StreamEventDef]:
	return help_events if kind == &"help" else sabotage_events


## The event of one kind and tier (null if there is none).
func event_for(kind: StringName, tier: int) -> StreamEventDef:
	for e: StreamEventDef in events_of(kind):
		if e.tier == tier:
			return e
	return null
