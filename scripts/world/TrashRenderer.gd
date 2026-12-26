class_name TrashRenderer
extends Node3D
## Draws a million pieces of trash at 144 fps (spec section 4.3).
##
## NEAR the boat: real 3D pieces. The grid is cut into chunks up to 16 x 16 cells.
## The chunks closest to the boat (as many as the quality preset's instance
## budget allows) get their pieces written into ONE MultiMesh per trash type,
## so all ~50,000 pieces cost about 10 draw calls. Each chunk's piece data is
## worked out once and cached; after that, nothing is uploaded per frame:
## waves, bobbing and spinning all happen in the shader (trash_motion).
## Grabbing a piece just zeroes that one piece's transform.
##
## Inside the near field there are two "bands": chunks right around the boat
## (the DETAIL band) are drawn with ink outlines on every piece; further out,
## small pieces skip their outline (it would be under a pixel wide), which
## halves the GPU work for most of the near field. So each type actually has
## two MultiMeshes: index = band * type_count + type.
##
## FAR away: the ocean shader paints a "trash crust" from a small texture that
## mirrors the grid (1 pixel per cell). Only the cells that changed are
## rewritten, once per frame. Freshly cleaned cells fade from murky to blue
## over about a second (their pixels are redrawn a few dozen times a second
## until they settle), and each one sends `water_cleaned` for a sparkle ring.

## A cell just became clean water (center of the cell, at the water line).
signal water_cleaned(where: Vector3)
## Ploughing: a piece was shoved from `from` to `to` (for the little hop).
signal piece_shoved(from: Vector3, to: Vector3, type_index: int, paint: float, seed_value: float, piece_scale: float)

# Whole-number division that rounds down is used on purpose in this file.
@warning_ignore_start("integer_division")

const STRIDE: int = 16 ## Floats per piece: 12 for the transform + 4 custom numbers.
const PAINT_JOBS: int = 4 ## Paint jobs per type (matches the shader's arrays).
const DENSITY_SCALE: int = 8 ## Density texture red = pieces x 8 (32 pieces = full).
## How fast the "lots of cells just emptied" count drains (per second; ~a quarter second).
const BURST_DECAY: float = 4.0
const INSTANCE_SHADER: Shader = preload("res://shaders/trash_instance.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/trash_outline.gdshader")
const SPARKLE_SHADER: Shader = preload("res://shaders/sparkle.gdshader")
## Vertical room (m) around the sea for the MultiMesh bounds (waves, lift, tall pieces).
const BOUNDS_BELOW: float = 1.5
const BOUNDS_HEIGHT: float = 4.0
## 0 = detail band (all outlines), 1 = outer band (outlines on big pieces only).
const BANDS: int = 2


## Everything about one chunk's pieces, grouped by trash type.
class ChunkData:
	extends RefCounted
	## Per type: STRIDE floats per piece, ready to copy into the MultiMesh.
	var buffers: Array[PackedFloat32Array] = []
	## Per type: slot key (cell index * 32 + slot) of each piece; -1 = removed.
	var keys: Array[PackedInt32Array] = []
	## Per type: where this chunk's pieces start in the type's MultiMesh.
	var offsets := PackedInt32Array()
	## Which band (and so which MultiMesh per type) this chunk is drawn in.
	var band: int = 0
	## Per type: how many of this chunk's pieces the MultiMesh has right now.
	## Pieces shoved in after that (ploughing) wait for the next re-upload.
	var shown := PackedInt32Array()
	## Gaps (removed pieces) + pieces appended since it was built. Too many =
	## time to rebuild it (_compact).
	var waste: int = 0


var field: TrashField
var look: TrashLookDef
var feel: FeelDef
var types: Array[TrashType] = []
## Built once per type and shared with flying / on-deck pieces.
var meshes: Array[ArrayMesh] = []
var float_materials: Array[ShaderMaterial] = []
var free_materials: Array[ShaderMaterial] = []
## Copies of free_materials for trash held in your first-person hands (drawn in front).
var view_materials: Array[ShaderMaterial] = []

## Far-field density: R = pieces, G = dominant type, B = clean age, A = 255.
var density_image: Image
var density_texture: ImageTexture

## F1 overlay numbers.
var stat_instances: int = 0
var stat_chunks: int = 0
var stat_dirty_chunks: int = 0
var stat_near_radius: float = 0.0
var stat_full_size_radius: float = 0.0
## Most chunks touched in one frame since the F1 overlay last looked (it resets this).
var stat_dirty_peak: int = 0

var _mm: Array[MultiMesh] = []
var _mmi: Array[MultiMeshInstance3D] = []
## Our own copy of each MultiMesh's numbers (what we last sent to the GPU).
## Hiding a piece or lighting up its outline edits this copy, and the changed
## MultiMeshes are sent again once at the end of the frame. (Editing one piece
## with MultiMesh.set_instance_* instead makes Godot read the whole list back
## from the graphics card first, after every rebuild: a ~10 ms stall.)
var _mm_bufs: Array[PackedFloat32Array] = []
var _mm_dirty := PackedInt32Array()
var _mm_is_dirty := PackedByteArray()
var _outline_materials: Array[ShaderMaterial] = []
## Outer-band copies of float_materials (outline only on big pieces).
var _far_materials: Array[ShaderMaterial] = []
## Chunks in the detail band (sorted chunk ids).
var _detail_chunks := PackedInt32Array()
var _pending_detail := PackedInt32Array()
var _chunks: Dictionary[int, ChunkData] = {}
var _included := PackedInt32Array()
var _near_center := Vector2(INF, INF)
var _near_radius: float = 0.0
var _recheck_timer: float = 0.0
# Render chunks can be smaller than the field's chunks. Gameplay (including
# sonar and drone searches) always sees the original grid.
var _chunk_size: int
var _chunks_per_side: int
var _budget: int = 50000
var _max_radius_chunks: int = 5
var _small_outlines: bool = true
var _focus: Node3D

