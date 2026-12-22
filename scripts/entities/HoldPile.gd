class_name HoldPile
extends Node3D
## The trash you've grabbed, sitting in a little heap on deck until you
## recycle it. (The hold's real contents live in GameState.hold; this node
## only shows them.) Pieces pile up in a spiral and stack in layers.
##
## Child of the boat, animated on the physics tick, so physics interpolation
## keeps the heap glued to the bobbing deck.

const MAX_SHOWN: int = 12 ## Pieces drawn on deck (more still count, they're just hidden).
const PER_LAYER: int = 6
const LAYER_HEIGHT: float = 0.07
const PILE_SCALE: float = 0.85
const GOLDEN_ANGLE: float = 2.39996
## The little drop-in bounce when a piece lands.
const BOUNCE_TIME: float = 0.28

var renderer: TrashRenderer
var center := Vector3.ZERO
var radius: float = 0.2

var _pieces: Array[MeshInstance3D] = []
var _types := PackedInt32Array()
var _paints := PackedFloat32Array()
var _seeds := PackedFloat32Array()
var _scales := PackedFloat32Array()
var _combos := PackedFloat32Array()
var _bounce := PackedFloat32Array()


func setup(trash_renderer: TrashRenderer, boat_def: BoatDef) -> void:
	renderer = trash_renderer
	set_boat(boat_def)
	for i: int in MAX_SHOWN:
		var mi: MeshInstance3D = renderer.make_loose_piece(0)
		mi.name = "Held%d" % i
		mi.visible = false
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
		add_child(mi)
		_pieces.append(mi)
	_bounce.resize(MAX_SHOWN)
	_bounce.fill(1.0)


## A new boat: the pile moves to its deck (Phase 3).
func set_boat(boat_def: BoatDef) -> void:
	center = boat_def.hold_pile_center
	radius = boat_def.hold_pile_radius
	_relayout()


func count() -> int:
	return _types.size()


## Deck spot for the i-th piece (boat space).
func slot_local(i: int) -> Vector3:
	var k: int = i % PER_LAYER
	@warning_ignore("integer_division")
	var layer: int = i / PER_LAYER # whole layers only
	var ang: float = float(k) * GOLDEN_ANGLE + float(layer) * 0.9
	var r: float = radius * sqrt((float(k) + 0.6) / float(PER_LAYER))
	return center + Vector3(cos(ang) * r, float(layer) * LAYER_HEIGHT, sin(ang) * r)


## The same spot in the world, where the boat is being drawn right now.
func slot_world(i: int) -> Vector3:
	return get_global_transform_interpolated() * slot_local(mini(i, MAX_SHOWN - 1))


## Shows a freshly landed piece on deck.
func add_piece(type_index: int, paint: float, seed_value: float, piece_scale: float,
		combo: float = 1.0) -> void:
	var i: int = _types.size()
	_types.append(type_index)
	_combos.append(combo)
	_paints.append(paint)
	_seeds.append(seed_value)
	_scales.append(piece_scale)
	if i >= MAX_SHOWN:
		return
	var mi: MeshInstance3D = _pieces[i]
	renderer.dress_loose_piece(mi, type_index, int(paint), seed_value)
	mi.position = slot_local(i)
	mi.rotation = Vector3(0.0, seed_value * TAU, 0.0)
	mi.scale = Vector3.ONE * piece_scale * PILE_SCALE
	mi.visible = true
	mi.reset_physics_interpolation()
	_bounce[i] = 0.0


## The heap for the save file (Phase 9): one [type, paint, seed, size, combo]
## per piece, all in one list.
func save_state() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i: int in _types.size():
		out.append_array([float(_types[i]), _paints[i], _seeds[i], _scales[i], _combos[i]])
	return out


## Puts a saved heap back on deck, and returns the types in it (the hold).
func load_state(saved: PackedFloat32Array, type_count: int) -> PackedInt32Array:
	clear()
	var out := PackedInt32Array()
	for k: int in range(0, saved.size() - 4, 5):
		var ty: int = int(saved[k])
		if ty < 0 or ty >= type_count or not is_finite(saved[k + 4]):
			continue
		add_piece(ty, saved[k + 1], saved[k + 2], saved[k + 3], clampf(saved[k + 4], 1.0, 100.0))
		out.append(ty)
	return out


## Info about piece i: x = type, y = paint job, z = seed, w = size.
func piece_info(i: int) -> Vector4:
	return Vector4(float(_types[i]), _paints[i], _seeds[i], _scales[i])


## The combo multiplier piece i was grabbed at.
func piece_combo(i: int) -> float:
	return _combos[i]


## Takes the oldest piece off the heap (the conveyor carried it away); the
## rest shuffle down to fill the gap.
func remove_first() -> void:
	if _types.is_empty():
		return
	_types.remove_at(0)
	_paints.remove_at(0)
	_seeds.remove_at(0)
	_scales.remove_at(0)
	_combos.remove_at(0)
	_relayout()


## Re-dresses every shown piece from the lists (after a removal or a new boat).
func _relayout() -> void:
	for i: int in _pieces.size():
		var mi: MeshInstance3D = _pieces[i]
		if i >= _types.size():
			mi.visible = false
			continue
		renderer.dress_loose_piece(mi, _types[i], int(_paints[i]), _seeds[i])
		mi.position = slot_local(i)
		mi.rotation = Vector3(0.0, _seeds[i] * TAU, 0.0)
		mi.scale = Vector3.ONE * _scales[i] * PILE_SCALE
		mi.visible = true
		mi.reset_physics_interpolation()
		_bounce[i] = 1.0


## Empties the heap (the pieces are flying to the recycler now).
func clear() -> void:
	_types.clear()
	_paints.clear()
	_seeds.clear()
	_scales.clear()
	_combos.clear()
	for mi: MeshInstance3D in _pieces:
		mi.visible = false


func _physics_process(delta: float) -> void:
	for i: int in mini(_types.size(), MAX_SHOWN):
		if _bounce[i] >= 1.0:
			continue
		_bounce[i] = minf(_bounce[i] + delta / BOUNCE_TIME, 1.0)
		var t: float = _bounce[i]
		# Squash on impact, stretch up, settle.
		var squash: float = sin(t * PI * 2.0) * (1.0 - t) * 0.35
		var s: float = _scales[i] * PILE_SCALE
		_pieces[i].scale = Vector3(s * (1.0 + squash * 0.5), s * (1.0 - squash), s * (1.0 + squash * 0.5))
