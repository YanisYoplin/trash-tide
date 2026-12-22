class_name OfflineIncomeDef
extends Resource
## Night Shift (spec 19). The share of steady income you keep is the
## offline_rate skill in data/skill_tree.tres, not another setting here.

## Maximum paid time for a single absence.
@export_range(0.0, 24.0, 0.25) var max_hours: float = 2.0
## Allow for half-empty loads, searching for trash and turning between passes.
## Applied to the collectors, never to a measured peak or the player's wallet.
@export_range(0.0, 1.0, 0.01) var collection_share: float = 0.25
## Typical drone round trip: same estimates as tools/pace_sim.gd. Use a
## fraction of ordinary reach so buying extra range never hurts your income.
@export_range(0.0, 1.0, 0.01) var drone_trip_share: float = 0.55
@export var drone_pad_seconds: float = 1.2
## How long the welcome-back card stays readable, in seconds of actual play.
@export_range(1.0, 20.0, 0.5) var summary_seconds: float = 7.0
