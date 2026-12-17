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
	quit()


func _save(res: Resource, path: String) -> void:
	if FileAccess.file_exists(path) and not _force:
		print("  keep   %s (already exists)" % path)
		return
	var err: Error = ResourceSaver.save(res, path)
	print("  %s  %s" % ["wrote" if err == OK else "FAILED (%s)" % error_string(err), path])
