class_name MasteryTrackDef
extends Resource
## A repeatable Captain's Mastery choice on the Sea Chart. The bonus is
## relative to the stat AFTER the shop and chart, not to its starting value.

@export var id: StringName
@export var display_name: String
@export var icon: StringName
@export var description: String
@export var stat: StringName
## The long-term limit as a fraction. Negative for shorter waiting times.
@export_range(-0.95, 1.0, 0.01) var bonus_limit: float
