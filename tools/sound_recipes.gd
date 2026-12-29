class_name SoundRecipes
extends RefCounted
## Recipes for every sound made from REAL recordings (the audio overhaul).
## tools/SoundKitchen.gd explains what each word in a layer means, and
## tools/cook_sounds.gd turns these into the .wav files in res://audio/sfx/.
## (Sounds that are still pure synthesizer live in tools/sound_designs.gd.)
##
## Names of recordings: plain numbers are Freesound sound ids; the rest are
## packs: cc_ wm_ rpg_ v2_ bfh_ ws_ bang_ loop_ = rubberduck, ken_ kui_ cas_ ui_
## jing_ = Kenney, sn_ = StarNinjas, crunch_ = tito. All of them are CC0
## (free for anyone to use); LICENSES.txt thanks every maker.
##
## The idea behind the "itch-scratching" ones, in order:
##   tick   a tiny sharp click, so your ear knows exactly when it happened
##   meat   the real material: crackling plastic, a crushed can, splitting wood
##   thump  a short low punch you feel more than hear
##   sweet  a real bell or drip, tuned to the music, that climbs as you go
##          (only for grabbing and buying: the Recycler never plays notes)
##
## volume_db is the mix: every cooked file is equally loud to the ear, so
## 0 = as loud as a crunch, -6 = clearly quieter, -12 = in the background.

const SINE: int = SoundLayer.Wave.SINE
const TRI: int = SoundLayer.Wave.TRIANGLE
const SAW: int = SoundLayer.Wave.SAW
const NOISE: int = SoundLayer.Wave.NOISE
const RUMBLE: int = SoundLayer.Wave.RUMBLE
const LP: int = SoundLayer.Filter.LOW_PASS
const HP: int = SoundLayer.Filter.HIGH_PASS
const BP: int = SoundLayer.Filter.BAND_PASS

# Notes (Hz) of the music's key, G major. The climbing ladders skip the two
# notes that can clash (C and F#), so any two of them sound sweet together.
const D2: float = 73.42
const E2: float = 82.41
const G2: float = 98.0
const G3: float = 196.0
const G4: float = 392.0
const A4: float = 440.0
const B4: float = 493.88
const D5: float = 587.33
const E5: float = 659.26
const G5: float = 783.99
const A5: float = 880.0
const B5: float = 987.77
const D6: float = 1174.66
const E6: float = 1318.51
const G6: float = 1567.98
const A6: float = 1760.0
const B6: float = 1975.53
const D7: float = 2349.32
const E7: float = 2637.02
const G7: float = 3135.96

## Grabs climb this as your combo grows (as high as a mouth can pop).
const GRAB_LADDER: Array = [G4, A4, B4, D5, E5, G5, A5, B5, D6]
## The bells the shop plays its little tunes with.
const CHIME_LADDER: Array = [G5, A5, B5, D6, E6, G6, A6, B6, D7, E7, G7]

## Single footsteps on wood (several people, several shoes).
const STEPS: Array = ["273400@4.90", "273397@5.92", "273400@6.86", "273397@15.44", "273400@3.34", "273397@14.49", "273400@1.76", "273397@4.57"]

## Sounds in the world, near the deck.
const DECK: Dictionary = {"positional": true, "near_distance": 5.0, "far_distance": 45.0}


## `base` with `more` on top.
static func _with(base: Dictionary, more: Dictionary) -> Dictionary:
	var out: Dictionary = base.duplicate()
	out.merge(more, true)
	return out


## A short low punch.
static func _thump(hz: float, db: float, decay: float = 0.13, at: float = 0.0) -> Dictionary:
	return {"wave": SINE, "frequency": hz * 2.4, "frequency_end": hz, "glide_curve": 0.35, "attack": 0.001,
			"decay": decay, "start": at, "db": db}


## Real glockenspiel notes: [[seconds, Hz, db], ...].
static func _bells(played: Array, db: float, ring: float = 0.9) -> Dictionary:
	return {"rec": ["glock"], "notes": played, "len": ring, "decay": ring * 1.2, "out": ring * 0.5, "db": db}


static func specs() -> Array[Dictionary]:
	var all: Array[Dictionary] = []
	all.append_array(_pick_up())
	all.append_array(_drop_in())
	all.append_array(_grinder())
	all.append_array(_coins_and_upgrades())
	all.append_array(_menus())
	all.append_array(_boat_and_you())
	all.append_array(_tools())
	all.append_array(_late_game())
	all.append_array(_sea())
	all.append_array(_chat())
	return all


# ----------------------------------------------------------------------------
# Picking things up
# ----------------------------------------------------------------------------

static func _pick_up() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		# The "pop" every grab makes: a finger popped out of a cheek. Only real
		# mouths in here: six pops plus one finger-on-the-lips "wop" bent two
		# ways. The cheek opens as the finger leaves, so each one slides up fast
		# ("bend"): that slide is what says "mouth". Every note of the combo has six
		# versions, and the notes stay where a real mouth can reach.
		{"id": &"plip", "ladder": GRAB_LADDER, "variants": 6, "volume_db": -2.0, "pitch_random": 0.35, "max_voices": 10, "min_gap": 0.012, "room": 0.05, "room_size": 0.2, "layers": [
			{"rec": ["212974@1.83", "234528@0.07", "212974@0.52", "212974@4.09", "212974@6.48", "234528@0.08", "212974@5.29", "212974@2.97"],
					"step": 1.0, "own": [900.0, 640.0, 745.0, 745.0, 850.0, 640.0, 745.0, 740.0],
					"bend": [[-9.0, 0.022], [-3.0, 0.03], [-7.0, 0.03], [-11.0, 0.018], [-8.0, 0.035], [-7.0, 0.05], [-5.0, 0.025], [-10.0, 0.028]],
					"len": 0.11, "decay": 0.12, "out": 0.05, "hp": 120.0, "db": 0.0},
			# The soft "puh" of the cheek itself, at its own pitch.
			{"rec": ["212974@1.83", "212974@0.52", "212974@4.09", "212974@5.29"], "len": 0.06, "decay": 0.07, "out": 0.03, "semi": -4.0, "hp": 90.0, "lp": 420.0, "db": -9.0},
		]},
		{"id": &"grab_swish", "takes": 3, "volume_db": -13.0, "pitch_random": 1.0, "min_gap": 0.05, "layers": [
			{"rec": ["ken_cloth2@0.09", "ken_cloth3@0.05", "ken_cloth1@0.07"], "len": 0.16, "hp": 300.0, "db": 0.0},
			{"rec": ["267950@0.05"], "len": 0.2, "in": 0.05, "semi": 3.0, "db": -4.0, "snap": false},
		]},
	]
	# The sound of the thing itself, in your hands.
	var stuff: Dictionary = {
		&"bottle": [
			# One clean clink of an empty bottle, set down on stone.
			{"rec": ["378868@0.00", "259671@8.04", "378853@0.06"], "len": 0.24, "decay": 0.4, "out": 0.14, "lp": 9000.0, "wobble": 2.0, "db": 0.0},
			{"rec": ["346701@0.14"], "len": 0.06, "lp": 7000.0, "wobble": 2.0, "db": -9.0},
		],
		&"can": [
			# A hollow tap, then thin metal crinkling in your fingers.
			{"rec": ["398984@0.01", "398982@0.00", "398988@0.00", "398983@0.00"], "len": 0.1, "db": -4.0, "wobble": 1.0},
			{"rec": ["275681@1.34", "275681@8.32", "275681@6.78", "275681@0.43", "275681@3.85"], "len": 0.2, "out": 0.1, "at": 0.015, "hp": 400.0, "lp": 9500.0, "db": 0.0},
			{"rec": ["337524@2.70", "337524@2.19", "337524@4.86", "337524@3.89"], "len": 0.22, "at": 0.05, "hp": 900.0, "out": 0.12, "db": -7.0},
		],
		&"bag": [
			# A grocery bag scrunched in one hand.
			{"rec": ["278122@20.33", "278121@21.93", "278122@6.08", "278122@1.57", "278122@10.40"], "len": 0.34, "in": 0.01, "out": 0.16, "hp": 220.0, "eq": [[4200.0, 5.0, 0.9]], "snap": false, "db": 0.0},
			{"rec": ["344552@9.40", "344555@4.00", "344552@10.30", "344555@5.20", "344552@11.10"], "len": 0.3, "in": 0.03, "out": 0.15, "at": 0.02, "hp": 1200.0, "lp": 11000.0, "snap": false, "db": -5.0},
		],
		&"box": [
			# Two hands on a cardboard box: pap, and a dry slide as it lifts.
			{"rec": ["215476@4.80", "215476@2.71", "215476@0.70", "215476@5.56", "215476@4.08"], "len": 0.15, "db": 0.0, "wobble": 0.8},
			{"rec": ["215476@3.52", "215476@4.08", "215476@3.19", "215476@2.71", "215476@4.80"], "len": 0.14, "at": 0.1, "db": -5.0, "wobble": 1.0},
			{"rec": ["422737@2.35", "334214@1.83", "422737@2.45", "334214@3.65", "422737@2.27"], "len": 0.18, "in": 0.03, "out": 0.12, "at": 0.03, "lp": 5500.0, "snap": false, "db": -9.0},
		],
		&"crate": [
			# A wooden box: hollow planks, knocked and lifted.
			{"rec": ["cc_wooded_box_open@0.16", "wm_wood_close_01", "wm_wood_close_02", "cc_wooded_box_open@0.16", "wm_wood_close_01"], "len": 0.28, "db": 0.0, "wobble": 1.5},
			{"rec": ["271375@6.12", "271375@5.58", "271375@3.76", "271375@6.49", "271375@7.56"], "len": 0.16, "at": 0.09, "db": -6.0, "wobble": 1.0},
			_thump(130.0, -7.0, 0.1),
		],
		&"tire": [
			# A rubber tire dropped on the ground: BUMM, and one small bounce.
			{"rec": ["267921@4.39", "267921@0.19", "267921@2.15"], "len": 0.42, "out": 0.2, "semi": -3.0, "lp": 2600.0, "wobble": 1.0, "db": 0.0},
			{"rec": ["267921@2.15", "267921@4.39", "267921@0.19"], "len": 0.3, "out": 0.15, "at": 0.19, "semi": -1.0, "lp": 2200.0, "wobble": 1.0, "db": -9.0},
			_thump(72.0, -4.0, 0.16),
		],
		&"barrel": [
			{"rec": ["340533@3.53", "340533@3.96", "340533@2.56", "340533@4.89", "340533@3.04"], "len": 0.34, "db": 0.0, "wobble": 1.0},
			_thump(75.0, -8.0, 0.14),
		],
		&"cart": [
			{"rec": ["rpg_chain_01", "rpg_chain_02", "rpg_chain_03"], "eq": [[9500.0, -10.0, 0.7]], "len": 0.32, "db": 0.0, "wobble": 1.0},
			{"rec": ["bfh_metal_falling_03", "bfh_metal_falling_04", "bfh_metal_falling_05"], "len": 0.2, "db": -3.0},
			{"rec": ["wm_metal_spring_02", "wm_metal_spring_01@0.03"], "len": 0.25, "at": 0.03, "db": -7.0},
		],
		&"fridge": [
			{"rec": ["387983@0.44", "411526@0.40", "32415@0.40"], "len": 0.3, "db": 0.0, "semi": -2.0},
			{"rec": ["wm_metal_sheet_03", "wm_metal_sheet_06", "wm_metal_sheet_02"], "len": 0.4, "at": 0.02, "db": -6.0, "semi": -4.0},
			_thump(65.0, -6.0, 0.2),
		],
		&"duck": [
			{"rec": ["201285@1.79", "201285@0.72", "201285@5.80", "201285@0.90"], "len": 0.22, "semi": -5.0, "db": 0.0},
			{"rec": ["rpg_item_gem_04@0.13", "rpg_item_gem_03", "rpg_item_gem_01"], "len": 0.3, "at": 0.05, "db": -8.0},
		],
	}
	for kind: StringName in stuff:
		out.append({"id": StringName("grab_" + kind), "takes": 5, "volume_db": -4.0, "pitch_random": 0.8, "max_voices": 4,
				"min_gap": 0.03, "crowd_db": 1.5, "room": 0.08, "room_size": 0.25, "layers": stuff[kind]})
	return out


