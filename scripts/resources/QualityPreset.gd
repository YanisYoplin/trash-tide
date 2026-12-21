class_name QualityPreset
extends Resource
## One graphics quality preset (potato / low / medium / high / ultra).
##
## The five presets live in res://data/quality_presets/*.tres. Open one in the
## Godot Inspector to tweak it; the game picks up the change next launch.
## Picking a preset in Settings copies these values into the player's settings.

@export var preset_id: StringName = &"high"
@export var display_name: String = "High"
## Lower number = cheaper preset. Used to sort presets in menus.
@export var sort_order: int = 3

@export_group("Anti-aliasing & resolution")
## Multisample anti-aliasing. Keeps the toon outlines crisp.
@export_enum("Off", "2x", "4x", "8x") var msaa: int = 1
## Cheap post-process anti-aliasing, mostly for presets without MSAA.
@export_enum("Off", "FXAA", "SMAA") var screen_space_aa: int = 0
## 3D render resolution as a fraction of the window (UI always stays sharp).
@export_range(0.5, 1.0, 0.01) var render_scale: float = 1.0
## How the 3D image is scaled back up when render_scale < 1.
@export_enum("Bilinear", "FSR 1", "FSR 2") var upscaler: int = 0

@export_group("Shadows")
@export var shadows_enabled: bool = true
@export_range(1024, 8192, 1024) var shadow_atlas_size: int = 4096
## Shadows are only drawn this many meters from the camera (toon style: near only).
@export_range(10.0, 300.0, 1.0) var shadow_max_distance: float = 80.0
## Phase 6: how much the shadow map is smoothed before the toon shader makes the
## edge hard again (0 = none: shadow pixels show as stair-steps; 1-5 = smoother,
## clean curved edges, a little slower).
@export_range(0, 5) var shadow_filter: int = 2

@export_group("Ocean & sky")
## Spacing (meters) between ocean vertices near the camera. Smaller = smoother waves.
@export_range(0.2, 2.0, 0.05) var ocean_inner_spacing: float = 0.45
## 0 = one foam layer, 1 = two layers, 2 = two layers + crest flecks.
@export_range(0, 2) var foam_detail: int = 2
## Number of drifting billboard clouds in the sky.
@export_range(0, 64) var cloud_count: int = 32
## Soft glow on emissive things (recycler core, golden duck, laser...).
@export var glow_enabled: bool = true

@export_group("Trash & life (used from Phase 1 on)")
## Max near-field trash instances drawn at once.
@export var trash_instance_budget: int = 50000
## Radius (in 16x16-cell chunks) of the near-field trash around the camera.
@export var near_field_radius_chunks: int = 5
## Draw outlines on small trash pieces too.
@export var small_trash_outlines: bool = true
## Multiplier on fish / birds / dolphins counts.
@export_range(0.0, 2.0, 0.05) var wildlife_multiplier: float = 1.0
## Cap for particle-heavy effects.
@export var max_particles: int = 2000
