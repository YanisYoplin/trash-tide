class_name MasteryPage
extends Control
## The second page of the Sea Chart. Keep the cards in place as points
## arrive and ranks change, so a player can buy again without re-aiming.

signal rank_requested(id: StringName)

const INK_TEAL := Color("17665d")
const RUST := Color("a33b22")
const CARD_WIDTH: float = 420.0
const RULES: MasteryDef = CaptainMastery.RULES

class Card:
	var track: MasteryTrackDef
	var icon: IconView
	var rank: Label
	var current: Label
	var next: Label
	var buy: Button

var _cards: Array[Card] = []
var _status: Label


func _init() -> void:
	name = "MasteryPage"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 14)
	add_child(column)
	column.add_child(UiTheme.big_label("CAPTAIN'S MASTERY", 60, UiTheme.CREAM, 14))
	_status = _label(column, "", 25, INK_TEAL, true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 22)
	grid.add_theme_constant_override(&"v_separation", 22)
	column.add_child(grid)
	for track: MasteryTrackDef in RULES.tracks:
		_add_card(grid, track)
	var note := _label(column, "Each rank costs more and adds a little less. Your ranks carry over to New Ocean+.", 21, UiTheme.INK)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resized.connect(_fit.bind(column))
	column.minimum_size_changed.connect(_fit.bind(column))
	visibility_changed.connect(_fit.bind(column))


## A CenterContainer can't shrink below its children's minimum size. Keep
## the natural card layout and scale just this column to fit the free space.
## The focus ring and the button hit areas follow the same transform.
func _fit(column: VBoxContainer) -> void:
	if not is_visible_in_tree() or size.x <= 0.0 or size.y <= 0.0:
		return
	var natural: Vector2 = column.get_combined_minimum_size()
	if natural.x <= 0.0 or natural.y <= 0.0:
		return
	var factor: float = minf(1.0, minf(size.x / natural.x, size.y / natural.y))
	column.size = natural
	column.scale = Vector2.ONE * factor
	column.position = (size - natural * factor) * 0.5


func refresh(mastery: CaptainMastery, skills: SkillTree, points: int) -> void:
	var unlocked: bool = mastery.unlocked(skills)
	if unlocked:
		_status.text = "Total rank %d   ·   Spend Eco Points on any specialty, as often as you like." % mastery.total_rank()
	else:
		_status.text = "Chart any %d stops to unlock   ·   %d charted   ·   Streamer stops are optional." % [
				RULES.stops_needed, skills.owned_count()]
	_status.add_theme_color_override(&"font_color", INK_TEAL if unlocked else RUST)
	for card: Card in _cards:
		var track: MasteryTrackDef = card.track
		var level: int = mastery.rank(track.id)
		var price: int = mastery.cost(track.id)
		card.rank.text = "RANK %d" % level
		card.icon.locked = not unlocked
		card.icon.fade = 0.0 if unlocked else 0.55
		var current: String = _percent(RULES.bonus(track, level))
		var next: String = _percent(RULES.bonus(track, level + 1))
		card.current.text = "Now  " + current
		card.next.text = "Next  " + next
		if price == 0:
			card.next.text = ""
		elif current == next:
			# After many oceans a rank can add less than a hundredth of a
			# percentage point. Don't imply that it does nothing.
			card.next.text = "Next gain < 0.01%"
		card.buy.disabled = not unlocked or price <= 0 or points < price
		if price <= 0:
			card.buy.text = "Max rank"
		elif not unlocked:
			card.buy.text = "Locked  ·  %d Eco Points" % price
		elif points < price:
			card.buy.text = "Need %d more  ·  %d Eco Points" % [price - points, price]
		else:
			card.buy.text = "Rank up  ·  %d Eco Points" % price


func celebrate(id: StringName) -> void:
	for card: Card in _cards:
		if card.track.id == id:
			card.icon.pivot_offset = card.icon.size * 0.5
			card.icon.scale = Vector2(1.4, 1.4)
			var tw := create_tween()
			tw.tween_property(card.icon, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			return


func _add_card(grid: GridContainer, track: MasteryTrackDef) -> void:
	var card := Card.new()
	card.track = track
	_cards.append(card)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = CARD_WIDTH
	panel.add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.CREAM, UiTheme.WOOD_DARK, 6, 20))
	grid.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 10)
	panel.add_child(body)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override(&"separation", 12)
	body.add_child(heading)
	card.icon = IconView.new()
	card.icon.icon = track.icon
	card.icon.custom_minimum_size = Vector2(74, 74)
	heading.add_child(card.icon)
	var names := VBoxContainer.new()
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.add_theme_constant_override(&"separation", 0)
	heading.add_child(names)
	_label(names, track.display_name, 32, UiTheme.INK, true)
	card.rank = _label(names, "", 19, UiTheme.WOOD_DARK)
	var about := _label(body, track.description, 20, UiTheme.INK)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.y = 60.0
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var preview := HBoxContainer.new()
	body.add_child(preview)
	card.current = _label(preview, "", 23, UiTheme.WOOD_DARK, true)
	card.next = _label(preview, "", 23, INK_TEAL, true)
	card.next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	card.buy = Button.new()
	card.buy.name = String(track.id)
	card.buy.custom_minimum_size.y = 54.0
	card.buy.add_theme_color_override(&"font_disabled_color", UiTheme.PARCHMENT_DARK)
	card.buy.pressed.connect(rank_requested.emit.bind(track.id))
	body.add_child(card.buy)


static func _label(parent: Control, text: String, pixels: int, ink: Color, display: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override(&"font", UiTheme.display_font() if display else UiTheme.body_font(800))
	label.add_theme_font_size_override(&"font_size", pixels)
	label.add_theme_color_override(&"font_color", ink)
	parent.add_child(label)
	return label


static func _percent(value: float) -> String:
	if value == 0.0:
		return "0%"
	return ("+" if value > 0.0 else "") + SkillNodeDef.number_text(value * 100.0) + "%"
