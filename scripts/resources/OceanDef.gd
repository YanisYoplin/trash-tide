class_name OceanDef
extends Resource
## Everything about how the ocean moves and looks. Lives in res://data/ocean.tres.

const MAX_WAVES: int = 4

@export_group("Waves")
## Up to 4 waves. The shader has exactly 4 slots; missing slots are flat.
@export var waves: Array[WaveDef] = []
## Global speed multiplier. Below 1 = lazier, storybook sea.
@export_range(0.1, 3.0, 0.01) var wave_speed_scale: float = 0.85
## Waves fade to flat between these distances from the camera (hides far-away aliasing).
@export var amplitude_fade_start: float = 140.0
@export var amplitude_fade_end: float = 450.0

@export_group("Mesh")
## Radius (m) of the evenly spaced, high-detail center of the ocean mesh.
@export var inner_radius: float = 48.0
## The mesh reaches out to this distance (m); fog hides the edge.
@export var outer_radius: float = 4000.0
## Number of ever-wider rings between inner_radius and outer_radius.
@export_range(8, 64) var outer_rings: int = 32

@export_group("Water colors")
## Water right around the camera (lighter, friendlier blue).
@export var color_near: Color = Color("2f72e0")
## Deep cobalt / ultramarine further away.
@export var color_deep: Color = Color("1846b8")
## Lighter band on wave crests.
@export var color_crest: Color = Color("4d95f0")
## Darker band in wave troughs.
@export var color_trough: Color = Color("143c9e")
## Distance (m) where near color starts fading into deep color.
@export var near_distance: float = 4.0
## Distance (m) where the water is fully the deep color.
@export var far_distance: float = 70.0
## Normalized height (-1..1) above which the crest band starts.
@export_range(-1.0, 1.0, 0.01) var crest_threshold: float = 0.45
@export_range(0.0, 1.0, 0.01) var crest_strength: float = 0.75
## Normalized height below which the trough band starts.
@export_range(-1.0, 1.0, 0.01) var trough_threshold: float = -0.5
@export_range(0.0, 1.0, 0.01) var trough_strength: float = 0.55
## Crest and trough bands fade away between these camera distances (m), so the
## far sea stays calm instead of blotchy.
@export var band_fade_start: float = 60.0
@export var band_fade_end: float = 220.0

@export_group("Foam squiggles")
@export var foam_color: Color = Color("ffffff")
## Extra cool light added to foam so it reads pure white under the warm sun
## (and pale periwinkle inside shadows). Raw linear values, not sRGB.
@export var foam_lift: Color = Color(0.0, 0.05, 0.17)
## Size (m) of one repeat of the foam pattern.
@export var foam_tile_meters: float = 30.0
## Width (m) of a foam stroke at its fattest. Strokes taper to points at their ends.
@export_range(0.02, 1.0, 0.01) var foam_stroke_width: float = 0.3
## Second foam layer strokes are this much thinner.
@export_range(0.1, 1.5, 0.01) var foam_layer_b_width_scale: float = 0.72
## Stops strokes from ballooning where the noise is nearly flat (noise units per repeat).
@export_range(0.1, 8.0, 0.05) var foam_min_slope: float = 2.0
## How strongly lines get bent into curls.
@export_range(0.0, 1.0, 0.005) var foam_warp_strength: float = 0.16
## Scroll speed of the two foam layers, in pattern repeats per second.
@export var foam_scroll_a: Vector2 = Vector2(0.0045, 0.0022)
@export var foam_scroll_b: Vector2 = Vector2(-0.003, 0.004)
## Fraction of the sea that has foam strokes (0 = none, 1 = everywhere).
@export_range(0.0, 1.0, 0.01) var foam_coverage: float = 0.55
## Foam fades out between these camera distances (m) so far water stays clean-looking.
@export var foam_fade_start: float = 30.0
@export var foam_fade_end: float = 130.0
## Tiny white flecks on the highest crests appear only closer than this (m).
@export var foam_fleck_distance: float = 45.0
## Noise frequency of the foam pattern (features per repeat).
@export var foam_noise_frequency: float = 4.0
@export var foam_noise_seed: int = 1337

@export_group("Sun glints (four-point stars)")
@export var glint_color: Color = Color("ffffff")
## How many star "slots" per meter.
@export var glint_cells_per_meter: float = 0.8
## Fraction of slots that can hold a star.
@export_range(0.0, 1.0, 0.01) var glint_chance: float = 0.28
## Star size relative to its slot.
@export_range(0.05, 1.0, 0.01) var glint_size: float = 0.42
@export var glint_twinkle_speed: float = 2.6
## Stars only appear closer than this (m).
@export var glint_max_distance: float = 75.0

@export_group("Hull foam")
## Width (m) of the white foam band hugging the boat hull.
@export var hull_foam_width: float = 0.14
## Ripple rings spreading from the hull: speed (rings per second).
@export var hull_ripple_speed: float = 0.4
## How far (m) a ripple ring travels before fading.
@export var hull_ripple_reach: float = 1.5