# ----------------------------------------------------------------------------
# Dropping things in the hopper (and on the deck pile)
# ----------------------------------------------------------------------------

static func _drop_in() -> Array[Dictionary]:
	# A dull ring from the steel hopper sits under everything that lands in it.
	var hopper: Dictionary = {"rec": ["bfh_metal_hit_02", "bfh_metal_hit_04", "bfh_metal_hit_03@0.03", "bfh_metal_hit_06"], "len": 0.35,
			"semi": -7.0, "lp": 2500.0, "at": 0.005, "db": -8.0, "wobble": 1.0}
	var stuff: Dictionary = {
		&"bottle": [
			{"rec": ["378853@0.32", "378867@0.00", "378868@0.00"], "len": 0.3, "decay": 0.35, "lp": 8000.0, "semi": -2.0, "wobble": 1.5, "db": 0.0}, hopper],
		&"can": [
			{"rec": ["wm_metal_hit_01", "wm_metal_hit_04", "wm_metal_hit_05", "wm_metal_hit_03@0.02"], "len": 0.22, "hp": 400.0, "db": 0.0},
			{"rec": ["bfh_metal_falling_03", "bfh_metal_falling_05", "bfh_metal_falling_04"], "len": 0.25, "at": 0.05, "hp": 900.0, "db": -7.0}, hopper],
		&"bag": [
			{"rec": ["ken_dropLeather@0.05", "ken_handleSmallLeather@0.10", "ken_cloth2@0.09"], "len": 0.16, "db": 0.0},
			{"rec": ["391128@1.11", "391128@1.38", "391128@0.58"], "len": 0.15, "hp": 700.0, "db": -5.0}],
		&"box": [
			{"rec": ["215473@7.84", "215473@4.65", "215476@3.52", "215476@4.08"], "len": 0.2, "db": 0.0}, hopper],
		&"crate": [
			{"rec": ["wm_wood_falling_01", "wm_wood_falling_03@0.02", "wm_wood_falling_02@0.12", "bfh_wood_falling_02"], "len": 0.35, "db": 0.0},
			_thump(85.0, -7.0, 0.14), hopper],
		&"tire": [
			{"rec": ["88499@14.03", "88499@17.39", "88499@18.55"], "len": 0.22, "semi": -6.0, "lp": 2500.0, "db": 0.0},
			_thump(65.0, -5.0, 0.18), hopper],
		&"barrel": [
			{"rec": ["340496@3.43", "340496@7.52", "340496@6.55", "340496@2.90"], "len": 0.45, "db": 0.0},
			_thump(60.0, -6.0, 0.2)],
		&"cart": [
			{"rec": ["bfh_metal_falling_01@0.28", "wm_metal_falling_02@0.03", "bfh_metal_falling_02@0.02"], "len": 0.5, "db": 0.0},
			{"rec": ["rpg_chain_03", "rpg_chain_01"], "eq": [[9500.0, -10.0, 0.7]], "len": 0.35, "at": 0.04, "db": -5.0}, _thump(75.0, -8.0, 0.15)],
		&"fridge": [
			{"rec": ["wm_metal_slam_01@0.04", "bang_bang_07@0.02", "cc_metal_09@0.04"], "len": 0.5, "db": 0.0, "semi": -2.0},
			{"rec": ["wm_metal_sheet_06@0.02", "wm_metal_sheet_03"], "len": 0.45, "at": 0.03, "db": -6.0, "semi": -5.0}, _thump(50.0, -4.0, 0.3)],
		&"duck": [
			{"rec": ["201285@0.17", "201285@0.72", "201285@1.79"], "len": 0.2, "semi": -4.0, "db": 0.0},
			{"rec": ["kui_glass_004"], "len": 0.5, "at": 0.06, "db": -8.0}, hopper],
	}
	var out: Array[Dictionary] = []
	for kind: StringName in stuff:
		out.append(_with(DECK, {"id": StringName("drop_" + kind), "takes": 4, "volume_db": -5.0, "pitch_random": 1.0, "max_voices": 4,
				"min_gap": 0.025, "crowd_db": 2.0, "room": 0.15, "room_size": 0.35, "layers": stuff[kind]}))
	out.append({"id": &"pile_drop", "takes": 5, "volume_db": -11.0, "pitch_random": 2.0, "max_voices": 4, "min_gap": 0.03, "crowd_db": 2.0,
			"room": 0.06, "room_size": 0.2, "layers": [
		{"rec": ["ken_footstep05", "ken_footstep06", "ken_footstep09", "ken_footstep00@0.02", "ken_footstep02"], "len": 0.13, "db": 0.0, "semi": -2.0},
		{"rec": ["cas_dice-throw-2", "cas_die-throw-3@0.07", "cas_chip-lay-3@0.08"], "len": 0.09, "db": -5.0},
	]})
	out.append(_with(DECK, {"id": &"clunk", "takes": 3, "volume_db": -2.0, "pitch_random": 1.0, "min_gap": 0.04, "room": 0.2, "room_size": 0.5, "layers": [
		{"rec": ["340632@0.25", "cc_metal_08@0.02", "bang_bang_03@0.07"], "len": 0.55, "db": 0.0}, _thump(52.0, -4.0, 0.28)]}))
	out.append(_with(DECK, {"id": &"tok", "takes": 4, "volume_db": -9.0, "pitch_random": 2.0, "max_voices": 6, "min_gap": 0.02, "layers": [
		{"rec": ["wm_wood_hit_06", "wm_wood_misc_05", "wm_wood_hammer_02", "rpg_wood_02"], "len": 0.12, "db": 0.0}]}))
	return out


# ----------------------------------------------------------------------------
# The Recycler: crushing, and what each machine adds
# ----------------------------------------------------------------------------

