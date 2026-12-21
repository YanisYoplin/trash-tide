class_name SoundBankDef
extends Resource
## Every sound effect in the game (Phase 7): res://data/audio/sound_bank.tres.
## SoundBank renders all of them on worker threads while the boot splash
## shows (spec section 16: "SFX synthesized at startup").

## Samples per second the sounds are made at. 32000 keeps everything up to
## 16,000 Hz (the top of most adults' hearing) at a third less work than CD's 44100.
@export var mix_rate: int = 32000
## Every sound is scaled so its loudest moment reaches this level (1 = the
## very top). SoundDef.volume_db then balances them.
@export_range(0.1, 1.0, 0.01) var peak: float = 0.89
@export var sounds: Array[SoundDef] = []


## The sound called `id`, or null.
func find(id: StringName) -> SoundDef:
	for s: SoundDef in sounds:
		if s.id == id:
			return s
	return null
