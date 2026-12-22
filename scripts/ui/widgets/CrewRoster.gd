class_name CrewRoster
extends VBoxContainer
## A preview of the four stations. Use the same reach and timing as the
## sailors, including the Bare Hands fallback if you don't own a tool yet.

const RULES: CrewDef = preload("res://data/crew.tres")
const TEAL := Color("17665d")

var _grid := GridContainer.new()
var _stations: Array[Label] = []
var _icons: Array[IconView] = []


func _init() -> void:
	add_theme_constant_override(&"separation", 14)
	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "Deck roster"
	add_child(title)
	_grid.add_theme_constant_override(&"h_separation", 16)
	_grid.add_theme_constant_override(&"v_separation", 12)
	add_child(_grid)
	for kind: StringName in CrewDef.SPECIALTIES:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := UiTheme.panel_box(Color("fff5dc"), UiTheme.WOOD, 3, 12)
		box.set_content_margin_all(14.0)
		panel.add_theme_stylebox_override(&"panel", box)
		_grid.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override(&"separation", 12)
		panel.add_child(row)
		var icon := IconView.new()
		icon.custom_minimum_size = Vector2(64, 64)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.icon = kind
		row.add_child(icon)
		_icons.append(icon)
		var info := Label.new()
		info.add_theme_font_override(&"font", UiTheme.body_font(800))
		info.add_theme_font_size_override(&"font_size", 18)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		_stations.append(info)
	var note := Label.new()
	note.text = "Deckhands use Bare Hands until you own their tool. You can use the same tool at the same time."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.theme_type_variation = &"SmallLabel"
	add_child(note)


func fit(columns: int) -> void:
	_grid.columns = columns


## Repaint when entering Crew or buying an upgrade, not on every payout.
func refresh(p: Progress) -> void:
	for i: int in _stations.size():
		var kind: StringName = CrewDef.SPECIALTIES[i]
		var specialty: String = ""
		for upgrade: UpgradeDef in p.shop.upgrades:
			if upgrade.grants_tool != null and upgrade.grants_tool.kind == kind:
				specialty = upgrade.grants_tool.display_name
				break
		var hired: bool = i < CrewDef.active_count(p, p.boat)
		var locked: bool = i >= p.boat.crew_stations.size()
		var label: Label = _stations[i]
		_icons[i].locked = locked
		_icons[i].fade = 0.0 if hired else 0.55
		label.add_theme_color_override(&"font_color", TEAL if hired else UiTheme.WOOD_DARK)
		var status: String = "Next hire" if i == p.level(&"hire_crew") else "Vacant"
		if hired or locked:
			status = "On duty" if hired else "Locked"
		label.text = "%d  ·  %s\n%s" % [i + 1, status, specialty]
		if locked:
			label.text += "\nNeeds " + ("Harbor Sentinel" if i < 2 else "Horizon")
		else:
			var gear: ToolDef = CrewDef.equipment(p, i)
			if gear.kind != kind:
				label.text += "\nBare Hands for now"
			var tool: CleanupTool = CleanupTool.create(gear, p)
			label.text += "\n%.1f m  ·  %.2f s per cast" % [RULES.reach(tool), RULES.cycle(tool)]