static func _grinder() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# What the thing sounds like as it's crushed.
	var stuff: Dictionary = {
		&"bottle": [
			{"rec": ["274117@2.88", "274117@3.44", "274117@2.24", "274117@4.21"], "len": 0.3, "hp": 160.0, "eq": [[450.0, 4.0, 1.0]], "db": 0.0},
			{"rec": ["274117@0.66", "274117@4.21", "274117@3.44", "274117@2.24", "378295@0.56"], "scatter": 6, "from": 0.05, "to": 0.38, "fall": 9.0,
					"len": 0.06, "wobble": 4.0, "hp": 700.0, "db": -4.0},
			{"rec": ["crunch_crunch.4@0.12", "crunch_crunch.5@0.34", "crunch_crunch.2@0.41", "crunch_crunch.1@0.66"], "len": 0.28, "hp": 500.0, "db": -4.0},
			_thump(85.0, -6.0, 0.13)],
		&"can": [
			{"rec": ["275681@3.13", "275681@0.43", "275681@3.61", "275681@1.34", "275681@6.78"], "len": 0.3, "hp": 200.0, "db": 0.0},
			{"rec": ["322428@3.50", "188397@2.07", "188398@3.07", "405647@0.22", "322427@1.53"], "len": 0.22, "at": 0.07, "hp": 500.0, "db": -3.0},
			{"rec": ["340533@3.53", "340533@2.56"], "len": 0.2, "semi": 5.0, "db": -8.0},
			_thump(80.0, -6.0, 0.14)],
		&"bag": [
			{"rec": ["278122@1.57", "278122@18.59", "278122@20.33", "278122@7.85"], "len": 0.35, "hp": 150.0, "in": 0.01, "db": 0.0},
			{"rec": ["391128@1.26", "391128@1.11", "391128@1.52", "388572@4.55"], "scatter": 4, "from": 0.0, "to": 0.3, "fall": 6.0, "len": 0.12, "hp": 900.0, "db": -2.0},
			_thump(75.0, -8.0, 0.12)],
		&"box": [
			{"rec": ["234223@1.36", "234223@1.78", "234223@2.33", "234223@2.54"], "len": 0.28, "db": 0.0},
			{"rec": ["364738@4.22", "364738@5.92", "364738@5.52"], "len": 0.22, "at": 0.06, "hp": 600.0, "db": -4.0},
			{"rec": ["215476@0.70", "215476@5.56", "215473@9.40"], "len": 0.2, "db": -3.0},
			_thump(75.0, -7.0, 0.14)],
		&"crate": [
			{"rec": ["109359@1.04", "wm_wood_breaking_01@0.03", "109359@0.79", "wm_wood_breaking_02"], "len": 0.4, "db": 0.0},
			{"rec": ["144945@0.34", "164472@0.16", "144890@1.10", "bfh_wood_breaking_01", "378292@0.74", "378292@1.08"], "scatter": 5, "from": 0.03, "to": 0.36,
					"fall": 8.0, "len": 0.14, "wobble": 2.0, "db": -3.0},
			_thump(70.0, -5.0, 0.18)],
		&"tire": [
			{"rec": ["88499@14.03", "88499@18.55", "88499@17.39"], "len": 0.28, "semi": -8.0, "lp": 2800.0, "db": 0.0},
			{"rec": ["ws_slime_05", "ws_slime_04", "ws_slime_09@0.10"], "len": 0.32, "semi": -6.0, "at": 0.03, "db": -3.0},
			{"rec": ["cc_spring_04@0.03", "cc_spring_08"], "len": 0.35, "semi": -9.0, "at": 0.05, "db": -9.0},
			_thump(52.0, -4.0, 0.24)],
		&"barrel": [
			{"rec": ["188396@3.44", "188396@1.47", "188397@1.83"], "len": 0.4, "semi": -9.0, "db": 0.0},
			{"rec": ["cc_metal_08@0.02", "cc_metal_09@0.04", "cc_metal_07@0.03"], "len": 0.5, "db": -1.0},
			{"rec": ["340496@3.43", "340496@7.52", "340496@6.55"], "len": 0.4, "at": 0.02, "db": -4.0},
			_thump(50.0, -4.0, 0.28)],
		&"cart": [
			{"rec": ["bfh_metal_falling_02@0.02", "wm_metal_falling_01@0.74", "bfh_metal_falling_01@0.28"], "len": 0.5, "db": 0.0},
			{"rec": ["188398@1.95", "188396@1.47"], "len": 0.35, "semi": -4.0, "db": -2.0},
			{"rec": ["rpg_chain_01", "wm_metal_spring_01@0.03", "wm_metal_spring_02"], "eq": [[9500.0, -10.0, 0.7]], "scatter": 4, "from": 0.05, "to": 0.4, "fall": 8.0, "len": 0.2, "wobble": 3.0, "db": -5.0},
			_thump(58.0, -5.0, 0.24)],
		&"fridge": [
			{"rec": ["bang_bang_03@0.07", "bang_bang_10", "209772@0.26"], "len": 0.7, "db": 0.0},
			{"rec": ["188396@1.47", "188397@1.83", "275681@1.34"], "len": 0.5, "semi": -10.0, "at": 0.03, "db": -1.0},
			{"rec": ["bfh_glass_falling_02", "bfh_glass_falling_03@0.02", "bfh_glass_falling_01"], "len": 0.5, "at": 0.12, "db": -6.0},
			{"rec": ["wm_metal_sheet_06@0.02", "wm_metal_sheet_03"], "len": 0.5, "semi": -6.0, "at": 0.05, "db": -4.0},
			_thump(42.0, -3.0, 0.42)],
		&"duck": [
			{"rec": ["201285@5.80", "201285@1.79"], "len": 0.22, "semi": -7.0, "db": 0.0},
			{"rec": ["rpg_item_gem_01", "rpg_item_gem_02", "rpg_item_gem_03", "kui_glass_005"], "scatter": 9, "from": 0.06, "to": 0.6, "fall": 8.0, "len": 0.18,
					"wobble": 5.0, "db": -3.0},
			_thump(70.0, -8.0, 0.15)],
	}
	for kind: StringName in stuff:
		var big: bool = kind in [&"barrel", &"cart", &"fridge", &"crate", &"tire"]
		out.append(_with(DECK, {"id": StringName("crush_" + kind), "takes": 5, "volume_db": 1.0 if big else -1.0, "pitch_random": 1.0, "max_voices": 4,
				"min_gap": 0.045, "crowd_db": 2.0, "glue": 0.35, "room": 0.12, "room_size": 0.35, "layers": stuff[kind]}))
	# What the machine adds. Each Recycler you buy bites differently.
	out.append_array([
		# Rusty Compactor: a tired old press. Ker-CHUNK.
		_with(DECK, {"id": &"bite_rusty", "takes": 4, "volume_db": -6.0, "pitch_random": 0.8, "max_voices": 3, "min_gap": 0.08, "crowd_db": 2.5, "room": 0.15, "layers": [
			{"rec": ["386202@1.46", "386202@3.13", "386204@0.04"], "len": 0.05, "semi": -5.0, "db": -8.0},
			{"rec": ["wm_metal_close_01@0.05", "cc_metal_07@0.03", "wm_metal_slam_01@0.04", "340632@0.25"], "len": 0.3, "at": 0.03, "semi": -4.0, "lp": 3000.0, "db": 0.0},
			{"rec": ["ken_creak1@0.16", "ken_creak2@0.54"], "len": 0.16, "at": 0.12, "semi": -5.0, "db": -10.0},
			_thump(58.0, -5.0, 0.18, 0.03)]}),
		# Shredder: steel teeth, brrrrt.
		_with(DECK, {"id": &"bite_shredder", "takes": 4, "volume_db": -5.0, "pitch_random": 1.0, "max_voices": 3, "min_gap": 0.07, "crowd_db": 2.5, "glue": 0.4, "room": 0.1, "layers": [
			{"rec": ["386209@0.00", "386209@0.10", "386208@4.55", "386208@0.28"], "scatter": 9, "from": 0.0, "to": 0.26, "fall": 6.0, "len": 0.05, "semi": -4.0, "wobble": 1.0, "db": 0.0},
			{"rec": ["386135@0.40", "386136@0.60", "386135@1.30", "386136@1.70"], "len": 0.3, "in": 0.01, "semi": -7.0, "lp": 5000.0, "snap": false, "db": -3.0, "trem": [31.0, 0.7]},
			_thump(66.0, -6.0, 0.2)]}),
		# Steam Recycler: a piston and a puff.
		_with(DECK, {"id": &"bite_steam", "takes": 4, "volume_db": -5.0, "pitch_random": 0.8, "max_voices": 3, "min_gap": 0.08, "crowd_db": 2.5, "room": 0.18, "layers": [
			{"rec": ["cc_metal_10@0.02", "cc_metal_07@0.03", "cc_metal_04"], "len": 0.25, "semi": -3.0, "db": -2.0},
			{"rec": ["v2_air_03", "v2_air_02@0.01", "v2_air_01"], "len": 0.34, "at": 0.05, "out": 0.25, "hp": 900.0, "db": 0.0, "wobble": 1.0},
			_thump(55.0, -4.0, 0.2)]}),
		# Plasma Recycler: wub-wub! A fat bass opening and shutting like a mouth.
		# Always the same low note and the same beat (it is not a tune), strong at
		# the bottom and soft at the top: only how far it opens changes.
		_with(DECK, {"id": &"bite_plasma", "takes": 5, "volume_db": -3.0, "pitch_random": 0.0, "max_voices": 1, "min_gap": 0.34, "room": 0.1, "room_size": 0.4, "layers": [
			{"wub": [[D2, 2.0, 0.44, 680.0], [D2, 2.0, 0.44, 580.0], [D2, 2.0, 0.44, 760.0], [D2, 2.0, 0.44, 620.0], [D2, 2.0, 0.44, 720.0]], "shut": 75.0, "sub": 0.6, "db": 0.0}]}),
		# ...and at rest it wubs slowly to itself.
		_with(DECK, {"id": &"hum_plasma", "loop": true, "len": 4.8, "volume_db": -17.0, "max_voices": 1, "near_distance": 3.0, "far_distance": 40.0, "layers": [
			{"wub": [[D2, 8.0, 4.8, 380.0]], "shut": 75.0, "sub": 0.6, "db": 0.0}]}),
		# Black Hole: a backwards breath, then a deep gulp.
		_with(DECK, {"id": &"swallow", "takes": 3, "volume_db": -3.0, "pitch_random": 1.0, "max_voices": 2, "min_gap": 0.22, "crowd_db": 2.0, "room": 0.3, "room_size": 0.9, "layers": [
			{"rec": ["rpg_spell_fire_03", "v2_air_01", "60002@0.03"], "len": 0.3, "rev": true, "in": 0.24, "out": 0.02, "semi": -3.0, "db": -3.0, "snap": false},
			{"wave": SINE, "frequency": 330.0, "frequency_end": 36.0, "glide_curve": 0.5, "start": 0.26, "attack": 0.004, "decay": 0.5, "db": 1.0},
			{"rec": ["162892@3.81", "ws_bubble_01", "ws_bubble_03@0.05"], "len": 0.4, "at": 0.28, "semi": -10.0, "db": -4.0}]}),
		_with(DECK, {"id": &"steam_whistle", "takes": 2, "volume_db": -7.0, "max_voices": 1, "min_gap": 6.0, "far_distance": 70.0, "room": 0.25, "room_size": 0.9, "layers": [
			{"rec": ["71778@0.40", "71778@1.20"], "len": 0.9, "in": 0.03, "out": 0.4, "snap": false, "db": 0.0}]}),
		# The machines at rest (loops; the game speeds them up when they bite).
		_with(DECK, {"id": &"hum_rusty", "loop": true, "len": 4.0, "hp": 70.0, "volume_db": -20.0, "max_voices": 1, "far_distance": 35.0, "layers": [
			{"rec": ["55053@0.10"], "tile": 1.9, "semi": -2.0, "lp": 1800.0, "db": 0.0},
			{"rec": ["loop_machine_08@0.2"], "tile": 4.0, "semi": -3.0, "lp": 2500.0, "db": -7.0}]}),
		_with(DECK, {"id": &"hum_shredder", "loop": true, "len": 3.6, "hp": 70.0, "volume_db": -20.0, "max_voices": 1, "layers": [
			{"rec": ["386132@0.6"], "tile": 1.9, "semi": -9.0, "lp": 2600.0, "db": 0.0},
			{"rec": ["340656@0.05"], "tile": 1.1, "semi": -5.0, "lp": 1800.0, "db": -5.0}]}),
		_with(DECK, {"id": &"hum_steam", "loop": true, "len": 6.0, "hp": 70.0, "volume_db": -19.0, "max_voices": 1, "layers": [
			{"rec": ["loop_pump_01@0.02"], "tile": 3.0, "semi": -3.0, "lp": 4500.0, "db": 0.0},
			{"rec": ["118202@2.50"], "tile": 1.0, "hp": 1500.0, "db": -11.0}]}),
	])
	return out


# ----------------------------------------------------------------------------
# Coins and upgrades: the payoff
# ----------------------------------------------------------------------------

