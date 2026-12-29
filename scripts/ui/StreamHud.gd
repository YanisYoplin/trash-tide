class_name StreamHud
extends Node
## Chat on the HUD (spec sections 13.4 and 17):
##   - alert cards slide in from the right: the viewer's name in huge text,
##     the event and the amount; teal = help, toxic orange = sabotage (or the
##     colorblind pair), and a "+" or "!" badge so colour is never the only clue
##   - the tug-of-war under the % plaque: CHAT HELPED vs CHAT DUMPED
##   - Top Helpers / Top Saboteurs on the right, under the minimap
##   - a viewer's name waits at the edge of the screen, with an arrow, while
##     the thing they sent is out of sight (ViewerNames)
##   - a pill for each connected chat (Twitch, TikTok...) and the Chat Shield
##   - every alert and leaderboard row carries its platform's tag ("TikTok",
##     "YT"...), so a streamer on several platforms sees who is where
## It stays out of the way until chat does something (or Streamer Mode or a
## real chat is on). Alerts never cover the webcam corner.

const INK := Color("2b1a0e")
const CREAM := Color("fff4d8")
const GOLD := Color("ffd23f")
const PILL := Color(0.99, 0.93, 0.78, 0.94)
const MAX_CARDS: int = 3
const MAX_RESULTS: int = 3
const CARD_WIDTH: float = 470.0
const CARD_GAP: float = 12.0
## The alert lane's top, as a share of the HUD's height.
const LANE_TOP: float = 0.33
## Alerts start under the chat column (leaderboard) unless that is lower than
## this share of the screen; then the leaderboard fades while they show.
const LANE_LOWEST: float = 0.55
const MARGIN: float = 24.0
const TUG_WIDTH: float = 520.0
## Each leaderboard column, and the least room a name gets in it (px).
const BOARD_COLUMN_WIDTH: float = 230.0
const BOARD_NAME_WIDTH: float = 96.0
## The status dot colours.
const DOT_OK := Color("4bd66a")
const DOT_WAIT := Color("ffc93c")
const DOT_BAD := Color("ff5a3c")
## Longest status line in a pill (characters).
const PILL_CHARS: int = 34

## One sliding alert.
class Card:
	var panel: PanelContainer
	var age: float = 0.0
	var y: float = -1.0
	var shielded: bool = false
	## A follower's or the likes' card: it makes way for paid events.
	var social: bool = false
	## Likes on this card so far (more likes add to it instead of a new card).
	var likes: int = 0
	var who: Label
	var how: Label


## One leaderboard line: a platform tag, "1. Name" (shortened if long), and
## the pieces (never cut off).
class BoardRow:
	var box: HBoxContainer
	var tag: PanelContainer
	var tag_text: Label
	var text: Label
	var pieces: Label


## One chat's status pill: a dot, the platform tag and its status line.
class StatusPill:
	var panel: PanelContainer
	var dot: Panel
	var tag: PanelContainer
	var tag_text: Label
	var text: Label

var def: StreamDef
var manager: StreamManager
var hud: HUD
var minimap: Control

var _tug_box: VBoxContainer
var _tug_bar: TugBar
var _help_label: Label
var _dump_label: Label
var _column: VBoxContainer
var _status_list: VBoxContainer
var _pills: Array[StatusPill] = []
var _shield: ShieldBadge
var _board: PanelContainer
var _help_rows: Array[BoardRow] = []
var _dump_rows: Array[BoardRow] = []
var _lane: Control
var _names: ViewerNames
var _cards: Array[Card] = []
var _status_wait: float = 0.0
var _receipt: Label
var _results: Array[String] = []
# Keep paid receipts separate so free balloons can't crowd them out. If a
# long shopping trip fills the line, roll further gifts into one exact total.
var _gift_results: Array[String] = []
var _extra_gifts: int = 0
var _extra_cleaned: int = 0
var _extra_added: int = 0
var _result_left: float = 0.0
# Small gifts have no opening card. Reserve a turn on the results line
# so a burst of finished events can't knock out their only thank-you.
var _thanks_count: int = 0
var _thanks_viewer: String = ""
var _showing_thanks: bool = false