## Waiting near-field set (chunks still being built while sailing).
var _pending_set := PackedInt32Array()
var _pending_radius: float = 0.0
var _pending_center := Vector2.ZERO
var _has_pending: bool = false

var _sparkle_mmi: MultiMeshInstance3D
var _sparkle_mm: MultiMesh
var _jackpot_types := PackedInt32Array()

## Hover: the piece under the mouse (rising) and the last one (falling).
var _hover_key: int = -1
var _hover_type: int = -1
var _hover_amount: float = 0.0
var _fade_key: int = -1
var _fade_type: int = -1
var _fade_amount: float = 0.0
var _dirty_flags := PackedByteArray()
var _touched := PackedInt32Array()
var _last_pollution: float = -1.0
## Cells fading from murky to blue, and when they were last redrawn.
var _fresh := PackedInt32Array()
var _fresh_timer: float = 0.0
## Big clears: when each fresh cell starts turning blue (share of the fade x 255,
## 0 = right away, the normal fade) and how many cells emptied lately.
var _roll_delay := PackedByteArray()
var _burst: float = 0.0
var _upload: bool = false
## Ploughing (Phase 5.5): MultiMeshes (band * types + type) that got shoved-in
## pieces and need re-uploading, a few times a second at most.
var _reupload := PackedByteArray()
var _reupload_any: bool = false
var _reupload_timer: float = 0.0
var _compact_timer: float = 0.0
## Chunks tidied so far (F1).
var stat_compactions: int = 0
var _bounds := AABB()


# =============================================================================
# Setup
# =============================================================================

## focus: the node the near field follows (the boat).
func setup(trash_field: TrashField, trash_look: TrashLookDef, game_feel: FeelDef,
		preset: QualityPreset, focus: Node3D) -> void:
	field = trash_field
	look = trash_look
	feel = game_feel
	types = field.types
	_focus = focus
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group(&"trash_renderer")
	_jackpot_types.clear()
	for ty: int in types.size():
		var t: TrashType = types[ty]
		if t.is_jackpot:
			_jackpot_types.append(ty)
		meshes.append(TrashModels.build(t.mesh_builder))
		_make_materials(t)
		var far: ShaderMaterial = float_materials[ty].duplicate()
		_far_materials.append(far)
	# One MultiMesh per band per type (index = band * type count + type).
	for band: int in BANDS:
		for ty: int in types.size():
			var t: TrashType = types[ty]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = meshes[ty]
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Trash_%s_%s" % [t.id, "detail" if band == 0 else "outer"]
			mmi.multimesh = mm
			mmi.material_override = float_materials[ty] if band == 0 else _far_materials[ty]
			mmi.cast_shadow = (GeometryInstance3D.SHADOW_CASTING_SETTING_ON if t.casts_shadow
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mmi)
			_mm.append(mm)
			_mmi.append(mmi)
			_mm_bufs.append(PackedFloat32Array())
	_mm_is_dirty.resize(_mm.size())
	_reupload.resize(_mm.size())
	_reupload.fill(0)
	_mm_is_dirty.fill(0)
	_setup_sparkles()
	_init_density()
	apply_preset(preset)


func apply_preset(preset: QualityPreset) -> void:
	_budget = maxi(preset.trash_instance_budget, 1000)
	# At spawn (and any grid corner) FOUR chunks touch the boat. Skipping
	# even one sets the shader's fade radius to zero. Subdivide until all
	# four fit even if every cell is completely full.
	var side: int = field.chunk_size
	while 4 * side * side * TrashField.SLOTS > _budget:
		side /= 2
	if side != _chunk_size:
		_chunks.clear() # The same chunk numbers now mean different places.
		_chunk_size = side
		_chunks_per_side = ceili(float(field.size) / float(side))
		_dirty_flags.resize(_chunks_per_side * _chunks_per_side)
	_max_radius_chunks = maxi(preset.near_field_radius_chunks, 1)
	_small_outlines = preset.small_trash_outlines
	for ty: int in types.size():
		var outlined: bool = _small_outlines or not types[ty].is_small
		float_materials[ty].next_pass = _outline_materials[ty] if outlined else null
		_far_materials[ty].next_pass = null if types[ty].is_small else _outline_materials[ty]
	_update_near_field(true)


func _make_materials(t: TrashType) -> void:
	var prim: PackedVector3Array = _linear_palette(t.paint_primary)
	var sec: PackedVector3Array = _linear_palette(t.paint_secondary)
	var outline_scale: float = look.outline_scale_small if t.is_small else look.outline_scale_big
	var made: Array[ShaderMaterial] = []
	for floating: bool in [true, false]:
		var m := ShaderMaterial.new()
		m.shader = INSTANCE_SHADER
		_set_motion(m, t, floating)
		m.set_shader_parameter(&"paint_primary", prim)
		m.set_shader_parameter(&"paint_secondary", sec)
		m.set_shader_parameter(&"emission_strength", t.emission_strength)
		var o := ShaderMaterial.new()
		o.shader = OUTLINE_SHADER
		_set_motion(o, t, floating)
		o.set_shader_parameter(&"thickness_scale", outline_scale)
		# Loose pieces (flying, on deck) are always close: they keep their outline.
		if floating:
			o.set_shader_parameter(&"fade_distance", look.small_outline_fade if t.is_small else look.big_outline_fade)
		m.next_pass = o
		made.append(m)
		if floating:
			_outline_materials.append(o)
	float_materials.append(made[0])
	free_materials.append(made[1])
	var held: ShaderMaterial = made[1].duplicate() as ShaderMaterial
	var held_outline: ShaderMaterial = made[1].next_pass.duplicate() as ShaderMaterial
	held.set_shader_parameter(&"view_model_depth", ToonMaterials.VIEW_MODEL_DEPTH)
	held_outline.set_shader_parameter(&"view_model_depth", ToonMaterials.VIEW_MODEL_DEPTH)
	held.next_pass = held_outline
	view_materials.append(held)


