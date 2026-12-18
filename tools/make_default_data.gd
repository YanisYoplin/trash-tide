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
		"shadow_max_distance": 30.0, "ocean_inner_spacing": 1.2, "foam_detail": 0, "cloud_count": 8,
		"glow_enabled": false, "trash_instance_budget": 5000, "near_field_radius_chunks": 2,
		"small_trash_outlines": false, "wildlife_multiplier": 0.25, "max_particles": 250,
	},
	&"low": {
		"display_name": "Low", "sort_order": 1, "msaa": 0, "screen_space_aa": 1,
		"render_scale": 0.85, "upscaler": 1, "shadows_enabled": true, "shadow_atlas_size": 2048,
		"shadow_max_distance": 40.0, "ocean_inner_spacing": 0.85, "foam_detail": 1, "cloud_count": 14,
		"glow_enabled": false, "trash_instance_budget": 10000, "near_field_radius_chunks": 3,
		"small_trash_outlines": false, "wildlife_multiplier": 0.5, "max_particles": 500,
	},
	&"medium": {
		"display_name": "Medium", "sort_order": 2, "msaa": 1, "screen_space_aa": 0,
		"render_scale": 1.0, "upscaler": 0, "shadows_enabled": true, "shadow_atlas_size": 2048,
		"shadow_max_distance": 60.0, "ocean_inner_spacing": 0.6, "foam_detail": 1, "cloud_count": 22,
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
		"shadow_max_distance": 120.0, "ocean_inner_spacing": 0.35, "foam_detail": 2, "cloud_count": 44,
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
	_save(HandsDef.new(), "res://data/hands.tres")
	# Phase 2: the wind and how sailing looks and feels.
	_save(WindDef.new(), "res://data/wind.tres")
	_save(SailingDef.new(), "res://data/sailing.tres")
	quit()


## The ten trash types (spec section 4.2), in type-index order. No brands, ever.
## Paint lists: four paint jobs each (sRGB colors).
var trash_type_specs: Array[Dictionary] = [
	{
		"id": &"plastic_bottle", "display_name": "Plastic Bottle", "value": 1.0, "rarity_weight": 40.0,
		"mesh_builder": &"plastic_bottle", "scale_range": Vector2(0.9, 1.15), "bob_amplitude": 0.025,
		"bob_speed": 2.4, "tilt_follow": 0.8, "pick_radius": 0.18, "pick_height": 0.03,
		"crust_color": Color("b6e6ee"),
		"paint_primary": PackedColorArray([Color("b9ecf2"), Color("a6e3b5"), Color("b3cff7"), Color("e9f6f5")]),
		"paint_secondary": PackedColorArray([Color("f2564a"), Color("ffd34d"), Color("3fa7e0"), Color("ff8fb0")]),
	},
	{
		"id": &"soda_can", "display_name": "Soda Can", "value": 2.0, "rarity_weight": 22.0,
		"mesh_builder": &"soda_can", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.02,
		"bob_speed": 2.6, "tilt_follow": 0.8, "pick_radius": 0.15, "pick_height": 0.03,
		"crust_color": Color("e8564a"),
		"paint_primary": PackedColorArray([Color("e8443a"), Color("3fae5a"), Color("3c7fd9"), Color("f39a2b")]),
		"paint_secondary": PackedColorArray([Color("fff5e1"), Color("ffd84a"), Color("fff5e1"), Color("2b2d42")]),
	},
	{
		"id": &"plastic_bag", "display_name": "Plastic Bag", "value": 1.0, "rarity_weight": 20.0,
		"mesh_builder": &"plastic_bag", "scale_range": Vector2(0.85, 1.2), "bob_amplitude": 0.012,
		"bob_speed": 1.7, "tilt_follow": 0.95, "pick_radius": 0.19, "pick_height": 0.03,
		"crust_color": Color("f2f1e8"),
		"paint_primary": PackedColorArray([Color("f6f5ee"), Color("f7e98e"), Color("bfe1f2"), Color("f5c3c8")]),
		"paint_secondary": PackedColorArray([Color("e9e6d8"), Color("e8d670"), Color("a9cfe3"), Color("e8aab1")]),
	},
	{
		"id": &"takeout_box", "display_name": "Takeout Box", "value": 2.0, "rarity_weight": 16.0,
		"mesh_builder": &"takeout_box", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.02,
		"bob_speed": 2.0, "tilt_follow": 0.85, "pick_radius": 0.17, "pick_height": 0.04,
		"crust_color": Color("f4eedf"),
		"paint_primary": PackedColorArray([Color("f8f4e8"), Color("f3e6c8"), Color("f8f4e8"), Color("efe7d6")]),
		"paint_secondary": PackedColorArray([Color("f2c95c"), Color("f08a5d"), Color("9bd16b"), Color("f2c95c")]),
	},
	{
		"id": &"crate", "display_name": "Crate", "value": 5.0, "rarity_weight": 8.0,
		"mesh_builder": &"crate", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.035,
		"bob_speed": 1.6, "tilt_follow": 0.6, "pick_radius": 0.3, "pick_height": 0.12,
		"crust_color": Color("c98d53"), "is_small": false, "casts_shadow": true, "cache_weight": 4.0,
		"paint_primary": PackedColorArray([Color("c98d53"), Color("b5654a"), Color("5f8fb8"), Color("8fae5c")]),
		"paint_secondary": PackedColorArray([Color("7a4a28"), Color("6a3a2a"), Color("3d5f80"), Color("5a7040")]),
	},
	{
		"id": &"oil_barrel", "display_name": "Oil Barrel", "value": 10.0, "rarity_weight": 5.0,
		"mesh_builder": &"oil_barrel", "scale_range": Vector2(0.92, 1.08), "bob_amplitude": 0.04,
		"bob_speed": 1.4, "tilt_follow": 0.6, "pick_radius": 0.32, "pick_height": 0.06,
		"crust_color": Color("d8433a"), "is_small": false, "casts_shadow": true, "cache_weight": 3.0,
		"paint_primary": PackedColorArray([Color("d8433a"), Color("3d78c9"), Color("f2c234"), Color("4ea65d")]),
		"paint_secondary": PackedColorArray([Color("f4f0e6"), Color("f4f0e6"), Color("2d2d38"), Color("f4f0e6")]),
	},
	{
		"id": &"tire", "display_name": "Tire", "value": 15.0, "rarity_weight": 2.5,
		"mesh_builder": &"tire", "scale_range": Vector2(0.9, 1.1), "bob_amplitude": 0.02,
		"bob_speed": 1.5, "tilt_follow": 0.7, "pick_radius": 0.3, "pick_height": 0.03,
		"crust_color": Color("3a3a46"), "is_small": false, "casts_shadow": true,
		"can_dominate": false, "cache_weight": 2.0,
		"paint_primary": PackedColorArray([Color("3a3a46"), Color("403b48"), Color("36384a"), Color("3d3d40")]),
		"paint_secondary": PackedColorArray([Color("f2f2f2"), Color("e8c547"), Color("f2f2f2"), Color("e86a5a")]),
	},
	{
		"id": &"shopping_cart", "display_name": "Shopping Cart", "value": 25.0, "rarity_weight": 1.2,
		"mesh_builder": &"shopping_cart", "scale_range": Vector2(0.95, 1.05), "bob_amplitude": 0.03,
		"bob_speed": 1.2, "tilt_follow": 0.5, "pick_radius": 0.4, "pick_height": 0.12,
		"crust_color": Color("c3ccd6"), "is_small": false, "casts_shadow": true,
		"can_dominate": false, "cache_weight": 1.0,
		"paint_primary": PackedColorArray([Color("e8443a"), Color("3c7fd9"), Color("f39a2b"), Color("3fae5a")]),
		"paint_secondary": PackedColorArray([Color("c3ccd6")]),
	},
	{
		"id": &"fridge", "display_name": "Fridge", "value": 50.0, "rarity_weight": 0.5,
		"mesh_builder": &"fridge", "scale_range": Vector2(0.95, 1.05), "bob_amplitude": 0.035,
		"bob_speed": 1.1, "tilt_follow": 0.45, "pick_radius": 0.42, "pick_height": 0.1,
		"crust_color": Color("9fd8c6"), "is_small": false, "casts_shadow": true,
		"can_dominate": false, "cache_weight": 0.5,
		"paint_primary": PackedColorArray([Color("f4efe2"), Color("9fd8c6"), Color("f6d77b"), Color("f2a7a0")]),
		"paint_secondary": PackedColorArray([Color("c9d3dc"), Color("e9b44c"), Color("c9d3dc"), Color("c9d3dc")]),
	},
	{
		"id": &"golden_duck", "display_name": "Golden Rubber Duck", "value": 500.0, "rarity_weight": 0.004,
		"mesh_builder": &"golden_duck", "scale_range": Vector2(1.0, 1.0), "bob_amplitude": 0.045,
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
