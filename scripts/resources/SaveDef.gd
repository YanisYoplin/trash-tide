class_name SaveDef
extends Resource
## How saving works, and what you earn while you're away (spec section 19).
## res://data/save.tres

@export_group("Autosave")
## The game saves by itself this often while you play (seconds).
@export var autosave_seconds: float = 30.0
## The three backups are at least this far apart (minutes), so together they
## reach back a good while instead of just the last minute.
@export var backup_every_minutes: float = 5.0

@export_group("While you were away")
## The Night Shift stop on the Sea Chart pays part of what you usually earn
## while the game is closed. No matter how long you're gone, it never pays
## for more hours than this.
@export var offline_max_hours: float = 2.0
## Shorter breaks than this pay nothing (minutes).
@export var offline_min_minutes: float = 3.0
## "What you usually earn" = your coins over the last minutes you played.
@export var income_window_minutes: int = 10
