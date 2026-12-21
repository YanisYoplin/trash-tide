class_name DayLook
extends Resource
## How the world looks at one moment of the day (spec 14.3): the sky, the
## light, the haze, the clouds. The day/night cycle blends between a few of
## these (dawn, day, sunset, night). Lives inside res://data/day_cycle.tres.

@export_group("Sky gradient")
@export var sky_zenith: Color = Color("2c68dc")
@export var sky_mid: Color = Color("5ea4f2")
@export var sky_horizon: Color = Color("cdeeff")

@export_group("Light")
## The sun's light by day, the moon's at night.
@export var light_color: Color = Color("fff6e6")
@export_range(0.0, 4.0, 0.01) var light_energy: float = 1.0
## What shadows are multiplied by (a cool color, never grey or black).
@export var toon_shadow_tint: Color = Color("8c90e2")
## Unlit effects (wind streaks, smoke curls) are multiplied by this.
@export var unlit_tint: Color = Color("ffffff")

@export_group("Sun & moon in the sky")
@export var sun_disc_color: Color = Color("fffbea")
@export var sun_halo_inner_color: Color = Color("fff4c8")
@export var sun_halo_outer_color: Color = Color("e4f5ff")
## The sun looks this much bigger (low sun at sunset looks huge).
@export_range(0.5, 3.0, 0.01) var sun_size_scale: float = 1.0
## 0 = no stars, 1 = a full starry sky.
@export_range(0.0, 1.0, 0.01) var star_amount: float = 0.0
## 0 = no moon, 1 = a bright glowing moon.
@export_range(0.0, 1.0, 0.01) var moon_amount: float = 0.0

@export_group("Clouds & haze")
@export var cloud_color: Color = Color("ffffff")
@export var cloud_shade_color: Color = Color("c6d2f6")
@export var cloud_edge_color: Color = Color("a6bdf0")
@export var fog_color: Color = Color("c4e8fd")
## The sea's colors are multiplied by this (white = as by day). Night darkens
## the water more than the boats and trash, so they still read clearly.
@export var sea_tint: Color = Color("ffffff")

@export_group("Night life")
## Boat lanterns and lit windows: 0 = off, 1 = full glow.
@export_range(0.0, 1.0, 0.01) var lanterns: float = 0.0
## How much more the 90% sea-glow shines (1 = as by day).
@export_range(0.0, 4.0, 0.01) var sea_glow_boost: float = 1.0


## A look in between two others (t = 0 gives a, 1 gives b).
static func mix_looks(a: DayLook, b: DayLook, t: float, into: DayLook) -> void:
	into.sky_zenith = a.sky_zenith.lerp(b.sky_zenith, t)
	into.sky_mid = a.sky_mid.lerp(b.sky_mid, t)
	into.sky_horizon = a.sky_horizon.lerp(b.sky_horizon, t)
	into.light_color = a.light_color.lerp(b.light_color, t)
	into.light_energy = lerpf(a.light_energy, b.light_energy, t)
	into.toon_shadow_tint = a.toon_shadow_tint.lerp(b.toon_shadow_tint, t)
	into.unlit_tint = a.unlit_tint.lerp(b.unlit_tint, t)
	into.sun_disc_color = a.sun_disc_color.lerp(b.sun_disc_color, t)
	into.sun_halo_inner_color = a.sun_halo_inner_color.lerp(b.sun_halo_inner_color, t)
	into.sun_halo_outer_color = a.sun_halo_outer_color.lerp(b.sun_halo_outer_color, t)
	into.sun_size_scale = lerpf(a.sun_size_scale, b.sun_size_scale, t)
	into.star_amount = lerpf(a.star_amount, b.star_amount, t)
	into.moon_amount = lerpf(a.moon_amount, b.moon_amount, t)
	into.cloud_color = a.cloud_color.lerp(b.cloud_color, t)
	into.cloud_shade_color = a.cloud_shade_color.lerp(b.cloud_shade_color, t)
	into.cloud_edge_color = a.cloud_edge_color.lerp(b.cloud_edge_color, t)
	into.fog_color = a.fog_color.lerp(b.fog_color, t)
	into.sea_tint = a.sea_tint.lerp(b.sea_tint, t)
	into.lanterns = lerpf(a.lanterns, b.lanterns, t)
	into.sea_glow_boost = lerpf(a.sea_glow_boost, b.sea_glow_boost, t)


## The daytime look, copied from the world's normal (daytime) colors.
static func from_world_look(w: WorldLook) -> DayLook:
	var d := DayLook.new()
	d.sky_zenith = w.sky_zenith
	d.sky_mid = w.sky_mid
	d.sky_horizon = w.sky_horizon
	d.light_color = w.sun_light_color
	d.light_energy = w.sun_energy
	d.toon_shadow_tint = w.toon_shadow_tint
	d.sun_disc_color = w.sun_disc_color
	d.sun_halo_inner_color = w.sun_halo_inner_color
	d.sun_halo_outer_color = w.sun_halo_outer_color
	d.cloud_color = w.cloud_color
	d.cloud_shade_color = w.cloud_shade_color
	d.cloud_edge_color = w.cloud_edge_color
	d.fog_color = w.fog_color
	return d
