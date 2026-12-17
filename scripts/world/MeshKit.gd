class_name MeshKit
extends RefCounted
## A tiny "Lego kit" for building chunky low-poly meshes in code.
##
## Every 3D model in the game is original and built from these primitives
## (boxes, cones, cylinders, tori, cloth sheets, raw quads). Usage:
##
##     var kit := MeshKit.new()
##     kit.box(Vector3(0, 1, 0), Vector3(1, 2, 1), Color("ff8800"))
##     var mesh: ArrayMesh = kit.commit()
##
## Each face gets a flat normal (crisp low-poly look) and a vertex color.
## commit() also bakes smoothed normals into CUSTOM0.xyz for the ink-outline
## shader, plus shininess (CUSTOM0.w) and cloth flex weights (UV2).
## Colors are given in normal (sRGB) hex and converted to linear for you.

var _pos := PackedVector3Array()
var _nrm := PackedVector3Array()
var _col := PackedColorArray()
var _uv2 := PackedVector2Array()
var _shiny := PackedFloat32Array()
var _outline_dir := PackedVector3Array()

## Shininess (0..1) given to the next shapes you add (hard specular blob).
var shininess: float = 0.0
## Cloth flex weights for the next shapes (x = billow, y = flutter). Usually zero.
var flex: Vector2 = Vector2.ZERO


func vertex_count() -> int:
	return _pos.size()


## Adds a triangle whose front side points roughly along `facing`.
## (Winding order is fixed up automatically, so you never have to think about it.)
func tri(a: Vector3, b: Vector3, c: Vector3, color: Color, facing: Vector3) -> void:
	_tri_full(a, b, c, color, facing, flex, flex, flex, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)


## Adds a 4-corner face. Corners go around the edge in order (either direction).
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, facing: Vector3) -> void:
	tri(a, b, c, color, facing)
	tri(a, c, d, color, facing)


## An axis-aligned (or rotated) box.
func box(center: Vector3, size: Vector3, color: Color, rot: Basis = Basis.IDENTITY) -> void:
	var h: Vector3 = size * 0.5
	var c: Array[Vector3] = []
	for i: int in 8:
		var local := Vector3(
				h.x if (i & 1) != 0 else -h.x,
				h.y if (i & 2) != 0 else -h.y,
				h.z if (i & 4) != 0 else -h.z)
		c.append(center + rot * local)
	quad(c[1], c[3], c[7], c[5], color, rot.x)
	quad(c[0], c[4], c[6], c[2], color, -rot.x)
	quad(c[2], c[6], c[7], c[3], color, rot.y)
	quad(c[0], c[1], c[5], c[4], color, -rot.y)
	quad(c[4], c[5], c[7], c[6], color, rot.z)
	quad(c[0], c[2], c[3], c[1], color, -rot.z)


