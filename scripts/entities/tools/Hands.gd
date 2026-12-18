class_name Hands
extends CleanupTool
## Tier 0: your bare hands. One click, one piece, within arm's reach (and a
## long cartoon stretch over the side). Slow and tedious, on purpose.
## First person: a hand reaches out, grabs the piece and carries it; the
## Recycler takes it from your hand (DeckhandHands does the show).
## Numbers: data/tools/bare_hands.tres.


func _init(tool_def: ToolDef, bought: Progress = null) -> void:
	super(tool_def, bought)