func setup(stream_def: StreamDef, stream_manager: StreamManager, the_hud: HUD, the_minimap: Control) -> void:
	def = stream_def
	manager = stream_manager
	hud = the_hud
	minimap = the_minimap
	name = "StreamHud"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build()
	EventBus.stream_event.connect(_on_stream_event)
	EventBus.stream_event_finished.connect(_on_event_finished)
	EventBus.stream_stats_changed.connect(_refresh_stats)
	EventBus.chat_shield_changed.connect(_on_shield_changed)
	EventBus.settings_changed.connect(_on_settings_changed)
	_refresh_colors()
	_refresh_stats()
	_refresh_visibility()


## Help or sabotage colour (the colorblind palette swaps them).
func kind_color(kind: StringName) -> Color:
	if Settings.colorblind_palette:
		return def.help_color_colorblind if kind == &"help" else def.sabotage_color_colorblind
	return def.help_color if kind == &"help" else def.sabotage_color


## Is anything chat-related worth showing yet?
func is_active() -> bool:
	return Settings.streamer_mode or Settings.any_chat_on() or manager.received > 0 \
			or manager.simulator.chaos or manager.teams != null


# =============================================================================
# Building
# =============================================================================

func _build() -> void:
	# --- Tug-of-war, under the % plaque --------------------------------------
	_tug_box = VBoxContainer.new()
	_tug_box.name = "TugOfWar"
	_tug_box.add_theme_constant_override(&"separation", 4)
	_tug_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tug_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var labels := HBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tug_box.add_child(labels)
	_help_label = _label(UiTheme.display_font(), 22, CREAM, 8)
	_help_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_child(_help_label)
	_dump_label = _label(UiTheme.display_font(), 22, CREAM, 8)
	_dump_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dump_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_child(_dump_label)
	_tug_bar = TugBar.new()
	_tug_bar.custom_minimum_size = Vector2(TUG_WIDTH, 18.0)
	_tug_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tug_box.add_child(_tug_bar)
	# A small gift can be thanked before there are any results to put on the rope.
	_receipt = _label(UiTheme.body_font(800), 19, CREAM, 6)
	_receipt.custom_minimum_size.x = TUG_WIDTH
	_receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_receipt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_receipt.clip_text = true
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color(0.08, 0.05, 0.03, 0.74)
	backing.set_corner_radius_all(8)
	_receipt.add_theme_stylebox_override(&"normal", backing)
	_receipt.visible = false
	_tug_box.add_child(_receipt)
	manager.gift_thanks.connect(_on_thanks)
	hud.add_top_center(_tug_box)

	# --- Right column: status pill + shield, then the leaderboard -------------
	_column = VBoxContainer.new()
	_column.name = "ChatColumn"
	_column.add_theme_constant_override(&"separation", 10)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.alignment = BoxContainer.ALIGNMENT_BEGIN
	hud.add_top_right(_column)
	var status_row := HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_END
	status_row.add_theme_constant_override(&"separation", 8)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(status_row)
	_shield = ShieldBadge.new()
	_shield.visible = false
	_shield.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	status_row.add_child(_shield)
	# One pill per chat, stacked (made as chats are switched on).
	_status_list = VBoxContainer.new()
	_status_list.add_theme_constant_override(&"separation", 4)
	_status_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_row.add_child(_status_list)
	_board = PanelContainer.new()
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.panel_box(Color(0.1, 0.07, 0.04, 0.72), Color("8e5a2e"), 3, 14)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 10.0
	_board.add_theme_stylebox_override(&"panel", sb)
	_column.add_child(_board)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override(&"separation", 18)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(cols)
	_help_rows = _board_column(cols, "TOP HELPERS")
	_dump_rows = _board_column(cols, "TOP SABOTEURS")

	# --- Viewers' names (under the alerts) --------------------------------------
	_names = ViewerNames.new()
	_names.def = def
	_names.hud = hud
	_names.events = manager.events
	hud.add_layer(_names)

	# --- Alerts lane ------------------------------------------------------------
	_lane = Control.new()
	_lane.name = "ChatAlerts"
	_lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_layer(_lane)


