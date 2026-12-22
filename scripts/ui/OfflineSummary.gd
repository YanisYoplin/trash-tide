extends PanelContainer
## Night Shift's one-shot card sits below the cleanup plaque, not over the
## crosshair. Coins are already in the wallet: no collect button to miss.

var _left: float
var _announced: bool = false


func _init(coins: float, seconds: float, capped: bool, lifetime: float) -> void:
	name = "OfflineSummary"
	visible = false
	_left = lifetime
	process_mode = Node.PROCESS_MODE_ALWAYS # Keep visibility in sync when a menu pauses the world.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_theme_stylebox_override(&"panel", StoryBox.make(UiTheme.PARCHMENT, UiTheme.WOOD))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var heading := Label.new()
	heading.text = "While you were away…"
	heading.theme_type_variation = &"HeaderLabel"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	row.add_child(CoinIcon.new())
	var reward := Label.new()
	reward.text = "+%s %s" % [Economy.format_big(coins), "coin" if coins == 1.0 else "coins"]
	reward.add_theme_font_override(&"font", UiTheme.display_font())
	reward.add_theme_font_size_override(&"font_size", 34)
	row.add_child(reward)
	var detail := Label.new()
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.text = "Night Shift: %s%s\nYour ocean is just as you left it." % [
			_duration(seconds), " (limit reached)" if capped else ""]
	column.add_child(detail)


## The boot splash and title can take as long as they need. Menus hide the
## card and pause its clock, so it never steals a click from the player.
func _process(delta: float) -> void:
	visible = GameState.is_playing()
	if not visible:
		return
	if not _announced:
		_announced = true
		AudioBus.play(&"coin")
	_left -= delta
	if _left <= 0.0:
		queue_free()


static func _duration(seconds: float) -> String:
	if seconds < 60.0:
		return "<1 min"
	var hours: int = floori(seconds / 3600.0)
	var minutes: int = floori(seconds / 60.0) % 60
	if hours == 0:
		return "%d min" % minutes
	return "%d h %d min" % [hours, minutes] if minutes > 0 else "%d h" % hours
