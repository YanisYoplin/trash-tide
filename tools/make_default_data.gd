extends SceneTree
## Bootstraps the data files in res://data/ with default values.
##
## Run from the project folder:
##   godot --headless --path . --script res://tools/make_default_data.gd
##
## It NEVER overwrites a file that already exists (so your Inspector tweaks are
## safe) unless you add "-- --force" at the end of the command.
## Values not listed here use the defaults written in scripts/resources/*.gd.

var _force: bool = false

## Per-preset overrides (spec section 4.3 / 21).
const PRESETS: Dictionary = {
	&"potato": {
		"display_name": "Potato", "sort_order": 0, "msaa": 0, "screen_space_aa": 1,
		"render_scale": 0.67, "upscaler": 1, "shadows_enabled": false, "shadow_atlas_size": 1024,
		"shadow_max_distance": 30.0, "shadow_filter": 0, "ocean_inner_spacing": 1.2, "foam_detail": 0, "cloud_count": 8,
		"glow_enabled": false, "trash_instance_budget": 5000, "near_field_radius_chunks": 2,
		"small_trash_outlines": false, "wildlife_multiplier": 0.25, "max_particles": 250,
	},
	&"low": {
		"display_name": "Low", "sort_order": 1, "msaa": 0, "screen_space_aa": 1,
		"render_scale": 0.85, "upscaler": 1, "shadows_enabled": true, "shadow_atlas_size": 2048,
		"shadow_max_distance": 40.0, "shadow_filter": 1, "ocean_inner_spacing": 0.85, "foam_detail": 1, "cloud_count": 14,
		"glow_enabled": false, "trash_instance_budget": 10000, "near_field_radius_chunks": 3,
		"small_trash_outlines": false, "wildlife_multiplier": 0.5, "max_particles": 500,
	},
	&"medium": {
		"display_name": "Medium", "sort_order": 2, "msaa": 1, "screen_space_aa": 0,
		"render_scale": 1.0, "upscaler": 0, "shadows_enabled": true, "shadow_atlas_size": 2048,
		"shadow_max_distance": 60.0, "shadow_filter": 1, "ocean_inner_spacing": 0.6, "foam_detail": 1, "cloud_count": 22,
		"glow_enabled": true, "trash_instance_budget": 25000, "near_field_radius_chunks": 4,
		"small_trash_outlines": false, "wildlife_multiplier": 0.75, "max_particles": 1000,
	},
	&"high": {
		"display_name": "High", "sort_order": 3, "msaa": 1, "screen_space_aa": 0,
		"render_scale": 1.0, "upscaler": 0, "shadows_enabled": true, "shadow_atlas_size": 4096,
		"shadow_max_distance": 80.0, "ocean_inner_spacing": 0.45, "foam_detail": 2, "cloud_count": 32,
		"glow_enabled": true, "trash_instance_budget": 50000, "near_field_radius_chunks": 5,
		"small_trash_outlines": true, "wildlife_multiplier": 1.0, "max_particles": 2000,
	},
	&"ultra": {
		"display_name": "Ultra", "sort_order": 4, "msaa": 2, "screen_space_aa": 0,
		"render_scale": 1.0, "upscaler": 0, "shadows_enabled": true, "shadow_atlas_size": 4096,
		"shadow_max_distance": 120.0, "shadow_filter": 3, "ocean_inner_spacing": 0.35, "foam_detail": 2, "cloud_count": 44,
		"glow_enabled": true, "trash_instance_budget": 100000, "near_field_radius_chunks": 7,
		"small_trash_outlines": true, "wildlife_multiplier": 1.25, "max_particles": 4000,
	},
}

## The four ocean waves: [direction degrees, wavelength m, amplitude m, steepness].
## A calm, storybook sea: long lazy swells plus a little chop.
const WAVES: Array = [
	[25.0, 28.0, 0.22, 0.65],
	[-38.0, 16.5, 0.12, 0.6],
	[72.0, 9.4, 0.06, 0.5],
	[158.0, 5.1, 0.03, 0.45],
]


func _initialize() -> void:
	_force = OS.get_cmdline_user_args().has("--force")
	for id: StringName in PRESETS:
		var preset := QualityPreset.new()
		preset.preset_id = id
		var values: Dictionary = PRESETS[id]
		for key: String in values:
			preset.set(key, values[key])
		_save(preset, "res://data/quality_presets/%s.tres" % id)

	var ocean := OceanDef.new()
	var waves: Array[WaveDef] = []
	for spec: Array in WAVES:
		var w := WaveDef.new()
		w.direction_degrees = spec[0]
		w.wavelength = spec[1]
		w.amplitude = spec[2]
		w.steepness = spec[3]
		waves.append(w)
	ocean.waves = waves
	_save(ocean, "res://data/ocean.tres")

	_save(WorldLook.new(), "res://data/world_look.tres")
	_save(CameraRigDef.new(), "res://data/camera_rig.tres")
	_save(BoatDef.new(), "res://data/boats/leaky_dinghy.tres")

	# Phase 1: the trash types, the balance sheet, tools, recycler and game feel.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/tools"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/recyclers"))
	var trash_types: Array[TrashType] = []
	for spec: Dictionary in trash_type_specs:
		var path: String = "res://data/trash_types/%s.tres" % spec["id"]
		var t := TrashType.new()
		for key: String in spec:
			t.set(key, spec[key])
		_save(t, path)
		# Link to the saved file (or the user's existing edited one).
		trash_types.append(load(path) as TrashType)
	var balance := BalanceDef.new()
	balance.trash_types = trash_types
	_save(balance, "res://data/balance.tres")
	_save(ToolDef.new(), "res://data/tools/bare_hands.tres")
	_save(RecyclerDef.new(), "res://data/recyclers/rusty_compactor.tres")
	_save(FeelDef.new(), "res://data/feel.tres")
	_save(TrashLookDef.new(), "res://data/trash_look.tres")
	# Phase 1.5: first person.
	_save(FirstPersonDef.new(), "res://data/first_person.tres")
	_save(DeckDef.new(), "res://data/deck.tres")
	_save(HandsDef.new(), "res://data/hands.tres")
	# Phase 2: the wind and how sailing looks and feels.
	_save(WindDef.new(), "res://data/wind.tres")
	_save(SailingDef.new(), "res://data/sailing.tres")
	_phase_3()
	_phase_4()
	_phase_5()
	_phase_6()
	_phase_7()
	_phase_8()
	_phase_9()
	quit()


## Phase 9: saving, New Ocean+.
func _phase_9() -> void:
	_save(OceanProgressionDef.new(), "res://data/ocean_progression.tres")
	_save(OfflineIncomeDef.new(), "res://data/offline_income.tres")
	_save(SaveDef.new(), "res://data/save.tres")
	_save(EndingDef.new(), "res://data/ending.tres")
	_save(SpeedTestDef.new(), "res://data/speed_test.tres")
	var credits := CreditsDef.new()
	for spec: Dictionary in credit_specs:
		credits.sections.append(_make(CreditsSection.new(), spec) as CreditsSection)
	_save(credits, "res://data/credits.tres")


## The credits: every job goes to everybody (CreditsDef mixes who's first).
var credit_specs: Array[Dictionary] = [
	{"title": "Business & Executive", "note": "Meetings were held. Mostly on the couch.", "picture": &"coins", "jobs": PackedStringArray([
		"Executive Producer", "Publisher", "CEO", "President", "COO", "Board Member"])},
	{"title": "Production", "note": "Asked \"is it done yet?\" about nine hundred times.", "picture": &"helm", "jobs": PackedStringArray([
		"Producer", "Senior Producer", "Associate Producer", "Game Director", "Project Manager",
		"Production Coordinator"])},
	{"title": "Design", "note": "Decided the sea should be blue.", "picture": &"star", "jobs": PackedStringArray([
		"Game Designer", "Lead Designer", "Art Director", "Localization Producer"])},
	{"title": "Technical", "note": "It worked on their computer.", "picture": &"gears", "jobs": PackedStringArray([
		"Lead Programmer", "Systems Programmer", "Engineer", "Technical Artist", "QA Lead", "Test Manager"])},
	{"title": "Other & Specialized", "note": "Nobody else applied.", "picture": &"magnet", "jobs": PackedStringArray([
		"Audio Director", "Sound Designer", "Marketing Director", "Legal", "Finance", "Sales"])},
	{"title": "Very Important Jobs", "note": "Somebody had to.", "picture": &"duck", "jobs": PackedStringArray([
		"Seagull Wrangler", "Whale Choreographer", "Golden Duck Hider", "Official Bottle Counter",
		"Person Who Yells \"Man Overboard!\"", "Head of Snacks", "Assistant to the Head of Snacks"])},
]


