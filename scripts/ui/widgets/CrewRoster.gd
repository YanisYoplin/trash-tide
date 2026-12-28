class_name CrewRoster
extends VBoxContainer
## One tool rack per station. Each rack is independent of the captain's hotbar.

const RULES: CrewDef = preload("res://data/crew.tres")
const TEAL := Color("17665d")

var _grid := GridContainer.new()
var _tallies: Array[Label] = []
var _stations: Array[Label] = []
var _racks: Array[HBoxContainer] = []
var _progress: Progress


func _init() -> void:
	add_theme_constant_override(&"separation", 12)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 20)
	add_child(header)
	var title := Label.new()
	title.theme_type_variation = &"HeaderLabel"
	title.text = "Deck roster"
	header.add_child(title)
	var note := Label.new()
	note.text = "Pick a tool for each hire. Everyone shares your tools and upgrades automatically."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.theme_type_variation = &"SmallLabel"
	header.add_child(note)
	_grid.add_theme_constant_override(&"h_separation", 16)
	_grid.add_theme_constant_override(&"v_separation", 12)
	add_child(_grid)
	for i: int in CrewDef.SPECIALTIES.size():
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var box := UiTheme.panel_box(Color("fff5dc"), UiTheme.WOOD, 3, 12)
		box.set_content_margin_all(12.0)
		panel.add_theme_stylebox_override(&"panel", box)
		_grid.add_child(panel)
		var col := VBoxContainer.new()
		col.add_theme_constant_override(&"separation", 8)
		panel.add_child(col)
		var info := Label.new()
		info.add_theme_font_override(&"font", UiTheme.body_font(800))
		info.add_theme_font_size_override(&"font_size", 18)
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(info)
		_stations.append(info)
		var rack := HBoxContainer.new()
		rack.alignment = BoxContainer.ALIGNMENT_CENTER
		rack.add_theme_constant_override(&"separation", 8)
		col.add_child(rack)
		_racks.append(rack)
		var group := ButtonGroup.new()
		for kind: StringName in CrewDef.KINDS:
			rack.add_child(_button(i, kind, group))
		var tally := Label.new()
		tally.theme_type_variation = &"SmallLabel"
		tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(tally)
		_tallies.append(tally)


func _button(station: int, kind: StringName, group: ButtonGroup) -> Button:
	var button := Button.new()
	button.name = String(kind)
	button.custom_minimum_size = Vector2(54, 54)
	button.toggle_mode = true
	button.button_group = group
	button.pressed.connect(_pick.bind(station, kind))
	for state: StringName in [&"normal", &"hover", &"disabled", &"pressed", &"hover_pressed"]:
		var selected: bool = state == &"pressed" or state == &"hover_pressed"
		var bg: Color = Color("ffd23f") if selected else Color("f5d299")
		if state == &"hover":
			bg = Color.WHITE
		elif state == &"disabled":
			bg = Color("e4d8bd")
		var box := UiTheme.panel_box(bg, TEAL if selected else UiTheme.WOOD, 4 if selected else 2, 9)
		box.shadow_size = 0
		box.set_content_margin_all(4.0)
		button.add_theme_stylebox_override(state, box)
	var icon := IconView.new()
	icon.icon = kind
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	return button


func _pick(station: int, kind: StringName) -> void:
	if CrewDef.assign(_progress, station, kind):
		_refresh_station(station)


func set_tally(i: int, caught: int, seconds: float) -> void:
	var rate: float = float(caught) / seconds if seconds > 0.0 else 0.0
	_tallies[i].text = "%s caught  ·  %s/s average" % [Economy.group_digits(caught), LiveRates.display(rate)]


func fit(columns: int) -> void:
	_grid.columns = columns


## Repaint when entering Crew or buying an upgrade, not on every payout.
func refresh(p: Progress) -> void:
	_progress = p
	for i: int in _stations.size():
		_refresh_station(i)


func _refresh_station(i: int) -> void:
	var p: Progress = _progress
	var hired: bool = i < CrewDef.active_count(p, p.boat)
	var label: Label = _stations[i]
	label.add_theme_color_override(&"font_color", TEAL if hired else UiTheme.WOOD_DARK)
	_racks[i].visible = hired
	_tallies[i].visible = hired
	if hired:
		set_tally(i, 0, 0.0)
	if i >= p.boat.crew_stations.size():
		label.text = "%d  ·  Locked\nNeeds %s" % [i + 1, "Harbor Sentinel" if i < 2 else "Horizon"]
		return
	var gear: ToolDef = CrewDef.equipment(p, i)
	var tool: CleanupTool = CleanupTool.create(gear, p)
	var feet: Vector3 = p.boat.crew_stations[i]
	var status: String = "Left" if feet.x < 0.0 else "Right"
	if feet.z < 0.0:
		status = "Front " + status.to_lower()
	if not hired:
		status = "Next hire" if i == p.level(&"hire_crew") else "Vacant"
	var capacity: int = RULES.capacity(tool)
	var catch_text: String = "1 piece" if capacity == 1 else "up to %d pcs" % capacity
	if gear.metal_only:
		catch_text = "up to %d metal" % capacity
	label.text = "%d  ·  %s  ·  %s\n%.1f m  ·  %.2f s/cast min  ·  %s" % [i + 1, status,
			gear.display_name, RULES.reach(tool), RULES.cycle(tool), catch_text]
	if not hired:
		return
	# Keep special effects visible even when the crew is between casts.
	var bonuses: PackedStringArray = []
	if gear.area == ToolDef.Area.CIRCLE:
		bonuses.append("%.1f m radius" % tool.area_radius())
	elif gear.area == ToolDef.Area.CONE:
		bonuses.append("%.0f° fan" % rad_to_deg(tool.cone_half_angle() * 2.0))
	if gear.kind == &"net" and p.perk(Progress.PERK_NET_MAGNET):
		bonuses.append("Magnetic Mesh")
	if CrewDef.powers_rig(gear):
		if p.level(&"storm_coil") > 0:
			bonuses.append("Storm Coil")
		if p.level(&"cut_recovery") > 0:
			bonuses.append("Hot Swap")
	if not bonuses.is_empty():
		label.text += "\n" + "  ·  ".join(bonuses)
	for j: int in CrewDef.KINDS.size():
		var kind: StringName = CrewDef.KINDS[j]
		var button := _racks[i].get_child(j) as Button
		var icon := button.get_child(0) as IconView
		button.disabled = not p.owns_tool_kind(kind)
		icon.locked = button.disabled
		icon.fade = 0.55 if button.disabled else 0.0
		button.button_pressed = gear.kind == kind
		if button.disabled:
			for upgrade: UpgradeDef in p.shop.upgrades:
				if upgrade.grants_tool != null and upgrade.grants_tool.kind == kind:
					button.tooltip_text = "Buy %s in Tools." % upgrade.grants_tool.display_name
					break
		else:
			var option: ToolDef = p.tool_of_kind(kind)
			button.tooltip_text = option.display_name + (" (metal only)" if option.metal_only else "")