static func _coins_and_upgrades() -> Array[Dictionary]:
	return [
		# One coin landing on the others: real clinks only, no bell and no tuned
		# notes (YanisYoplin: "randomized instead, not melody based"). Every take is
		# another coin at another pitch, and the game picks them at random.
		{"id": &"coin", "takes": 14, "volume_db": -6.0, "pitch_random": 4.0, "max_voices": 8, "min_gap": 0.03, "crowd_db": 1.0, "room": 0.1, "room_size": 0.3, "lp": 6800.0, "layers": [
			{"rec": ["sn_coin.2@0.13", "sn_coin.7@0.11", "sn_coin.9@0.09", "sn_coin.1@0.09", "sn_coin.8@0.12", "sn_coin.3@0.10", "sn_coin.11@0.25", "sn_coin.5@0.14", "sn_coin.6@0.12"],
					"len": 0.2, "decay": 0.26, "hp": 500.0, "lp": 6500.0, "semi": -5.0, "wobble": 4.0, "db": 0.0},
			# ...and it bounces once or twice against its neighbours.
			{"rec": ["sn_coin.8@0.12", "sn_coin.5@0.14", "sn_coin.1@0.09", "sn_coin.6@0.12", "sn_coin.2@0.13", "sn_coin.9@0.09", "sn_coin.3@0.10"],
					"scatter": 2, "from": 0.04, "to": 0.14, "fall": 5.0, "len": 0.12, "hp": 700.0, "semi": -4.0, "wobble": 5.0, "db": -5.0},
			# The weight of it: a poker chip set down.
			{"rec": ["cas_chip-lay-1", "cas_chip-lay-2", "cas_chip-lay-3@0.08"], "len": 0.09, "semi": -6.0, "wobble": 2.0, "lp": 3000.0, "db": -5.0}]},
		# What the Black Hole pays with instead: a handful of coins tumbling
		# somewhere deep down, far away. (No bell here either.)
		{"id": &"void_pay", "takes": 6, "volume_db": -13.0, "pitch_random": 3.0, "max_voices": 2, "min_gap": 1.1, "crowd_db": 1.5, "room": 0.45, "room_size": 1.4, "layers": [
			{"rec": ["418860@11.15", "211447@1.42", "rpg_item_coins_04@0.05", "190945@3.91"], "len": 0.8, "out": 0.5, "semi": -9.0, "wobble": 3.0, "hp": 200.0, "lp": 2200.0, "db": 0.0},
			{"rec": ["v2_air_02@0.01", "v2_air_01", "v2_air_03"], "len": 0.3, "rev": true, "in": 0.24, "out": 0.02, "semi": -5.0, "lp": 1800.0, "snap": false, "db": -7.0}]},
		# A handful of coins pouring out (big payouts).
		{"id": &"coin_pour", "takes": 4, "volume_db": -6.0, "pitch_random": 1.0, "max_voices": 2, "min_gap": 0.9, "crowd_db": 2.0, "room": 0.12, "layers": [
			{"rec": ["418860@11.15", "211447@1.42", "rpg_item_coins_04@0.05", "190945@3.91"], "len": 0.7, "out": 0.35, "hp": 600.0, "db": 0.0},
			{"rec": ["sn_coin.1@0.09", "sn_coin.3@0.10", "sn_coin.6@0.12", "sn_coin.8@0.12", "sn_coin.9@0.09", "rpg_item_coins_01", "400115@0.19"], "scatter": 14,
					"from": 0.0, "to": 0.7, "fall": 10.0, "bunch": 1.4, "len": 0.16, "wobble": 2.0, "db": -3.0}]},
		# Cha-CHING: a crank, a drawer, a bell, and coins.
		{"id": &"ka_ching", "takes": 3, "volume_db": -4.0, "max_voices": 2, "min_gap": 0.08, "room": 0.12, "layers": [
			{"rec": ["396467@0.03", "396467@0.39"], "len": 0.13, "db": -7.0, "snap": false},
			{"rec": ["cc_microwave_door_close@0.32", "153364@0.37", "wm_metal_close_01@0.05"], "len": 0.18, "at": 0.05, "db": -5.0},
			{"rec": ["96521@0.12"], "len": 0.9, "decay": 1.0, "at": 0.09, "db": 0.0},
			{"rec": ["204466@0.24"], "len": 0.7, "decay": 0.9, "at": 0.09, "semi": 2.0, "db": -5.0},
			{"rec": ["sn_coin.1@0.09", "sn_coin.3@0.10", "sn_coin.6@0.12", "sn_coin.8@0.12", "rpg_item_coins_01", "rpg_item_coins_02"], "scatter": 8,
					"from": 0.13, "to": 0.5, "fall": 9.0, "len": 0.15, "wobble": 2.0, "db": -4.0}]},
		# Buying an upgrade: pip-POP! Two mouth pops, a cork, and a tap of the
		# hammer. The game adds bells that climb with the level.
		{"id": &"upgrade_hit", "takes": 4, "volume_db": 0.0, "pitch_random": 0.4, "max_voices": 3, "min_gap": 0.05, "room": 0.1, "room_size": 0.35, "layers": [
			{"rec": ["212974@1.83", "212974@4.09", "212974@0.52", "212974@5.29"], "tune": D5, "tune_lo": 350.0, "tune_hi": 1000.0, "len": 0.1, "decay": 0.12, "db": -5.0},
			{"rec": ["234528@0.07"], "tune": G5, "own": [560.0], "len": 0.14, "decay": 0.18, "at": 0.085, "db": 0.0},
			{"rec": ["434143@0.68", "434143@3.46", "434143@2.09", "434143@5.43"], "len": 0.22, "decay": 0.25, "at": 0.085, "db": -1.0},
			{"rec": ["386108@0.00", "386105@0.00", "386111@0.00", "386102@0.00"], "len": 0.4, "decay": 0.4, "at": 0.085, "lp": 6000.0, "db": -9.0},
			_thump(58.0, -4.0, 0.2, 0.085)]},
		# One bell note of the shop's little tunes (one take per note).
		{"id": &"chime", "ladder": CHIME_LADDER, "volume_db": -5.0, "max_voices": 14, "min_gap": 0.0, "room": 0.22, "room_size": 0.7, "layers": [
			{"rec": ["glock"], "step": 1.0, "len": 1.1, "decay": 1.1, "out": 0.5, "db": 0.0},
			{"wave": SINE, "step": 0.5, "attack": 0.002, "decay": 0.35, "db": -8.0},
			{"rec": ["kui_pluck_002", "kui_pluck_001"], "step": 1.0, "tune_lo": 300.0, "tune_hi": 3000.0, "len": 0.1, "db": -12.0}]},
		# The last level of an upgrade: MAXED.
		{"id": &"upgrade_max", "takes": 1, "volume_db": 0.0, "max_voices": 1, "min_gap": 0.3, "room": 0.3, "room_size": 1.1, "layers": [
			{"rec": ["386105@0.00"], "len": 1.2, "decay": 1.4, "db": -2.0},
			{"rec": ["386108@0.00"], "len": 0.9, "decay": 1.0, "at": 0.16, "semi": 3.0, "db": -3.0},
			{"rec": ["cc_gong_01@0.01"], "len": 1.3, "decay": 1.8, "at": 0.16, "db": -5.0},
			_bells([[0.16, G5, 0.0], [0.24, B5, 0.0], [0.32, D6, 0.0], [0.40, G6, 0.0], [0.48, B6, 0.0], [0.56, D7, 0.0], [0.66, G7, 1.0], [0.66, G6, 0.0], [0.66, B6, -1.0]], -2.0, 1.3),
			{"rec": ["182571@1.60"], "len": 1.6, "in": 0.35, "out": 0.9, "at": 0.2, "hp": 300.0, "snap": false, "db": -9.0},
			{"rec": ["rpg_item_gem_01", "rpg_item_gem_02", "rpg_item_gem_03", "kui_glass_004"], "scatter": 14, "from": 0.6, "to": 1.6, "fall": 10.0, "len": 0.2, "wobble": 6.0, "db": -9.0},
			_thump(48.0, -4.0, 0.35), _thump(55.0, -4.0, 0.3, 0.16)]},
		# A brand-new tool: whoosh, ta-ta-ta... TA-DAAA! A real brass band and a
		# kettle drum land together on a big clang, then sparkles and a cheer.
		{"id": &"new_tool", "takes": 1, "volume_db": 2.5, "max_voices": 1, "min_gap": 0.3, "room": 0.25, "room_size": 1.0, "layers": [
			{"rec": ["ken_metalLatch@0.04"], "len": 0.12, "db": -5.0},
			{"rec": ["60028@0.06"], "len": 0.4, "in": 0.12, "out": 0.12, "at": 0.12, "snap": false, "db": -8.0},
			{"rec": ["374126@0.0", "374078@0.0", "374078@0.0"], "notes": [[0.05, G4, -3.0], [0.17, B4, -2.0], [0.29, D5, -1.0]], "tune_lo": 330.0, "tune_hi": 700.0, "len": 0.13, "out": 0.05, "db": 0.0},
			{"rec": ["373936@0.0"], "notes": [[0.05, G2, -8.0], [0.17, G2, -7.0], [0.29, G2, -6.0]], "tune_lo": 80.0, "tune_hi": 260.0, "len": 0.2, "out": 0.1, "db": 0.0},
			# TA-DAAA (at 0.45)
			{"rec": ["374159@0.02"], "notes": [[0.45, D5, 0.0]], "tune_lo": 450.0, "tune_hi": 750.0, "len": 1.15, "out": 0.6, "db": 0.0},
			{"rec": ["374155@0.02"], "notes": [[0.45, G5, 0.0]], "tune_lo": 700.0, "tune_hi": 1100.0, "len": 1.2, "out": 0.6, "db": 0.0},
			{"rec": ["374159@0.02"], "notes": [[0.45, B4, 0.0]], "tune_lo": 450.0, "tune_hi": 750.0, "len": 1.15, "out": 0.6, "db": -1.0},
			{"rec": ["374043@0.05"], "notes": [[0.45, G3, 0.0]], "tune_lo": 150.0, "tune_hi": 260.0, "len": 1.2, "out": 0.6, "snap": false, "db": -1.0},
			{"rec": ["373936@0.0"], "notes": [[0.45, G2, 0.0]], "tune_lo": 80.0, "tune_hi": 260.0, "len": 1.2, "out": 0.6, "db": 1.0},
			{"rec": ["wm_metal_slam_01@0.04"], "len": 0.4, "at": 0.45, "db": -2.0},
			{"rec": ["386102@0.00"], "len": 0.9, "decay": 1.0, "at": 0.45, "db": -6.0},
			{"rec": ["434143@0.68"], "len": 0.2, "at": 0.45, "db": -3.0},
			_bells([[0.62, G5, 0.0], [0.70, B5, 0.0], [0.78, D6, 0.0], [0.86, G6, 0.0], [0.94, B6, 0.0], [1.02, D7, 0.0]], -4.0, 1.0),
			{"rec": ["182571@1.60"], "len": 1.3, "in": 0.25, "out": 0.8, "at": 0.55, "hp": 300.0, "snap": false, "db": -9.0},
			_thump(45.0, -1.0, 0.4, 0.45)]},
		# A new Recycler: a huge machine drops onto the deck and powers up.
		{"id": &"new_recycler", "takes": 1, "volume_db": 1.0, "max_voices": 1, "min_gap": 0.5, "room": 0.3, "room_size": 1.2, "layers": [
			{"rec": ["340632@0.25"], "len": 1.0, "db": 0.0},
			{"rec": ["bang_bang_03@0.07"], "len": 0.9, "db": 0.0},
			{"rec": ["171510@11.55", "171510@12.28", "171510@14.01", "171510@15.02"], "scatter": 14, "from": 0.45, "to": 1.25, "fall": -4.0, "bunch": 0.7, "len": 0.09, "db": -5.0},
			{"rec": ["426817@0.29"], "len": 0.9, "at": 0.5, "in": 0.05, "out": 0.4, "db": -8.0, "snap": false},
			{"wave": SAW, "frequency": 49.0, "frequency_end": 196.0, "glide_curve": 1.6, "filter": LP, "cutoff": 300.0, "cutoff_end": 1800.0, "start": 0.45, "attack": 0.1, "hold": 0.7, "decay": 0.5, "db": -7.0},
			{"rec": ["386108@0.00"], "len": 1.0, "decay": 1.2, "at": 1.32, "db": -3.0},
			_bells([[1.32, G5, 0.0], [1.32, D6, 0.0], [1.32, G6, 0.0], [1.42, B6, 0.0], [1.52, D7, 0.0]], 0.0, 1.3),
			_thump(40.0, -2.0, 0.5), _thump(49.0, -4.0, 0.35, 1.32)]},
		{"id": &"cant_afford", "takes": 2, "volume_db": -7.0, "max_voices": 1, "min_gap": 0.25, "layers": [
			# Two dull knocks on an empty chest, and one lonely coin.
			{"rec": ["wm_wood_hit_03", "wm_wood_hit_05@0.05"], "len": 0.18, "semi": -5.0, "db": 0.0},
			{"rec": ["wm_wood_hit_05@0.05", "wm_wood_hit_03"], "len": 0.22, "semi": -8.0, "at": 0.13, "db": 0.0},
			{"rec": ["rpg_item_coins_01"], "len": 0.12, "at": 0.15, "semi": -4.0, "db": -12.0}]},
		{"id": &"combo_up", "ladder": [G5, A5, B5, D6, E6, G6, A6, B6], "volume_db": -6.0, "max_voices": 3, "min_gap": 0.1, "room": 0.2, "room_size": 0.6, "layers": [
			{"rec": ["glock"], "step": 1.0, "len": 0.5, "decay": 0.5, "db": -2.0},
			{"rec": ["glock"], "step": 1.5, "at": 0.06, "len": 0.8, "decay": 0.8, "db": 0.0},
			{"rec": ["204636"], "step": 1.0, "tune_lo": 700.0, "len": 0.25, "db": -5.0},
			{"rec": ["267950@0.05"], "len": 0.25, "in": 0.1, "semi": 4.0, "snap": false, "db": -10.0}]},
		{"id": &"crit", "takes": 3, "volume_db": 0.0, "max_voices": 2, "min_gap": 0.1, "room": 0.2, "layers": [
			{"rec": ["rpg_blade_01", "rpg_blade_02", "rpg_blade_03"], "len": 0.25, "db": -3.0},
			{"rec": ["386113@0.00", "386114@0.00", "386123@0.00"], "len": 0.5, "decay": 0.5, "at": 0.03, "db": -2.0},
			_bells([[0.03, D7, 0.0], [0.09, G7, 0.0]], -2.0, 0.6), _thump(55.0, -3.0, 0.25, 0.03)]},
		{"id": &"duck_squeak", "takes": 4, "volume_db": -2.0, "pitch_random": 0.5, "max_voices": 2, "min_gap": 0.2, "layers": [
			{"rec": ["201285@1.79", "201285@0.72", "201285@5.80", "201285@0.90"], "len": 0.24, "semi": -5.0, "db": 0.0},
			{"rec": ["201285@0.17", "201285@0.90", "201285@0.72", "201285@1.79"], "len": 0.24, "at": 0.2, "semi": -3.0, "db": 0.0}]},
		{"id": &"jackpot", "takes": 1, "volume_db": 1.0, "max_voices": 1, "min_gap": 0.5, "room": 0.3, "room_size": 1.1, "layers": [
			{"rec": ["201285@1.79"], "len": 0.24, "semi": -5.0, "db": -1.0}, {"rec": ["201285@0.72"], "len": 0.24, "at": 0.18, "semi": -2.0, "db": -1.0},
			_bells([[0.36, G5, 0.0], [0.44, B5, 0.0], [0.52, D6, 0.0], [0.60, G6, 0.0], [0.68, B6, 0.0], [0.76, D7, 0.0], [0.88, G7, 0.0], [0.88, D7, 0.0], [0.88, B6, 0.0]], 0.0, 1.4),
			{"rec": ["190945@1.68"], "len": 1.5, "at": 0.8, "in": 0.1, "out": 0.6, "hp": 700.0, "db": -5.0, "snap": false},
			{"rec": ["sn_coin.1@0.09", "sn_coin.3@0.10", "sn_coin.6@0.12", "sn_coin.8@0.12", "rpg_item_coins_01"], "scatter": 22, "from": 0.4, "to": 2.0, "fall": 8.0, "len": 0.16, "wobble": 3.0, "db": -5.0},
			{"rec": ["182571@1.60"], "len": 2.2, "in": 0.4, "out": 1.2, "at": 0.5, "hp": 300.0, "snap": false, "db": -8.0},
			_thump(50.0, -4.0, 0.35, 0.88)]},
		{"id": &"eco_point", "takes": 3, "volume_db": -5.0, "min_gap": 0.15, "room": 0.2, "room_size": 0.7, "layers": [
			{"rec": ["353685@6.18", "353685@2.02", "353685@4.98"], "tune": A5, "tune_lo": 600.0, "tune_hi": 2500.0, "len": 0.25, "db": -2.0},
			_bells([[0.05, A6, 0.0], [0.12, E7, 0.0]], 0.0, 0.8),
			{"rec": ["382654@15.80", "382654@16.31", "211246@0.45"], "len": 0.25, "hp": 1500.0, "in": 0.03, "snap": false, "db": -12.0}]},
		# A stop on the Sea Chart: ink hits parchment, then a run up the bells.
		{"id": &"ink_splat", "takes": 2, "volume_db": -1.0, "min_gap": 0.1, "room": 0.2, "room_size": 0.7, "layers": [
			{"rec": ["ws_slime_01", "ws_slime_13"], "len": 0.25, "semi": 2.0, "db": -1.0},
			{"rec": ["ken_bookPlace1@0.02", "ken_bookPlace3@0.01"], "len": 0.16, "db": -3.0},
			_bells([[0.12, G5, 0.0], [0.18, B5, 0.0], [0.24, D6, 0.0], [0.30, G6, 0.0], [0.38, D7, 1.0]], -1.0, 0.9), _thump(70.0, -6.0, 0.16)]},
		{"id": &"banner_slam", "takes": 2, "volume_db": 0.5, "max_voices": 1, "min_gap": 0.3, "room": 0.3, "room_size": 1.0, "layers": [
			{"rec": ["wm_wood_slam_02", "wm_wood_slam_03"], "len": 0.4, "semi": -3.0, "db": 0.0}, {"rec": ["332661@0.02", "332668@0.04"], "len": 0.3, "db": 1.0},
			{"rec": ["ken_clothBelt@0.52", "78966@4.58"], "len": 0.25, "at": 0.02, "db": -8.0}, _thump(45.0, -4.0, 0.35)]},
		{"id": &"confetti_pop", "takes": 3, "volume_db": -4.0, "pitch_random": 1.0, "max_voices": 2, "min_gap": 0.1, "room": 0.15, "layers": [
			{"rec": ["324530@0.46", "324532@0.36", "324535@0.41"], "len": 0.12, "db": 0.0},
			{"rec": ["391128@1.26", "388572@4.13", "388572@1.66", "378284@5.94"], "scatter": 12, "from": 0.05, "to": 0.7, "fall": 12.0, "len": 0.08, "hp": 2500.0, "wobble": 4.0, "db": -8.0}]},
		{"id": &"perk_whoosh", "takes": 3, "volume_db": -6.0, "pitch_random": 1.0, "max_voices": 2, "min_gap": 0.2, "positional": true, "near_distance": 8.0, "far_distance": 70.0, "layers": [
			{"rec": ["60002@0.03", "60028@0.06", "60011@0.02"], "len": 0.35, "in": 0.03, "out": 0.2, "snap": false, "db": 0.0},
			{"rec": ["267950@0.05"], "len": 0.35, "in": 0.1, "snap": false, "db": -5.0}]},
	]