## Phase 3: tools 1-5, boats 2-3, the shop's upgrades, the shop and the pace.
func _phase_3() -> void:
	for dir: String in ["res://data/upgrades", "res://data/boats", "res://data/tools"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var tools: Dictionary[StringName, ToolDef] = {}
	tools[&"bare_hands"] = load("res://data/tools/bare_hands.tres") as ToolDef
	for spec: Dictionary in tool_specs:
		var path: String = "res://data/tools/%s.tres" % spec["id"]
		_save(_make(ToolDef.new(), spec), path)
		tools[spec["id"]] = load(path) as ToolDef
	var boats: Dictionary[StringName, BoatDef] = {}
	boats[&"leaky_dinghy"] = load("res://data/boats/leaky_dinghy.tres") as BoatDef
	for spec: Dictionary in boat_specs:
		var path: String = "res://data/boats/%s.tres" % spec["boat_id"]
		# The modern ships (Phase 5.5): sizes and gear spots come from their
		# plans in ShipModels, so the data always matches the model.
		if ShipModels.is_ship(spec["model_builder"]):
			spec.merge(ShipModels.layout(spec["model_builder"]), true)
		_save(_make(BoatDef.new(), spec), path)
		boats[spec["boat_id"]] = load(path) as BoatDef
	for id: StringName in [&"harbor_sentinel", &"horizon"]:
		var path: String = "res://data/boats/%s.tres" % id
		_save(ShipModels.crew_boat(id), path)
		boats[id] = load(path) as BoatDef
	# Phase 5: the bigger Recyclers.
	var recyclers: Dictionary[StringName, RecyclerDef] = {}
	recyclers[&"rusty_compactor"] = load("res://data/recyclers/rusty_compactor.tres") as RecyclerDef
	for spec: Dictionary in recycler_specs:
		var path: String = "res://data/recyclers/%s.tres" % spec["id"]
		_save(_make(RecyclerDef.new(), spec), path)
		recyclers[spec["id"]] = load(path) as RecyclerDef
	var shop := ShopDef.new()
	shop.starting_tool = tools[&"bare_hands"]
	shop.starting_boat = boats[&"leaky_dinghy"]
	shop.starting_recycler = recyclers[&"rusty_compactor"]
	var upgrades: Array[UpgradeDef] = []
	for spec: Dictionary in upgrade_specs:
		var u := UpgradeDef.new()
		for key: String in spec:
			if key == "tool":
				u.grants_tool = tools[spec[key]]
			elif key == "boat":
				u.grants_boat = boats[spec[key]]
			elif key == "recycler":
				u.grants_recycler = recyclers[spec[key]]
			else:
				u.set(key, spec[key])
		var path: String = "res://data/upgrades/%s.tres" % spec["id"]
		_save(u, path)
		upgrades.append(load(path) as UpgradeDef)
	shop.upgrades = upgrades
	_save(shop, "res://data/shop.tres")
	_save(PaceDef.new(), "res://data/pace.tres")


## Phase 4: the sea-chart skill tree, milestones, perks, wildlife, the deckhand.
func _phase_4() -> void:
	var tree := SkillTreeDef.new()
	var nodes: Array[SkillNodeDef] = []
	var captain := SkillNodeDef.new()
	captain.description = "You, at the wheel of the cleanup. Every route on the chart starts here."
	captain.cost = 0
	captain.kind = SkillNodeDef.Kind.ROOT
	nodes.append(captain)
	for b: int in branch_specs.size():
		var branch: Dictionary = branch_specs[b]
		var angle: float = branch["angle"]
		var stops: Array = branch["stops"]
		for i: int in stops.size():
			var spec: Dictionary = stops[i]
			var slot: Array = BRANCH_SLOTS[i]
			var n := SkillNodeDef.new()
			n.branch = (b + 1) as SkillNodeDef.Branch
			var a: float = deg_to_rad(angle + float(slot[1]))
			n.chart_position = (Vector2(cos(a), sin(a)) * float(slot[0])).round()
			n.kind = slot[2]
			var req: Array[StringName] = []
			for r: int in slot[3]:
				req.append(&"captain" if r < 0 else (stops[r] as Dictionary)["id"])
			n.requires = req
			for key: String in spec:
				n.set(key, spec[key])
			nodes.append(n)
	tree.nodes = nodes
	_save(tree, "res://data/skill_tree.tres")
	var ms := MilestonesDef.new()
	var list: Array[MilestoneDef] = []
	for spec: Dictionary in milestone_specs:
		list.append(_make(MilestoneDef.new(), spec) as MilestoneDef)
	ms.milestones = list
	_save(ms, "res://data/milestones.tres")
	_save(PerksDef.new(), "res://data/perks.tres")
	_save(WildlifeDef.new(), "res://data/wildlife.tres")
	_save(DeckhandDef.new(), "res://data/deckhand.tres")


## Phase 5: the late game's shared numbers (drones, booms, big clears, Sonar).
## Phase 8: the ten chat events (spec section 13.2 / 13.3) and the chat rules.
func _phase_8() -> void:
	var s := StreamDef.new()
	var all_trash: Array[StringName] = [&"plastic_bottle", &"soda_can", &"plastic_bag", &"takeout_box", &"crate",
			&"tire", &"oil_barrel", &"shopping_cart", &"fridge"]
	s.help_events = [
		_chat_event({"id": &"seagull_squad", "kind": &"help", "tier": 1, "display_name": "Seagull Squad",
			"chat_command": "!clean", "shout": "SEAGULL SQUAD!", "min_amount": 1, "pieces": 180, "radius": 26.0, "count": 12,
			"per_cell": 4, "height": 22.0, "speed": 15.0, "duration": 12.0, "model_scale": 2.2}),
		_chat_event({"id": &"cleanup_bomb", "kind": &"help", "tier": 2, "display_name": "Cleanup Bomb",
			"chat_command": "!bomb", "shout": "CLEANUP BOMB!", "min_amount": 100, "pieces": 1800, "radius": 11.0, "height": 45.0,
			"distance_min": 9.0, "distance_max": 34.0, "duration": 1.0}),
		_chat_event({"id": &"hungry_whale", "kind": &"help", "tier": 3, "display_name": "Hungry Whale",
			"chat_command": "!whale", "shout": "HUNGRY WHALE!", "min_amount": 500, "pieces": 7500, "radius": 4.6, "length": 110.0,
			"speed": 9.0, "distance_min": 12.0, "distance_max": 40.0, "model_scale": 2.6}),
		_chat_event({"id": &"cleanup_fleet", "kind": &"help", "tier": 4, "display_name": "Cleanup Fleet",
			"chat_command": "!fleet", "shout": "CLEANUP FLEET!", "min_amount": 1000, "pieces": 26000, "count": 5, "radius": 2.6,
			"width": 9.0, "duration": 20.0, "speed": 6.5, "distance_min": 12.0, "distance_max": 24.0}),
		_chat_event({"id": &"tsunami_of_clean", "kind": &"help", "tier": 5, "display_name": "Tsunami of Clean",
			"chat_command": "!tsunami", "shout": "TSUNAMI OF CLEAN!", "min_amount": 5000, "pieces": 70000, "width": 150.0, "length": 170.0,
			"speed": 22.0, "height": 12.0, "distance_min": 14.0, "distance_max": 14.0}),
	]
	s.sabotage_events = [
		_chat_event({"id": &"litterbug", "kind": &"sabotage", "tier": 1, "display_name": "Litterbug",
			"chat_command": "!dump", "shout": "LITTERBUG!", "min_amount": 1, "pieces": 160, "length": 70.0, "radius": 1.5, "per_cell": 2,
			"height": 14.0, "speed": 16.0, "distance_min": 14.0, "distance_max": 40.0,
			"trash_ids": [&"plastic_bottle"] as Array[StringName]}),
		_chat_event({"id": &"garbage_truck", "kind": &"sabotage", "tier": 2, "display_name": "Garbage Truck Drop",
			"chat_command": "!truck", "shout": "GARBAGE TRUCK!", "min_amount": 100, "pieces": 900, "radius": 8.0, "per_cell": 5,
			"height": 70.0, "distance_min": 16.0, "distance_max": 40.0,
			"trash_ids": [&"plastic_bag", &"takeout_box", &"soda_can", &"plastic_bottle"] as Array[StringName]}),
		_chat_event({"id": &"meteor_shower", "kind": &"sabotage", "tier": 3, "display_name": "Trash Meteor Shower",
			"chat_command": "!meteor", "shout": "TRASH METEOR SHOWER!", "min_amount": 500, "pieces": 3200, "count": 9, "radius": 5.0,
			"per_cell": 6, "height": 90.0, "duration": 6.0, "distance_min": 16.0, "distance_max": 60.0,
			"trash_ids": [&"crate", &"tire", &"fridge", &"takeout_box", &"plastic_bag", &"soda_can"] as Array[StringName]}),
		_chat_event({"id": &"cargo_spill", "kind": &"sabotage", "tier": 4, "display_name": "Cargo Ship Spill",
			"chat_command": "!spill", "shout": "CARGO SHIP SPILL!", "min_amount": 1000, "pieces": 9000, "length": 150.0, "width": 16.0,
			"per_cell": 5, "speed": 9.0, "distance_min": 24.0, "distance_max": 45.0,
			"trash_ids": [&"crate", &"oil_barrel", &"shopping_cart", &"tire", &"plastic_bottle"] as Array[StringName]}),
		_chat_event({"id": &"trashnado", "kind": &"sabotage", "tier": 5, "display_name": "TRASHNADO",
			"chat_command": "!trashnado", "shout": "TRASHNADO!", "min_amount": 5000, "pieces": 22000, "radius": 9.0, "per_cell": 6,
			"duration": 26.0, "speed": 5.5, "height": 34.0, "distance_min": 24.0, "distance_max": 55.0,
			"trash_ids": all_trash}),
	]
	# Free for viewers: a follower's balloon and one for all the likes.
	var small: Array[StringName] = [&"plastic_bottle", &"soda_can", &"plastic_bag", &"takeout_box"]
	s.follow_event = _chat_event({"id": &"new_follower", "kind": &"sabotage", "display_name": "New Follower",
			"shout": "NEW FOLLOWER!", "pieces": 25, "radius": 20.0, "per_cell": 5, "height": 11.0, "duration": 2.2,
			"distance_min": 14.0, "distance_max": 28.0, "model_scale": 1.5, "trash_ids": small})
	s.like_event = _chat_event({"id": &"stream_likes", "kind": &"sabotage", "display_name": "Likes",
			"shout": "LIKES BRING TRASH!", "pieces": 1, "radius": 20.0, "per_cell": 5, "height": 11.0, "duration": 2.2,
			"distance_min": 14.0, "distance_max": 28.0, "model_scale": 1.5, "trash_ids": small})
	_save(s, "res://data/stream_events.tres")


func _chat_event(spec: Dictionary) -> StreamEventDef:
	var e := StreamEventDef.new()
	for key: String in spec:
		e.set(key, spec[key])
	return e


## Phase 7: every synthesized sound effect (recipes in tools/sound_designs.gd).
func _phase_7() -> void:
	DirAccess.make_dir_recursive_absolute("res://data/audio")
	var bank := SoundBankDef.new()
	bank.sounds = SoundDesigns.build()
	_save(bank, "res://data/audio/sound_bank.tres")
	_save(AudioDef.new(), "res://data/audio/audio.tres")
	_save(SoundDesigns.music(), "res://data/audio/music.tres")


func _phase_6() -> void:
	_save(FxDef.new(), "res://data/fx.tres")
	var day := DayCycleDef.new()
	day.dawn = DayCycleDef.default_dawn()
	day.sunset = DayCycleDef.default_sunset()
	day.night = DayCycleDef.default_night()
	_save(day, "res://data/day_cycle.tres")


func _phase_5() -> void:
	_save(LateGameDef.new(), "res://data/late_game.tres")


## Every branch has the same shape (radius on the chart, degrees off the
## branch line, kind, which earlier stops lead to it; -1 = the Captain):
##        s1
##      /    \
##    s2      s3
##    | \    / |
##   n1   s4   n2
##     \  |  /
##        k
var BRANCH_SLOTS: Array = [
	[150.0, 0.0, SkillNodeDef.Kind.SMALL, [-1]],
	[265.0, -14.0, SkillNodeDef.Kind.SMALL, [0]],
	[265.0, 14.0, SkillNodeDef.Kind.SMALL, [0]],
	[385.0, -21.0, SkillNodeDef.Kind.NOTABLE, [1]],
	[385.0, 21.0, SkillNodeDef.Kind.NOTABLE, [2]],
	[350.0, 0.0, SkillNodeDef.Kind.SMALL, [1, 2]],
	[480.0, 0.0, SkillNodeDef.Kind.KEYSTONE, [5, 3, 4]],
]

## The five branches (spec section 11). In each, the stops are in
## BRANCH_SLOTS order: s1, s2, s3, n1, n2, s4, keystone.
## In effect_text, %s = the stop's number and {name} = a number from perks.tres.
var branch_specs: Array = [
	{"angle": -90.0, "stops": [
		{"id": &"long_arms", "display_name": "Long Arms", "icon": &"reach", "cost": 1,
			"stat": &"reach_bonus", "value": 0.15, "effect_text": "Every tool reaches %s m further.",
			"description": "Stretch, stretch... grab!"},
		{"id": &"wide_sweep", "display_name": "Wide Sweep", "icon": &"net", "cost": 1,
			"stat": &"area_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.08, "as_percent": true,
			"effect_text": "Net, claw, magnet and hose circles are %s bigger.",
			"description": "Wider swings, fuller nets."},
		{"id": &"eagle_eye", "display_name": "Eagle Eye", "icon": &"crit", "cost": 2,
			"stat": &"crit_chance", "value": 0.04, "as_percent": true,
			"effect_text": "%s chance that a grab is a CRIT, worth x{crit_multiplier} coins.",
			"description": "Spot the shiny ones."},
		{"id": &"magnetic_mesh", "display_name": "Magnetic Mesh", "icon": &"magnet", "cost": 4,
			"stat": &"perk_net_magnet", "value": 1.0, "needs_feature": &"net", "needs_text": "Needs the Scoop Net.",
			"effect_text": "Every net scoop also fires a magnet pulse: up to {net_magnet_pieces} metal pieces from a ring x{net_magnet_radius} as wide as the net.",
			"description": "Wire woven into the mesh. Cans don't stand a chance."},
		{"id": &"critical_haul", "display_name": "Critical Haul", "icon": &"crit", "cost": 5,
			"stat": &"crit_bonus", "value": 2.0, "effect_text": "CRIT grabs pay +x%s more on top of x{crit_multiplier}.",
			"description": "Make every lucky grab count."},
		{"id": &"packed_nets", "display_name": "Packed Nets", "icon": &"net", "cost": 2,
			"stat": &"pieces_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.1, "as_percent": true,
			"effect_text": "Area tools take %s more pieces per swing.",
			"description": "Squeeze it all in."},
		{"id": &"maelstrom_hands", "display_name": "Maelstrom Hands", "icon": &"whirlpool", "cost": 10,
			"stat": &"perk_whirlpool", "value": 1.0,
			"effect_text": "Every {whirlpool_every}th piece you grab spins up a whirlpool that sends up to {whirlpool_pieces} pieces into the Recycler.",
			"description": "The sea itself helps you clean."},
	]},
	{"angle": -18.0, "stops": [
		{"id": &"polished_gears", "display_name": "Polished Gears", "icon": &"gears", "cost": 1,
			"stat": &"recycler_value", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.05, "as_percent": true,
			"effect_text": "Every piece is worth %s more.", "description": "A little oil goes a long way."},
		{"id": &"greased_rollers", "display_name": "Greased Rollers", "icon": &"gears", "cost": 1,
			"stat": &"recycler_speed", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.1, "as_percent": true,
			"effect_text": "The Recycler crunches %s faster.", "description": "Crunch, crunch, CRUNCH."},
		{"id": &"combo_spring", "display_name": "Combo Spring", "icon": &"combo", "cost": 2,
			"stat": &"combo_window", "value": 0.5, "effect_text": "Your combo lasts %s s longer between grabs.",
			"description": "Keep the streak alive."},
		{"id": &"coin_fountain", "display_name": "Coin Fountain", "icon": &"coins", "cost": 4,
			"stat": &"bonus_coin_chance", "value": 0.1, "as_percent": true,
			"effect_text": "%s chance a crunched piece pays x{bonus_coin_multiplier} coins.",
			"description": "Sometimes the Recycler just... spits out treasure."},
		{"id": &"hot_streak", "display_name": "Hot Streak", "icon": &"combo", "cost": 5,
			"stat": &"combo_max", "value": 1.0, "effect_text": "Your combo can climb x%s higher.",
			"description": "On fire!"},
		{"id": &"fine_sorting", "display_name": "Fine Sorting", "icon": &"coins", "cost": 2,
			"stat": &"recycler_value", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.05, "as_percent": true,
			"effect_text": "Every piece is worth %s more.", "description": "Glass here, metal there."},
		{"id": &"golden_grinder", "display_name": "Golden Grinder", "icon": &"grinder", "cost": 10,
			"stat": &"perk_grinder", "value": 1.0,
			"effect_text": "Every {grinder_every}th piece the Recycler crunches pays x{grinder_multiplier} coins.",
			"description": "Ding ding ding!"},
	]},
	{"angle": 54.0, "stops": [
		{"id": &"trimmed_sails", "display_name": "Trimmed Sails", "icon": &"sail", "cost": 1,
			"stat": &"sail_speed", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.06, "as_percent": true,
			"effect_text": "Sail %s faster.", "description": "Every rope pulled just right."},
		{"id": &"quick_rudder", "display_name": "Quick Rudder", "icon": &"helm", "cost": 1,
			"stat": &"turn_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.15, "as_percent": true,
			"effect_text": "Turn %s faster.", "description": "Hard to port!"},
		{"id": &"narrow_keel", "display_name": "Narrow Keel", "icon": &"boat", "cost": 2,
			"stat": &"hull_scale", "op": SkillNodeDef.Op.MULTIPLY, "value": 0.92, "as_percent": true,
			"effect_text": "Your hull squeezes through gaps %s narrower.",
			"description": "Slip between the trash walls."},
		{"id": &"ram_scoop", "display_name": "Ram Scoop", "icon": &"ram", "cost": 4,
			"stat": &"perk_ram", "value": 1.0,
			"effect_text": "Bumping into trash scoops up to {ram_pieces} pieces near the bow straight into the Recycler.",
			"description": "Who needs brakes?"},
		{"id": &"nitro_gust", "display_name": "Nitro Gust", "icon": &"wind", "cost": 5,
			"stat": &"perk_nitro", "value": 1.0,
			"effect_text": "Press {key:dash} for a gust: x{nitro_speed} speed for {nitro_seconds} s (ready again after {nitro_recharge} s).",
			"description": "WHOOSH."},
		{"id": &"trimmed_sails_2", "display_name": "Trimmed Sails II", "icon": &"sail", "cost": 2,
			"stat": &"sail_speed", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.06, "as_percent": true,
			"effect_text": "Sail %s faster.", "description": "Even tighter."},
		{"id": &"trade_winds", "display_name": "Trade Winds", "icon": &"wind", "cost": 10,
			"stat": &"perk_trade_winds", "value": 1.0,
			"effect_text": "The wind always blows your way: full speed in every direction.",
			"description": "The sea is on your side now."},
	]},
	{"angle": 126.0, "stops": [
		{"id": &"roomy_hopper", "display_name": "Roomy Hopper", "icon": &"hopper", "cost": 1,
			"stat": &"hopper_bonus", "value": 2.0, "effect_text": "The Recycler's hopper holds %s more pieces.",
			"description": "More room to wait."},
		{"id": &"belt_grease", "display_name": "Belt Grease", "icon": &"belt", "cost": 1,
			"stat": &"belt_speed", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.15, "as_percent": true,
			"needs_feature": &"conveyor", "needs_text": "Needs the Conveyor Belt.",
			"effect_text": "The conveyor belt runs %s faster.", "description": "Squeak-free."},
		{"id": &"drone_tuning", "display_name": "Drone Tuning", "icon": &"drone", "cost": 2,
			"stat": &"drone_speed", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.1, "as_percent": true,
			"needs_feature": &"drones", "needs_text": "Needs Cleaner Drones.",
			"effect_text": "Cleaner drones fly %s faster.", "description": "Bzzzzt."},
		{"id": &"crane_autopilot", "display_name": "Crane Autopilot", "icon": &"crane", "cost": 4,
			"stat": &"perk_autocrane", "value": 1.0, "needs_feature": &"crane", "needs_text": "Needs the Claw Crane.",
			"effect_text": "The deck crane grabs on its own every {autocrane_seconds} s.",
			"description": "It's learned a few tricks."},
		{"id": &"drone_swarm", "display_name": "Drone Swarm", "icon": &"drone", "cost": 5,
			"stat": &"drone_count", "value": 2.0, "needs_feature": &"drones", "needs_text": "Needs Cleaner Drones.",
			"effect_text": "%s extra cleaner drones.", "description": "The more the merrier."},
		{"id": &"sticky_hull", "display_name": "Sticky Hull", "icon": &"sticky", "cost": 4,
			"kind": SkillNodeDef.Kind.NOTABLE, "stat": &"perk_sticky", "value": 1.0,
			"effect_text": "Trash you brush past while sailing sticks to the hull and goes into the Recycler.",
			"description": "A coat of very sticky paint."},
		{"id": &"night_shift", "display_name": "Night Shift", "icon": &"moon", "cost": 10,
			"stat": &"offline_rate", "value": 0.5, "as_percent": true,
			"needs_feature": &"saves", "needs_text": "Opens with offline earnings.",
			"effect_text": "Earn %s of estimated automatic income while the game is closed.",
			"description": "The crew keeps working while you sleep."},
	]},
	{"angle": 198.0, "stops": [
		{"id": &"hype_boost", "display_name": "Hype Boost", "icon": &"chat", "cost": 1,
			"stat": &"chat_help_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.1, "as_percent": true,
			"needs_feature": &"streamer", "needs_text": "Opens with Streamer Mode or a live chat (Settings, Stream).",
			"effect_text": "Chat's cleanups are %s stronger.", "description": "Your chat believes in you."},
		{"id": &"thick_skin", "display_name": "Thick Skin", "icon": &"shield", "cost": 1,
			"stat": &"sabotage_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 0.9, "as_percent": true,
			"needs_feature": &"streamer", "needs_text": "Opens with Streamer Mode or a live chat (Settings, Stream).",
			"effect_text": "Chat's sabotage is %s weaker.", "description": "Nice try, chat."},
		{"id": &"hype_boost_2", "display_name": "Hype Boost II", "icon": &"chat", "cost": 2,
			"stat": &"chat_help_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.1, "as_percent": true,
			"needs_feature": &"streamer", "needs_text": "Opens with Streamer Mode or a live chat (Settings, Stream).",
			"effect_text": "Chat's cleanups are %s stronger.", "description": "LET'S GOOO!"},
		{"id": &"chat_shield", "display_name": "Chat Shield", "icon": &"shield", "cost": 4,
			"stat": &"perk_chat_shield", "value": 1.0,
			"needs_feature": &"streamer", "needs_text": "Opens with Streamer Mode or a live chat (Settings, Stream).",
			"effect_text": "Halves the next sabotage load, then recharges.",
			"description": "Not today."},
		{"id": &"fan_club", "display_name": "Fan Club", "icon": &"heart", "cost": 5,
			"stat": &"chat_coin_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 1.25, "as_percent": true,
			"needs_feature": &"streamer", "needs_text": "Opens with Streamer Mode or a live chat (Settings, Stream).",
			"effect_text": "Chat events pay %s more coins.", "description": "They brought snacks."},
		{"id": &"thick_skin_2", "display_name": "Thick Skin II", "icon": &"shield", "cost": 2,
			"stat": &"sabotage_mult", "op": SkillNodeDef.Op.MULTIPLY, "value": 0.9, "as_percent": true,
			"needs_feature": &"streamer", "needs_text": "Opens with Streamer Mode or a live chat (Settings, Stream).",
			"effect_text": "Chat's sabotage is %s weaker.", "description": "Unbothered."},
		{"id": &"main_character", "display_name": "Main Character", "icon": &"star", "cost": 10,
			"stat": &"perk_main_character", "value": 1.0,
			"needs_feature": &"streamer", "needs_text": "Opens with Streamer Mode or a live chat (Settings, Stream).",
			"effect_text": "Every chat cleanup also spins up a whirlpool around your boat.",
			"description": "The whole sea is watching."},
	]},
]

## The % milestones (spec section 12) and their rewards.
var milestone_specs: Array[Dictionary] = [
	{"percent": 0.1, "eco_points": 3, "title": "A PATCH OF BLUE!",
		"reward_text": "The first patch of open sea!"},
	{"percent": 1.0, "eco_points": 5, "title": "1% CLEAN!", "reward": &"fish",
		"reward_text": "Fish are back! Schools swim in your clean water."},
	{"percent": 5.0, "eco_points": 8, "title": "5% CLEAN!", "reward": &"gulls",
		"reward_text": "Seagulls! They might land on your boat."},
	{"percent": 10.0, "eco_points": 10, "title": "10% CLEAN!", "reward": &"turtles",
		"reward_text": "Sea turtles paddle through the clean water."},
	{"percent": 25.0, "eco_points": 12, "title": "25% CLEAN!", "reward": &"dolphins",
		"reward_text": "Dolphins! Watch them leap."},
	{"percent": 50.0, "eco_points": 15, "title": "HALFWAY THERE!", "reward": &"orcas",
		"reward_text": "A pod of orcas has come to see."},
	{"percent": 75.0, "eco_points": 15, "title": "75% CLEAN!", "reward": &"whale",
		"reward_text": "Something BIG is out there... a humpback whale!"},
	{"percent": 90.0, "eco_points": 18, "title": "90% CLEAN!", "reward": &"glow",
		"reward_text": "The clean sea glows with tiny sea sparkles."},
	{"percent": 99.0, "eco_points": 20, "title": "99% CLEAN!", "reward": &"rainbow",
		"reward_text": "A rainbow over the sea."},
	{"percent": 99.9, "eco_points": 25, "title": "ALMOST PERFECT!",
		"reward_text": "Just a few pieces left. Find them!"},
	{"percent": 100.0, "eco_points": 30, "title": "THE OCEAN IS CLEAN!",
		"reward_text": "You did it. Every last piece."},
]


func _make(res: Resource, spec: Dictionary) -> Resource:
	for key: String in spec:
		res.set(key, spec[key])
	return res


## Tools 1-5 (spec section 7). Bare Hands (tool 0) uses the ToolDef defaults.
var tool_specs: Array[Dictionary] = [
	{
		"id": &"grabber_stick", "display_name": "Grabber Stick", "tier": 1, "kind": &"stick",
		"icon": &"stick", "reach": 2.3, "cooldown": 0.18, "strike_time": 0.16, "recover_time": 0.18,
		"description": "A long pincer on a pole. Reaches further, snaps faster, and flicks the trash onto your deck.",
	},
	{
		"id": &"scoop_net", "display_name": "Scoop Net", "tier": 2, "kind": &"net", "icon": &"net",
		"reach": 1.8, "area": ToolDef.Area.CIRCLE, "area_radius": 0.7, "pieces_per_action": 8,
		"cooldown": 0.65, "size_stat": &"net_size", "combo_weight": 0.5, "strike_time": 0.28,
		"recover_time": 0.32,
		"description": "Scoops up every piece in a circle where you aim. The first big \"ooh\".",
	},
	{
		"id": &"claw_crane", "display_name": "Claw Crane", "tier": 3, "kind": &"crane", "icon": &"crane",
		"min_boat_tier": 2, "reach": 3.6, "area": ToolDef.Area.CIRCLE, "area_radius": 1.7,
		"pieces_per_action": 45, "cooldown": 2.0, "auto_deposit": true, "size_stat": &"crane_size",
		"combo_weight": 0.25, "strike_time": 0.9, "recover_time": 1.4,
		"description": "A deck crane drops its claw on a big clump and dumps it straight into the Recycler. Needs a Fishing Skiff or bigger.",
	},
	{
		"id": &"magnet_pulse", "display_name": "Magnet Pulse", "tier": 4, "kind": &"magnet",
		"icon": &"magnet", "reach": 4.0, "area": ToolDef.Area.CIRCLE, "area_radius": 3.0,
		"pieces_per_action": 90, "metal_only": true, "auto_deposit": true, "cooldown": 1.1, "size_stat": &"magnet_size",
		"combo_weight": 0.12, "strike_time": 0.24, "recover_time": 0.45,
		"description": "A big pulse yanks every bit of METAL in a wide circle (cans, barrels, carts, fridges) and flings it all straight into the Recycler.",
	},
	{
		"id": &"vacuum_hose", "display_name": "Vacuum Hose", "tier": 5, "kind": &"vacuum",
		"icon": &"vacuum", "reach": 0.0, "area": ToolDef.Area.CONE, "area_radius": 4.5,
		"cone_half_angle_deg": 28.0, "cooldown": 0.04, "hold_to_use": true, "auto_deposit": true,
		"size_stat": &"vacuum_size", "combo_weight": 0.04, "strike_time": 0.0, "recover_time": 0.0,
		"description": "Hold the button: a roaring stream of trash shoots up the hose from a cone in front of you, straight into the Recycler. Your hold never fills up.",
	},
	# --- Phase 5: tools 6-9 ---
	{
		"id": &"cleaner_drones", "display_name": "Cleaner Drones", "tier": 6, "kind": &"drones",
		"icon": &"drone", "min_boat_tier": 3, "passive": true, "reach": 45.0, "area": ToolDef.Area.CIRCLE,
		"area_radius": 1.7, "size_stat": &"drone_size", "pieces_per_action": 22, "cooldown": 0.0, "auto_deposit": true,
		"combo_weight": 0.05, "strike_time": 0.0, "recover_time": 0.0,
		"description": "Little helper drones lift off the deck on their own, scoop up clumps nearby and drop them in the Recycler. Your first idle income.",
	},
	{
		"id": &"sweeper_booms", "display_name": "Sweeper Booms", "tier": 7, "kind": &"booms",
		"icon": &"booms", "min_boat_tier": 5, "passive": true, "reach": 6.0, "area": ToolDef.Area.CONE,
		"area_radius": 6.0, "cone_half_angle_deg": 34.0, "cooldown": 0.0, "auto_deposit": true,
		"size_stat": &"boom_size", "combo_weight": 0.01, "strike_time": 0.0, "recover_time": 0.0,
		"description": "Two long chains of floats spread out in a V from the bow. Just sail: everything they sweep goes straight to the Recycler.",
	},
	{
		"id": &"depth_charges", "display_name": "Depth Charge Racks", "tier": 7, "kind": &"charges",
		"icon": &"charges", "min_boat_tier": 3, "passive": true, "reach": 22.0, "area": ToolDef.Area.CIRCLE,
		"area_radius": 3.1, "pieces_per_action": 70, "cooldown": 0.0, "auto_deposit": true,
		"size_stat": &"charge_radius", "combo_weight": 0.01, "strike_time": 0.0, "recover_time": 0.0,
		"description": "Launchers on both rails lob barrels at the thickest trash on each side. It sinks... BOOM! Everything in the blast flies into the Recycler.",
	},
	{
		"id": &"whirlpool_generator", "display_name": "Whirlpool Generator", "tier": 8, "kind": &"whirlpool",
		"icon": &"whirlpool", "min_boat_tier": 6, "reach": 24.0, "area": ToolDef.Area.CIRCLE,
		"area_radius": 6.0, "pieces_per_action": 3000, "cooldown": 8.0, "auto_deposit": true,
		"size_stat": &"whirlpool_size", "combo_weight": 0.004, "strike_time": 0.2, "recover_time": 0.4,
		"description": "Blow the giant seashell horn: a toon whirlpool spins up and spirals a HUGE circle of trash into the Recycler.",
	},
	{
		"id": &"orbital_laser", "display_name": "Orbital Cleanup Laser", "tier": 9, "kind": &"laser",
		"icon": &"laser", "min_boat_tier": 6, "reach": 200.0, "area": ToolDef.Area.CIRCLE,
		"area_radius": 5.0, "pieces_per_action": 2500, "cooldown": 1.8, "auto_deposit": true,
		"size_stat": &"laser_size", "combo_weight": 0.003, "strike_time": 0.1, "recover_time": 0.3,
		"description": "Click anywhere you can see: a beam from the clouds vaporizes a big circle of trash. God mode.",
	},
	{
		"id": &"channel_cutter", "display_name": "Channel Cutter", "tier": 10, "kind": &"cutter",
		"icon": &"cutter", "min_boat_tier": 5, "reach": 85.0, "area": ToolDef.Area.CIRCLE,
		"area_radius": 6.0, "pieces_per_action": 7500, "cooldown": 15.0, "auto_deposit": true,
		"size_stat": &"cutter_size", "combo_weight": 0.001, "strike_time": 1.5,
		"description": "Aim across a trash bank and cut a straight lane for your ship.",
	},
	{
		"id": &"wake_net", "display_name": "Wake Net", "tier": 11, "kind": &"wake_net",
		"icon": &"wake_net", "min_boat_tier": 5, "reach": 3.0, "area": ToolDef.Area.CIRCLE,
		"area_radius": 5.0, "pieces_per_action": 150, "cooldown": 0.15, "auto_deposit": true,
		"passive": true, "size_stat": &"wake_width", "combo_weight": 0.0, "strike_time": 0.0, "recover_time": 0.0,
		"description": "Tow a pair of nets behind your ship to catch trash on both sides as you sail.",
	},
]


## Boats 2-3 (spec section 9). The Leaky Dinghy uses the BoatDef defaults.
## Deck spots must match the models in scripts/entities/BoatModels.gd.
var boat_specs: Array[Dictionary] = [
	{
		"boat_id": &"fishing_skiff", "display_name": "Fishing Skiff", "tier": 2,
		"plough_max_cell": 12, "plough_rate": 45.0, "plough_speed_keep": 0.4, "plough_clearance": 0.55, "plough_reach_cells": 6,
		"model_builder": &"fishing_skiff", "hull_half_length": 2.4, "hull_half_width": 1.0,
		"waterline_half_width": 0.84, "waterline_half_length": 2.3, "waterline_bow_pinch": 0.55,
		"waterline_center_offset": -0.1, "heave_frequency": 2.8, "tilt_frequency": 2.3,
		"pitch_scale": 1.05, "roll_scale": 1.15, "max_tilt_deg": 12.0, "idle_rock_deg": 1.0,
		"recycler_mount": Vector3(0.2, 0.305, 1.2), "hold_pile_center": Vector3(-0.25, 0.095, 0.4),
		"hold_pile_radius": 0.3, "stand_position": Vector3(-0.3, 0.09, 1.9),
		"crane_mounts": PackedVector3Array([Vector3(0.6, 0.09, 0.55)]),
		"conveyor_start": Vector3(-0.15, 0.11, 0.62), "conveyor_end": Vector3(0.1, 0.11, 0.97),
		"camera_zoom": 1.3, "tool_slots": 2, "max_speed": 4.0, "reverse_speed": 1.1,
		"acceleration": 1.9, "coast_drag": 0.7, "brake": 3.2, "turn_rate_deg": 54.0,
		"turn_rate_still_deg": 22.0, "turn_full_speed": 1.4, "turn_response": 4.0,
		"footprint_inset": 0.1,
	},
	{
		"boat_id": &"trawler", "display_name": "Trawler", "tier": 3, "model_builder": &"trawler",
		"plough_max_cell": 18, "plough_rate": 90.0, "plough_speed_keep": 0.5, "plough_clearance": 0.6, "plough_reach_cells": 7,
		"hull_half_length": 3.4, "hull_half_width": 1.36, "waterline_half_width": 1.18,
		"waterline_half_length": 3.25, "waterline_bow_pinch": 0.5, "waterline_center_offset": -0.1,
		"heave_frequency": 2.2, "tilt_frequency": 1.9, "pitch_scale": 0.95, "roll_scale": 0.95,
		"max_tilt_deg": 10.0, "idle_rock_deg": 0.8,
		"recycler_mount": Vector3(-0.45, 0.335, 1.45), "hold_pile_center": Vector3(0.1, 0.195, -0.15),
		"hold_pile_radius": 0.42, "stand_position": Vector3(-0.35, 0.42, 2.6),
		"crane_mounts": PackedVector3Array([Vector3(0.8, 0.12, 1.15)]),
		"charge_mounts": PackedVector3Array([Vector3(0.95, 0.12, 0.35)]),
		"conveyor_start": Vector3(-0.1, 0.2, 0.25), "conveyor_end": Vector3(-0.38, 0.14, 1.12),
		"camera_zoom": 1.65, "tool_slots": 3, "max_speed": 5.2, "reverse_speed": 1.3,
		"acceleration": 2.0, "coast_drag": 0.75, "brake": 3.4, "turn_rate_deg": 44.0,
		"turn_rate_still_deg": 18.0, "turn_full_speed": 1.6, "turn_response": 3.4,
		"keel_grip": 5.5, "footprint_inset": 0.12,
	},
	# --- Phase 5.5: the modern ships (tiers 4-8). Sizes and gear spots come
	# from ShipModels (see the loop above); these are how they handle. ---
	{
		"boat_id": &"cleanup_barge", "display_name": "Cleanup Barge", "tier": 4, "model_builder": &"cleanup_barge",
		"plough_max_cell": 26, "plough_rate": 180.0, "plough_speed_keep": 0.55, "plough_clearance": 0.7, "plough_reach_cells": 8,
		"waterline_bow_pinch": 0.3, "waterline_center_offset": -0.05, "heave_frequency": 1.8, "tilt_frequency": 1.6,
		"pitch_scale": 0.8, "roll_scale": 0.8, "max_tilt_deg": 7.0, "idle_rock_deg": 0.6,
		"camera_zoom": 2.4, "tool_slots": 4, "max_speed": 6.0, "reverse_speed": 1.5,
		"acceleration": 2.0, "coast_drag": 0.8, "brake": 3.4, "turn_rate_deg": 36.0,
		"turn_rate_still_deg": 15.0, "turn_full_speed": 1.8, "turn_response": 3.0,
		"keel_grip": 6.0, "footprint_inset": 0.14,
	},
	{
		"boat_id": &"eco_clipper", "display_name": "Eco Clipper", "tier": 5, "model_builder": &"eco_clipper",
		"plough_max_cell": 32, "plough_rate": 300.0, "plough_speed_keep": 0.6, "plough_clearance": 0.8, "plough_reach_cells": 10,
		"waterline_bow_pinch": 0.5, "waterline_center_offset": -0.12, "heave_frequency": 1.5, "tilt_frequency": 1.3,
		"pitch_scale": 0.7, "roll_scale": 0.75, "max_tilt_deg": 6.0, "idle_rock_deg": 0.5,
		"camera_zoom": 2.9, "tool_slots": 5, "max_speed": 7.4, "reverse_speed": 1.6,
		"acceleration": 2.2, "coast_drag": 0.8, "brake": 3.4, "turn_rate_deg": 31.0,
		"turn_rate_still_deg": 13.0, "turn_full_speed": 2.0, "turn_response": 2.8,
		"keel_grip": 6.5, "footprint_inset": 0.16,
	},
	{
		"boat_id": &"mothership", "display_name": "The Mothership", "tier": 6, "model_builder": &"mothership",
		"plough_max_cell": 32, "plough_rate": 450.0, "plough_speed_keep": 0.65, "plough_clearance": 0.9, "plough_reach_cells": 12,
		"waterline_bow_pinch": 0.5, "waterline_center_offset": -0.12, "heave_frequency": 1.2, "tilt_frequency": 1.0,
		"pitch_scale": 0.55, "roll_scale": 0.6, "max_tilt_deg": 4.5, "idle_rock_deg": 0.4,
		"camera_zoom": 3.7, "tool_slots": 6, "max_speed": 8.5, "reverse_speed": 1.8,
		"acceleration": 2.2, "coast_drag": 0.8, "brake": 3.5, "turn_rate_deg": 26.0,
		"turn_rate_still_deg": 11.0, "turn_full_speed": 2.2, "turn_response": 2.6,
		"keel_grip": 7.0, "footprint_inset": 0.18,
	},
	{
		"boat_id": &"tidebreaker", "display_name": "Tidebreaker", "tier": 7, "model_builder": &"tidebreaker",
		"plough_max_cell": 32, "plough_rate": 650.0, "plough_speed_keep": 0.7, "plough_clearance": 1.0, "plough_reach_cells": 14,
		"waterline_bow_pinch": 0.5, "waterline_center_offset": -0.12, "heave_frequency": 1.0, "tilt_frequency": 0.85,
		"pitch_scale": 0.45, "roll_scale": 0.5, "max_tilt_deg": 3.5, "idle_rock_deg": 0.3,
		"camera_zoom": 4.4, "tool_slots": 7, "max_speed": 9.5, "reverse_speed": 2.0,
		"acceleration": 2.3, "coast_drag": 0.8, "brake": 3.6, "turn_rate_deg": 23.0,
		"turn_rate_still_deg": 10.0, "turn_full_speed": 2.4, "turn_response": 2.4,
		"keel_grip": 7.5, "footprint_inset": 0.2,
	},
	{
		"boat_id": &"ocean_ark", "display_name": "Ocean Ark", "tier": 8, "model_builder": &"ocean_ark",
		"plough_max_cell": 32, "plough_rate": 900.0, "plough_speed_keep": 0.75, "plough_clearance": 1.1, "plough_reach_cells": 16,
		"waterline_bow_pinch": 0.5, "waterline_center_offset": -0.12, "heave_frequency": 0.85, "tilt_frequency": 0.7,
		"pitch_scale": 0.4, "roll_scale": 0.45, "max_tilt_deg": 3.0, "idle_rock_deg": 0.25,
		"camera_zoom": 5.2, "tool_slots": 8, "max_speed": 10.5, "reverse_speed": 2.2,
		"acceleration": 2.4, "coast_drag": 0.8, "brake": 3.7, "turn_rate_deg": 20.0,
		"turn_rate_still_deg": 9.0, "turn_full_speed": 2.6, "turn_response": 2.2,
		"keel_grip": 8.0, "footprint_inset": 0.22,
	},
]


## The Recyclers after the Rusty Compactor (spec section 8). The Rusty
## Compactor uses the RecyclerDef defaults. queue_capacity = how many pieces
## the conveyor/crane can stack inside (big hauls wait in a separate backlog).
var recycler_specs: Array[Dictionary] = [
	{
		"id": &"shredder", "display_name": "Shredder", "tier": 2, "model_builder": &"shredder",
		"process_speed": 6.0, "value_multiplier": 1.25, "queue_capacity": 20,
	},
	{
		"id": &"steam_recycler", "display_name": "Steam Recycler", "tier": 3, "model_builder": &"steam_recycler",
		"process_speed": 18.0, "value_multiplier": 1.6, "queue_capacity": 40,
	},
	{
		"id": &"plasma_recycler", "display_name": "Plasma Recycler", "tier": 4, "model_builder": &"plasma_recycler",
		"process_speed": 80.0, "value_multiplier": 2.2, "queue_capacity": 120,
	},
	{
		"id": &"black_hole_recycler", "display_name": "Black Hole Recycler", "tier": 5,
		"model_builder": &"black_hole_recycler", "process_speed": 2000.0, "value_multiplier": 3.5,
		"queue_capacity": 100000,
	},
]


## The shop (spec section 10), in card order. "tool" / "boat" = what it gives
## you. Prices are tuned with tools/pace_sim.gd to hit the pacing table (§12).
var upgrade_specs: Array[Dictionary] = [
	# --- Tools ---
	{
		"id": &"grabber_stick", "display_name": "Grabber Stick", "icon": &"stick",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 150.0, "max_level": 1, "tool": &"grabber_stick",
		"description": "Longer reach, faster grabs. Your hands will thank you.",
	},
	{
		"id": &"scoop_net", "display_name": "Scoop Net", "icon": &"net",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 520.0, "max_level": 1, "tool": &"scoop_net",
		"description": "Grab a whole circle of trash at once.",
	},
	{
		"id": &"claw_crane", "display_name": "Claw Crane", "icon": &"crane",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 2200.0, "max_level": 1, "tool": &"claw_crane",
		"requires_boat_tier": 2,
		"description": "A deck crane that drops big clumps straight into the Recycler.",
	},
	{
		"id": &"extra_crane", "display_name": "Extra Crane", "icon": &"crane",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 150000.0, "growth": 3.5, "max_level": 3,
		"stat": &"extra_cranes", "value_start": 0.0, "value_step": 1.0, "stat_label": "Extra cranes",
		"requires": &"claw_crane", "requires_boat_tier": 4,
		"description": "Bolt another Claw Crane to a free crane spot. Clicking sends the nearest free crane; Crane Autopilot runs them all. Bigger ships have more spots.",
	},
	{
		"id": &"magnet_pulse", "display_name": "Magnet Pulse", "icon": &"magnet",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 30000.0, "max_level": 1, "tool": &"magnet_pulse",
		"requires": &"claw_crane",
		"description": "Yank every bit of metal in a wide circle.",
	},
	{
		"id": &"vacuum_hose", "display_name": "Vacuum Hose", "icon": &"vacuum",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 120000.0, "max_level": 1, "tool": &"vacuum_hose",
		"requires_boat_tier": 3,
		"description": "Hold to suck up a whole cone of trash.",
	},
	{
		"id": &"longer_arms", "display_name": "Noodle Arms", "icon": &"arms",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 90.0, "growth": 1.32, "max_level": 25,
		"stat": &"reach_bonus", "value_start": 0.0, "value_step": 0.25, "taper_from": 8, "taper": 0.9, "stat_label": "Extra reach",
		"value_suffix": " m", "value_decimals": 2,
		"description": "Stretchier arms: every tool reaches further from the boat.",
	},
	{
		"id": &"quick_hands", "display_name": "Too Much Coffee", "icon": &"quick",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 140.0, "growth": 1.31, "max_level": 25,
		"stat": &"cooldown_mult",
		"values": PackedFloat32Array([1.0, 0.9, 0.82, 0.75, 0.69, 0.64, 0.6, 0.57, 0.54, 0.52,
				0.5, 0.48, 0.465, 0.45, 0.435, 0.42, 0.41, 0.4, 0.39, 0.38, 0.372, 0.364, 0.357, 0.35,
				0.344, 0.338]),
		"stat_label": "Wait between grabs", "as_percent": true,
		"description": "Less waiting between grabs, for every tool.",
	},
	{
		"id": &"net_size", "display_name": "Big Mouth Net", "icon": &"net",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 300.0, "growth": 1.28, "max_level": 25,
		"stat": &"net_size", "value_start": 1.0, "value_step": 0.1, "taper_from": 10, "taper": 0.88, "stat_label": "Net",
		"as_multiplier": true, "value_decimals": 1, "requires": &"scoop_net",
		"description": "A bigger hoop: a wider circle and more pieces per scoop.",
	},
	{
		"id": &"claw_size", "display_name": "Mega Pincher", "icon": &"crane",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 2000.0, "growth": 1.28, "max_level": 25,
		"stat": &"crane_size", "value_start": 1.0, "value_step": 0.12, "taper_from": 10, "taper": 0.88, "stat_label": "Claw",
		"as_multiplier": true, "value_decimals": 1, "requires": &"claw_crane",
		"description": "A bigger claw grabs a bigger clump.",
	},
	{
		"id": &"magnet_strength", "display_name": "Fridge Fancier", "icon": &"magnet",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 12500.0, "growth": 1.25, "max_level": 25,
		"stat": &"magnet_size", "value_start": 1.0, "value_step": 0.12, "taper_from": 10, "taper": 0.88, "stat_label": "Pulse",
		"as_multiplier": true, "value_decimals": 1, "requires": &"magnet_pulse",
		"description": "A stronger pulse pulls metal from further away.",
	},
	{
		"id": &"vacuum_power", "display_name": "Maximum Slurp", "icon": &"vacuum",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 35000.0, "growth": 1.24, "max_level": 25,
		"stat": &"vacuum_size", "value_start": 1.0, "value_step": 0.12, "taper_from": 10, "taper": 0.88, "stat_label": "Suction",
		"as_multiplier": true, "value_decimals": 1, "requires": &"vacuum_hose",
		"description": "A longer, wider cone and much stronger suction: more trash up the hose every second.",
	},
	# --- Hold ---
	{
		"id": &"bigger_pockets", "display_name": "Bottomless Pants", "icon": &"pockets",
		"category": UpgradeDef.Category.HOLD, "base_cost": 80.0, "growth": 1.35, "max_level": 25,
		"stat": &"hold_capacity",
		"values": PackedFloat32Array([1, 2, 3, 5, 7, 10, 13, 17, 21, 25, 30, 36, 43, 50, 60, 68,
				76, 85, 94, 104, 114, 125, 136, 148, 160, 172]),
		"stat_label": "Hold", "value_suffix": " pcs",
		"description": "Carry more trash before you have to empty it into the Recycler.",
	},
	# --- Recycler ---
	{
		"id": &"recycler_overclock", "display_name": "Recycler Overclock", "icon": &"gears",
		"category": UpgradeDef.Category.RECYCLER, "base_cost": 300.0, "growth": 1.3, "max_level": 25,
		"stat": &"recycler_speed", "value_start": 1.0, "value_step": 0.25, "taper_from": 10, "taper": 0.9, "stat_label": "Crunch speed",
		"as_multiplier": true, "value_decimals": 2,
		"description": "The Recycler crunches trash faster.",
	},
	{
		"id": &"premium_sorting", "display_name": "Premium Sorting", "icon": &"coins",
		"category": UpgradeDef.Category.RECYCLER, "base_cost": 250.0, "growth": 1.33, "max_level": 25,
		"stat": &"recycler_value", "value_start": 1.0, "value_step": 0.15, "taper_from": 12, "taper": 0.9, "stat_label": "Value",
		"as_multiplier": true, "value_decimals": 2,
		"description": "Sort the good stuff out first: more coins for every piece.",
	},
	{
		"id": &"bigger_hopper", "display_name": "Second Stomach", "icon": &"hopper",
		"category": UpgradeDef.Category.RECYCLER, "base_cost": 400.0, "growth": 1.3, "max_level": 25,
		"stat": &"hopper_bonus", "value_start": 0.0, "value_step": 8.0, "taper_from": 10, "taper": 0.92, "stat_label": "Hopper",
		"value_suffix": " pcs",
		"description": "The hopper is the Recycler's waiting line. A bigger one lets the conveyor keep unloading longer. Overclock speeds up recycling.",
	},
	# --- Boat ---
	{
		"id": &"bigger_sails", "display_name": "Big Bedsheets", "icon": &"sail",
		"category": UpgradeDef.Category.BOAT, "base_cost": 350.0, "growth": 1.32, "max_level": 20,
		"stat": &"sail_speed", "value_start": 1.0, "value_step": 0.08, "taper_from": 8, "taper": 0.85, "stat_label": "Speed",
		"as_multiplier": true, "value_decimals": 2,
		"description": "More canvas: sail faster.",
	},
	{
		"id": &"autopilot", "display_name": "Autopilot", "icon": &"boat",
		"category": UpgradeDef.Category.BOAT, "base_cost": 2500.0, "growth": 6.0, "max_level": 2,
		"stat": &"autopilot", "value_start": 0.0, "value_step": 1.0, "stat_label": "Autopilot level",
		"description": "Press {key:tiller} to leave the tiller. Level 1: hold speed and heading. Level 2: seek trash across the ocean. Stop beside it for hand tools, or keep sweeping with Sweeper Booms.",
	},
	{
		"id": &"fishing_skiff", "display_name": "Fishing Skiff", "icon": &"boat",
		"category": UpgradeDef.Category.BOAT, "base_cost": 5000.0, "max_level": 1, "boat": &"fishing_skiff",
		"description": "A real little work boat: faster, a second tool slot, and a crane mount.",
	},
	{
		"id": &"trawler", "display_name": "Trawler", "icon": &"boat",
		"category": UpgradeDef.Category.BOAT, "base_cost": 24000.0, "max_level": 1, "boat": &"trawler",
		"requires_boat_tier": 2,
		"description": "A chunky workhorse: faster still, three tool slots. Needs wider lanes!",
	},
	# --- Automation ---
	{
		"id": &"conveyor_belt", "display_name": "Conveyor Belt", "icon": &"belt",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 6500.0, "max_level": 1,
		"stat": &"conveyor", "value_start": 0.0, "value_step": 1.0,
		"description": "Never deposit by hand again: a belt carries your trash pile into the Recycler.",
	},
	{
		"id": &"belt_speed", "display_name": "Zoomy Belt", "icon": &"belt",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 900.0, "growth": 1.3, "max_level": 25,
		"stat": &"belt_speed", "value_start": 1.5, "value_step": 0.5, "taper_from": 10, "taper": 0.92, "stat_label": "Belt",
		"value_suffix": "/s", "value_decimals": 1, "requires": &"conveyor_belt",
		"description": "The belt carries more pieces per second.",
	},
	# --- Phase 4 ---
	{
		"id": &"lucky_duck", "display_name": "Lucky Duck", "icon": &"duck",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 2500.0, "growth": 1.8, "max_level": 10,
		"stat": &"duck_chance", "value_start": 0.0, "value_step": 0.0005, "taper_from": 5, "taper": 0.9, "stat_label": "Duck chance",
		"as_percent": true, "value_decimals": 2, "requires_percent": 0.1,
		"description": "Every grab has a tiny chance to turn up a golden rubber duck (an Eco Point and a fortune in coins).",
	},
	# --- Phase 5: the late game ---
	{
		"id": &"cleaner_drones", "display_name": "Cleaner Drones", "icon": &"drone",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 12000.0, "max_level": 1,
		"tool": &"cleaner_drones", "requires_boat_tier": 3,
		"description": "Three helper drones that clean on their own. Needs a Trawler; they perch on your Recycler until a Cleanup Barge gives them a drone bay.",
	},
	{
		"id": &"drone_count", "display_name": "Bring a Friend", "icon": &"drone",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 24000.0, "growth": 1.7, "max_level": 13,
		"stat": &"drone_count", "value_start": 3.0, "value_step": 1.0, "stat_label": "Drones",
		"requires": &"cleaner_drones",
		"description": "Another drone joins the swarm.",
	},
	{
		"id": &"drone_speed", "display_name": "Angry Bees", "icon": &"quick",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 16000.0, "growth": 1.25, "max_level": 25,
		"stat": &"drone_speed", "value_start": 1.0, "value_step": 0.12, "taper_from": 10, "taper": 0.9, "stat_label": "Drone speed",
		"as_multiplier": true, "value_decimals": 2, "requires": &"cleaner_drones",
		"description": "Zippier rotors: drones fly faster.",
	},
	{
		"id": &"drone_range", "display_name": "Long Leash", "icon": &"drone",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 30000.0, "growth": 1.32, "max_level": 15,
		"stat": &"drone_range", "value_start": 1.0, "value_step": 0.1, "taper_from": 8, "taper": 0.9,
		"stat_label": "Range", "as_multiplier": true, "value_decimals": 2, "requires": &"cleaner_drones",
		"description": "Bigger batteries: drones spot and fetch trash further from the boat.",
	},
	{
		"id": &"depth_charges", "display_name": "Depth Charge Racks", "icon": &"charges",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 100000.0, "max_level": 1,
		"tool": &"depth_charges", "requires_boat_tier": 3,
		"description": "Automatic depth charges off both rails: every few seconds, each side blows up the thickest trash nearby. Needs a Trawler.",
	},
	{
		"id": &"charge_radius", "display_name": "Bigger Badaboom", "icon": &"charges",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 65000.0, "growth": 1.19, "max_level": 25,
		"stat": &"charge_radius", "value_start": 1.0, "value_step": 0.07, "taper_from": 6, "taper": 0.85, "stat_label": "Blast",
		"as_multiplier": true, "value_decimals": 2, "requires": &"depth_charges",
		"description": "Bigger charges: a wider blast that takes more trash.",
	},
	{
		"id": &"charge_reload", "display_name": "Reload Speed", "icon": &"quick",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 60000.0, "growth": 1.19, "max_level": 25,
		"stat": &"charge_reload", "value_start": 1.0, "value_step": -0.03, "taper_from": 8, "taper": 0.88, "stat_label": "Reload time",
		"as_multiplier": true, "value_decimals": 2, "requires": &"depth_charges",
		"description": "Faster loaders: less waiting between volleys.",
	},
	{
		"id": &"charge_racks", "display_name": "Extra Racks", "icon": &"charges",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 220000.0, "growth": 3.0, "max_level": 3,
		"stat": &"charge_racks", "value_start": 0.0, "value_step": 1.0, "stat_label": "Extra barrels per side",
		"requires": &"depth_charges",
		"description": "One more barrel per side in every volley. Bigger boats have room for more racks.",
	},
	{
		"id": &"sweeper_booms", "display_name": "Sweeper Booms", "icon": &"booms",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 95000.0, "max_level": 1,
		"tool": &"sweeper_booms", "requires_boat_tier": 5,
		"description": "Floating booms that sweep up everything you sail through. Needs an Eco Clipper.",
	},
	{
		"id": &"boom_size", "display_name": "Longer Booms", "icon": &"booms",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 120000.0, "growth": 1.18, "max_level": 25,
		"stat": &"boom_size", "value_start": 1.0, "value_step": 0.1, "taper_from": 10, "taper": 0.88, "stat_label": "Booms",
		"as_multiplier": true, "value_decimals": 1, "requires": &"sweeper_booms",
		"description": "Longer booms sweep a wider path and take more per second.",
	},
	{
		"id": &"whirlpool_generator", "display_name": "Whirlpool Generator", "icon": &"whirlpool",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 1000000.0, "max_level": 1,
		"tool": &"whirlpool_generator", "requires_boat_tier": 6,
		"description": "Summon a giant whirlpool that spirals a huge circle of trash into the Recycler. Needs The Mothership.",
	},
	{
		"id": &"whirlpool_size", "display_name": "Bigger Whirlpool", "icon": &"whirlpool",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 300000.0, "growth": 1.2, "max_level": 25,
		"stat": &"whirlpool_size", "value_start": 1.0, "value_step": 0.1, "taper_from": 10, "taper": 0.88, "stat_label": "Whirlpool",
		"as_multiplier": true, "value_decimals": 1, "requires": &"whirlpool_generator",
		"description": "A wider whirlpool swallows more trash.",
	},
	{
		"id": &"orbital_laser", "display_name": "Orbital Cleanup Laser", "icon": &"laser",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 3500000.0, "max_level": 1,
		"tool": &"orbital_laser", "requires_boat_tier": 6, "requires": &"whirlpool_generator",
		"description": "Click anywhere: a beam from the clouds vaporizes a big circle. Uses The Mothership's uplink dish.",
	},
	{
		"id": &"laser_size", "display_name": "Chonky Laser", "icon": &"laser",
		"category": UpgradeDef.Category.TOOLS, "base_cost": 450000.0, "growth": 1.2, "max_level": 25,
		"stat": &"laser_size", "value_start": 1.0, "value_step": 0.1, "taper_from": 10, "taper": 0.88, "stat_label": "Beam",
		"as_multiplier": true, "value_decimals": 1, "requires": &"orbital_laser",
		"description": "A fatter beam clears a bigger circle.",
	},
	{
		"id": &"shredder", "display_name": "Shredder", "icon": &"shredder",
		"category": UpgradeDef.Category.RECYCLER, "base_cost": 7500.0, "max_level": 1, "recycler": &"shredder",
		"description": "A new Recycler: big toothed rollers chew trash faster and pay a bit more.",
	},
	{
		"id": &"steam_recycler", "display_name": "Steam Recycler", "icon": &"steam",
		"category": UpgradeDef.Category.RECYCLER, "base_cost": 100000.0, "max_level": 1,
		"recycler": &"steam_recycler", "requires": &"shredder",
		"description": "A puffing boiler with a spinning flywheel: much faster, much richer.",
	},
	{
		"id": &"plasma_recycler", "display_name": "Plasma Recycler", "icon": &"plasma",
		"category": UpgradeDef.Category.RECYCLER, "base_cost": 2600000.0, "max_level": 1,
		"recycler": &"plasma_recycler", "requires": &"steam_recycler",
		"description": "Tesla rings zap trash into glowing plasma. Fast enough for drones and booms.",
	},
	{
		"id": &"black_hole_recycler", "display_name": "Black Hole Recycler", "icon": &"black_hole",
		"category": UpgradeDef.Category.RECYCLER, "base_cost": 4000000.0, "max_level": 1,
		"recycler": &"black_hole_recycler", "requires": &"plasma_recycler",
		"description": "A tiny swirling black hole. It spaghettifies everything, instantly, and never fills up.",
	},
	{
		"id": &"cleanup_barge", "display_name": "Cleanup Barge", "icon": &"barge",
		"category": UpgradeDef.Category.BOAT, "base_cost": 75000.0, "max_level": 1, "boat": &"cleanup_barge",
		"requires_boat_tier": 3,
		"description": "A wide, flat work barge: four tool slots and a drone bay with landing pads.",
	},
	{
		"id": &"eco_clipper", "display_name": "Eco Clipper", "icon": &"clipper",
		"category": UpgradeDef.Category.BOAT, "base_cost": 160000.0, "max_level": 1, "boat": &"eco_clipper",
		"requires_boat_tier": 4,
		"description": "A long, fast green ship with two tall wing sails, boom mounts and five tool slots.",
	},
	{
		"id": &"mothership", "display_name": "The Mothership", "icon": &"mothership",
		"category": UpgradeDef.Category.BOAT, "base_cost": 5000000.0, "max_level": 1, "boat": &"mothership",
		"requires_boat_tier": 5,
		"description": "A gleaming flagship with a greenhouse dome, wind turbines, a drone helideck and a laser uplink: six tool slots, whirlpool ready.",
	},
	{
		"id": &"tidebreaker", "display_name": "Tidebreaker", "icon": &"tidebreaker",
		"category": UpgradeDef.Category.BOAT, "base_cost": 4000000.0, "max_level": 1, "boat": &"tidebreaker",
		"requires_boat_tier": 6,
		"description": "A giant red cleanup icebreaker that shoves through anything: seven tool slots, four crane spots, six drone pads.",
	},
	{
		"id": &"ocean_ark", "display_name": "Ocean Ark", "icon": &"ark",
		"category": UpgradeDef.Category.BOAT, "base_cost": 3200000.0, "max_level": 1, "boat": &"ocean_ark",
		"requires_boat_tier": 7,
		"description": "A floating forest: two forest domes, three wing sails, eight tool slots and eight drone pads.",
	},
	{
		"id": &"harbor_sentinel", "display_name": "Harbor Sentinel", "icon": &"sentinel",
		"category": UpgradeDef.Category.BOAT, "base_cost": 8000000.0, "max_level": 1, "boat": &"harbor_sentinel",
		"requires_boat_tier": 8,
		"description": "Your first crew ship. Hire two deckhands in the Crew tab to work the rails while you sail or shop.",
	},
	{
		"id": &"horizon", "display_name": "Horizon", "icon": &"horizon",
		"category": UpgradeDef.Category.BOAT, "base_cost": 18000000.0, "max_level": 1, "boat": &"horizon",
		"requires_boat_tier": 9,
		"description": "Four working stations. Bring your first two deckhands aboard and hire another pair to cover more water.",
	},
	{
		"id": &"hire_crew", "display_name": "Hire Deckhand", "icon": &"crew",
		"category": UpgradeDef.Category.CREW, "base_cost": 650000.0, "growth": 1.8, "max_level": 4,
		"requires_boat_tier": 9, "stat": &"hire_crew", "stat_label": "Crew",
		"description": "One deckhand per station. They borrow your tools, work at a slower pace and send each catch straight to the Recycler.",
	},
	{
		"id": &"crew_speed", "display_name": "Quick Crew", "icon": &"quick",
		"category": UpgradeDef.Category.CREW, "base_cost": 80000.0, "growth": 1.16, "max_level": 25,
		"requires": &"hire_crew", "stat": &"crew_speed", "stat_label": "Work rate", "value_start": 1.0,
		"value_step": 0.055, "taper_from": 10, "taper": 0.93, "value_decimals": 2, "as_multiplier": true,
		"description": "Shorter breaks between catches for every deckhand, including future hires.",
	},
	{
		"id": &"crew_reach", "display_name": "Long Lines", "icon": &"reach",
		"category": UpgradeDef.Category.CREW, "base_cost": 60000.0, "growth": 1.16, "max_level": 25,
		"requires": &"hire_crew", "stat": &"crew_reach", "stat_label": "Extra reach", "value_step": 0.7,
		"taper_from": 10, "taper": 0.93, "value_decimals": 1, "value_suffix": " m",
		"description": "Let every deckhand fish farther from their station. Useful when your booms have cleared the water near the hull.",
	},
	{
		"id": &"echo_salvage", "display_name": "Echo Salvage", "icon": &"echo",
		"category": UpgradeDef.Category.AUTOMATION, "base_cost": 200000.0, "growth": 1.35, "max_level": 5,
		"requires_boat_tier": 5, "requires_percent": 90.0, "stat": &"echo_salvage", "value_step": 50.0,
		"stat_label": "Pieces per ping",
		"description": "At {clean} clean, press {key:sonar_ping} to retrieve scattered trash from across the map. No sailing required.",
	},
	# Ocean+ refits multiply existing stats. Buy them before or after the original levels.
	{
		"id": &"riptide_pump", "display_name": "Riptide Pump", "icon": &"vacuum",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 2400000.0, "growth": 1.5, "max_level": 3,
		"requires_ocean": 2, "requires": &"vacuum_hose", "stat": &"vacuum_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.06, "stat_label": "Pump", "value_decimals": 2, "as_multiplier": true,
		"description": "Stretch the Vacuum Hose cone and pull in more pieces per second. Stacks with Maximum Slurp.",
	},
	{
		"id": &"cargo_wings", "display_name": "Cargo Wings", "icon": &"drone",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 4000000.0, "growth": 1.5, "max_level": 3,
		"requires_ocean": 2, "requires": &"cleaner_drones", "stat": &"drone_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.1, "stat_label": "Scoop radius", "value_decimals": 2, "as_multiplier": true,
		"description": "Give every Cleaner Drone a wider scoop and a larger bag. Bring home more from each long flight.",
	},
	{
		"id": &"storm_eye", "display_name": "Eye of the Storm", "icon": &"whirlpool",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 5750000.0, "growth": 1.5, "max_level": 3,
		"requires_ocean": 2, "requires": &"whirlpool_generator", "stat": &"whirlpool_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.06, "stat_label": "Vortex radius", "value_decimals": 2, "as_multiplier": true,
		"description": "Pull two nearby patches into one whirlpool. Widens the circle even after you max Bigger Whirlpool.",
	},
	{
		"id": &"relay_crew", "display_name": "Relay Crew", "icon": &"crew",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 6700000.0, "growth": 1.5, "max_level": 3,
		"requires_ocean": 3, "requires": &"hire_crew", "stat": &"crew_speed", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.1, "stat_label": "Work rate", "value_decimals": 2, "as_multiplier": true,
		"description": "Shorten the wait between casts for every deckhand, whatever tool you assign. Stacks with Quick Crew.",
	},
	{
		"id": &"broadside", "display_name": "Broadside", "icon": &"charges",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 8000000.0, "growth": 1.5, "max_level": 3,
		"requires_ocean": 3, "requires": &"depth_charges", "stat": &"charge_radius", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.07, "stat_label": "Blast radius", "value_decimals": 2, "as_multiplier": true,
		"description": "Widen every depth charge blast and lift more pieces per barrel on both sides of the ship.",
	},
	{
		"id": &"solar_lens", "display_name": "Solar Lens", "icon": &"laser",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 12000000.0, "growth": 1.5, "max_level": 3,
		"requires_ocean": 3, "requires": &"orbital_laser", "stat": &"laser_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.08, "stat_label": "Beam radius", "value_decimals": 2, "as_multiplier": true,
		"description": "Widen the Orbital Cleanup Laser beam to clear a larger circle with each shot. Stacks with Chonky Laser.",
	},
	{
		"id": &"channel_cutter", "display_name": "Channel Cutter", "icon": &"cutter",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 3500000.0, "max_level": 1,
		"requires_ocean": 2, "requires_boat_tier": 5, "tool": &"channel_cutter",
		"description": "Aim across a trash bank and fire. A wave cuts a straight lane from your ship and sends the catch to the Recycler.",
	},
	{
		"id": &"cutter_size", "display_name": "Wide Passage", "icon": &"cutter",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 1600000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 2, "requires": &"channel_cutter", "stat": &"cutter_size",
		"value_start": 1.0, "value_step": 0.08, "stat_label": "Lane width", "value_decimals": 2, "as_multiplier": true,
		"description": "Give a wide hull room to turn. Each wave clears a broader path and carries more trash.",
	},
	{
		"id": &"polar_coils", "display_name": "Polar Coils", "icon": &"magnet",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 1700000.0, "growth": 1.35, "max_level": 3,
		"requires_ocean": 2, "requires": &"magnet_pulse", "stat": &"magnet_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.1, "stat_label": "Pulse radius", "value_decimals": 1, "as_multiplier": true,
		"description": "Pull in metal from farther out with each Magnet Pulse. Stacks with Fridge Fancier.",
	},
	{
		"id": &"wake_net", "display_name": "Wake Net", "icon": &"wake_net",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 7500000.0, "max_level": 1,
		"requires_ocean": 3, "requires_boat_tier": 5, "tool": &"wake_net",
		"description": "Skim the edge of a patch. Nets trail both sides of your stern while you sail. No hotbar slot needed.",
	},
	{
		"id": &"wake_width", "display_name": "Outriggers", "icon": &"wake_net",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 3200000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 3, "requires": &"wake_net", "stat": &"wake_width",
		"value_start": 1.0, "value_step": 0.15, "stat_label": "Net width", "value_decimals": 2, "as_multiplier": true,
		"description": "Spread your Wake Net farther to each side to catch pieces along wide channels.",
	},
	{
		"id": &"wake_rate", "display_name": "Power Winches", "icon": &"gears",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 3900000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 3, "requires": &"wake_net", "stat": &"wake_rate",
		"value_start": 1.0, "value_step": 0.2, "stat_label": "Haul rate", "value_decimals": 1, "as_multiplier": true,
		"description": "Reel in your Wake Net faster. Skim thick patches without leaving as much behind.",
	},
	{
		"id": &"cutter_reload", "display_name": "Double Boiler", "icon": &"cutter",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 10500000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 4, "requires": &"channel_cutter", "stat": &"cutter_reload",
		"value_start": 1.0, "value_step": -0.08, "stat_label": "Wait time", "as_percent": true,
		"description": "Fire the Channel Cutter more often to carve a winding route. Stacks with Too Much Coffee.",
	},
	{
		"id": &"supply_lift", "display_name": "Barrel Lift", "icon": &"charges",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 12000000.0, "growth": 1.35, "max_level": 4,
		"requires_ocean": 4, "requires": &"depth_charges", "stat": &"charge_reload", "multiplies_stat": true,
		"value_start": 1.0, "value_step": -0.07, "stat_label": "Reload time", "as_percent": true,
		"description": "Keep both rails supplied. Shorten the wait between volleys even with Reload Speed maxed out.",
	},
	{
		"id": &"jet_rotors", "display_name": "Jet Rotors", "icon": &"drone",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 14500000.0, "growth": 1.35, "max_level": 4,
		"requires_ocean": 4, "requires": &"cleaner_drones", "stat": &"drone_speed", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.1, "stat_label": "Drone speed", "value_decimals": 1, "as_multiplier": true,
		"description": "Give every drone more speed and acceleration on the trip out and back.",
	},
	{
		"id": &"early_sonar", "display_name": "Deep Sounder", "icon": &"sonar",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 18000000.0, "growth": 1.35, "max_level": 4,
		"requires_ocean": 5, "stat": &"early_sonar", "value_step": 0.02, "stat_label": "Earlier by", "as_percent": true,
		"description": "Wake Sonar earlier on every map. At full power, start hunting stragglers at 90% clean instead of 98%.",
	},
	{
		"id": &"echo_array", "display_name": "Echo Array", "icon": &"echo",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 22000000.0, "growth": 1.35, "max_level": 4,
		"requires_ocean": 5, "requires": &"echo_salvage", "stat": &"echo_salvage", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.25, "stat_label": "Ping haul", "value_decimals": 2, "as_multiplier": true,
		"description": "Boost Echo Salvage in Automation. Raise your haul to 500 pieces per ping before any Rig bonuses.",
	},
	{
		"id": &"wing_booms", "display_name": "Wing Booms", "icon": &"booms",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 24000000.0, "growth": 1.35, "max_level": 4,
		"requires_ocean": 5, "requires": &"sweeper_booms", "stat": &"boom_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.06, "stat_label": "Boom length", "value_decimals": 2, "as_multiplier": true,
		"description": "Sweep a wider path ahead of the bow and raise your collection rate. Stacks with Longer Booms.",
	},
	# Keep the original IDs so earlier voyages retain their paid levels.
	{
		"id": &"pump_charter", "display_name": "Turbo Pump", "icon": &"vacuum",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 12000000.0, "growth": 1.35, "max_level": 3,
		"taper_from": 1, "taper": 0.5,
		"requires_ocean": 4, "requires": &"vacuum_hose", "stat": &"vacuum_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.2, "stat_label": "Hose size", "as_multiplier": true, "value_decimals": 2,
		"description": "Extend the Vacuum Hose's reach and pull in more pieces per second.",
	},
	{
		"id": &"fleet_charter", "display_name": "Drone Scoops", "icon": &"drone",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 12000000.0, "growth": 1.35, "max_level": 3,
		"taper_from": 1, "taper": 0.5,
		"requires_ocean": 4, "requires": &"cleaner_drones", "stat": &"drone_size", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.25, "stat_label": "Drone scoop", "as_multiplier": true, "value_decimals": 2,
		"description": "Give each drone a wider scoop and room for more trash per trip.",
	},
	{
		"id": &"salvo_charter", "display_name": "Wider Blasts", "icon": &"charges",
		"category": UpgradeDef.Category.OCEAN_PLUS, "base_cost": 12000000.0, "growth": 1.35, "max_level": 3,
		"taper_from": 1, "taper": 0.5,
		"requires_ocean": 4, "requires": &"depth_charges", "stat": &"charge_radius", "multiplies_stat": true,
		"value_start": 1.0, "value_step": 0.2, "stat_label": "Blast radius", "as_multiplier": true, "value_decimals": 2,
		"description": "Clear a wider circle with every depth charge on both sides of the ship.",
	},
	# The Rig: the first row gives each play style a new action. The other
	# cards improve those tools or change where the captain can aim.
	{
		"id": &"storm_coil", "display_name": "Storm Coil", "icon": &"storm_coil",
		"category": UpgradeDef.Category.RIG, "base_cost": 8500000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 4, "requires": &"vacuum_hose", "stat": &"storm_coil", "stat_label": "Jumps",
		"description": "Chain lightning from your catches. Charge it with the hose, magnet, Cutter, laser or whirlpool.",
	},
	{
		"id": &"bow_breaker", "display_name": "Bow Breaker", "icon": &"ram",
		"category": UpgradeDef.Category.RIG, "base_cost": 6000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 3, "requires": &"channel_cutter", "stat": &"bow_breaker", "value_step": 450, "stat_label": "Per wave",
		"description": "Steer into a bank. Your bow fires waves straight ahead while you sail, leaving your hands free.",
	},
	{
		"id": &"auto_echo", "display_name": "Auto Echo", "icon": &"echo",
		"category": UpgradeDef.Category.RIG, "base_cost": 14000000.0, "max_level": 1,
		"requires_ocean": 5, "requires": &"echo_salvage", "stat": &"auto_echo",
		"description": "Press {key:sonar_ping} once to keep fishing out the last scraps with Sonar. Press again to stop.",
	},
	{
		"id": &"fan_nozzle", "display_name": "Fan Nozzle", "icon": &"vacuum",
		"category": UpgradeDef.Category.RIG, "base_cost": 8000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 4, "requires": &"vacuum_hose", "stat": &"fan_nozzle", "value_step": 5, "stat_label": "Each side", "value_suffix": "°",
		"description": "Open the hose into a wider fan. Sweep across a whole bank without turning as far.",
	},
	{
		"id": &"magnet_throw", "display_name": "Magnet Sling", "icon": &"magnet",
		"category": UpgradeDef.Category.RIG, "base_cost": 13000000.0, "growth": 1.35, "max_level": 6,
		"requires_ocean": 5, "requires": &"magnet_pulse", "stat": &"magnet_throw", "value_step": 6, "stat_label": "Extra reach", "value_suffix": " m",
		"description": "Throw a Magnet Pulse across open water. Aim at distant metal to start a chain with Storm Coil.",
	},
	{
		"id": &"bow_range", "display_name": "Long Swell", "icon": &"cutter",
		"category": UpgradeDef.Category.RIG, "base_cost": 19000000.0, "growth": 1.35, "max_level": 6,
		"requires_ocean": 5, "requires": &"bow_breaker", "stat": &"bow_range", "value_start": 18, "value_step": 4, "stat_label": "Wave reach", "value_suffix": " m",
		"description": "Send Bow Breaker waves farther ahead. Line up the next bank before you reach it.",
	},
	{
		"id": &"arc_reach", "display_name": "Forked Bolt", "icon": &"storm_coil",
		"category": UpgradeDef.Category.RIG, "base_cost": 25000000.0, "growth": 1.35, "max_level": 4,
		"requires_ocean": 6, "requires": &"storm_coil", "stat": &"arc_reach", "value_start": 18, "value_step": 4, "stat_label": "Jump reach", "value_suffix": " m",
		"description": "Bridge gaps between patches so the lightning can keep jumping across clean water.",
	},
	{
		"id": &"cut_length", "display_name": "Deep Cut", "icon": &"cutter",
		"category": UpgradeDef.Category.RIG, "base_cost": 32000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 6, "requires": &"channel_cutter", "stat": &"cut_length", "value_step": 12, "stat_label": "Extra lane", "value_suffix": " m",
		"description": "Cut a longer lane. The wave also carries more pieces so thick banks won't cut it short as easily.",
	},
	{
		"id": &"echo_limit", "display_name": "Deep Haul", "icon": &"sonar",
		"category": UpgradeDef.Category.RIG, "base_cost": 26000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 6, "requires": &"auto_echo", "stat": &"echo_limit", "value_step": 200, "stat_label": "Extra per ping",
		"description": "Add room on every ping, on top of Echo Array. Pick up faraway scraps while you work the big patches.",
	},
	{
		"id": &"arc_load", "display_name": "Thunderhead", "icon": &"storm_coil",
		"category": UpgradeDef.Category.RIG, "base_cost": 41000000.0, "growth": 1.35, "max_level": 6,
		"requires_ocean": 7, "requires": &"storm_coil", "stat": &"arc_load", "value_start": 80, "value_step": 40, "stat_label": "Per strike",
		"description": "Pull more trash into the Recycler at each lightning strike. Aim beside a dense patch.",
	},
	{
		"id": &"vortex_cast", "display_name": "Far Tide", "icon": &"whirlpool",
		"category": UpgradeDef.Category.RIG, "base_cost": 36000000.0, "growth": 1.35, "max_level": 6,
		"requires_ocean": 7, "requires": &"whirlpool_generator", "stat": &"vortex_cast", "value_step": 12, "stat_label": "Extra reach", "value_suffix": " m",
		"description": "Open a whirlpool far off the deck. Start clearing the next patch while you finish this one.",
	},
	{
		"id": &"bow_reload", "display_name": "Surge Pump", "icon": &"ram",
		"category": UpgradeDef.Category.RIG, "base_cost": 65000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 8, "requires": &"bow_breaker", "stat": &"bow_reload", "value_start": 6, "value_step": -0.8,
		"stat_label": "Wave gap", "value_suffix": " s", "value_decimals": 1,
		"description": "Send the next bow wave sooner. Stay on course to punch through a thick patch.",
	},
	{
		"id": &"echo_cooldown", "display_name": "Fast Return", "icon": &"echo",
		"category": UpgradeDef.Category.RIG, "base_cost": 85000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 8, "requires": &"auto_echo", "stat": &"echo_cooldown", "value_start": 1, "value_step": -0.1,
		"stat_label": "Ping wait", "as_percent": true,
		"description": "Cut the wait between Sonar pings, even while Auto Echo is running.",
	},
	{
		"id": &"arc_charge", "display_name": "Flash Charge", "icon": &"storm_coil",
		"category": UpgradeDef.Category.RIG, "base_cost": 97000000.0, "growth": 1.35, "max_level": 6,
		"requires_ocean": 9, "requires": &"storm_coil", "stat": &"arc_charge", "value_start": 600, "value_step": -50, "stat_label": "Pieces to fire",
		"description": "Need fewer catches to fire Storm Coil. Keep the hose moving to feed it.",
	},
	{
		"id": &"cut_recovery", "display_name": "Hot Swap", "icon": &"quick",
		"category": UpgradeDef.Category.RIG, "base_cost": 135000000.0, "growth": 1.35, "max_level": 6,
		"requires_ocean": 10, "requires": &"channel_cutter", "stat": &"cut_recovery", "value_step": 0.15,
		"stat_label": "Refund cap", "as_percent": true,
		"description": "Fire the Cutter, then catch with your hose or magnet. Each catch shaves time off that reload.",
	},
	{
		"id": &"belt_batch", "display_name": "Belt Lanes", "icon": &"belt",
		"category": UpgradeDef.Category.RIG, "base_cost": 2800000.0, "growth": 1.35, "max_level": 4,
		"requires_ocean": 3, "requires": &"conveyor_belt", "stat": &"belt_batch", "value_start": 1,
		"stat_label": "Per pickup",
		"description": "Carry several pieces side by side. Keep scooping while the belt clears the deck.",
	},
	{
		"id": &"crane_reel", "display_name": "Rapid Reel", "icon": &"crane",
		"category": UpgradeDef.Category.RIG, "base_cost": 4600000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 4, "requires": &"claw_crane", "stat": &"crane_reel", "value_start": 1, "value_step": -0.08,
		"stat_label": "Travel time", "as_percent": true,
		"description": "Get every deck crane back sooner, whether you aim the claw or leave it to Crane Autopilot.",
	},
	{
		"id": &"drone_dispatch", "display_name": "Quick Launch", "icon": &"drone",
		"category": UpgradeDef.Category.RIG, "base_cost": 16000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 6, "requires": &"cleaner_drones", "stat": &"drone_dispatch", "value_start": 1, "value_step": -0.12,
		"stat_label": "Launch wait", "as_percent": true,
		"description": "Cut time on deck between drone trips. Your next wave of drones gets out to the bank sooner.",
	},
	{
		"id": &"boom_reach", "display_name": "Forward Sweep", "icon": &"booms",
		"category": UpgradeDef.Category.RIG, "base_cost": 34000000.0, "growth": 1.35, "max_level": 6,
		"requires_ocean": 7, "requires": &"sweeper_booms", "stat": &"boom_reach", "value_step": 2,
		"stat_label": "Extra reach", "value_suffix": " m",
		"description": "Stretch the booms ahead of your ship. Catch trash sooner as you steer into a bank.",
	},
	{
		"id": &"laser_echo", "display_name": "Aftershock", "icon": &"laser",
		"category": UpgradeDef.Category.RIG, "base_cost": 84000000.0, "growth": 1.35, "max_level": 5,
		"requires_ocean": 9, "requires": &"orbital_laser", "stat": &"laser_echo", "value_step": 0.1,
		"stat_label": "Extra radius", "as_percent": true,
		"description": "A second pulse sweeps up trash around the edge of your laser blast. Aim between two patches.",
	},
]


## The ten trash types (spec section 4.2), in type-index order. No brands, ever.
## Paint lists: four paint jobs each (sRGB colors).
var trash_type_specs: Array[Dictionary] = [
	{
		"id": &"plastic_bottle", "display_name": "Plastic Bottle", "value": 1.0, "rarity_weight": 40.0,
		"mesh_builder": &"plastic_bottle", "sound": &"bottle", "scale_range": Vector2(0.9, 1.15), "bob_amplitude": 0.025,
		"bob_speed": 2.4, "tilt_follow": 0.8, "pick_radius": 0.18, "pick_height": 0.03,
		"crust_color": Color("b6e6ee"),
		"paint_primary": PackedColorArray([Color("b9ecf2"), Color("a6e3b5"), Color("b3cff7"), Color("e9f6f5")]),
		"paint_secondary": PackedColorArray([Color("f2564a"), Color("ffd34d"), Color("3fa7e0"), Color("ff8fb0")]),
	},
	{
		"id": &"soda_can", "is_metal": true, "display_name": "Soda Can", "value": 2.0, "rarity_weight": 22.0,
		"mesh_builder": &"soda_can", "sound": &"can", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.02,
		"bob_speed": 2.6, "tilt_follow": 0.8, "pick_radius": 0.15, "pick_height": 0.03,
		"crust_color": Color("e8564a"),
		"paint_primary": PackedColorArray([Color("e8443a"), Color("3fae5a"), Color("3c7fd9"), Color("f39a2b")]),
		"paint_secondary": PackedColorArray([Color("fff5e1"), Color("ffd84a"), Color("fff5e1"), Color("2b2d42")]),
	},
	{
		"id": &"plastic_bag", "display_name": "Plastic Bag", "value": 1.0, "rarity_weight": 20.0,
		"mesh_builder": &"plastic_bag", "sound": &"bag", "scale_range": Vector2(0.85, 1.2), "bob_amplitude": 0.012,
		"bob_speed": 1.7, "tilt_follow": 0.95, "pick_radius": 0.19, "pick_height": 0.03,
		"crust_color": Color("f2f1e8"),
		"paint_primary": PackedColorArray([Color("f6f5ee"), Color("f7e98e"), Color("bfe1f2"), Color("f5c3c8")]),
		"paint_secondary": PackedColorArray([Color("e9e6d8"), Color("e8d670"), Color("a9cfe3"), Color("e8aab1")]),
	},
	{
		"id": &"takeout_box", "display_name": "Takeout Box", "value": 2.0, "rarity_weight": 16.0,
		"mesh_builder": &"takeout_box", "sound": &"box", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.02,
		"bob_speed": 2.0, "tilt_follow": 0.85, "pick_radius": 0.17, "pick_height": 0.04,
		"crust_color": Color("f4eedf"),
		"paint_primary": PackedColorArray([Color("f8f4e8"), Color("f3e6c8"), Color("f8f4e8"), Color("efe7d6")]),
		"paint_secondary": PackedColorArray([Color("f2c95c"), Color("f08a5d"), Color("9bd16b"), Color("f2c95c")]),
	},
	{
		"id": &"crate", "display_name": "Crate", "value": 5.0, "rarity_weight": 8.0,
		"mesh_builder": &"crate", "sound": &"crate", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.035,
		"bob_speed": 1.6, "tilt_follow": 0.6, "pick_radius": 0.3, "pick_height": 0.12,
		"crust_color": Color("c98d53"), "is_small": false, "casts_shadow": true, "cache_weight": 4.0,
		"paint_primary": PackedColorArray([Color("c98d53"), Color("b5654a"), Color("5f8fb8"), Color("8fae5c")]),
		"paint_secondary": PackedColorArray([Color("7a4a28"), Color("6a3a2a"), Color("3d5f80"), Color("5a7040")]),
	},
	{
		"id": &"oil_barrel", "is_metal": true, "display_name": "Oil Barrel", "value": 10.0, "rarity_weight": 5.0,
		"mesh_builder": &"oil_barrel", "sound": &"barrel", "scale_range": Vector2(0.92, 1.08), "bob_amplitude": 0.04,
		"bob_speed": 1.4, "tilt_follow": 0.6, "pick_radius": 0.32, "pick_height": 0.06,
		"crust_color": Color("d8433a"), "is_small": false, "casts_shadow": true, "cache_weight": 3.0,
		"paint_primary": PackedColorArray([Color("d8433a"), Color("3d78c9"), Color("f2c234"), Color("4ea65d")]),
		"paint_secondary": PackedColorArray([Color("f4f0e6"), Color("f4f0e6"), Color("2d2d38"), Color("f4f0e6")]),
	},
	{
		"id": &"tire", "display_name": "Tire", "value": 15.0, "rarity_weight": 2.5,
		"mesh_builder": &"tire", "sound": &"tire", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.02,
		"bob_speed": 1.5, "tilt_follow": 0.7, "pick_radius": 0.3, "pick_height": 0.03,
		"crust_color": Color("3a3a46"), "is_small": false, "casts_shadow": true,
		"can_dominate": false, "cache_weight": 2.0,
		"paint_primary": PackedColorArray([Color("3a3a46"), Color("403b48"), Color("36384a"), Color("3d3d40")]),
		"paint_secondary": PackedColorArray([Color("f2f2f2"), Color("e8c547"), Color("f2f2f2"), Color("e86a5a")]),
	},
	{
		"id": &"shopping_cart", "is_metal": true, "display_name": "Shopping Cart", "value": 25.0, "rarity_weight": 1.2,
		"mesh_builder": &"shopping_cart", "sound": &"cart", "scale_range": Vector2(0.95, 1.05), "bob_amplitude": 0.03,
		"bob_speed": 1.2, "tilt_follow": 0.5, "pick_radius": 0.4, "pick_height": 0.12,
		"crust_color": Color("c3ccd6"), "is_small": false, "casts_shadow": true,
		"can_dominate": false, "cache_weight": 1.0,
		"paint_primary": PackedColorArray([Color("e8443a"), Color("3c7fd9"), Color("f39a2b"), Color("3fae5a")]),
		"paint_secondary": PackedColorArray([Color("c3ccd6")]),
	},
	{
		"id": &"fridge", "is_metal": true, "display_name": "Fridge", "value": 50.0, "rarity_weight": 0.5,
		"mesh_builder": &"fridge", "sound": &"fridge", "scale_range": Vector2(0.95, 1.05), "bob_amplitude": 0.035,
		"bob_speed": 1.1, "tilt_follow": 0.45, "pick_radius": 0.42, "pick_height": 0.1,
		"crust_color": Color("9fd8c6"), "is_small": false, "casts_shadow": true,
		"can_dominate": false, "cache_weight": 0.5,
		"paint_primary": PackedColorArray([Color("f4efe2"), Color("9fd8c6"), Color("f6d77b"), Color("f2a7a0")]),
		"paint_secondary": PackedColorArray([Color("c9d3dc"), Color("e9b44c"), Color("c9d3dc"), Color("c9d3dc")]),
	},
	{
		"id": &"golden_duck", "display_name": "Golden Rubber Duck", "value": 500.0, "rarity_weight": 0.03,
		"mesh_builder": &"golden_duck", "sound": &"duck", "scale_range": Vector2(1.0, 1.0), "bob_amplitude": 0.045,
		"bob_speed": 2.0, "tilt_follow": 0.7, "pick_radius": 0.26, "pick_height": 0.1,
		"crust_color": Color("ffc93c"), "is_small": false, "casts_shadow": true,
		"can_dominate": false, "is_jackpot": true, "emission_strength": 0.35,
		"paint_primary": PackedColorArray([Color("ffffff")]),
		"paint_secondary": PackedColorArray([Color("ffffff")]),
	},
]


func _save(res: Resource, path: String) -> void:
	if FileAccess.file_exists(path) and not _force:
		print("  keep   %s (already exists)" % path)
		return
	var err: Error = ResourceSaver.save(res, path)
	print("  %s  %s" % ["wrote" if err == OK else "FAILED (%s)" % error_string(err), path])
