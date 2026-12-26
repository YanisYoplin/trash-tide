class_name SkillNodeDef
extends Resource
## One stop on the sea-chart skill tree (spec section 11). Lives inside
## data/skill_tree.tres or data/skill_tree_outer.tres.
##
## Buying a stop costs Eco Points and changes one "stat": the same stat names
## the shop uses (see Progress.gd), plus a few new ones. It either ADDS to the
## stat or MULTIPLIES it. Stats named perk_... switch a brand-new trick on
## (1 = on): the numbers for those tricks live in data/perks.tres.

enum Branch { CAPTAIN, COLLECTOR, RECYCLER, NAVIGATOR, AUTOMATION, STREAMER }
## ROOT = the Captain in the middle. SMALL = a little number bump.
## NOTABLE = a new trick. KEYSTONE = a big, build-defining trick.
enum Kind { ROOT, SMALL, NOTABLE, KEYSTONE }
enum Op { ADD, MULTIPLY }

@export var id: StringName = &"captain"
@export var display_name: String = "Captain"
@export_multiline var description: String = ""
## Which picture is drawn in the medallion (see ShopIcons.gd).
@export var icon: StringName = &"captain"
@export var branch: Branch = Branch.CAPTAIN
@export var kind: Kind = Kind.ROOT
## Where it sits on the chart (chart units; the Captain is at 0, 0).
@export var chart_position: Vector2 = Vector2.ZERO
## Price in Eco Points.
@export var cost: int = 1
## You can buy this stop once you own ANY ONE of these. A dotted route is
## drawn from each of them.
@export var requires: Array[StringName] = []

@export_group("Effect")
## The stat it changes ("" = nothing, like the Captain).
@export var stat: StringName = &""
@export var op: Op = Op.ADD
@export var value: float = 0.0
## The exact effect, for the tooltip. "%s" is replaced by the number.
@export var effect_text: String = ""
## Show the number as a percent: ADD 0.04 -> "4%", MULTIPLY 1.05 -> "5%".
@export var as_percent: bool = false

@export_group("Needs")
## First ocean on which you can buy this stop. Later voyages keep it.
@export var requires_ocean: int = 1
## A part of the game that must exist first: &"net", &"crane", &"conveyor",
## &"drones", &"saves" or &"streamer". "" = nothing needed.
@export var needs_feature: StringName = &""
## What the chart says while that part is missing.
@export var needs_text: String = ""


## The number as the tooltip shows it ("0.15", "4%", "10%").
func value_text() -> String:
	if as_percent:
		var pct: float = absf(value - 1.0) * 100.0 if op == Op.MULTIPLY else value * 100.0
		return "%s%%" % _trim(pct)
	return _trim(value)


## The exact effect in plain words, e.g. "Every tool reaches 0.15 m further".
func effect_line() -> String:
	if effect_text.contains("%s"):
		return effect_text % value_text()
	return effect_text


func kind_name() -> String:
	match kind:
		Kind.SMALL:
			return "Small"
		Kind.NOTABLE:
			return "Notable"
		Kind.KEYSTONE:
			return "Keystone"
	return "Start"


## A number written short: 2 -> "2", 0.15 -> "0.15", 1.50 -> "1.5".
static func number_text(v: float) -> String:
	return _trim(v)


static func _trim(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	var s: String = "%.2f" % v
	return s.rstrip("0").rstrip(".")
