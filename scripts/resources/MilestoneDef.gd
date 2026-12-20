class_name MilestoneDef
extends Resource
## One "% cleaned" milestone (spec section 12): a banner, Eco Points, and a
## reward you can see in clean water (wildlife, glowing waves, a rainbow).

@export var percent: float = 1.0
@export var eco_points: int = 5
## The big banner text.
@export var title: String = "1% CLEAN!"
## The line under it: what you just unlocked.
@export var reward_text: String = ""
## What appears: &"fish", &"gulls", &"turtles", &"dolphins", &"orcas",
## &"whale", &"glow", &"rainbow" ("" = nothing new).
@export var reward: StringName = &""