func _set_motion(m: ShaderMaterial, t: TrashType, floating: bool) -> void:
	m.set_shader_parameter(&"floating", floating)
	m.set_shader_parameter(&"metal", t.is_metal)
	m.set_shader_parameter(&"bob_amplitude", t.bob_amplitude)
	m.set_shader_parameter(&"bob_speed", t.bob_speed)
	m.set_shader_parameter(&"tilt_follow", t.tilt_follow)
	m.set_shader_parameter(&"hover_lift", feel.hover_lift)
	m.set_shader_parameter(&"hover_scale", feel.hover_scale)
	m.set_shader_parameter(&"hover_color", feel.hover_outline_color)


static func _linear_palette(colors: PackedColorArray) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in PAINT_JOBS:
		var c: Color = Color.WHITE if colors.is_empty() else colors[mini(i, colors.size() - 1)]
		var l: Color = c.srgb_to_linear()
		out.append(Vector3(l.r, l.g, l.b))
	return out


func _setup_sparkles() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := ShaderMaterial.new()
	mat.shader = SPARKLE_SHADER
	mat.set_shader_parameter(&"star_size", look.sparkle_size)
	quad.material = mat
	_sparkle_mm = MultiMesh.new()
	_sparkle_mm.transform_format = MultiMesh.TRANSFORM_3D
	_sparkle_mm.use_custom_data = true
	_sparkle_mm.mesh = quad
	_sparkle_mmi = MultiMeshInstance3D.new()
	_sparkle_mmi.name = "JackpotSparkles"
	_sparkle_mmi.multimesh = _sparkle_mm
	_sparkle_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparkle_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_sparkle_mmi)


# =============================================================================
# Every frame
# =============================================================================

func _process(delta: float) -> void:
	if field == null:
		return
	stat_dirty_chunks = 0
	_apply_field_changes()
	_apply_field_additions(delta)
	_compact(delta)
	_collect_cleaned()
	_burst *= maxf(1.0 - delta * BURST_DECAY, 0.0)
	_age_fresh(delta)
	_update_density_texture()
	field.clear_dirty()
	_recheck_timer -= delta
	var center: Vector2 = _focus_xz()
	# In a dense patch, refresh before the boat can sail out of its own circle.
	var step: float = minf(look.near_rebuild_distance, _near_radius * 0.25)
	if _recheck_timer <= 0.0 or center.distance_to(_pending_center if _has_pending else _near_center) > step:
		_recheck_timer = look.near_recheck_seconds
		_update_near_field(false)
	if _has_pending:
		_continue_pending()
	_animate_hover(delta)
	_flush_instances()
	var pollution: float = float(field.remaining) / float(maxi(field.total_trash, 1))
	if not is_equal_approx(pollution, _last_pollution):
		_last_pollution = pollution
		_push_field_globals()


func _focus_xz() -> Vector2:
	if _focus == null:
		return Vector2.ZERO
	var p: Vector3 = _focus.global_position
	return Vector2(p.x, p.z)


## Hides the pieces the field says were removed since last frame.
func _apply_field_changes() -> void:
	var n: int = field.pending_removed.size()
	if n == 0:
		return
	_touched.clear()
	var mass: bool = n > look.mass_removal_threshold
	var sparkles_changed: bool = false
	for k: int in n:
		var key: int = field.pending_removed[k]
		var ty: int = field.pending_removed_types[k]
		var chunk: int = _render_chunk(key / TrashField.SLOTS)
		if _dirty_flags[chunk] == 0:
			_dirty_flags[chunk] = 1
			_touched.append(chunk)
		if key == _hover_key:
			_hover_key = -1
			_hover_amount = 0.0
		if key == _fade_key:
			_fade_key = -1
		if _jackpot_types.has(ty):
			sparkles_changed = true
		if mass or not _chunks.has(chunk):
			continue
		var data: ChunkData = _chunks[chunk]
		var local: int = data.keys[ty].find(key)
		if local < 0:
			continue
		# Take the arrays out, edit them while nobody else holds them (no copy), put back.
		var keys: PackedInt32Array = data.keys[ty]
		data.keys[ty] = PackedInt32Array()
		keys[local] = -1
		data.keys[ty] = keys
		var buf: PackedFloat32Array = data.buffers[ty]
		data.buffers[ty] = PackedFloat32Array()
		for j: int in 12:
			buf[local * STRIDE + j] = 0.0
		data.buffers[ty] = buf
		data.waste += 1
		if _included.has(chunk) and local < _shown(data, ty):
			_zero_instance(data.band * types.size() + ty, data.offsets[ty] + local)
	stat_dirty_chunks = _touched.size()
	stat_dirty_peak = maxi(stat_dirty_peak, stat_dirty_chunks)
	for chunk: int in _touched:
		_dirty_flags[chunk] = 0
	if mass:
		# Lots changed at once: rebuild the touched chunks from the field.
		for chunk: int in _touched:
			_chunks.erase(chunk)
		_rebuild_now(_included, _detail_chunks, _near_radius, _near_center)
	elif sparkles_changed:
		_rebuild_sparkles()