# ----------------------------------------------------------------------------
# Menus: wood, brass and paper
# ----------------------------------------------------------------------------

static func _menus() -> Array[Dictionary]:
	return [
		{"id": &"ui_click", "takes": 4, "volume_db": -11.0, "pitch_random": 0.6, "min_gap": 0.03, "layers": [
			{"rec": ["wm_wood_hit_06", "rpg_wood_02", "wm_wood_misc_05", "wm_wood_hammer_02"], "len": 0.07, "semi": 5.0, "db": 0.0},
			{"rec": ["cc_switch_01@0.02", "cc_switch_02@0.03", "v2_switch_01", "v2_switch_02"], "len": 0.05, "hp": 1200.0, "db": -3.0}]},
		{"id": &"ui_hover", "takes": 2, "volume_db": -24.0, "pitch_random": 1.0, "min_gap": 0.05, "layers": [
			{"rec": ["kui_tick_001", "kui_tick_002"], "len": 0.03, "semi": -3.0, "db": 0.0}]},
		{"id": &"ui_open", "takes": 2, "volume_db": -9.0, "min_gap": 0.2, "layers": [
			{"rec": ["ken_bookOpen", "ken_bookFlip2@0.03"], "len": 0.2, "db": 0.0}, {"rec": ["211246@0.45", "382654@15.80"], "len": 0.35, "in": 0.03, "out": 0.2, "snap": false, "db": -4.0},
			_bells([[0.06, G6, 0.0], [0.13, D7, 0.0]], -7.0, 0.5)]},
		{"id": &"ui_close", "takes": 2, "volume_db": -10.0, "min_gap": 0.2, "layers": [
			{"rec": ["ken_bookClose@0.07", "ken_bookPlace2@0.03"], "len": 0.2, "db": 0.0}, {"rec": ["ken_bookFlip3@0.03", "ken_bookFlip2@0.03"], "len": 0.18, "db": -5.0}]},
		{"id": &"page_turn", "takes": 3, "volume_db": -13.0, "pitch_random": 1.0, "min_gap": 0.06, "layers": [
			{"rec": ["ken_bookFlip2@0.03", "ken_bookFlip3@0.03", "ken_bookFlip1@0.59"], "len": 0.22, "db": 0.0}]},
		{"id": &"chart_open", "takes": 2, "volume_db": -6.0, "min_gap": 0.3, "room": 0.1, "layers": [
			{"rec": ["382654@15.80", "382654@16.31"], "len": 0.5, "in": 0.03, "out": 0.25, "snap": false, "db": 0.0},
			{"rec": ["ken_bookPlace1@0.02", "ken_bookPlace3@0.01"], "len": 0.2, "at": 0.38, "db": -3.0}, _bells([[0.4, D6, 0.0], [0.4, G6, 0.0]], -9.0, 0.8)]},
		{"id": &"toast", "takes": 1, "volume_db": -10.0, "min_gap": 0.3, "room": 0.15, "layers": [_bells([[0.0, E6, 0.0], [0.08, A6, 0.0]], 0.0, 0.6),
			{"rec": ["rpg_wood_02"], "len": 0.06, "db": -8.0}]},
		{"id": &"hold_full", "takes": 1, "volume_db": -9.0, "max_voices": 1, "min_gap": 0.4, "layers": [
			{"rec": ["cc_wooded_box_open@0.16"], "len": 0.12, "semi": 0.0, "db": 0.0}, {"rec": ["wm_wood_hit_05@0.05"], "len": 0.14, "at": 0.1, "semi": -5.0, "db": 0.0}]},
		{"id": &"too_far", "takes": 2, "volume_db": -8.0, "max_voices": 1, "min_gap": 0.3, "layers": [
			{"rec": ["cc_spring_05@0.02", "cc_spring_02@0.05"], "len": 0.45, "out": 0.25, "db": 0.0}]},
	]


# ----------------------------------------------------------------------------
# The boat and you
# ----------------------------------------------------------------------------

static func _boat_and_you() -> Array[Dictionary]:
	return [
		{"id": &"bump", "takes": 3, "volume_db": 0.0, "pitch_random": 1.0, "max_voices": 2, "min_gap": 0.15, "room": 0.15, "room_size": 0.5, "layers": [
			{"rec": ["wm_wood_slam_01@0.02", "wm_wood_slam_02", "wm_wood_slam_04@0.06"], "len": 0.35, "semi": -5.0, "db": 0.0},
			{"rec": ["340496@2.90", "340533@3.96", "340533@4.89"], "len": 0.3, "at": 0.02, "db": -8.0}, {"rec": ["332667@0.15", "332661@0.02", "332668@0.04"], "len": 0.22, "db": 0.0}]},
		{"id": &"creak", "takes": 4, "volume_db": -16.0, "pitch_random": 1.5, "max_voices": 2, "min_gap": 1.0, "positional": true, "near_distance": 4.0, "far_distance": 30.0, "layers": [
			{"rec": ["273466@4.07", "273466@3.82", "273466@3.31", "216881@0.46"], "len": 0.4, "in": 0.02, "out": 0.15, "semi": -3.0, "db": 0.0}]},
		{"id": &"sail_flap", "takes": 3, "volume_db": -13.0, "pitch_random": 1.5, "max_voices": 2, "min_gap": 0.3, "layers": [
			{"rec": ["78966@4.58", "78966@1.83", "78966@4.72"], "len": 0.25, "db": 0.0}, {"rec": ["ken_cloth4@0.03", "ken_cloth1@0.07", "ken_cloth3@0.05"], "len": 0.25, "semi": -5.0, "db": -3.0}]},
		{"id": &"footstep", "takes": 8, "volume_db": -12.0, "pitch_random": 0.8, "max_voices": 3, "min_gap": 0.12, "room": 0.05, "room_size": 0.2, "layers": [
			# Soft shoes on hollow planks: heel, a low knock from under the deck.
			{"rec": STEPS, "len": 0.17, "out": 0.09, "semi": -2.0, "lp": 5500.0, "db": 0.0},
			{"rec": ["wm_wood_hit_05@0.05", "wm_wood_hit_03", "wm_wood_hit_05@0.05"], "len": 0.12, "at": 0.006, "semi": -8.0, "lp": 1200.0, "wobble": 1.5, "db": -7.0},
			_thump(88.0, -6.0, 0.08)]},
		{"id": &"jump", "takes": 2, "volume_db": -13.0, "min_gap": 0.2, "layers": [
			{"rec": ["168258@2.06", "168258@0.84"], "len": 0.12, "db": 0.0}, {"rec": ["ken_cloth2@0.09", "ken_cloth1@0.07"], "len": 0.22, "at": 0.03, "db": -3.0}]},
		{"id": &"land", "takes": 3, "volume_db": -7.0, "pitch_random": 1.0, "min_gap": 0.2, "layers": [
			{"rec": STEPS, "len": 0.2, "semi": -4.0, "lp": 5000.0, "db": 0.0}, {"rec": ["273397@15.44", "273400@3.34", "273400@1.76"], "len": 0.2, "at": 0.04, "semi": -3.0, "db": -3.0}, _thump(70.0, -4.0, 0.14)]},
		{"id": &"overboard", "takes": 1, "volume_db": 1.0, "max_voices": 1, "min_gap": 1.0, "layers": [
			{"rec": ["316574@0.00"], "len": 1.5, "out": 0.8, "semi": -3.0, "snap": false, "db": 0.0}, {"rec": ["376799@19.60"], "len": 1.8, "in": 0.02, "out": 1.2, "semi": -2.0, "snap": false, "db": -2.0},
			{"rec": ["332658@14.36", "332658@14.48", "420869@9.66", "332658@4.07"], "scatter": 12, "from": 0.3, "to": 1.5, "fall": 8.0, "len": 0.2, "semi": -4.0, "wobble": 3.0, "db": -5.0}, _thump(45.0, -5.0, 0.35)]},
		{"id": &"tiller", "takes": 2, "volume_db": -11.0, "min_gap": 0.2, "layers": [
			{"rec": ["wm_wood_close_01", "wm_wood_close_02"], "len": 0.2, "db": 0.0}, {"rec": ["wm_wood_squeak_01@0.17", "ken_creak3@0.07"], "len": 0.18, "at": 0.06, "db": -7.0}]},
		{"id": &"boat_horn", "takes": 1, "volume_db": 1.0, "max_voices": 1, "min_gap": 1.0, "positional": true, "near_distance": 30.0, "far_distance": 250.0, "room": 0.15, "room_size": 1.4, "layers": [
			{"rec": ["420716@1.00"], "len": 1.9, "in": 0.06, "out": 0.5, "snap": false, "db": 0.0}]},
		{"id": &"nitro", "takes": 1, "volume_db": 0.0, "max_voices": 1, "min_gap": 0.5, "layers": [
			{"rec": ["140036@0.30"], "len": 1.0, "in": 0.02, "out": 0.7, "snap": false, "db": -2.0}, {"rec": ["60028@0.60"], "len": 0.7, "out": 0.4, "db": 0.0}, {"rec": ["78966@4.58"], "len": 0.3, "semi": -3.0, "at": 0.05, "db": -4.0},
			_thump(50.0, -4.0, 0.3)]},
		{"id": &"ship_bell", "takes": 1, "volume_db": -4.0, "max_voices": 1, "min_gap": 2.0, "room": 0.15, "room_size": 1.0, "layers": [
			{"rec": ["353232@0.38"], "len": 2.3, "out": 0.9, "db": 0.0}]},
	]


