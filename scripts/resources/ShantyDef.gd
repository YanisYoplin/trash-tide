class_name ShantyDef
extends Resource
## One tune in the band's song book (MusicDef.songs). ShantyComposer writes the
## notes from these few settings, always the same ones for the same numbers.

## The tune's name (the F1 overlay shows what's playing).
@export var title: String = "Shanty"
## Changes the tune: each number writes a different song.
@export var seed_value: int = 1
## Beats a minute.
@export var tempo_bpm: float = 76.0
## Quick steps in a bar: 6 = "ONE-and-a TWO-and-a" (6/8, a jig), 8 = "one-and
## two-and three-and four-and" (4/4, a reel).
@export_enum("6/8:6", "4/4:8") var steps: int = 6
## The key's home note (55 = G, 50 = D, 48 = C). Keep to those three: the pops
## and coins are tuned to notes that fit all of them.
@export var key_root: int = 55
## True = the darker, old-sailor sound (its home is the key's sad chord).
@export var minor: bool = false
## True = a calm tune for after dark: slow, long notes, lower, a soft harp in
## the lead and only a whisper of a shaker for drums.
@export var night: bool = false
## Times through (verse, verse, middle, verse) before the next tune.
@export_range(1, 10) var rounds: int = 3