## Ploughing: pieces shoved into chunks we've already built are added to
## them; their MultiMeshes are re-uploaded a few times a second (never a full
## rebuild). Chunks not built yet read the pieces straight from the field.
func _apply_field_additions(delta: float) -> void:
	var n: int = field.pending_added.size()
	var moves: PackedInt32Array = field.pending_moves
	for k: int in n:
		var key: int = field.pending_added[k]
		var ty: int = field.pending_added_types[k]
		if k * 2 + 1 < moves.size() and moves[k * 2] >= 0 and piece_shoved.has_connections():
			var from_key: int = moves[k * 2]
			var a: Vector2 = field.slot_position(from_key / TrashField.SLOTS, from_key % TrashField.SLOTS)
			var b: Vector2 = field.slot_position(key / TrashField.SLOTS, key % TrashField.SLOTS)
			var lk: Vector4 = field.slot_look(key / TrashField.SLOTS, key % TrashField.SLOTS)
			var t: TrashType = types[ty]
			piece_shoved.emit(Vector3(a.x, t.waterline_offset, a.y), Vector3(b.x, t.waterline_offset, b.y), ty,
					float(paint_index(ty, lk.w)), lk.w, lerpf(t.scale_range.x, t.scale_range.y, lk.y))
		var chunk: int = _render_chunk(key / TrashField.SLOTS)
		if not _chunks.has(chunk):
			continue
		var data: ChunkData = _chunks[chunk]
		var keys: PackedInt32Array = data.keys[ty]
		data.keys[ty] = PackedInt32Array()
		keys.append(key)
		data.keys[ty] = keys
		var buf: PackedFloat32Array = data.buffers[ty]
		data.buffers[ty] = PackedFloat32Array()
		var at: int = buf.size()
		buf.resize(at + STRIDE)
		_write_piece(buf, at, key, ty)
		data.buffers[ty] = buf
		data.waste += 1
		if _included.has(chunk):
			_reupload[data.band * types.size() + ty] = 1
			_reupload_any = true
		if _jackpot_types.has(ty):
			_rebuild_sparkles()
	_reupload_timer -= delta
	if not _reupload_any or _reupload_timer > 0.0 or _has_pending:
		return
	_reupload_timer = look.plough_upload_seconds
	_reupload_any = false
	for band: int in BANDS:
		for ty: int in types.size():
			var mi: int = band * types.size() + ty
			if _reupload[mi] == 1:
				_reupload[mi] = 0
				stat_instances -= _mm[mi].instance_count
				_upload_one(band, ty, _bounds)
	_reapply_hover()


## Removed pieces leave invisible gaps in a chunk's lists, and dumped or
## shoved pieces are appended. Where lots happens in one place (chat floods,
## a parked boat with every tool running) the gaps pile up and the GPU still
## draws them. This rebuilds the worst chunk from the field (one at a time,
## at most every compact_gap seconds) and re-uploads its band.
func _compact(delta: float) -> void:
	_compact_timer -= delta
	if _compact_timer > 0.0 or _has_pending:
		return
	var worst: int = -1
	var worst_waste: int = 0
	# A small patch can empty before it ever reaches a full chunk's limit.
	var min_waste: int = maxi(1, look.compact_min_waste * _chunk_size * _chunk_size
			/ (field.chunk_size * field.chunk_size))
	for chunk: int in _included:
		var data: ChunkData = _chunks[chunk]
		if data.waste < min_waste:
			continue
		var limit: int = int(float(_piece_count(chunk)) * look.compact_waste_share)
		if data.waste >= limit and data.waste > worst_waste:
			worst = chunk
			worst_waste = data.waste
	if worst < 0:
		return
	_compact_timer = look.compact_gap
	stat_compactions += 1
	var band: int = _chunks[worst].band
	var fresh: ChunkData = _build_chunk(worst)
	fresh.band = band
	_chunks[worst] = fresh
	for ty: int in types.size():
		var mi: int = band * types.size() + ty
		stat_instances -= _mm[mi].instance_count
		_upload_one(band, ty, _bounds)
		_reupload[mi] = 0
	_reapply_hover()
	if not _jackpot_types.is_empty():
		_rebuild_sparkles()


## How many of a chunk's pieces of one type the MultiMesh holds right now.
static func _shown(data: ChunkData, ty: int) -> int:
	return data.shown[ty] if ty < data.shown.size() else data.keys[ty].size()


## Rewrites the density pixels of cells that changed, then uploads the texture.

func _update_density_texture() -> void:
	var r: Rect2i = field.dirty_rect
	if r.size != Vector2i.ZERO:
		var changed: int = field.pending_removed.size()
		var added: int = field.pending_added.size()
		if r.get_area() > (changed + added) * 2 + 256:
			# Changes far apart (a laser blast out there while the booms work
			# here): only redraw the cells that changed, not the whole box
			# between them.
			for k: int in changed:
				var i: int = field.pending_removed[k] / TrashField.SLOTS
				density_image.set_pixel(i % field.size, i / field.size, _density_color(i))
			for k: int in added:
				var i: int = field.pending_added[k] / TrashField.SLOTS
				density_image.set_pixel(i % field.size, i / field.size, _density_color(i))
		else:
			for z: int in range(r.position.y, r.end.y):
				for x: int in range(r.position.x, r.end.x):
					density_image.set_pixel(x, z, _density_color(z * field.size + x))
		_upload = true
	if _upload:
		_upload = false
		density_texture.update(density_image)


## New clean water: start fading it to blue and send the sparkles.
func _collect_cleaned() -> void:
	var quiet: PackedInt32Array = field.quietly_emptied
	var cleaned: PackedInt32Array = field.newly_cleaned
	var batch: int = quiet.size() + cleaned.size()
	if batch == 0:
		return
	_burst += float(batch)
	var rolling: bool = _burst >= float(look.clean_roll_batch)
	# Ploughed lanes fade to blue too, but without the cleaning sparkles.
	for k: int in quiet.size():
		_start_fade(quiet[k], rolling)
	for k: int in cleaned.size():
		var i: int = cleaned[k]
		_start_fade(i, rolling)
		if k < look.cleaned_sparkles_per_frame:
			var c: Vector2 = field.cell_center(field.cell_of_index(i))
			water_cleaned.emit(Vector3(c.x, 0.0, c.y))