# ----------------------------------------------------------------------------
# Tools
# ----------------------------------------------------------------------------

static func _tools() -> Array[Dictionary]:
	return [
		{"id": &"tool_switch", "takes": 4, "volume_db": -8.0, "pitch_random": 0.8, "min_gap": 0.08, "layers": [
			{"rec": ["ken_beltHandle1", "ken_beltHandle2@0.19", "ken_clothBelt@0.52", "ken_clothBelt2@0.42"], "len": 0.18, "db": -1.0},
			{"rec": ["ken_metalLatch@0.04", "ken_metalClick@0.27", "386204@0.04", "wm_tools_05@0.03"], "len": 0.12, "at": 0.06, "db": 0.0}]},
		{"id": &"stick_snap", "takes": 4, "volume_db": -6.0, "pitch_random": 1.0, "min_gap": 0.05, "positional": true, "near_distance": 5.0, "far_distance": 40.0, "layers": [
			{"rec": ["386204@0.04", "386202@1.46", "386202@3.13", "386202@4.38"], "len": 0.07, "db": 0.0}, {"rec": ["cas_chip-lay-1@0.04", "cas_chip-lay-2@0.08", "cas_chips-collide-3@0.12"], "len": 0.06, "at": 0.02, "db": -2.0}, _thump(110.0, -9.0, 0.06)]},
		# The net swings (whup), drags through the sea (shhhlosh), comes up
		# streaming with a soft rattle of trash.
		{"id": &"net_scoop", "takes": 4, "volume_db": -2.0, "pitch_random": 1.0, "min_gap": 0.1, "positional": true, "near_distance": 6.0, "far_distance": 45.0, "layers": [
			{"rec": ["75542@0.04", "75541@0.04", "75543@0.04"], "len": 0.24, "in": 0.03, "out": 0.1, "semi": -6.0, "hp": 120.0, "snap": false, "db": -5.0},
			{"rec": ["316594@0.43", "316579@0.00", "316574@0.05", "316568@0.00"], "len": 0.8, "in": 0.07, "out": 0.4, "at": 0.1, "hp": 140.0, "lp": 7500.0, "snap": false, "db": 0.0},
			{"rec": ["425074@7.60", "425072@10.40", "376799@20.60"], "len": 0.7, "in": 0.2, "out": 0.45, "at": 0.42, "hp": 500.0, "snap": false, "db": -8.0},
			{"rec": ["cas_die-throw-2@0.22", "274117@3.44", "wm_wood_misc_05", "398982@0.00"], "scatter": 5, "from": 0.35, "to": 0.75, "fall": 5.0, "len": 0.09, "wobble": 3.0, "lp": 5000.0, "db": -13.0}]},
		{"id": &"magnet_pulse", "takes": 2, "volume_db": 0.0, "max_voices": 2, "min_gap": 0.2, "positional": true, "near_distance": 8.0, "far_distance": 70.0, "room": 0.2, "layers": [
			{"wave": SINE, "frequency": 150.0, "frequency_end": 48.0, "vibrato": 0.3, "vibrato_rate": 30.0, "attack": 0.003, "decay": 0.55, "db": 1.0},
			{"wave": SAW, "frequency": 294.0, "frequency_end": 98.0, "filter": LP, "cutoff": 1600.0, "tremolo": 0.6, "tremolo_rate": 40.0, "attack": 0.003, "decay": 0.4, "db": -4.0},
			{"rec": ["209772@0.26", "cc_metal_12@0.30"], "len": 0.6, "decay": 0.8, "db": -3.0}, {"rec": ["wm_metal_spring_01@0.03", "wm_metal_spring_02"], "len": 0.3, "db": -8.0}]},
		{"id": &"magnet_clinks", "takes": 3, "volume_db": -4.0, "max_voices": 2, "min_gap": 0.2, "crowd_db": 2.0, "positional": true, "near_distance": 6.0, "far_distance": 45.0, "room": 0.1, "layers": [
			{"rec": ["wm_metal_hit_01", "wm_metal_hit_02", "wm_metal_hit_04@0.02", "wm_metal_hit_05", "398984@0.01", "398982@0.00", "bfh_metal_hit_05", "bfh_metal_falling_03", "340533@2.56"],
					"scatter": 18, "from": 0.0, "to": 0.65, "fall": 6.0, "len": 0.14, "wobble": 4.0, "hp": 400.0, "db": 0.0}]},
		{"id": &"vacuum", "loop": true, "len": 5.0, "volume_db": -7.0, "max_voices": 1, "layers": [
			{"rec": ["271460@4.00"], "semi": -3.0, "db": 0.0}, {"rec": ["28012@1.00"], "tile": 2.4, "semi": -2.0, "lp": 5000.0, "db": -5.0},
			{"wave": NOISE, "filter": BP, "cutoff": 900.0, "resonance": 0.3, "tremolo": 0.25, "tremolo_rate": 5.0, "db": -7.0}]},
		# Each piece shooting up the hose: thoop!
		{"id": &"vacuum_thup", "takes": 6, "volume_db": -7.0, "pitch_random": 3.0, "max_voices": 7, "min_gap": 0.03, "crowd_db": 1.0, "layers": [
			{"rec": ["324534@0.54", "324536@0.43", "324537@0.31", "324538@0.61", "324535@0.41", "324530@0.46"], "len": 0.08, "hp": 160.0, "db": 0.0},
			{"wave": SINE, "frequency": 180.0, "frequency_end": 520.0, "glide_curve": 0.7, "attack": 0.001, "decay": 0.06, "db": -1.0},
			{"rec": ["cas_die-throw-3@0.07", "cas_chip-lay-3@0.08", "274117@0.66"], "len": 0.05, "at": 0.03, "db": -6.0}]},
		{"id": &"crane_motor", "loop": true, "len": 4.0, "volume_db": -10.0, "max_voices": 4, "positional": true, "near_distance": 6.0, "far_distance": 50.0, "layers": [
			{"rec": ["340634@0.60"], "db": 0.0, "semi": 2.0}, {"rec": ["353531@0.60"], "tile": 2.4, "semi": -7.0, "lp": 2500.0, "db": -5.0}]},
		{"id": &"claw_clank", "takes": 4, "volume_db": 0.0, "pitch_random": 1.0, "max_voices": 4, "min_gap": 0.1, "positional": true, "near_distance": 7.0, "far_distance": 55.0, "room": 0.15, "layers": [
			{"rec": ["cc_metal_09@0.04", "cc_metal_08@0.02", "bang_bang_06", "340632@0.25"], "len": 0.5, "db": 0.0},
			{"rec": ["rpg_chain_03", "rpg_chain_02", "rpg_chain_01"], "eq": [[9500.0, -10.0, 0.7]], "len": 0.35, "at": 0.06, "db": -7.0}, _thump(55.0, -5.0, 0.2)]},
		{"id": &"conveyor", "loop": true, "len": 4.0, "volume_db": -13.0, "max_voices": 1, "positional": true, "near_distance": 4.0, "far_distance": 30.0, "layers": [
			{"rec": ["loop_rolling@0.02"], "tile": 1.0, "db": 0.0}, {"rec": ["v2_loop_machine_03@0.05"], "tile": 1.6, "lp": 2200.0, "db": -5.0}]},
	]


# ----------------------------------------------------------------------------
# The late game
# ----------------------------------------------------------------------------