func _board_column(parent: HBoxContainer, title: String) -> Array[BoardRow]:
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.custom_minimum_size = Vector2(BOARD_COLUMN_WIDTH, 0.0)
	parent.add_child(col)
	var head: Label = _label(UiTheme.display_font(), 18, GOLD, 6)
	head.text = title
	col.add_child(head)
	var rows: Array[BoardRow] = []
	for k: int in def.leaderboard_size:
		var r := BoardRow.new()
		r.box = HBoxContainer.new()
		r.box.add_theme_constant_override(&"separation", 6)
		r.box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(r.box)
		r.tag = _tag(13)
		r.tag_text = r.tag.get_child(0) as Label
		r.tag.visible = false
		r.box.add_child(r.tag)
		r.text = _label(UiTheme.body_font(800), 16, CREAM, 5)
		r.text.clip_text = true
		r.text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		r.text.custom_minimum_size = Vector2(BOARD_NAME_WIDTH, 0.0)
		r.text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.box.add_child(r.text)
		r.pieces = _label(UiTheme.body_font(800), 16, CREAM, 5)
		r.pieces.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.box.add_child(r.pieces)
		rows.append(r)
	return rows


## A small rounded platform tag (its colour and text are set later).
func _tag(font_size: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(6)
	sb.border_color = INK
	sb.set_border_width_all(2)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 1.0
	p.add_theme_stylebox_override(&"panel", sb)
	var l: Label = _label(UiTheme.body_font(800), font_size, Color.WHITE, 3)
	p.add_child(l)
	return p


## Paints a tag for platform `id` (`long` = full name, else the short tag).
func _paint_tag(tag: PanelContainer, text: Label, id: String, long: bool) -> void:
	var sb := tag.get_theme_stylebox(&"panel") as StyleBoxFlat
	var c: Color = def.platform_color(id)
	if sb != null and sb.bg_color != c:
		sb.bg_color = c
	var t: String = def.platform_name(id) if long else def.platform_tag(id)
	if text.text != t:
		text.text = t


# =============================================================================
# Every frame
# =============================================================================

func _process(delta: float) -> void:
	_place_column()
	_update_cards(delta)
	_update_names(delta)
	_status_wait -= delta
	if _status_wait <= 0.0:
		_status_wait = 0.25
		_refresh_status()
	# The shop keeps running, but covers the HUD. Only count reading time
	# on deck, and wait until then to play the thank-you sound too.
	if GameState.is_playing() and hud.visible:
		if _result_left > 0.0:
			_result_left -= delta
			if _result_left <= 0.0:
				_next_result()
		elif _thanks_count > 0 or not _gift_results.is_empty() or not _results.is_empty():
			_next_result()
	if _shield.visible:
		_shield.charge = manager.shield_charge()
		_shield.ready_now = manager.shield_ready()


## Keeps the chat column right under the minimap.
func _place_column() -> void:
	var w: float = maxf(_column.size.x, 1.0)
	var top: float = MARGIN
	if minimap != null and minimap.visible:
		top = minimap.position.y + minimap.size.y + 12.0
	# A webcam above the big chart can push a wide leaderboard down onto
	# the last two tool slots. Fit it to the spare width in that case.
	var k: float = 1.0
	if _board.visible:
		var bar: Rect2 = hud.tool_area()
		var bottom: float = _column.get_parent_control().global_position.y + top + _column.get_combined_minimum_size().y
		if bottom > bar.position.y - CARD_GAP:
			k = clampf((hud.hud_size().x - MARGIN - bar.end.x - CARD_GAP) / w, 0.7, 1.0)
		# The result line can extend down beside the top leaderboard row.
		if _tug_box.visible and _receipt.visible:
			var spare: float = hud.hud_size().x - MARGIN - _tug_box.get_global_rect().end.x - CARD_GAP
			k = minf(k, clampf(spare / w, 0.7, 1.0))
	_column.scale = Vector2.ONE * k
	_column.position = Vector2(-w * k - MARGIN, top)


func _update_cards(delta: float) -> void:
	if _cards.is_empty():
		_board.modulate.a = move_toward(_board.modulate.a, 1.0, delta * 5.0)
		return
	var view: Vector2 = hud.hud_size()
	var cam: Rect2 = hud.webcam_rect()
	var right: float = view.x - MARGIN
	var lane_top: float = view.y * LANE_TOP
	# A webcam on the right pushes the minimap and leaderboard down there, so
	# the alerts slide in from the left instead (never over the webcam).
	var from_left: bool = cam.size != Vector2.ZERO and cam.position.x > view.x * 0.5
	var fade_board: bool = false
	if not from_left:
		# Under the leaderboard when there's room; otherwise the board steps aside.
		var under: float = view.y * LANE_TOP
		if _column.visible:
			under = _column.get_global_rect().end.y - _lane.get_global_rect().position.y + CARD_GAP
		if under <= view.y * LANE_LOWEST:
			lane_top = maxf(lane_top, under)
		else:
			fade_board = _cards.size() > 0
	# A full burst needs three readable cards, even with a large streamer HUD.
	var stack: float = 0.0
	var widest: float = CARD_WIDTH
	for card: Card in _cards:
		stack += card.panel.size.y + CARD_GAP
		widest = maxf(widest, card.panel.size.x)
	# Leave the bottom row clear for cargo and tools, and keep the centre
	# of the screen clear for aiming even on a narrow display.
	var bottom: float = hud.chat_alert_bottom(from_left)
	if stack + lane_top > bottom and not from_left:
		lane_top = view.y * LANE_TOP
		fade_board = not _cards.is_empty()
	var fit: float = clampf((bottom - lane_top) / maxf(stack, 1.0), 0.0, 1.0)
	fit = minf(fit, maxf(view.x * 0.5 - MARGIN * 2.0, 0.0) / widest)
	_board.modulate.a = move_toward(_board.modulate.a, 0.0 if fade_board else 1.0, delta * 5.0)
	var y: float = lane_top
	var k: int = 0
	while k < _cards.size():
		var c: Card = _cards[k]
		c.age += delta
		var life: float = def.alert_seconds
		var slide: float = def.alert_slide_seconds
		if c.age >= life + slide:
			c.panel.queue_free()
			_cards.remove_at(k)
			continue
		# Slide in with a little overshoot, slide out the same way.
		var u: float = 1.0
		if c.age < slide:
			u = _back_out(c.age / slide)
		elif c.age > life:
			u = 1.0 - _back_in((c.age - life) / slide)
		c.panel.scale = Vector2.ONE * fit
		var w: float = c.panel.size.x * fit
		var x: float = lerpf(-w - 20.0, MARGIN, u) if from_left else lerpf(view.x + 20.0, right - w, u)
		c.y = y if c.y < 0.0 else lerpf(c.y, y, minf(delta * 10.0, 1.0))
		c.panel.position = Vector2(x, c.y)
		y += (c.panel.size.y + CARD_GAP) * fit
		k += 1


## Names of viewers whose event is out of sight step aside for our panels.
func _update_names(delta: float) -> void:
	_names.walls.clear()
	# The minimap and everything under it (and a webcam over it) are one wall.
	var webcam: Rect2 = hud.webcam_rect()
	var right := Rect2()
	if _column.visible:
		right = _column.get_global_rect()
	if minimap != null and minimap.visible:
		right = minimap.get_global_rect() if right.size == Vector2.ZERO else right.merge(minimap.get_global_rect())
	if webcam.size != Vector2.ZERO:
		if right.size != Vector2.ZERO and webcam.position.x > hud.hud_size().x * 0.5 and webcam.position.y == 0.0:
			right = right.merge(webcam)
		else:
			_names.walls.append(webcam)
	if right.size != Vector2.ZERO:
		_names.walls.append(right)
	_names.ceiling = hud.top_center_end() + CARD_GAP
	_names.lowest = hud.chat_alert_bottom(false) - CARD_GAP
	_names.small_boxes.clear()
	hud.add_small_boxes(_names.small_boxes)
	for c: Card in _cards:
		_names.walls.append(c.panel.get_global_rect())
	_names.refresh(delta)


static func _back_out(u: float) -> float:
	var s: float = 1.6
	var v: float = u - 1.0
	return 1.0 + v * v * ((s + 1.0) * v + s)


static func _back_in(u: float) -> float:
	var s: float = 1.6
	return u * u * ((s + 1.0) * u - s)


# =============================================================================
# Events
# =============================================================================

func _on_stream_event(e: Dictionary) -> void:
	if e.has("social"):
		_on_social(e)
		return
	var kind: StringName = StringName(String(e.get("kind", "help")))
	var d: StreamEventDef = e.get("def")
	var shielded: bool = bool(e.get("shielded", false))
	var shout: String = d.shout if d != null else "?"
	if e.get("team", false):
		shout = "TEAM: " + shout
	_add_card(String(e.get("user", "")), String(e.get("source", "")), kind, shout,
			_amount_text(e), shielded)
	AudioBus.play(&"alert_help" if kind == &"help" else &"alert_sabotage")
	_tug_bar.tug(kind == &"help")
	_refresh_visibility()


## A new follower, or a batch of likes ("142 likes!").
func _on_social(e: Dictionary) -> void:
	var n: int = int(e["amount"])
	var who: String = String(e["user"])
	var d: StreamEventDef = e["def"]
	_tug_bar.tug(false)
	_refresh_visibility()
	if e["social"] == ChatSocial.LIKE:
		AudioBus.play(&"plip")
		var from: String = "from your viewers"
		if not who.is_empty():
			from = "from %s%s" % [who, " and more" if (e["users"] as Array).size() > 1 else ""]
		for card: Card in _cards:
			if card.likes > 0 and card.age < def.alert_seconds:
				card.likes += n
				card.who.text = _likes_text(card.likes)
				card.how.text = from
				card.age = minf(card.age, def.alert_slide_seconds)
				return
		var c: Card = _add_social_card(e, _likes_text(n), d.shout, from, def.like_color)
		if c != null:
			c.likes = n
		return
	AudioBus.play(&"toast")
	if n > 1:
		_add_social_card(e, "%s new followers!" % Economy.group_digits(n), "THEY BROUGHT TRASH!",
				"%s and more" % who, def.follow_color)
	else:
		_add_social_card(e, who, d.shout, "brought %s pieces of trash!" % Economy.group_digits(int(e["pieces"])), def.follow_color)


static func _likes_text(n: int) -> String:
	return "%s like%s!" % [Economy.group_digits(n), "" if n == 1 else "s"]


## Paid events come first: with three cards up already there is no room for
## this one (the name still floats over the balloon).
func _add_social_card(e: Dictionary, who: String, shout: String, how: String, tint: Color) -> Card:
	if _cards.size() >= MAX_CARDS:
		return null
	var c: Card = _add_card(who, String(e["source"]), &"sabotage", shout, how, false, tint)
	c.social = true
	return c


func _on_thanks(viewer: String, count: int) -> void:
	_thanks_count += count
	_thanks_viewer = viewer
	if _result_left <= 0.0:
		_next_result()


func _on_event_finished(e: Dictionary, pieces: int) -> void:
	var d: StreamEventDef = e["def"]
	var who: String = String(e.get("user", "")).left(14)
	var others: int = (e["users"] as Array).size() - 1
	if who.is_empty():
		who = "Chat"
	elif others > 0:
		who += " +%d" % others
	var verb: String = "cleared" if d.kind == &"help" else "added"
	# Put the count before the event name so even a long title can't hide it.
	var text: String = "%s %s %s  •  %s" % [who, verb, Economy.group_digits(pieces), d.display_name]
	var paid: Dictionary = e.get("paid", {})
	if paid.is_empty():
		_result(text)
		return
	if _gift_results.size() < def.max_waiting and _extra_gifts == 0:
		_gift_results.append(text)
	else:
		_extra_gifts += 1
		if d.kind == &"help":
			_extra_cleaned += pieces
		else:
			_extra_added += pieces
	if _result_left <= 0.0:
		_next_result()


## A separate, bounded line lets viewers see actual pieces after the opening
## card has gone, even when three events finish on the same frame.
func _result(text: String) -> void:
	if _results.size() >= MAX_RESULTS:
		_results.pop_front()
	_results.append(text)
	if _result_left <= 0.0:
		_next_result()


func _next_result() -> void:
	if not GameState.is_playing() or not hud.visible:
		return
	if _extra_gifts > 0 and _gift_results.size() < def.max_waiting:
		_gift_results.append("%d more acts: %s cleared, %s added" % [_extra_gifts,
				Economy.group_digits(_extra_cleaned), Economy.group_digits(_extra_added)])
		_extra_gifts = 0
		_extra_cleaned = 0
		_extra_added = 0
	var waiting: bool = not _gift_results.is_empty() or not _results.is_empty()
	_receipt.visible = _thanks_count > 0 or waiting
	_refresh_visibility()
	if not _receipt.visible:
		_showing_thanks = false
		return
	_result_left = def.alert_seconds
	_showing_thanks = _thanks_count > 0 and (not _showing_thanks or not waiting)
	if _showing_thanks:
		_receipt.text = "Thanks for the gift, %s!" % _thanks_viewer if _thanks_count == 1 else \
				"Thanks for %d gifts, %s and chat!" % [_thanks_count, _thanks_viewer]
		_thanks_count = 0
		AudioBus.play(&"plip")
	elif not _gift_results.is_empty():
		_receipt.text = _gift_results.pop_front()
	else:
		_receipt.text = _results.pop_front()


## "500 bits", "gifted 5 subs", "typed !clean", "7 viewers"...
func _amount_text(e: Dictionary) -> String:
	var amount: int = int(e.get("amount", 1))
	var merged: int = (e["users"] as Array).size() if e.has("users") else int(e.get("merged", 1))
	if e.get("team", false):
		return "Shared goal  •  %d contributors" % merged
	var digits: String = Economy.group_digits(amount)
	# What the bridge says they gave ("sent 3 Roses", "Super Chat $5.00").
	var shown: String = String(e.get("shown", ""))
	if not shown.is_empty() and String(e.get("raw_type", "")) != "merged":
		return shown + "!" if shown.begins_with("sent ") else shown
	match String(e.get("raw_type", "")):
		"bits":
			return "cheered %s bits!" % digits
		"sub":
			return "subscribed!"
		"gift":
			return "sent %s!" % digits if amount > 1 else "sent a gift!"
		"command":
			# Use our own command label, never the viewer's message text.
			var event: StreamEventDef = e.get("def")
			return "typed %s" % event.chat_command if event != null else "used a chat command!"
		"merged":
			var platforms: int = int(e.get("platforms", 1))
			if platforms > 1:
				return "%d viewers on %d platforms" % [merged, platforms]
			return "%d events combined" % int(e["merged"]) if merged == 1 else "%d viewers joined forces" % merged
		"money":
			return "sent %s!" % def.amount_text(String(e.get("source", "")), amount)
		"simulated", "chaos":
			return def.amount_text(String(e.get("source", "")), amount)
	return "x%s" % digits


func _add_card(user: String, platform: String, kind: StringName, shout: String, amount: String, shielded: bool,
		tint: Color = Color.TRANSPARENT) -> Card:
	while _cards.size() >= MAX_CARDS:
		var goes: int = 0 # the oldest, but a follow or like card first
		for k: int in _cards.size():
			if _cards[k].social:
				goes = k
				break
		_cards[goes].panel.queue_free()
		_cards.remove_at(goes)
	var color: Color = kind_color(kind) if tint.a <= 0.0 else tint
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StoryBox.make(color.darkened(0.15), INK, 5, 18, false)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override(&"panel", sb)
	panel.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	# The badge: + for help, ! for sabotage (readable without colour).
	var badge: Label = _label(UiTheme.display_font(), 54, CREAM, 12)
	badge.text = "+" if kind == &"help" else "!"
	badge.custom_minimum_size = Vector2(40.0, 0.0)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(badge)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	# Quiet cards put the platform beside the viewer, saving a line per act.
	var compact: bool = Settings.popups != Settings.Popups.ALL
	var heading: BoxContainer = col
	if compact:
		heading = HBoxContainer.new()
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heading.add_theme_constant_override(&"separation", 8)
		col.add_child(heading)
	var tag: PanelContainer = _tag(16)
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_paint_tag(tag, tag.get_child(0) as Label, platform, true)
	heading.add_child(tag)
	var who: Label = _label(UiTheme.display_font(), 32 if compact else 46, CREAM, 10)
	who.text = user
	who.clip_text = true
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(who)
	var what: Label = _label(UiTheme.display_font(), 24 if compact else 28, GOLD if kind == &"help" else Color("fff0a8"), 9)
	what.text = shout
	col.add_child(what)
	var how: Label = _label(UiTheme.body_font(800), 18, CREAM, 6)
	how.text = "Shield -%d%%  •  %s" % [roundi((1.0 - def.shield_share) * 100.0), amount] if shielded else amount
	how.clip_text = true
	how.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if shielded:
		how.add_theme_color_override(&"font_color", Color("b8f6ff"))
	col.add_child(how)
	_lane.add_child(panel)
	var c := Card.new()
	c.panel = panel
	c.shielded = shielded
	c.who = who
	c.how = how
	_cards.append(c)
	return c


func _refresh_stats() -> void:
	var st: StreamStats = manager.stats
	_help_label.text = "CHAT HELPED: %s" % Economy.group_digits(st.helped)
	_dump_label.text = "CHAT DUMPED: %s" % Economy.group_digits(st.dumped)
	_tug_bar.share = st.help_share()
	var helpers: Array = st.top(&"help", def.leaderboard_size)
	var dumpers: Array = st.top(&"sabotage", def.leaderboard_size)
	for k: int in _help_rows.size():
		_fill_row(_help_rows[k], helpers, k)
	for k: int in _dump_rows.size():
		_fill_row(_dump_rows[k], dumpers, k)
	_refresh_visibility()


## One leaderboard line from rows [[name, pieces, platform], ...].
func _fill_row(r: BoardRow, rows: Array, k: int) -> void:
	if k >= rows.size():
		r.tag.visible = false
		r.text.text = "-" if k == 0 else ""
		r.pieces.text = ""
		return
	var row: Array = rows[k]
	r.tag.visible = true
	_paint_tag(r.tag, r.tag_text, String(row[2]), false)
	r.text.text = "%d. %s" % [k + 1, String(row[0])]
	r.pieces.text = Economy.group_digits(int(row[1]))


## One pill per chat: a coloured dot (green connected, yellow trying, red
## needs setup), the platform tag and a short status line.
func _refresh_status() -> void:
	var list: Array[StreamAdapter] = manager.status_adapters()
	while _pills.size() < list.size():
		_pills.append(_make_status_pill())
	for k: int in _pills.size():
		var p: StatusPill = _pills[k]
		p.panel.visible = k < list.size()
		if k >= list.size():
			continue
		var a: StreamAdapter = list[k]
		var text: String = a.status_text
		var dot: Color = DOT_OK
		match a.status:
			StreamAdapter.Status.CONNECTING, StreamAdapter.Status.RETRYING:
				dot = DOT_WAIT
			StreamAdapter.Status.NEEDS_SETUP, StreamAdapter.Status.OFF:
				dot = DOT_BAD
		if a == manager.simulator:
			text = "CHAOS MODE" if manager.simulator.chaos else InputDefaults.words("Simulator ({key:toggle_stream_sim})")
		if Settings.chat_paused:
			text = "Chat paused"
			dot = DOT_WAIT
		# Single-platform chats show their platform's tag; the others their name.
		p.tag.visible = not a.platform.is_empty() and a != manager.simulator
		if p.tag.visible:
			_paint_tag(p.tag, p.tag_text, a.platform, true)
		var line: String = text if p.tag.visible or a == manager.simulator else "%s: %s" % [a.label(), text]
		if line.length() > PILL_CHARS:
			if a is TwitchAdapter and line.begins_with("Reading #"):
				# Even on a long channel name keep the live count visible.
				var suffix: String = line.substr(line.find(" · "))
				line = line.substr(0, PILL_CHARS - suffix.length() - 1) + "…" + suffix
			else:
				line = line.substr(0, PILL_CHARS - 1) + "…"
		if p.text.text != line:
			p.text.text = line
		var sb: StyleBoxFlat = p.dot.get_theme_stylebox(&"panel") as StyleBoxFlat
		if sb != null and sb.bg_color != dot:
			sb.bg_color = dot


func _make_status_pill() -> StatusPill:
	var p := StatusPill.new()
	p.panel = _pill()
	p.panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_status_list.add_child(p.panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.panel.add_child(row)
	p.dot = Panel.new()
	p.dot.custom_minimum_size = Vector2(14.0, 14.0)
	p.dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_box := StyleBoxFlat.new()
	dot_box.bg_color = DOT_WAIT
	dot_box.set_corner_radius_all(7)
	dot_box.border_color = INK
	dot_box.set_border_width_all(2)
	p.dot.add_theme_stylebox_override(&"panel", dot_box)
	row.add_child(p.dot)
	p.tag = _tag(14)
	p.tag_text = p.tag.get_child(0) as Label
	row.add_child(p.tag)
	p.text = _label(UiTheme.body_font(800), 18, Color("5a3618"), 0)
	row.add_child(p.text)
	return p


func _on_shield_changed(ready_now: bool) -> void:
	_shield.visible = manager.shield_owned()
	if ready_now:
		AudioBus.play(&"shield_up")


func _on_settings_changed(section: StringName, key: StringName) -> void:
	if key == &"popups":
		_refresh_visibility()
	elif section == &"stream" or key == &"colorblind_palette":
		_refresh_colors()
		_refresh_visibility()


func _refresh_colors() -> void:
	_tug_bar.help_color = kind_color(&"help")
	_tug_bar.sabotage_color = kind_color(&"sabotage")
	_tug_bar.queue_redraw()


func _refresh_visibility() -> void:
	var on: bool = is_active()
	_status_list.visible = on
	# The shared goals run in the background. Show only actual cleanup or dumps,
	# and keep the numeric breakdown for players who opted into all text.
	var has_results: bool = manager.stats.helped > 0 or manager.stats.dumped > 0
	_tug_box.visible = on and (has_results or _receipt.visible)
	_tug_bar.visible = has_results
	_help_label.get_parent_control().visible = has_results and Settings.popups == Settings.Popups.ALL
	_board.visible = on and Settings.show_leaderboard and has_results
	_shield.visible = manager.shield_owned()


func _pill() -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiTheme.panel_box(PILL, Color("8e5a2e"), 3, 14)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	p.add_theme_stylebox_override(&"panel", sb)
	return p


func _label(font: Font, font_size: int, color: Color, outline: int) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	if outline > 0:
		l.add_theme_color_override(&"font_outline_color", INK)
		l.add_theme_constant_override(&"outline_size", outline)
	return l