## Starts a fresh cell fading. In a big clear its start is delayed by a smooth
## noise pattern, so the blue rolls across in waves.
func _start_fade(i: int, rolling: bool) -> void:
	_fresh.append(i)
	if not rolling:
		_roll_delay[i] = 0
		return
	var n: float = clampf((_roll_noise(field.cell_of_index(i)) - 0.2) / 0.6, 0.0, 1.0)
	_roll_delay[i] = clampi(int(n * (1.0 - look.clean_roll_window) * 255.0), 1, 255)


## Smooth value noise (0..1) over the grid, blobs `clean_roll_scale` cells wide.
func _roll_noise(cell: Vector2i) -> float:
	var x: float = float(cell.x) / look.clean_roll_scale
	var y: float = float(cell.y) / look.clean_roll_scale
	var x0: int = floori(x)
	var y0: int = floori(y)
	var fx: float = smoothstep(0.0, 1.0, x - float(x0))
	var fy: float = smoothstep(0.0, 1.0, y - float(y0))
	var top: float = lerpf(_lattice(x0, y0), _lattice(x0 + 1, y0), fx)
	var bottom: float = lerpf(_lattice(x0, y0 + 1), _lattice(x0 + 1, y0 + 1), fx)
	return lerpf(top, bottom, fy)


static func _lattice(x: int, y: int) -> float:
	var h: int = (x * 73856093) ^ (y * 19349663) ^ 0x5bd1e995
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h >> 7) & 0xFFFF) / 65535.0


## Fades fresh cells a step toward blue, a few dozen times a second.
func _age_fresh(delta: float) -> void:
	if _fresh.is_empty():
		_fresh_timer = 0.0
		return
	_fresh_timer += delta
	if _fresh_timer < 1.0 / look.clean_fade_updates:
		return
	var step: int = maxi(int(_fresh_timer / maxf(look.clean_fade_time, 0.01) * 255.0), 1)
	_fresh_timer = 0.0
	var k: int = 0
	while k < _fresh.size():
		var i: int = _fresh[k]
		var age: int = mini(field.clean_age[i] + step, TrashField.CLEAN_AGE_SETTLED)
		field.clean_age[i] = age
		density_image.set_pixel(i % field.size, i / field.size, _density_color(i))
		if age >= TrashField.CLEAN_AGE_SETTLED or field.count[i] > 0:
			# Settled (or trash came back): stop tracking it. Swap-remove = no shifting.
			_fresh[k] = _fresh[_fresh.size() - 1]
			_fresh.resize(_fresh.size() - 1)
		else:
			k += 1
	_upload = true


## One density pixel: R = pieces (x8), G = dominant type, B = clean age,
## A = "trash here" (255 = trash, fading to 0 as fresh clean water settles).
## The ocean shader smooths A between cells for soft, round shorelines.
func _density_color(i: int) -> Color:
	var c: int = field.count[i]
	var presence: int = 255 if c > 0 else _clean_presence(i)
	return Color(
			float(mini(c * DENSITY_SCALE, 255)) / 255.0,
			float(field.dominant_type(i)) / 255.0,
			float(field.clean_age[i]) / 255.0,
			float(presence) / 255.0)


## "Trash here" for an empty cell: 255 just cleaned, 0 settled blue water.
## Normal cells fade evenly; rolling cells (big clears) wait their turn, then
## turn blue quickly.
func _clean_presence(i: int) -> int:
	var age: int = field.clean_age[i]
	var delay: int = _roll_delay[i]
	if delay == 0:
		return TrashField.CLEAN_AGE_SETTLED - age
	var u: float = clampf(float(age - delay) / (look.clean_roll_window * 255.0), 0.0, 1.0)
	return int(255.0 * (1.0 - u))


func _init_density() -> void:
	var n: int = field.size * field.size
	_roll_delay.resize(n)
	_roll_delay.fill(0)
	var data := PackedByteArray()
	data.resize(n * 4)
	for i: int in n:
		var o: int = i * 4
		data[o] = mini(field.count[i] * DENSITY_SCALE, 255)
		data[o + 1] = field.dominant_type(i)
		data[o + 2] = field.clean_age[i]
		data[o + 3] = 255 if field.count[i] > 0 else 0
	density_image = Image.create_from_data(field.size, field.size, false, Image.FORMAT_RGBA8, data)
	density_texture = ImageTexture.create_from_image(density_image)
	_push_field_globals()


## Tells every shader where the grid is: xy = corner, z = 1 / width (m), w = pollution 0..1.
func _push_field_globals() -> void:
	var width: float = float(field.size) * field.cell_size
	var pollution: float = float(field.remaining) / float(maxi(field.total_trash, 1))
	RenderingServer.global_shader_parameter_set(&"trash_field",
			Vector4(field.origin.x, field.origin.y, 1.0 / width, pollution))


# =============================================================================
# Choosing and building the near field
# =============================================================================

func _render_chunk(cell: int) -> int:
	return (cell / field.size / _chunk_size) * _chunks_per_side + (cell % field.size) / _chunk_size


func _render_rect(chunk: int) -> Rect2i:
	var x: int = (chunk % _chunks_per_side) * _chunk_size
	var z: int = (chunk / _chunks_per_side) * _chunk_size
	return Rect2i(x, z, mini(_chunk_size, field.size - x), mini(_chunk_size, field.size - z))


## Only count the smaller patches when choosing what to draw. Normal-sized
## chunks already have a running total in the field.
func _piece_count(chunk: int) -> int:
	if _chunk_size == field.chunk_size:
		return field.chunk_counts[chunk]
	var rect: Rect2i = _render_rect(chunk)
	var total: int = 0
	for z: int in range(rect.position.y, rect.end.y):
		var row: int = z * field.size
		for x: int in range(rect.position.x, rect.end.x):
			total += field.count[row + x]
	return total


