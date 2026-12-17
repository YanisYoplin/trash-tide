class_name WorldLook
extends Resource
## The art direction knobs for sky, sun, fog, toon shading and wind.
## Lives in res://data/world_look.tres.

@export_group("Sky gradient")
@export var sky_zenith: Color = Color("2c68dc")
@export var sky_mid: Color = Color("5ea4f2")
@export var sky_horizon: Color = Color("cdeeff")
## Height (0..1 of the dome) where the mid color sits.
@export_range(0.01, 1.0, 0.01) var sky_mid_height: float = 0.22

@export_group("Sun")
## Sun height above the horizon (degrees).
@export_range(5.0, 90.0, 0.5) var sun_elevation_deg: float = 48.0
## Compass direction of the sun (degrees, 0 = north / -Z, 90 = east / +X).
@export_range(-180.0, 180.0, 0.5) var sun_azimuth_deg: float = 145.0
## Color of the sunlight hitting things (warm).
@export var sun_light_color: Color = Color("fff6e6")
@export_range(0.0, 4.0, 0.01) var sun_energy: float = 1.0
@export var sun_disc_color: Color = Color("fffbea")
## Angular radius of the sun disc (degrees).
@export_range(0.5, 10.0, 0.1) var sun_disc_size_deg: float = 2.6
@export var sun_halo_inner_color: Color = Color("fff4c8")
@export_range(1.0, 30.0, 0.1) var sun_halo_inner_deg: float = 6.5
@export var sun_halo_outer_color: Color = Color("e4f5ff")
@export_range(1.0, 60.0, 0.1) var sun_halo_outer_deg: float = 13.0

@export_group("Clouds")
@export var cloud_color: Color = Color("ffffff")
@export var cloud_shade_color: Color = Color("c6d2f6")
@export var cloud_edge_color: Color = Color("a6bdf0")
## Height (degrees above horizon) of the puffy cloud bank on the horizon.
@export_range(0.0, 20.0, 0.1) var horizon_cloud_height_deg: float = 5.5
## How much the back row of horizon clouds fades into the sky (reads as further away).
@export_range(0.0, 1.0, 0.01) var horizon_back_layer_tint: float = 0.45
## Billboard clouds: altitude range (m) and distance range (m) from the camera.
@export var cloud_altitude_min: float = 140.0
@export var cloud_altitude_max: float = 320.0
@export var cloud_radius_min: float = 380.0
@export var cloud_radius_max: float = 1700.0
## Billboard cloud width range (m).
@export var cloud_width_min: float = 120.0
@export var cloud_width_max: float = 320.0
## Billboard clouds are this many times wider than tall.
@export var cloud_aspect_min: float = 2.1
@export var cloud_aspect_max: float = 2.9
@export var cloud_seed: int = 4242

@export_group("Cloud shadows on the sea")
## Size of shadow blobs (smaller number = bigger blobs).
@export var cloud_shadow_scale: float = 0.0042
## 0 = no shadows, 1 = all shadow.
@export_range(0.0, 1.0, 0.01) var cloud_shadow_coverage: float = 0.36
## How dark the cloud shadow is (0..1 of the full toon shadow).
@export_range(0.0, 1.0, 0.01) var cloud_shadow_strength: float = 0.4
## Edge softness of the cloud shadow.
@export_range(0.001, 0.3, 0.001) var cloud_shadow_softness: float = 0.05

@export_group("Fog & haze")
## Fog melts the far ocean into this color. Keep it close to sky_horizon.
@export var fog_color: Color = Color("c4e8fd")
@export var fog_begin: float = 25.0
@export var fog_end: float = 800.0
@export_range(0.1, 8.0, 0.01) var fog_curve: float = 1.0

@export_group("Toon shading")
## What shadows multiply colors by. Cool, saturated blue-purple, never grey.
@export var toon_shadow_tint: Color = Color("8c90e2")
## Color of the ink outlines.
@export var outline_color: Color = Color("1d203d")
## Outline thickness in pixels at the reference distance.
@export_range(0.0, 8.0, 0.05) var outline_thickness_px: float = 2.4
## Distance (m) at which outlines have full thickness; further = thinner.
@export var outline_reference_distance: float = 14.0
## Far-away outlines never get thinner than this fraction of full thickness.
@export_range(0.0, 1.0, 0.01) var outline_min_scale: float = 0.35
## Shadow-map offsets that stop "shadow acne" speckles on thin parts (sail, flag).
@export var shadow_bias: float = 0.05
@export var shadow_normal_bias: float = 2.4
## The sharp first shadow slice covers this many meters from the camera (the boat lives here).
@export var shadow_near_split_meters: float = 22.0

@export_group("Post")
## >1 boosts saturation slightly to keep colors punchy.
@export_range(0.5, 2.0, 0.01) var saturation: float = 1.08
@export_range(0.0, 2.0, 0.01) var glow_intensity: float = 0.6
@export_range(0.0, 1.0, 0.01) var vignette_strength: float = 0.28
@export var vignette_color: Color = Color("0d1640")

@export_group("Wind")
## Compass direction the wind blows toward (degrees).
@export_range(-180.0, 180.0, 1.0) var wind_direction_deg: float = 35.0
## 0 = calm, 1 = normal breeze, 2 = gale.
@export_range(0.0, 2.0, 0.01) var wind_strength: float = 1.0
## Clouds drift this many m/s at wind strength 1.
@export var cloud_drift_speed: float = 6.0
