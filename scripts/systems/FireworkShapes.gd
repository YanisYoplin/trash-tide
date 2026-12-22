class_name FireworkShapes
extends RefCounted
## The shapes fireworks burst into (Fireworks draws them). Pure math, so the
## tests can check it.

enum Shape { BALL, RING, WILLOW, STAR, HEART, FISH }


## Which way each spark of a shape flies (length 1 = the edge of the burst).
static func directions(shape: int, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4000 + shape
	for i: int in count:
		var u: float = (float(i) + 0.5) / float(count)
		match shape:
			Shape.RING:
				# Two crossed rings, like a cartoon atom.
				var a: float = u * TAU * 2.0
				var ring := Vector3(cos(a), sin(a) * 0.35, sin(a))
				out.append(ring.rotated(Vector3.FORWARD, 0.6 if u < 0.5 else -0.6))
			Shape.STAR:
				# Five points, drawn as an outline.
				out.append(_star_point(u) * rng.randf_range(0.94, 1.0))
			Shape.HEART:
				var t: float = u * TAU
				out.append(Vector3(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2.0 * t) \
						- 2.0 * cos(3.0 * t) - cos(4.0 * t), 0.0) / 16.5)
			Shape.FISH:
				out.append(_fish_point(u))
			_:
				# Evenly spread over a ball (the "sunflower" pattern).
				var y: float = 1.0 - 2.0 * u
				var r: float = sqrt(maxf(1.0 - y * y, 0.0))
				var g: float = float(i) * 2.39996
				var d := Vector3(cos(g) * r, y, sin(g) * r)
				var inner: float = 0.5 if i % 3 == 0 else 1.0
				if shape == Shape.WILLOW:
					inner = rng.randf_range(0.35, 1.0)
					d.y = absf(d.y) * 0.8 + 0.15
				out.append(d * inner)
	return out


static func _star_point(u: float) -> Vector3:
	var corners: float = u * 10.0
	var k: int = int(corners)
	var a0: float = PI * 0.5 + TAU * float(k) / 10.0
	var a1: float = PI * 0.5 + TAU * float(k + 1) / 10.0
	var p0 := Vector2.from_angle(a0) * (1.0 if k % 2 == 0 else 0.42)
	var p1 := Vector2.from_angle(a1) * (0.42 if k % 2 == 0 else 1.0)
	var p: Vector2 = p0.lerp(p1, corners - float(k))
	return Vector3(p.x, p.y, 0.0)


## A cartoon fish: an oval body, a forked tail and one eye.
static func _fish_point(u: float) -> Vector3:
	if u < 0.06:
		var e: float = u / 0.06 * TAU
		return Vector3(0.52 + cos(e) * 0.05, 0.1 + sin(e) * 0.05, 0.0)
	if u < 0.7:
		var a: float = (u - 0.06) / 0.64 * TAU
		return Vector3(0.18 + cos(a) * 0.72, sin(a) * 0.42, 0.0)
	# The tail: from the body out to both tips and back.
	var tail: PackedVector2Array = [Vector2(-0.52, 0.06), Vector2(-1.0, 0.45), Vector2(-0.84, 0.0),
			Vector2(-1.0, -0.45), Vector2(-0.52, -0.06)]
	var t: float = (u - 0.7) / 0.3 * 4.0
	var k: int = mini(int(t), 3)
	var p: Vector2 = tail[k].lerp(tail[k + 1], t - float(k))
	return Vector3(p.x, p.y, 0.0)