## Picks the chunks nearest the boat that fit in the instance budget.
func _update_near_field(force: bool) -> void:
	var center: Vector2 = _focus_xz()
	var cs_m: float = float(_chunk_size) * field.cell_size
	# The preset's viewing distance still uses full field chunks. Only visit
	# the nearby square, not every small patch in the entire ocean.
	var max_r: float = float(_max_radius_chunks * field.chunk_size) * field.cell_size
	var order := PackedInt64Array()
	var cps: int = _chunks_per_side
	var local: Vector2 = center - field.origin
	var lo := Vector2i(((local - Vector2.ONE * max_r) / cs_m).ceil()) - Vector2i.ONE
	var hi := Vector2i(((local + Vector2.ONE * max_r) / cs_m).floor())
	for cz: int in range(maxi(lo.y, 0), mini(hi.y + 1, cps)):
		for cx: int in range(maxi(lo.x, 0), mini(hi.x + 1, cps)):
			var x0: float = field.origin.x + float(cx) * cs_m
			var z0: float = field.origin.y + float(cz) * cs_m
			var dx: float = maxf(maxf(x0 - center.x, center.x - (x0 + cs_m)), 0.0)
			var dz: float = maxf(maxf(z0 - center.y, center.y - (z0 + cs_m)), 0.0)
			var d: float = sqrt(dx * dx + dz * dz)
			if d > max_r:
				continue
			order.append((int(d * 256.0) << 24) | (cz * cps + cx))
	order.sort()
	var chosen := PackedInt32Array()
	var detail := PackedInt32Array()
	var total: int = 0
	var radius: float = max_r
	for key: int in order:
		var chunk: int = key & 0xFFFFFF
		var c: int = _piece_count(chunk)
		if total + c > _budget:
			radius = float(key >> 24) / 256.0
			break
		total += c
		chosen.append(chunk)
		if float(key >> 24) / 256.0 < look.detail_radius:
			detail.append(chunk)
	chosen.sort()
	detail.sort()
	if not force and chosen == _included and detail == _detail_chunks:
		# Even if we need exactly the same pieces, the fade must follow the boat.
		_has_pending = false
		_set_near_circle(radius, center)
		return
	if force:
		_rebuild_now(chosen, detail, radius, center)
	else:
		_pending_set = chosen
		_pending_detail = detail
		_pending_radius = radius
		_pending_center = center
		_has_pending = true


## Builds a few missing chunks per frame; swaps them in once all are ready.
func _continue_pending() -> void:
	var start: int = Time.get_ticks_usec()
	var budget_us: int = int(look.chunk_build_budget_ms * 1000.0)
	for chunk: int in _pending_set:
		if _chunks.has(chunk):
			continue
		_chunks[chunk] = _build_chunk(chunk)
		if Time.get_ticks_usec() - start > budget_us:
			return
	_has_pending = false
	_rebuild_now(_pending_set, _pending_detail, _pending_radius, _pending_center)


func _rebuild_now(chosen: PackedInt32Array, detail: PackedInt32Array, radius: float, center: Vector2) -> void:
	for chunk: int in chosen:
		if not _chunks.has(chunk):
			_chunks[chunk] = _build_chunk(chunk)
	# Forget chunks that are no longer near (they're rebuilt if we come back).
	for chunk: int in _chunks.keys():
		var at: int = chosen.bsearch(chunk)
		if at == chosen.size() or chosen[at] != chunk:
			_chunks.erase(chunk)
	_included = chosen
	_detail_chunks = detail
	_has_pending = false
	_upload_all()
	_set_near_circle(radius, center)
	stat_chunks = _included.size()


func _set_near_circle(radius: float, center: Vector2) -> void:
	_near_radius = radius
	_near_center = center
	# Fade only the outer half of the available trash, not the clear water
	# in front of it. New Ocean+ starts with a wide, empty turning bay.
	var width: float = minf(look.near_fade_width, radius * 0.5)
	if _chunk_size < field.chunk_size and radius < float(_max_radius_chunks * field.chunk_size) * field.cell_size:
		var nearest: Vector2 = field.nearest_trash(center, radius)
		if nearest.is_finite():
			var span: float = radius - center.distance_to(nearest)
			width = minf(width, maxf(field.cell_size, span * 0.5))
	var fade_start: float = radius - width
	stat_full_size_radius = fade_start
	RenderingServer.global_shader_parameter_set(&"trash_near",
			Vector4(center.x, center.y, fade_start, maxf(radius, fade_start + 0.01)))
	stat_near_radius = radius


## Copies every included chunk's pieces into the per-type MultiMeshes.
func _upload_all() -> void:
	var cs_m: float = float(_chunk_size) * field.cell_size
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for chunk: int in _included:
		var cx: int = chunk % _chunks_per_side
		var cz: int = chunk / _chunks_per_side
		var x0: float = field.origin.x + float(cx) * cs_m
		var z0: float = field.origin.y + float(cz) * cs_m
		lo = Vector2(minf(lo.x, x0), minf(lo.y, z0))
		hi = Vector2(maxf(hi.x, x0 + cs_m), maxf(hi.y, z0 + cs_m))
	var bounds := AABB(Vector3(lo.x - 1.0, -BOUNDS_BELOW, lo.y - 1.0),
			Vector3(hi.x - lo.x + 2.0, BOUNDS_HEIGHT, hi.y - lo.y + 2.0))
	if _included.is_empty():
		bounds = AABB(Vector3.ZERO, Vector3.ONE)
	_bounds = bounds
	_reupload.fill(0)
	_reupload_any = false
	stat_instances = 0
	for chunk: int in _included:
		_chunks[chunk].band = 0 if _detail_chunks.has(chunk) else 1
	for band: int in BANDS:
		for ty: int in types.size():
			_upload_one(band, ty, bounds)
	_reapply_hover()
	_rebuild_sparkles()


