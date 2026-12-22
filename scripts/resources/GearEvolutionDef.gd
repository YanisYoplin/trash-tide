class_name GearEvolutionDef
extends Resource
## Free effects for finishing a machine's upgrades. These limits are extra:
## a missing bonus target never costs a normal piece, swing or shot.

@export_group("Magnetic Sweep")
## Extra metres beyond the claw and most metal pieces pulled per clamp.
@export_range(0.1, 5.0) var magnet_margin: float = 2.5
@export_range(1, 64) var magnet_limit: int = 36
@export_range(0, 8) var magnet_flights: int = 5

@export_group("Undertow")
## Let the geyser start falling before the spiral opens beneath it.
@export_range(0.0, 1.0) var vortex_delay: float = 0.6
@export_range(0.5, 3.0) var vortex_seconds: float = 1.4
@export_range(0.1, 5.0) var vortex_margin: float = 2.5
@export_range(1, 128) var vortex_limit: int = 88
@export_range(1, 16) var vortex_per_frame: int = 8
@export_range(0, 8) var vortex_flights: int = 5
@export var vortex_turns_per_second: float = 1.2

@export_group("Twin Jets")
## While sailing, each tip periodically pulls a pocket outside the V.
@export_range(0.4, 3.0) var jet_seconds: float = 0.85
@export_range(0.5, 4.0) var jet_radius: float = 2.3
@export_range(1, 32) var jet_limit: int = 18
@export_range(0, 4) var jet_flights: int = 2
@export var jet_pull_seconds: float = 0.32

@export_group("Tractor Beams")
## Each drone can find one bonus catch on its return trip. Stop looking
## after a few tries, even on a very long trip over clean water.
@export_range(0.1, 1.0) var scan_interval: float = 0.25
@export_range(1, 8) var scan_attempts: int = 4
@export_range(0.5, 4.0) var beam_radius: float = 2.2
@export_range(1, 10) var beam_limit: int = 6
@export_range(0, 4) var beam_flights: int = 2
@export_range(0.1, 1.0) var beam_seconds: float = 0.4
@export var beam_width: float = 0.11
@export var beam_color := Color("6cffac")

@export_group("Effects budget")
## Leave the last few pooled flights for hands, cranes and the main tools.
@export_range(0, 32) var reserve_flights: int = 12
