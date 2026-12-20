class_name SkillTreeDef
extends Resource
## The whole sea-chart skill tree (spec section 11): every stop, in one file
## (data/skill_tree.tres). Edit the stops in the Inspector to rebalance.

@export var nodes: Array[SkillNodeDef] = []
## Names printed along each branch, in SkillNodeDef.Branch order.
@export var branch_names: PackedStringArray = PackedStringArray([
	"Captain", "Collector", "Recycler", "Navigator", "Automation", "Streamer"])
## Ink color of each branch, in SkillNodeDef.Branch order.
@export var branch_colors: PackedColorArray = PackedColorArray([
	Color("8a5a2b"), Color("2f8f6b"), Color("c9821f"), Color("2f6fb3"), Color("8a4fb8"), Color("d8436b")])
## How far the chart reaches from the Captain (chart units). Panning stops here.
@export var chart_radius: float = 640.0


func find(node_id: StringName) -> SkillNodeDef:
	for n: SkillNodeDef in nodes:
		if n.id == node_id:
			return n
	return null


func branch_color(b: SkillNodeDef.Branch) -> Color:
	var i: int = int(b)
	return branch_colors[i] if i < branch_colors.size() else Color.BLACK


func branch_name(b: SkillNodeDef.Branch) -> String:
	var i: int = int(b)
	return branch_names[i] if i < branch_names.size() else ""