## Fills one band's MultiMesh for one trash type.
func _upload_one(band: int, ty: int, bounds: AABB) -> void:
	var buf := PackedFloat32Array()
	var n: int = 0
	for chunk: int in _included:
		var data: ChunkData = _chunks[chunk]
		if data.band != band:
			continue
		var offs: PackedInt32Array = data.offsets
		offs[ty] = n
		data.offsets = offs
		var sh: PackedInt32Array = data.shown
		if sh.size() != types.size():
			sh.resize(types.size())
		sh[ty] = data.keys[ty].size()
		data.shown = sh
		buf.append_array(data.buffers[ty])
		n += data.keys[ty].size()
	var mm: MultiMesh = _mm[band * types.size() + ty]
	mm.instance_count = 0
	mm.custom_aabb = bounds
	mm.instance_count = n
	if n > 0:
		mm.buffer = buf
	_mm_bufs[band * types.size() + ty] = buf
	stat_instances += n


## Works out every piece in one chunk: its transform and custom numbers.
func _build_chunk(chunk: int) -> ChunkData:
	var nt: int = types.size()
	var data := ChunkData.new()
	data.offsets.resize(nt)
	# Pass 1: list the living slots and count pieces per type.
	var slot_keys := PackedInt32Array()
	var slot_types := PackedByteArray()
	var per_type := PackedInt32Array()
	per_type.resize(nt)
	per_type.fill(0)
	var rect: Rect2i = _render_rect(chunk)
	for z: int in range(rect.position.y, rect.end.y):
		for x: int in range(rect.position.x, rect.end.x):
			var ci: int = z * field.size + x
			var bits: int = field.alive[ci]
			if bits == 0:
				continue
			for slot: int in TrashField.SLOTS:
				if (bits >> slot) & 1 == 0:
					continue
				var ty: int = field.slot_type(ci, slot)
				slot_keys.append(ci * TrashField.SLOTS + slot)
				slot_types.append(ty)
				per_type[ty] += 1
	# Pass 2: write each piece into its type's section of one flat array.
	var starts := PackedInt32Array()
	starts.resize(nt)
	var acc: int = 0
	for ty: int in nt:
		starts[ty] = acc
		acc += per_type[ty]
	var cursor: PackedInt32Array = starts.duplicate()
	var flat := PackedFloat32Array()
	flat.resize(acc * STRIDE)
	var sorted_keys := PackedInt32Array()
	sorted_keys.resize(acc)
	for k: int in slot_keys.size():
		var key: int = slot_keys[k]
		var ty: int = slot_types[k]
		var pos: int = cursor[ty]
		cursor[ty] = pos + 1
		sorted_keys[pos] = key
		_write_piece(flat, pos * STRIDE, key, ty)
	for ty: int in nt:
		var a: int = starts[ty]
		var b: int = a + per_type[ty]
		data.buffers.append(flat.slice(a * STRIDE, b * STRIDE))
		data.keys.append(sorted_keys.slice(a, b))
	return data


## One piece's STRIDE floats, written into `flat` at float `o`: its
## transform (a spin around Y, a size, its resting spot) and custom numbers.
func _write_piece(flat: PackedFloat32Array, o: int, key: int, ty: int) -> void:
	var ci: int = key / TrashField.SLOTS
	var slot: int = key % TrashField.SLOTS
	var t: TrashType = types[ty]
	var p: Vector2 = field.slot_position(ci, slot)
	var lk: Vector4 = field.slot_look(ci, slot)
	var sc: float = lerpf(t.scale_range.x, t.scale_range.y, lk.y)
	var c: float = cos(lk.x) * sc
	var s: float = sin(lk.x) * sc
	# Transform rows (a spin around Y, uniform size) then position.
	flat[o] = c
	flat[o + 1] = 0.0
	flat[o + 2] = s
	flat[o + 3] = p.x
	flat[o + 4] = 0.0
	flat[o + 5] = sc
	flat[o + 6] = 0.0
	flat[o + 7] = t.waterline_offset
	flat[o + 8] = -s
	flat[o + 9] = 0.0
	flat[o + 10] = c
	flat[o + 11] = p.y
	# Custom: bob phase, hover (0), paint job, random seed.
	flat[o + 12] = lk.z
	flat[o + 13] = 0.0
	flat[o + 14] = float(paint_index(ty, lk.w))
	flat[o + 15] = lk.w


## Which paint job a piece wears (from its random number).
func paint_index(type_index: int, rnd: float) -> int:
	var jobs: int = clampi(types[type_index].paint_primary.size(), 1, PAINT_JOBS)
	return mini(int(fposmod(rnd * 7.0, 1.0) * float(jobs)), jobs - 1)


func _rebuild_sparkles() -> void:
	var buf := PackedFloat32Array()
	var count: int = 0
	var per: int = maxi(look.sparkles_per_jackpot, 0)
	for ty: int in _jackpot_types:
		for chunk: int in _included:
			var data: ChunkData = _chunks[chunk]
			var keys: PackedInt32Array = data.keys[ty]
			var src: PackedFloat32Array = data.buffers[ty]
			for local: int in keys.size():
				if keys[local] < 0:
					continue
				var o: int = local * STRIDE
				for k: int in per:
					var f: float = float(k) / float(maxi(per, 1))
					buf.append_array(PackedFloat32Array([
						1.0, 0.0, 0.0, src[o + 3],
						0.0, 1.0, 0.0, src[o + 7],
						0.0, 0.0, 1.0, src[o + 11],
						f + src[o + 12] * 0.37, look.sparkle_orbit_radius * (0.7 + 0.6 * f),
						look.sparkle_height * (0.6 + 0.8 * fposmod(f * 3.7, 1.0)), fposmod(f * 5.3 + 0.2, 1.0),
					]))
					count += 1
	_sparkle_mm.instance_count = 0
	_sparkle_mm.custom_aabb = _mm[0].custom_aabb if not _mm.is_empty() else AABB()
	_sparkle_mm.instance_count = count
	if count > 0:
		_sparkle_mm.buffer = buf