## A cylinder, cone (r_top = 0) or truncated cone along `axis`.
## cap_color with alpha 0 means "same as color".
func frustum(base: Vector3, axis: Vector3, height: float, r_bottom: float, r_top: float,
		sides: int, color: Color, cap_bottom: bool = true, cap_top: bool = true,
		cap_color: Color = Color(0, 0, 0, 0)) -> void:
	var up: Vector3 = axis.normalized()
	var ref: Vector3 = Vector3.UP if absf(up.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var u: Vector3 = up.cross(ref).normalized()
	var v: Vector3 = up.cross(u).normalized()
	var top: Vector3 = base + up * height
	var top_col: Color = color if cap_color.a <= 0.0 else cap_color
	for i: int in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		var d0: Vector3 = u * cos(a0) + v * sin(a0)
		var d1: Vector3 = u * cos(a1) + v * sin(a1)
		var b0: Vector3 = base + d0 * r_bottom
		var b1: Vector3 = base + d1 * r_bottom
		var t0: Vector3 = top + d0 * r_top
		var t1: Vector3 = top + d1 * r_top
		quad(b0, b1, t1, t0, color, d0 + d1)
		if cap_bottom and r_bottom > 0.0:
			tri(base, b1, b0, color, -up)
		if cap_top and r_top > 0.0:
			tri(top, t0, t1, top_col, up)


## A donut (e.g. a coil of rope) lying around `axis`.
func torus(center: Vector3, axis: Vector3, major_radius: float, minor_radius: float,
		segments: int, tube_sides: int, color: Color) -> void:
	var up: Vector3 = axis.normalized()
	var ref: Vector3 = Vector3.UP if absf(up.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var u: Vector3 = up.cross(ref).normalized()
	var v: Vector3 = up.cross(u).normalized()
	for i: int in segments:
		var a0: float = TAU * float(i) / float(segments)
		var a1: float = TAU * float(i + 1) / float(segments)
		var r0: Vector3 = u * cos(a0) + v * sin(a0)
		var r1: Vector3 = u * cos(a1) + v * sin(a1)
		var c0: Vector3 = center + r0 * major_radius
		var c1: Vector3 = center + r1 * major_radius
		for j: int in tube_sides:
			var b0: float = TAU * float(j) / float(tube_sides)
			var b1: float = TAU * float(j + 1) / float(tube_sides)
			var p00: Vector3 = c0 + (r0 * cos(b0) + up * sin(b0)) * minor_radius
			var p01: Vector3 = c0 + (r0 * cos(b1) + up * sin(b1)) * minor_radius
			var p10: Vector3 = c1 + (r1 * cos(b0) + up * sin(b0)) * minor_radius
			var p11: Vector3 = c1 + (r1 * cos(b1) + up * sin(b1)) * minor_radius
			var mid: Vector3 = (p00 + p01 + p10 + p11) * 0.25
			quad(p00, p10, p11, p01, color, mid - (c0 + c1) * 0.5)


## A flat polygon fan (e.g. a lid or the inside of a bucket).
func disc(center: Vector3, normal: Vector3, radius: float, sides: int, color: Color) -> void:
	var up: Vector3 = normal.normalized()
	var ref: Vector3 = Vector3.UP if absf(up.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var u: Vector3 = up.cross(ref).normalized()
	var v: Vector3 = up.cross(u).normalized()
	for i: int in sides:
		var a0: float = TAU * float(i) / float(sides)
		var a1: float = TAU * float(i + 1) / float(sides)
		tri(center, center + (u * cos(a0) + v * sin(a0)) * radius,
				center + (u * cos(a1) + v * sin(a1)) * radius, color, up)


## A double-sided cloth sheet (sail, flag...) over a patch P(s, t), s and t in 0..1.
##   point_fn(s, t) -> Vector3     where each point of the sheet is
##   color_fn(s, t) -> Color       color of the cell centered at (s, t)
##   flex_fn(s, t)  -> Vector2     how much that point billows / flutters
## plane_normal: which way the sheet's "front" faces.
func cloth(point_fn: Callable, color_fn: Callable, flex_fn: Callable, nu: int, nv: int,
		plane_normal: Vector3, thickness: float = 0.006) -> void:
	var n: Vector3 = plane_normal.normalized()
	var pts: Array[Vector3] = []
	var flexes: Array[Vector2] = []
	var centroid := Vector3.ZERO
	for j: int in nv + 1:
		for i: int in nu + 1:
			var s: float = float(i) / float(nu)
			var t: float = float(j) / float(nv)
			var p: Vector3 = point_fn.call(s, t)
			var f: Vector2 = flex_fn.call(s, t)
			pts.append(p)
			flexes.append(f)
			centroid += p
	centroid /= float(pts.size())
	# Outline direction for a thin sheet = outward within its own plane, so the
	# ink line traces the cloth's border instead of collapsing.
	var outs: Array[Vector3] = []
	for p: Vector3 in pts:
		var o: Vector3 = p - centroid
		o -= n * o.dot(n)
		outs.append(o.normalized() if o.length_squared() > 1e-8 else n)
	var off: Vector3 = n * (thickness * 0.5)
	for j: int in nv:
		for i: int in nu:
			var i00: int = j * (nu + 1) + i
			var i10: int = i00 + 1
			var i01: int = i00 + (nu + 1)
			var i11: int = i01 + 1
			var col: Color = color_fn.call((float(i) + 0.5) / float(nu), (float(j) + 0.5) / float(nv))
			for side: int in 2:
				var sgn: float = 1.0 if side == 0 else -1.0
				var o: Vector3 = off * sgn
				var facing: Vector3 = n * sgn
				_tri_full(pts[i00] + o, pts[i10] + o, pts[i11] + o, col, facing,
						flexes[i00], flexes[i10], flexes[i11], outs[i00], outs[i10], outs[i11])
				_tri_full(pts[i00] + o, pts[i11] + o, pts[i01] + o, col, facing,
						flexes[i00], flexes[i11], flexes[i01], outs[i00], outs[i11], outs[i01])


## Bakes everything into an ArrayMesh.
func commit() -> ArrayMesh:
	var count: int = _pos.size()
	var mesh := ArrayMesh.new()
	if count == 0:
		return mesh
	# Smoothed normals: average the face normals of all corners at the same spot.
	var sums: Dictionary[Vector3i, Vector3] = {}
	for i: int in count:
		if _outline_dir[i] != Vector3.ZERO:
			continue
		var key: Vector3i = _key(_pos[i])
		var acc: Vector3 = sums.get(key, Vector3.ZERO)
		sums[key] = acc + _nrm[i]
	var custom := PackedFloat32Array()
	custom.resize(count * 4)
	for i: int in count:
		var o: Vector3 = _outline_dir[i]
		if o == Vector3.ZERO:
			var s: Vector3 = sums[_key(_pos[i])]
			o = s.normalized() if s.length_squared() > 1e-10 else _nrm[i]
		custom[i * 4] = o.x
		custom[i * 4 + 1] = o.y
		custom[i * 4 + 2] = o.z
		custom[i * 4 + 3] = _shiny[i]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pos
	arrays[Mesh.ARRAY_NORMAL] = _nrm
	arrays[Mesh.ARRAY_COLOR] = _col
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_CUSTOM0] = custom
	var flags: int = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh


# -----------------------------------------------------------------------------

func _tri_full(a: Vector3, b: Vector3, c: Vector3, color: Color, facing: Vector3,
		fa: Vector2, fb: Vector2, fc: Vector2, oa: Vector3, ob: Vector3, oc: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		return # zero-area triangle: skip
	var pa: Vector3 = a
	var pb: Vector3 = b
	var pc: Vector3 = c
	var flb: Vector2 = fb
	var flc: Vector2 = fc
	var olb: Vector3 = ob
	var olc: Vector3 = oc
	if n.dot(facing) < 0.0:
		pb = c
		pc = b
		flb = fc
		flc = fb
		olb = oc
		olc = ob
		n = -n
	n = n.normalized()
	var lin: Color = color.srgb_to_linear()
	# Godot treats clockwise triangles as front-facing, so emit a, c, b.
	_push(pa, n, lin, fa, oa)
	_push(pc, n, lin, flc, olc)
	_push(pb, n, lin, flb, olb)


func _push(p: Vector3, n: Vector3, col: Color, f: Vector2, o: Vector3) -> void:
	_pos.append(p)
	_nrm.append(n)
	_col.append(col)
	_uv2.append(f)
	_shiny.append(shininess)
	_outline_dir.append(o)


static func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0))