static func _late_game() -> Array[Dictionary]:
	return [
		# Storm Coil: one jump of lightning. "Dzzzt!" Real sparks from a welder, the
		# click of a gas stove's lighter and a little mains buzz underneath. No bells
		# and no notes (YanisYoplin: "randomized instead, not melody based"): twelve
		# different zaps at any pitch, and the game picks them at random.
		{"id": &"zap", "takes": 12, "volume_db": -9.0, "pitch_random": 5.0, "max_voices": 4, "min_gap": 0.04, "crowd_db": 1.5, "positional": true, "near_distance": 14.0, "far_distance": 120.0, "room": 0.14, "room_size": 0.6, "lp": 7500.0, "layers": [
			# The snap, so you know exactly when it struck.
			{"rec": ["370339@3.00", "370339@2.66", "386381@0.09", "370339@3.38", "370339@3.72"], "len": 0.05, "semi": -7.0, "wobble": 4.0, "db": -3.0},
			# The sizzle. Every take is another spark, sliding up or down as it dies.
			{"rec": ["396240@1.66", "396240@0.78", "396240@2.28", "396240@1.06", "396240@3.08", "396240@1.99", "396240@0.95", "396240@2.53", "396240@3.81", "396240@1.62", "396240@2.87", "396240@4.19"],
					"bend": [[9.0, 0.06], [-6.0, 0.05], [5.0, 0.09], [11.0, 0.04], [-8.0, 0.07], [7.0, 0.05], [-4.0, 0.1], [10.0, 0.07], [-7.0, 0.04], [6.0, 0.06], [12.0, 0.05], [-5.0, 0.06]],
					"len": 0.22, "decay": 0.3, "out": 0.1, "semi": -5.0, "wobble": 4.0, "hp": 200.0, "lp": 6500.0, "db": 0.0},
			# A few stray sparks jump off after it.
			{"rec": ["370339@3.38", "386381@0.09", "396240@1.06", "370339@3.00", "386381@0.29", "396240@0.78", "370339@3.72"],
					"scatter": 4, "from": 0.05, "to": 0.27, "fall": 9.0, "len": 0.035, "semi": -4.0, "wobble": 7.0, "db": -6.0},
			# The bzz of the current itself.
			{"rec": ["341612@0.30", "341612@1.40", "341612@2.10", "341612@0.80", "341612@2.70"], "len": 0.14, "out": 0.08, "wobble": 6.0, "hp": 90.0, "lp": 1800.0, "snap": false, "db": -5.0},
			_thump(64.0, -9.0, 0.09)]},
		{"id": &"drone_buzz", "loop": true, "len": 4.0, "volume_db": -17.0, "max_voices": 3, "layers": [
			{"rec": ["416418@3.00"], "semi": 3.0, "hp": 250.0, "lp": 6000.0, "db": 0.0}]},
		{"id": &"drone_launch", "takes": 2, "volume_db": -8.0, "pitch_random": 2.0, "max_voices": 3, "min_gap": 0.08, "positional": true, "near_distance": 7.0, "far_distance": 50.0, "layers": [
			{"rec": ["353526@0.10", "417983@0.20"], "len": 0.4, "in": 0.02, "out": 0.2, "semi": 5.0, "snap": false, "db": 0.0}, {"wave": SAW, "frequency": 180.0, "frequency_end": 560.0, "filter": LP, "cutoff": 2200.0, "attack": 0.02, "decay": 0.4, "db": -4.0}]},
		{"id": &"drone_drop", "takes": 4, "volume_db": -7.0, "pitch_random": 1.5, "max_voices": 3, "min_gap": 0.1, "crowd_db": 1.5, "positional": true, "near_distance": 7.0, "far_distance": 50.0, "layers": [
			{"rec": ["cas_die-throw-1@0.15", "wm_metal_hit_04@0.02", "wm_wood_misc_05", "398982@0.00", "274117@3.44"], "scatter": 5, "from": 0.0, "to": 0.2, "fall": 4.0, "len": 0.1, "wobble": 3.0, "db": 0.0},
			{"rec": ["bfh_metal_hit_02", "bfh_metal_hit_04"], "len": 0.25, "semi": -6.0, "lp": 2500.0, "db": -4.0}]},
		{"id": &"booms_swish", "loop": true, "len": 5.0, "volume_db": -11.0, "max_voices": 1, "layers": [
			{"rec": ["ws_loop_water_02@0.50"], "db": 0.0}, {"rec": ["391128@1.26", "274117@0.66", "cas_die-throw-3@0.07", "398982@0.00"], "scatter": 34, "from": 0.0, "to": 5.2, "len": 0.08, "wobble": 4.0, "db": -20.0}]},
		{"id": &"plough", "loop": true, "len": 5.0, "volume_db": -10.0, "max_voices": 1, "layers": [
			{"rec": ["v2_loop_water_01@0.50"], "semi": -2.0, "db": -2.0}, {"rec": ["274117@0.66", "cas_die-throw-2@0.22", "wm_wood_misc_05", "340533@2.56", "398982@0.00", "215476@3.52", "wm_metal_hit_04@0.02"],
					"scatter": 60, "from": 0.0, "to": 5.2, "len": 0.1, "semi": -2.0, "wobble": 4.0, "lp": 6000.0, "db": -14.0}]},
		{"id": &"firework_launch", "takes": 2, "volume_db": -9.0, "pitch_random": 2.0, "max_voices": 3, "min_gap": 0.15, "positional": true, "near_distance": 20.0, "far_distance": 200.0, "layers": [
			{"rec": ["bang_cannon_04", "bang_shot_01"], "len": 0.2, "lp": 1500.0, "db": -4.0}, {"wave": SINE, "frequency": 700.0, "frequency_end": 2400.0, "noise_mix": 0.35, "attack": 0.05, "hold": 0.3, "decay": 0.5, "vibrato": 0.3, "vibrato_rate": 11.0, "db": 0.0}]},
		{"id": &"firework_boom", "takes": 5, "volume_db": 0.0, "pitch_random": 1.5, "max_voices": 5, "min_gap": 0.05, "positional": true, "near_distance": 25.0, "far_distance": 260.0, "room": 0.25, "room_size": 1.6, "layers": [
			{"rec": ["349800@0.40", "347119@0.00", "bang_fw_06", "bang_fw_01@0.04", "bang_fw_03"], "len": 0.9, "out": 0.4, "db": 0.0},
			{"rec": ["349824@20.98", "349824@22.02", "349824@24.29", "349824@19.53"], "scatter": 16, "from": 0.25, "to": 1.3, "fall": 10.0, "len": 0.07, "wobble": 5.0, "hp": 1200.0, "db": -8.0}, _thump(42.0, -4.0, 0.4)]},
		{"id": &"charge_launch", "takes": 3, "volume_db": -2.0, "pitch_random": 1.0, "max_voices": 4, "min_gap": 0.06, "positional": true, "near_distance": 8.0, "far_distance": 80.0, "layers": [
			{"rec": ["bang_cannon_05", "bang_cannon_04", "bang_cannon_03@0.03"], "len": 0.35, "out": 0.2, "lp": 5000.0, "db": 0.0}, {"rec": ["wm_metal_hit_03@0.02", "340533@3.04"], "len": 0.25, "semi": -3.0, "db": -6.0}, _thump(58.0, -4.0, 0.2)]},
		# The barrel smacks the water flat and is gone.
		{"id": &"charge_plop", "takes": 3, "volume_db": -6.0, "pitch_random": 1.0, "max_voices": 4, "min_gap": 0.06, "positional": true, "near_distance": 9.0, "far_distance": 70.0, "layers": [
			{"rec": ["316579@0.00", "316574@0.10", "316568@0.03"], "len": 0.5, "out": 0.35, "semi": -4.0, "hp": 90.0, "snap": false, "db": 0.0},
			{"rec": ["wm_metal_hit_03@0.02", "340533@3.04"], "len": 0.12, "semi": -6.0, "lp": 1500.0, "db": -8.0}, _thump(62.0, -2.0, 0.16)]},
		# Far under the water: a huge soft BOOM you feel in your chest. Then the
		# sea heaves up in one big wave and falls back.
		{"id": &"charge_boom", "takes": 3, "volume_db": 2.0, "pitch_random": 0.8, "max_voices": 4, "min_gap": 0.08, "positional": true, "near_distance": 14.0, "far_distance": 160.0, "room": 0.2, "room_size": 1.6, "glue": 0.5, "layers": [
			{"rec": ["94185@0.00", "bang_cannon_02", "401630@2.43"], "len": 1.3, "out": 0.9, "semi": -5.0, "lp": 900.0, "db": 2.0},
			{"wave": RUMBLE, "filter": LP, "cutoff": 260.0, "cutoff_end": 90.0, "attack": 0.01, "hold": 0.25, "decay": 1.3, "db": -3.0},
			{"rec": ["376799@0.55", "376799@19.25", "376799@5.10"], "len": 2.1, "in": 0.16, "out": 1.4, "at": 0.1, "semi": -4.0, "hp": 120.0, "lp": 6000.0, "snap": false, "db": -3.0},
			_thump(34.0, 0.0, 0.7)]},
		{"id": &"whirlpool", "takes": 1, "volume_db": 1.0, "max_voices": 1, "min_gap": 1.0, "positional": true, "near_distance": 16.0, "far_distance": 160.0, "layers": [
			{"rec": ["162892@9.30"], "len": 3.2, "in": 0.4, "out": 1.2, "semi": -5.0, "snap": false, "db": 0.0}, {"rec": ["v2_loop_water_03@0.50"], "len": 3.2, "in": 0.6, "out": 1.0, "semi": -3.0, "snap": false, "db": -2.0, "trem": [2.2, 0.5]},
			{"wave": RUMBLE, "filter": LP, "cutoff": 160.0, "attack": 0.6, "hold": 1.6, "decay": 1.0, "db": -3.0}]},
	]


# ----------------------------------------------------------------------------
# Water and sea life
# ----------------------------------------------------------------------------

static func _sea() -> Array[Dictionary]:
	return [
		# Calm waves, one at a time: each rolls in, breaks softly and runs out
		# again, crossing from one ear to the other. SeaSounds plays them every
		# few seconds, so the sea never repeats itself.
		{"id": &"sea_wave", "ambient": true, "stereo": true, "half_rate": true, "takes": 10, "volume_db": -7.0, "pitch_random": 1.0, "max_voices": 4, "min_gap": 0.5,
				"pan": [[-0.5, 0.35], [0.45, -0.3], [-0.3, 0.5], [0.5, -0.4], [-0.45, 0.1], [0.3, -0.5], [-0.2, 0.4], [0.5, 0.0], [-0.4, 0.3], [0.2, -0.45]], "layers": [
			{"rec": ["425072@4.00", "376796@1.60", "425073@12.10", "392647@13.00", "425074@5.30", "376796@8.00", "425072@7.90", "425074@0.00", "376796@14.60", "392647@7.60"],
					"len": 5.9, "in": 1.4, "out": 3.0, "hp": 70.0, "lp": 3800.0, "spread": 0.11, "snap": false, "db": 0.0}]},
		# The wide, quiet sea in between: soft and far away.
		{"id": &"sea_bed", "ambient": true, "loop": true, "stereo": true, "half_rate": true, "len": 9.0, "volume_db": -20.0, "max_voices": 1, "layers": [
			{"rec": ["245683@5.00"], "hp": 60.0, "lp": 700.0, "spread": 0.4, "db": 0.0}]},
		# Water slipping along the hull while you sail.
		{"id": &"sea_wash", "ambient": true, "loop": true, "stereo": true, "half_rate": true, "len": 10.0, "volume_db": -13.0, "max_voices": 1, "layers": [
			{"rec": ["323781@3.00"], "hp": 90.0, "lp": 3200.0, "spread": 0.3, "db": 0.0},
			{"rec": ["347432@2.00"], "hp": 200.0, "lp": 2600.0, "spread": 0.2, "trem": [0.3, 0.6], "db": -5.0}]},
		# A light breeze, only when it really blows.
		{"id": &"sea_wind", "ambient": true, "loop": true, "stereo": true, "half_rate": true, "len": 9.0, "volume_db": -21.0, "max_voices": 1, "layers": [
			{"rec": ["337692@1.20"], "tile": 4.2, "hp": 90.0, "lp": 900.0, "spread": 0.4, "db": 0.0}]},
		# Paddle strokes on a real lake, with the hiss of a small wave closing.
		{"id": &"splash_small", "takes": 6, "volume_db": -9.0, "pitch_random": 1.5, "max_voices": 7, "min_gap": 0.025, "crowd_db": 1.5, "positional": true, "near_distance": 5.0, "far_distance": 45.0, "layers": [
			{"rec": ["316594@0.07", "316572@0.14", "316579@0.10", "316594@0.31", "316568@0.05", "316574@0.35"], "len": 0.36, "in": 0.01, "out": 0.24, "hp": 120.0, "lp": 8500.0, "db": 0.0},
			{"rec": ["425074@1.60", "425072@6.60", "425074@7.30"], "len": 0.45, "in": 0.03, "out": 0.35, "at": 0.03, "hp": 300.0, "snap": false, "db": -8.0}]},
		# A wave thrown up and falling back into the sea.
		{"id": &"splash_big", "takes": 12, "volume_db": 0.0, "pitch_random": 1.0, "max_voices": 4, "min_gap": 0.08, "positional": true, "near_distance": 9.0, "far_distance": 90.0, "layers": [
			{"rec": ["316574@0.00", "316579@0.00", "316568@0.03", "316574@0.30",
					"316570@0.00", "9508@0.00", "316582@0.00", "316589@0.00", "316581@0.00", "316595@0.00", "316580@0.00", "316596@0.00"], "len": 1.1, "in": 0.015, "out": 0.7, "semi": -2.0, "hp": 70.0, "snap": false, "db": 0.0},
			{"rec": ["376799@19.60", "376799@0.95", "376799@5.60", "376799@20.10",
					"425074@6.60", "425072@5.30", "376796@2.90", "392647@14.30", "425073@13.40", "376796@9.30", "425074@1.30", "392647@8.90"], "len": 1.7, "in": 0.03, "out": 1.2, "at": 0.03, "semi": -1.0, "hp": 90.0, "lp": 8000.0, "snap": false, "db": -1.5}, _thump(52.0, -5.0, 0.25)]},
		{"id": &"fish_flip", "takes": 4, "volume_db": -14.0, "pitch_random": 2.0, "max_voices": 3, "min_gap": 0.3, "positional": true, "near_distance": 7.0, "far_distance": 45.0, "layers": [
			{"rec": ["ws_splash_10@0.02", "ws_splash_09", "ws_splash_14", "269007@0.22"], "len": 0.22, "db": 0.0}]},
		{"id": &"breach", "takes": 2, "volume_db": 1.0, "max_voices": 2, "min_gap": 0.5, "positional": true, "near_distance": 16.0, "far_distance": 160.0, "room": 0.15, "room_size": 1.2, "layers": [
			{"rec": ["316574@0.00", "316568@0.03"], "len": 1.4, "out": 0.9, "semi": -6.0, "snap": false, "db": 0.0}, {"rec": ["376799@19.40", "376799@0.75"], "len": 2.2, "at": 0.05, "in": 0.05, "out": 1.5, "semi": -4.0, "snap": false, "db": 0.0}, _thump(38.0, -3.0, 0.5)]},
		{"id": &"gull", "takes": 4, "volume_db": -9.0, "pitch_random": 1.0, "max_voices": 3, "min_gap": 1.5, "positional": true, "near_distance": 12.0, "far_distance": 110.0, "layers": [
			{"rec": ["166703@4.27", "174898@0.40", "174896@0.60", "174895@0.80"], "len": 1.3, "in": 0.04, "out": 0.3, "hp": 750.0, "snap": false, "db": 0.0}]},
		{"id": &"buoy_bell", "takes": 2, "volume_db": -10.0, "pitch_random": 0.5, "max_voices": 1, "min_gap": 4.0, "positional": true, "near_distance": 16.0, "far_distance": 160.0, "room": 0.3, "room_size": 1.8, "layers": [
			{"rec": ["353233@0.13", "353232@0.68"], "len": 2.0, "out": 1.0, "semi": -6.0, "db": 0.0}]},
		{"id": &"hull_slap", "takes": 5, "volume_db": -14.0, "pitch_random": 1.5, "max_voices": 3, "min_gap": 0.25, "positional": true, "near_distance": 5.0, "far_distance": 40.0, "layers": [
			{"rec": ["ws_splash_08@0.14", "ws_splash_12@0.04", "ws_splash_13@0.25", "143257@0.15", "143257@0.46"], "len": 0.35, "out": 0.2, "semi": -6.0, "lp": 2500.0, "db": 0.0}]},
		{"id": &"trash_knock", "takes": 7, "volume_db": -17.0, "pitch_random": 3.0, "max_voices": 6, "min_gap": 0.05, "positional": true, "near_distance": 5.0, "far_distance": 35.0, "layers": [
			{"rec": ["274117@0.66", "cas_die-throw-2@0.22", "wm_wood_hit_06", "340533@3.04", "398982@0.00", "wm_metal_hit_03@0.02", "215476@3.52"], "len": 0.16, "lp": 5000.0, "db": 0.0}]},
	]