# =============================================================================
# Hover highlight
# =============================================================================

## Highlights the piece in (cell index, slot); pass -1 to clear.
func set_hover(cell_index: int, slot: int) -> void:
	var key: int = -1 if cell_index < 0 else cell_index * TrashField.SLOTS + slot
	if key == _hover_key:
		return
	if _hover_key >= 0:
		# Snap any older fading piece down, then let the current one fade.
		if _fade_key >= 0:
			_write_hover(_fade_key, _fade_type, 0.0)
		_fade_key = _hover_key
		_fade_type = _hover_type
		_fade_amount = _hover_amount
	_hover_key = key
	_hover_type = field.slot_type(cell_index, slot) if key >= 0 else -1
	_hover_amount = 0.0
	if key == _fade_key:
		_hover_amount = _fade_amount
		_fade_key = -1


func _animate_hover(delta: float) -> void:
	var speed: float = 1.0 / maxf(feel.hover_fade_time, 0.01)
	if _hover_key >= 0 and _hover_amount < 1.0:
		_hover_amount = minf(_hover_amount + delta * speed, 1.0)
		_write_hover(_hover_key, _hover_type, _ease_out_back(_hover_amount))
	if _fade_key >= 0:
		_fade_amount = maxf(_fade_amount - delta * speed * 1.5, 0.0)
		_write_hover(_fade_key, _fade_type, _fade_amount * _fade_amount)
		if _fade_amount <= 0.0:
			_fade_key = -1


func _reapply_hover() -> void:
	if _hover_key >= 0:
		_write_hover(_hover_key, _hover_type, _ease_out_back(_hover_amount))


func _write_hover(key: int, ty: int, amount: float) -> void:
	var chunk: int = _render_chunk(key / TrashField.SLOTS)
	if ty < 0 or not _chunks.has(chunk) or not _included.has(chunk):
		return
	var data: ChunkData = _chunks[chunk]
	var local: int = data.keys[ty].find(key)
	if local < 0 or local >= _shown(data, ty):
		return
	# Custom number 2 (float 13 of the piece) = how lit its outline is.
	_set_instance_float(data.band * types.size() + ty, data.offsets[ty] + local, 13, amount)


## Hides one piece in our copy of MultiMesh `mi` (a zero transform draws nothing).
func _zero_instance(mi: int, instance: int) -> void:
	var buf: PackedFloat32Array = _mm_bufs[mi]
	var o: int = instance * STRIDE
	if o + STRIDE > buf.size():
		return
	_mm_bufs[mi] = PackedFloat32Array() # (so `buf` is the only owner: no copy)
	for j: int in 12:
		buf[o + j] = 0.0
	_mm_bufs[mi] = buf
	_mark_dirty(mi)


## Sets one number of one piece (0-11 transform, 12-15 custom) in our copy.
func _set_instance_float(mi: int, instance: int, index: int, value: float) -> void:
	var buf: PackedFloat32Array = _mm_bufs[mi]
	var o: int = instance * STRIDE + index
	if o >= buf.size():
		return
	_mm_bufs[mi] = PackedFloat32Array()
	buf[o] = value
	_mm_bufs[mi] = buf
	_mark_dirty(mi)


func _mark_dirty(mi: int) -> void:
	if _mm_is_dirty[mi] == 0:
		_mm_is_dirty[mi] = 1
		_mm_dirty.append(mi)


## Sends every MultiMesh we edited this frame to the GPU (one upload each).
func _flush_instances() -> void:
	for mi: int in _mm_dirty:
		_mm_is_dirty[mi] = 0
		if _mm[mi].instance_count * STRIDE == _mm_bufs[mi].size() and _mm_bufs[mi].size() > 0:
			_mm[mi].buffer = _mm_bufs[mi]
	_mm_dirty.clear()


static func _ease_out_back(t: float) -> float:
	var c1: float = 1.70158
	var u: float = t - 1.0
	return 1.0 + (c1 + 1.0) * u * u * u + c1 * u * u


# =============================================================================
# Loose pieces (flying through the air, sitting on deck)
# =============================================================================

## A standalone, toon-shaded copy of one piece (not floating on the sea).
func make_loose_piece(type_index: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = meshes[type_index]
	mi.material_override = free_materials[type_index]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return mi


## Makes a loose piece look like a particular piece (paint job, size, type).
## `in_hand` = it's held in your first-person hands (always drawn in front).
func dress_loose_piece(mi: MeshInstance3D, type_index: int, paint: int, seed_value: float,
		in_hand: bool = false) -> void:
	mi.mesh = meshes[type_index]
	mi.material_override = view_materials[type_index] if in_hand else free_materials[type_index]
	mi.set_instance_shader_parameter(&"free_custom", Vector4(0.0, 0.0, float(paint), seed_value))


## Paint job + random seed of a piece still in the sea (so its flying copy matches).
func slot_paint(cell_index: int, slot: int, type_index: int) -> Vector2:
	var lk: Vector4 = field.slot_look(cell_index, slot)
	return Vector2(float(paint_index(type_index, lk.w)), lk.w)


## World size of a piece in the sea (its random size roll).
func slot_scale(cell_index: int, slot: int, type_index: int) -> float:
	var t: TrashType = types[type_index]
	return lerpf(t.scale_range.x, t.scale_range.y, field.slot_look(cell_index, slot).y)


## How a piece in the sea is turned (its random spin around "up"), without size.
func slot_rotation(cell_index: int, slot: int) -> Basis:
	return Basis(Vector3.UP, field.slot_look(cell_index, slot).x)
