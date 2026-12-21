class_name DayCycleDef
extends Resource
## The day/night cycle (spec 14.3): golden sunsets with pink-orange skies,
## deep blue nights with big stars and a glowing moon, then dawn.
## (res://data/day_cycle.tres). The daytime look is the world's normal look
## (data/world_look.tres); the other three looks live here.
##
## Times are shares of one whole day: 0 = sunrise, 0.5 = halfway round, 1 = the
## next sunrise.

@export_group("Clock")
## Real minutes for one whole day and night.
@export var cycle_minutes: float = 30.0
## Where in the day a new game starts (0.2 = a bright morning).
@export_range(0.0, 1.0, 0.001) var start_at: float = 0.2

@export_group("Schedule (shares of the day)")
## Full daytime look from here...
@export_range(0.0, 1.0, 0.001) var day_from: float = 0.06
## ...until here, then it warms toward sunset.
@export_range(0.0, 1.0, 0.001) var day_until: float = 0.53
## The sun touches the horizon here (sunset at its most golden).
@export_range(0.0, 1.0, 0.001) var sunset_at: float = 0.62
## Full night from here...
@export_range(0.0, 1.0, 0.001) var night_from: float = 0.69
## ...until here, then dawn breaks (dawn is at its pinkest at 0 / 1).
@export_range(0.0, 1.0, 0.001) var night_until: float = 0.93

@export_group("Sun & moon paths")
## The sun's height at noon (the game's normal daytime sun is 48 degrees up).
@export var sun_noon_elevation_deg: float = 48.0
## Compass direction (degrees) where the sun rises, and where it sets.
@export var sun_rise_azimuth_deg: float = 50.0
@export var sun_set_azimuth_deg: float = 240.0
@export var moon_top_elevation_deg: float = 38.0
@export var moon_rise_azimuth_deg: float = 70.0
@export var moon_set_azimuth_deg: float = 290.0
## The light never comes from lower than this (very low light makes huge,
## flickery shadows), even when the sun or moon is right on the horizon.
@export var light_min_elevation_deg: float = 14.0
## Share of the day the light takes to swing from the setting sun to the
## rising moon (and back at dawn).
@export_range(0.001, 0.2, 0.001) var light_swap_share: float = 0.03

@export_group("Lanterns")
## Warm light hung over the deck at night (a lamp you can see by).
@export var lantern_color: Color = Color("ffc073")
@export var lantern_energy: float = 2.4
## How far the lantern light reaches, as a multiple of the boat's length.
@export var lantern_range_scale: float = 1.4
## Height of the lantern light above the deck (m).
@export var lantern_height: float = 2.2
## Size of the little glowing lantern hung below the masthead on the dinghy (m);
## bigger boats get a bigger one.
@export var lantern_size: float = 0.3

@export_group("Looks")
@export var dawn: DayLook
@export var sunset: DayLook
@export var night: DayLook


static func default_dawn() -> DayLook:
	var d := DayLook.new()
	d.sky_zenith = Color("4a66bf")
	d.sky_mid = Color("f2a7c3")
	d.sky_horizon = Color("ffd9a6")
	d.light_color = Color("ffd2ab")
	d.light_energy = 0.85
	d.toon_shadow_tint = Color("958ae6")
	d.unlit_tint = Color("ffe9de")
	d.sun_disc_color = Color("fff5d8")
	d.sun_halo_inner_color = Color("ffdca6")
	d.sun_halo_outer_color = Color("ffc0b4")
	d.sun_size_scale = 1.4
	d.star_amount = 0.12
	d.moon_amount = 0.0
	d.cloud_color = Color("ffe6d6")
	d.cloud_shade_color = Color("cfa3cf")
	d.cloud_edge_color = Color("a987b7")
	d.fog_color = Color("f7cfc0")
	d.sea_tint = Color("e9d6ea")
	d.lanterns = 0.35
	d.sea_glow_boost = 1.5
	return d


static func default_sunset() -> DayLook:
	var d := DayLook.new()
	d.sky_zenith = Color("3b4fae")
	d.sky_mid = Color("db7fa6")
	d.sky_horizon = Color("ffad66")
	d.light_color = Color("ffb27c")
	d.light_energy = 0.95
	d.toon_shadow_tint = Color("8a6fd8")
	d.unlit_tint = Color("ffd9c4")
	d.sun_disc_color = Color("fff0c2")
	d.sun_halo_inner_color = Color("ffcc85")
	d.sun_halo_outer_color = Color("ff9f7c")
	d.sun_size_scale = 1.7
	d.star_amount = 0.0
	d.moon_amount = 0.0
	d.cloud_color = Color("ffd3b0")
	d.cloud_shade_color = Color("c784b9")
	d.cloud_edge_color = Color("9b5f9f")
	d.fog_color = Color("f4ab8c")
	d.sea_tint = Color("f2cfc4")
	d.lanterns = 0.45
	d.sea_glow_boost = 1.4
	return d


static func default_night() -> DayLook:
	var d := DayLook.new()
	d.sky_zenith = Color("0b1747")
	d.sky_mid = Color("1b2f72")
	d.sky_horizon = Color("33528f")
	d.light_color = Color("a4bcff")
	d.light_energy = 0.62
	d.toon_shadow_tint = Color("4b4fb0")
	d.unlit_tint = Color("8e9fd6")
	d.sun_disc_color = Color("fff8e0")
	d.sun_halo_inner_color = Color("dbe6ff")
	d.sun_halo_outer_color = Color("9fb4ec")
	d.sun_size_scale = 1.0
	d.star_amount = 1.0
	d.moon_amount = 1.0
	d.cloud_color = Color("5a6db2")
	d.cloud_shade_color = Color("34447f")
	d.cloud_edge_color = Color("27336a")
	d.fog_color = Color("23396f")
	d.sea_tint = Color("5d6aa6")
	d.lanterns = 1.0
	d.sea_glow_boost = 2.6
	return d