# ----------------------------------------------------------------------------
# Chat events
# ----------------------------------------------------------------------------

static func _chat() -> Array[Dictionary]:
	return [
		{"id": &"alert_help", "takes": 1, "volume_db": -1.0, "max_voices": 1, "min_gap": 0.4, "room": 0.25, "room_size": 1.0, "layers": [
			_bells([[0.0, G5, 0.0], [0.09, B5, 0.0], [0.18, D6, 0.0], [0.27, G6, 1.0], [0.27, B6, 0.0], [0.27, D7, -2.0]], 0.0, 1.2),
			{"rec": ["204636"], "notes": [[0.0, G5, 0.0], [0.09, B5, 0.0], [0.18, D6, 0.0], [0.27, G6, 0.0]], "len": 0.4, "tune_lo": 700.0, "db": -4.0}, _thump(98.0, -11.0, 0.2, 0.27)]},
		{"id": &"alert_sabotage", "takes": 1, "volume_db": 1.0, "max_voices": 1, "min_gap": 0.4, "room": 0.25, "room_size": 1.0, "layers": [
			{"rec": ["cc_gong_02@0.02"], "len": 1.1, "decay": 1.3, "semi": -4.0, "db": -1.0},
			{"wave": SAW, "frequency": 98.0, "filter": LP, "cutoff": 900.0, "attack": 0.01, "hold": 0.16, "decay": 0.15, "db": -2.0}, {"wave": SAW, "frequency": 92.5, "filter": LP, "cutoff": 900.0, "start": 0.28, "attack": 0.01, "hold": 0.3, "decay": 0.4, "db": -1.0}, _thump(46.0, -4.0, 0.4)]},
		{"id": &"meteor_whoosh", "takes": 2, "volume_db": -1.0, "pitch_random": 1.0, "max_voices": 2, "min_gap": 0.3, "positional": true, "near_distance": 20.0, "far_distance": 200.0, "layers": [
			{"rec": ["rpg_spell_fire_03", "rpg_spell_fire_04"], "len": 1.3, "in": 0.3, "out": 0.4, "semi": -4.0, "snap": false, "db": 0.0}, {"wave": SINE, "frequency": 900.0, "frequency_end": 220.0, "noise_mix": 0.4, "attack": 0.4, "hold": 0.5, "decay": 0.4, "db": -7.0}]},
		{"id": &"meteor_boom", "takes": 3, "volume_db": 3.0, "pitch_random": 0.8, "max_voices": 2, "min_gap": 0.3, "positional": true, "near_distance": 22.0, "far_distance": 220.0, "glue": 0.5, "room": 0.2, "room_size": 1.8, "layers": [
			{"rec": ["94185@0.00", "bang_cannon_02", "401630@3.75"], "len": 1.1, "out": 0.6, "semi": -5.0, "db": 1.0}, {"rec": ["bfh_rock_breaking_01", "bfh_rock_falling_09", "bfh_rock_breaking_02@0.46"], "len": 0.7, "at": 0.05, "semi": -4.0, "db": -4.0},
			{"rec": ["391969@5.69", "391969@4.67"], "len": 1.1, "at": 0.1, "out": 0.7, "semi": -5.0, "db": -3.0}, _thump(32.0, -2.0, 0.7)]},
		{"id": &"bubble_boom", "takes": 2, "volume_db": 0.5, "max_voices": 2, "min_gap": 0.2, "positional": true, "near_distance": 20.0, "far_distance": 180.0, "room": 0.2, "room_size": 1.0, "layers": [
			{"rec": ["401630@0.13", "401630@2.43"], "len": 0.8, "out": 0.5, "db": 0.0}, {"rec": ["324530@0.46", "324532@0.36"], "len": 0.12, "db": -2.0},
			{"rec": ["168861@7.27", "168861@4.12", "168861@0.26", "168861@9.59", "332658@14.36", "420869@9.66"], "scatter": 26, "from": 0.05, "to": 1.4, "fall": 8.0, "bunch": 1.3, "len": 0.12, "wobble": 7.0, "db": -5.0}]},
		{"id": &"whale_gulp", "takes": 2, "volume_db": 1.0, "pitch_random": 1.0, "max_voices": 2, "min_gap": 0.4, "positional": true, "near_distance": 14.0, "far_distance": 140.0, "room": 0.2, "room_size": 1.0, "layers": [
			{"wave": SINE, "frequency": 260.0, "frequency_end": 70.0, "glide_curve": 0.6, "attack": 0.02, "decay": 0.35, "db": 0.0}, {"rec": ["162892@3.81", "ws_bubble_03@0.05"], "len": 0.6, "semi": -9.0, "db": -1.0}, {"rec": ["ws_slime_05", "ws_slime_09@0.10"], "len": 0.4, "semi": -7.0, "at": 0.05, "db": -4.0}]},
		{"id": &"tsunami_roar", "loop": true, "len": 6.0, "volume_db": 0.0, "max_voices": 1, "positional": true, "near_distance": 24.0, "far_distance": 260.0, "layers": [
			{"rec": ["77468@4.00"], "semi": -4.0, "db": 0.0}, {"wave": RUMBLE, "filter": LP, "cutoff": 180.0, "db": -1.0}]},
		{"id": &"seaplane", "loop": true, "len": 5.0, "volume_db": -4.0, "max_voices": 1, "positional": true, "near_distance": 14.0, "far_distance": 220.0, "layers": [
			{"rec": ["403316@6.00"], "db": 0.0}]},
		{"id": &"truck_crash", "takes": 1, "volume_db": 3.0, "max_voices": 1, "min_gap": 0.5, "positional": true, "near_distance": 20.0, "far_distance": 220.0, "room": 0.2, "room_size": 1.4, "layers": [
			{"rec": ["332058@0.02"], "len": 0.8, "out": 0.4, "db": 0.0, "snap": false}, {"rec": ["bang_bang_03@0.07"], "len": 0.9, "semi": -4.0, "db": 1.0}, {"rec": ["321143@0.01"], "len": 1.8, "out": 0.9, "at": 0.12, "db": -4.0},
			{"rec": ["wm_metal_falling_01@0.03"], "len": 1.5, "out": 0.6, "at": 0.45, "db": -6.0}, _thump(36.0, -3.0, 0.6)]},
		{"id": &"cargo_horn", "takes": 1, "volume_db": 3.0, "max_voices": 1, "min_gap": 2.0, "positional": true, "near_distance": 30.0, "far_distance": 320.0, "room": 0.25, "room_size": 2.2, "layers": [
			{"rec": ["371290@5.00"], "len": 2.6, "in": 0.12, "out": 0.9, "snap": false, "db": 0.0}]},
		{"id": &"shield_up", "takes": 1, "volume_db": -5.0, "max_voices": 1, "min_gap": 1.0, "room": 0.3, "room_size": 1.2, "layers": [
			_bells([[0.0, D6, 0.0], [0.07, G6, 0.0], [0.14, A6, 0.0], [0.21, D7, 0.0]], 0.0, 1.0), {"rec": ["60002@0.03"], "len": 0.4, "in": 0.15, "semi": 3.0, "snap": false, "db": -6.0}]},
		{"id": &"shield_block", "takes": 1, "volume_db": 0.5, "max_voices": 1, "min_gap": 0.4, "room": 0.3, "room_size": 1.2, "layers": [
			{"rec": ["cc_gong_01@0.01"], "len": 1.0, "decay": 1.2, "db": -2.0}, {"rec": ["324530@0.46"], "len": 0.12, "db": -2.0}, {"rec": ["168861@7.27", "168861@4.12", "168861@0.26"], "scatter": 12, "from": 0.03, "to": 0.7, "fall": 9.0, "len": 0.12, "wobble": 7.0, "db": -4.0},
			_bells([[0.0, G5, 0.0], [0.0, D6, 0.0]], -5.0, 1.0), _thump(60.0, -4.0, 0.3)]},
		{"id": &"sea_parts", "takes": 1, "volume_db": 2.0, "max_voices": 1, "min_gap": 1.0, "room": 0.25, "room_size": 1.8, "layers": [
			{"rec": ["376799@19.24"], "len": 2.0, "in": 0.5, "out": 0.9, "semi": -3.0, "snap": false, "db": 0.0}, {"rec": ["391969@2.20"], "len": 0.9, "rev": true, "out": 0.05, "semi": -4.0, "db": -4.0},
			{"wave": RUMBLE, "filter": LP, "cutoff": 140.0, "attack": 0.4, "hold": 0.8, "decay": 1.0, "db": -2.0}, _bells([[0.9, G5, 0.0], [1.0, D6, 0.0], [1.1, G6, 0.0]], -7.0, 1.2)]},
	]
