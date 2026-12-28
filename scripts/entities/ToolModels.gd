class_name ToolModels
extends RefCounted
## Original, procedurally built tool models (Phase 3): the props your hands
## hold in first person, the deck crane and the conveyor belt.
##
## Hand props are built pointing straight ahead (-Z) from where the hand grips
## them (the origin), +Y up. Sizes are in meters. Colors are art constants.

const WOOD := Color("c18d57")
const WOOD_DARK := Color("7d4e2b")
const GRIP_RED := Color("e8503a")
const PINCER_RED := Color("e23b2e")
const BRASS := Color("f1c84c")
const NET_ROPE := Color("f4e8c9")
const NET_SHADE := Color("d9c79f")
const HOOP_BLUE := Color("2c6fb8")
const MAGNET_RED := Color("e8352a")
const MAGNET_TIP := Color("e9eef2")
const NOZZLE_YELLOW := Color("ffc93c")
const NOZZLE_DARK := Color("394a5a")
const HOSE := Color("5b6e7e")
const HOSE_RING := Color("2f3c48")
const REMOTE_YELLOW := Color("ffd447")
const BUTTON_RED := Color("ff4a3a")
const CRANE_ORANGE := Color("f08a32")
const CRANE_STRIPE := Color("2b1a0e")
const STEEL := Color("b8c6d1")
const STEEL_DARK := Color("6d7f8e")
const CABLE := Color("3a3a40")
const BELT := Color("3d4650")
const BELT_SLAT := Color("6b7a87")
const FRAME_TEAL := Color("2fa79a")
const ROLLER := Color("c9d3da")
const SHELL_CREAM := Color("f7e7cf")
const SHELL_PINK := Color("f2a3a8")
const SCREEN_GREEN := Color("6dff8a")

## Grabber Stick: pole length (grip to pincer tip).
const STICK_LENGTH: float = 1.15
## Where the pincer jaws hinge (and how long they are).
const STICK_JAW_PIVOT := Vector3(0.0, 0.0, -1.06)
const STICK_JAW_LENGTH: float = 0.1
## Scoop Net: pole length (grip to hoop) and hoop size.
const NET_POLE_LENGTH: float = 1.3
const NET_HOOP_RADIUS: float = 0.24
## Where the left hand holds the net pole.
const NET_LEFT_GRIP: float = 0.34
## Vacuum nozzle: length (grip to mouth) and where the left hand holds it.
const NOZZLE_LENGTH: float = 0.62
const NOZZLE_LEFT_GRIP: float = 0.3
const NOZZLE_MOUTH_RADIUS: float = 0.085
## Remote control (crane): where the big red button is.
const REMOTE_BUTTON := Vector3(0.0, 0.035, -0.09)
## Deck crane: mast height, jib lengths, claw finger length.
const CRANE_MAST_HEIGHT: float = 1.55
## The fixed outer jib (a box beam) and, when the arm is pulled all the way in,
## how far the pulley at its tip sits from the jib root.
const CRANE_JIB_OUTER: float = 1.4
const CRANE_JIB_INNER: float = 1.5
## The telescope: nested sections, each sliding out of the one before it by up
## to this much (m). Every section keeps CRANE_STAGE_LENGTH - travel (at least
## a hand-width) tucked inside its parent, so the arm never comes apart.
const CRANE_STAGE_TRAVEL: Array[float] = [1.1, 1.15, 1.15]
const CRANE_STAGE_LENGTH: float = 1.42
const CRANE_FINGER: float = 0.34


# =============================================================================
# Hand props
# =============================================================================

## A wooden reacher-grabber: red rubber grip, brass collar, pincer hinge.
static func stick() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3(0.0, 0.0, 0.1), Vector3.FORWARD, 0.2, 0.024, 0.022, 8, GRIP_RED)
	kit.frustum(Vector3(0.0, 0.0, -0.1), Vector3.FORWARD, 0.95, 0.015, 0.012, 6, WOOD)
	kit.shininess = 0.8
	kit.frustum(Vector3(0.0, 0.0, -0.09), Vector3.FORWARD, 0.03, 0.022, 0.022, 8, BRASS)
	kit.frustum(Vector3(0.0, 0.0, -1.03), Vector3.FORWARD, 0.04, 0.02, 0.02, 8, BRASS)
	kit.shininess = 0.0
	# A trigger under the grip.
	kit.box(Vector3(0.0, -0.035, 0.0), Vector3(0.016, 0.04, 0.05), WOOD_DARK)
	return kit.commit()


## One pincer jaw, hinged at the origin, pointing ahead (-Z).
static func stick_jaw() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, 0.0, -STICK_JAW_LENGTH * 0.5), Vector3(0.018, 0.012, STICK_JAW_LENGTH), PINCER_RED)
	kit.box(Vector3(0.0, -0.008, -STICK_JAW_LENGTH + 0.008), Vector3(0.022, 0.02, 0.018), PINCER_RED)
	return kit.commit()


## A long-handled scoop net: wooden pole, blue hoop, a bag of cream netting.
static func net() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3(0.0, 0.0, 0.12), Vector3.FORWARD, NET_POLE_LENGTH + 0.12, 0.019, 0.016, 6, WOOD)
	kit.frustum(Vector3(0.0, 0.0, 0.1), Vector3.FORWARD, 0.16, 0.024, 0.024, 8, GRIP_RED)
	var hoop_c := Vector3(0.0, 0.0, -NET_POLE_LENGTH - NET_HOOP_RADIUS)
	kit.torus(hoop_c, Vector3.UP, NET_HOOP_RADIUS, 0.016, 16, 4, HOOP_BLUE)
	# The bag: a rounded cone of netting hanging below the hoop, checked like a mesh.
	var bag_point := func(s: float, t: float) -> Vector3:
		var ang: float = s * TAU
		var depth: float = t * 0.3
		var r: float = NET_HOOP_RADIUS * (1.0 - t * t * 0.85)
		return hoop_c + Vector3(cos(ang) * r, -depth, sin(ang) * r)
	var bag_color := func(s: float, t: float) -> Color:
		var checker: bool = (int(s * 16.0) + int(t * 5.0)) % 2 == 0
		return NET_ROPE if checker else NET_SHADE
	var no_flex := func(_s: float, _t: float) -> Vector2:
		return Vector2.ZERO
	kit.cloth(bag_point, bag_color, no_flex, 16, 4, Vector3.UP, 0.004)
	return kit.commit()


## A big cartoon horseshoe magnet, opening forward, with silver tips.
static func magnet() -> ArrayMesh:
	var kit := MeshKit.new()
	var r: float = 0.07
	var thick: float = 0.03
	var segs: int = 9
	# The curved back (behind the hand's fingers), a half circle in the XZ plane.
	for i: int in segs:
		var a0: float = PI * float(i) / float(segs)
		var a1: float = PI * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * r, 0.0, -0.05 + sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0.0, -0.05 + sin(a1) * r)
		kit.bar(p0, p1, thick * 2.0, MAGNET_RED)
	# The two legs, then silver tips.
	for sgn: float in [-1.0, 1.0]:
		kit.box(Vector3(sgn * r, 0.0, -0.13), Vector3(thick * 2.0, thick * 2.0, 0.16), MAGNET_RED)
		kit.shininess = 0.9
		kit.box(Vector3(sgn * r, 0.0, -0.245), Vector3(thick * 2.05, thick * 2.05, 0.07), MAGNET_TIP)
		kit.shininess = 0.0
	return kit.commit()


## A chunky vacuum nozzle with a flared mouth; a ribbed hose trails off
## behind and down (out of view).
static func vacuum() -> ArrayMesh:
	var kit := MeshKit.new()
	var profile := PackedVector2Array([
		# (radius, distance along the nozzle)
		Vector2(0.05, 0.0), Vector2(0.05, 0.18), Vector2(0.055, 0.4),
		Vector2(0.065, 0.52), Vector2(NOZZLE_MOUTH_RADIUS, 0.58), Vector2(NOZZLE_MOUTH_RADIUS + 0.008, NOZZLE_LENGTH),
	])
	var cols := PackedColorArray([NOZZLE_YELLOW, NOZZLE_YELLOW, GRIP_RED, NOZZLE_YELLOW, NOZZLE_DARK])
	kit.lathe(Vector3(0.0, 0.0, 0.0), Vector3.FORWARD, profile, 10, cols, true, false)
	# Dark inside of the mouth.
	kit.disc(Vector3(0.0, 0.0, -NOZZLE_LENGTH + 0.03), Vector3.BACK, NOZZLE_MOUTH_RADIUS * 0.9, 10, HOSE_RING)
	# The hose: ribbed rings curving back and down from the grip.
	var prev := Vector3(0.0, 0.0, 0.02)
	for i: int in 9:
		var t: float = float(i + 1) / 9.0
		var p := Vector3(0.04 * t, -0.42 * t * t, 0.02 + 0.32 * t)
		kit.bar(prev, p, 0.07, HOSE)
		kit.torus(p, (p - prev).normalized(), 0.04, 0.009, 10, 3, HOSE_RING)
		prev = p
	return kit.commit()


## A chunky yellow remote control for the deck crane: stubby antenna, a
## joystick and one BIG red button.
static func remote() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, 0.0, -0.05), Vector3(0.09, 0.045, 0.16), REMOTE_YELLOW)
	kit.box(Vector3(0.0, 0.026, -0.02), Vector3(0.07, 0.006, 0.07), NOZZLE_DARK)
	kit.frustum(Vector3(0.025, 0.025, -0.01), Vector3.UP, 0.035, 0.006, 0.006, 6, NOZZLE_DARK)
	kit.ellipsoid(Vector3(0.025, 0.065, -0.01), Vector3(0.014, 0.014, 0.014), 3, 6, GRIP_RED)
	kit.shininess = 0.6
	kit.frustum(REMOTE_BUTTON + Vector3(0.0, -0.01, 0.0), Vector3.UP, 0.016, 0.024, 0.022, 10, BUTTON_RED)
	kit.shininess = 0.0
	kit.frustum(Vector3(-0.03, 0.02, -0.12), Vector3(0.0, 1.0, -0.4), 0.12, 0.005, 0.003, 5, NOZZLE_DARK)
	kit.ellipsoid(Vector3(-0.03, 0.13, -0.164), Vector3(0.012, 0.012, 0.012), 3, 6, BUTTON_RED)
	return kit.commit()


## The Whirlpool Generator's horn: a big spiral seashell with a brass
## mouthpiece and a teal swirl painted round it. Blow it and the sea spins.
## Held like the remote (origin = in your palm, the bell points ahead/up).
static func horn() -> ArrayMesh:
	var kit := MeshKit.new()
	# The shell: rings that grow along a gentle spiral, cream with pink bands.
	var steps: int = 9
	var prev := Vector3(0.0, 0.0, 0.03)
	for i: int in steps:
		var u: float = float(i + 1) / float(steps)
		var ang: float = u * 2.4
		var here := Vector3(sin(ang) * 0.03 * u, 0.02 + u * 0.06, 0.03 - u * 0.2)
		var r0: float = 0.012 + 0.05 * pow(float(i) / float(steps), 1.4)
		var r1: float = 0.012 + 0.05 * pow(u, 1.4)
		var col: Color = SHELL_PINK if i % 3 == 1 else SHELL_CREAM
		kit.frustum(prev, here - prev, (here - prev).length(), r0, r1, 10, col, i == 0, false)
		prev = here
	# The bell: a wide flared mouth with a dark inside.
	kit.frustum(prev, Vector3(0.0, 0.35, -1.0), 0.04, 0.062, 0.095, 12, SHELL_PINK, false, false)
	var mouth: Vector3 = prev + Vector3(0.0, 0.35, -1.0).normalized() * 0.04
	kit.disc(mouth, Vector3(0.0, 0.35, -1.0), 0.09, 12, Color("5a2b3a"))
	kit.torus(mouth, Vector3(0.0, 0.35, -1.0), 0.095, 0.01, 12, 3, SHELL_CREAM)
	# Little spikes along the spiral, and a teal swirl ribbon.
	for k: int in 4:
		var t: float = 0.3 + float(k) * 0.17
		var p := Vector3(sin(t * 2.4) * 0.03 * t, 0.02 + t * 0.06 + 0.03, 0.03 - t * 0.2)
		kit.frustum(p, Vector3(0.2, 1.0, 0.1), 0.03, 0.012, 0.0, 5, SHELL_CREAM, false, false)
	kit.torus(Vector3(0.0, 0.05, -0.06), Vector3(0.0, 0.3, -1.0), 0.045, 0.008, 12, 3, HOOP_BLUE)
	# The brass mouthpiece at the narrow end (toward you).
	kit.shininess = 0.8
	kit.frustum(Vector3(0.0, 0.0, 0.03), Vector3.BACK, 0.05, 0.012, 0.02, 8, BRASS)
	kit.shininess = 0.0
	return kit.commit()


## Channel Cutter: twin rails and a gold arrow, like the lane on the water.
static func cutter_remote() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, 0.0, -0.05), Vector3(0.11, 0.05, 0.19), FRAME_TEAL)
	kit.box(Vector3(0.0, 0.025, -0.09), Vector3(0.088, 0.012, 0.1), NOZZLE_DARK)
	kit.frustum(REMOTE_BUTTON + Vector3.BACK * 0.04, Vector3.UP, 0.012, 0.023, 0.02, 10, REMOTE_YELLOW)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(side * 0.05, 0.03, -0.105), Vector3(0.012, 0.025, 0.14), SHELL_CREAM)
		kit.bar(Vector3(side * 0.026, 0.037, -0.092), Vector3(0.0, 0.037, -0.12), 0.012, REMOTE_YELLOW)
	return kit.commit()


## The Orbital Laser's remote: a chunky silver handset with a little satellite
## dish on top, a glowing green screen and one big "FIRE" button.
static func laser_remote() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.shininess = 0.5
	kit.box(Vector3(0.0, 0.0, -0.05), Vector3(0.1, 0.05, 0.18), STEEL)
	kit.box(Vector3(0.0, -0.005, 0.03), Vector3(0.105, 0.055, 0.03), STEEL_DARK)
	kit.shininess = 0.0
	# The screen: a crosshair on green.
	kit.box(Vector3(0.0, 0.026, -0.1), Vector3(0.07, 0.004, 0.05), SCREEN_GREEN)
	kit.box(Vector3(0.0, 0.029, -0.1), Vector3(0.05, 0.002, 0.004), NOZZLE_DARK)
	kit.box(Vector3(0.0, 0.029, -0.1), Vector3(0.004, 0.002, 0.036), NOZZLE_DARK)
	# The big button (pressed by your thumb, like the crane's).
	kit.shininess = 0.6
	kit.frustum(REMOTE_BUTTON + Vector3(0.0, -0.01, 0.0), Vector3.UP, 0.016, 0.026, 0.024, 10, BUTTON_RED)
	kit.box(REMOTE_BUTTON + Vector3(0.0, -0.012, 0.0), Vector3(0.07, 0.008, 0.07), REMOTE_YELLOW)
	kit.shininess = 0.0
	# A little dish on a stalk, pointing at the sky.
	kit.frustum(Vector3(0.0, 0.025, -0.13), Vector3.UP, 0.05, 0.006, 0.006, 6, NOZZLE_DARK)
	kit.frustum(Vector3(0.0, 0.075, -0.13), Vector3(0.0, 1.0, -0.3), 0.025, 0.006, 0.04, 10, STEEL, true, false)
	kit.ellipsoid(Vector3(0.0, 0.11, -0.14), Vector3(0.008, 0.008, 0.008), 3, 6, BUTTON_RED)
	return kit.commit()


# =============================================================================
# The deck crane (built around its own pivots)
# =============================================================================

## Base plate and mast (doesn't turn). Origin = on the deck.
static func crane_base() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3.ZERO, Vector3.UP, 0.12, 0.34, 0.3, 10, STEEL_DARK)
	# Striped mast: orange and ink bands, like a real dockside crane.
	var bands: int = 6
	for i: int in bands:
		var y0: float = 0.12 + (CRANE_MAST_HEIGHT - 0.12) * float(i) / float(bands)
		var h: float = (CRANE_MAST_HEIGHT - 0.12) / float(bands)
		kit.box(Vector3(0.0, y0 + h * 0.5, 0.0), Vector3(0.16, h, 0.16),
				CRANE_ORANGE if i % 2 == 0 else CRANE_STRIPE)
	return kit.commit()


## The turning part: cab + outer jib, pointing ahead (-Z). Origin = top of the mast.
static func crane_jib() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, 0.14, 0.08), Vector3(0.36, 0.28, 0.4), CRANE_ORANGE)
	kit.box(Vector3(0.0, 0.2, -0.13), Vector3(0.3, 0.14, 0.02), Color("bfe6f2"))
	kit.box(Vector3(0.0, 0.3, 0.08), Vector3(0.4, 0.04, 0.44), CRANE_STRIPE)
	# Counterweight block behind the cab.
	kit.box(Vector3(0.0, 0.1, 0.38), Vector3(0.34, 0.22, 0.18), STEEL_DARK)
	# Outer jib: a hollow-looking box beam with diagonal bracing.
	var y: float = 0.22
	kit.box(Vector3(0.0, y, -CRANE_JIB_OUTER * 0.5 - 0.1), Vector3(0.16, 0.14, CRANE_JIB_OUTER), CRANE_ORANGE)
	# A dark collar round the mouth the first section slides out of.
	kit.box(Vector3(0.0, y, -CRANE_JIB_OUTER - 0.07), Vector3(0.19, 0.17, 0.07), CRANE_STRIPE)
	for k: int in 5:
		var z: float = -0.25 - float(k) * 0.24
		kit.bar(Vector3(0.085, y - 0.06, z), Vector3(0.085, y + 0.06, z - 0.18), 0.02, CRANE_STRIPE)
		kit.bar(Vector3(-0.085, y - 0.06, z), Vector3(-0.085, y + 0.06, z - 0.18), 0.02, CRANE_STRIPE)
	return kit.commit()


## One section of the telescopic jib (0 = the biggest, sliding out of the
## outer jib; the last one carries the pulley). Each is a little thinner than
## the one it slides out of, with a dark collar round its front end.
## Origin = its back end; it points ahead (-Z).
static func crane_jib_stage(stage: int) -> ArrayMesh:
	var kit := MeshKit.new()
	var last: bool = stage >= CRANE_STAGE_TRAVEL.size() - 1
	var length: float = CRANE_JIB_INNER if last else CRANE_STAGE_LENGTH
	var w: float = 0.13 - 0.022 * float(stage)
	var h: float = 0.115 - 0.019 * float(stage)
	var colors: Array[Color] = [CRANE_ORANGE, STEEL, BRASS]
	kit.box(Vector3(0.0, 0.0, -length * 0.5), Vector3(w, h, length), colors[mini(stage, colors.size() - 1)])
	if last:
		# The pulley head at the tip.
		kit.shininess = 0.7
		kit.frustum(Vector3(-0.05, -0.02, -length), Vector3.RIGHT, 0.1, 0.06, 0.06, 10, STEEL)
		kit.shininess = 0.0
	else:
		kit.box(Vector3(0.0, 0.0, -length + 0.035), Vector3(w + 0.025, h + 0.025, 0.07), CRANE_STRIPE)
	return kit.commit()


## The claw's hub (the fingers hang off it). Origin = where the cable ties on.
static func crane_hub() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3(0.0, -0.16, 0.0), Vector3.UP, 0.16, 0.13, 0.06, 8, CRANE_ORANGE)
	kit.torus(Vector3(0.0, 0.01, 0.0), Vector3.RIGHT, 0.04, 0.012, 8, 3, STEEL_DARK)
	kit.shininess = 0.6
	kit.ellipsoid(Vector3(0.0, -0.17, 0.0), Vector3(0.09, 0.04, 0.09), 3, 8, STEEL)
	kit.shininess = 0.0
	return kit.commit()


## One claw finger, hinged at the origin, hanging down and curling in at the tip.
static func crane_finger() -> ArrayMesh:
	var kit := MeshKit.new()
	# Bows outward (-Z), then curls back in at the tip (+Z).
	var knee := Vector3(0.0, -CRANE_FINGER * 0.6, -0.07)
	var tip := Vector3(0.0, -CRANE_FINGER, 0.03)
	kit.bar(Vector3.ZERO, knee, 0.045, STEEL)
	kit.bar(knee, tip, 0.04, STEEL)
	kit.frustum(tip, Vector3(0.0, -0.3, 1.0), 0.06, 0.022, 0.004, 5, STEEL_DARK)
	return kit.commit()


## A unit cable (1 m long, pointing down): scale its Y to any length.
static func cable() -> ArrayMesh:
	var kit := MeshKit.new()
	kit.frustum(Vector3.ZERO, Vector3.DOWN, 1.0, 0.012, 0.012, 5, CABLE, false, false)
	return kit.commit()


# =============================================================================
# The conveyor belt
# =============================================================================

## The belt's frame and rollers, `length` m long along -Z, `width` m wide.
## Origin = the start of the belt, on its top surface.
static func belt_frame(length: float, width: float) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, -0.035, -length * 0.5), Vector3(width, 0.03, length), BELT)
	for sgn: float in [-1.0, 1.0]:
		kit.box(Vector3(sgn * (width * 0.5 + 0.015), 0.0, -length * 0.5), Vector3(0.03, 0.07, length + 0.04), FRAME_TEAL)
		for k: int in 3:
			var z: float = -length * (0.15 + 0.35 * float(k))
			kit.box(Vector3(sgn * (width * 0.5 + 0.015), -0.08, z), Vector3(0.025, 0.1, 0.025), FRAME_TEAL)
	kit.shininess = 0.7
	for z: float in [0.0, -length]:
		kit.frustum(Vector3(-width * 0.5, -0.03, z), Vector3.RIGHT, width, 0.03, 0.03, 8, ROLLER)
	kit.shininess = 0.0
	return kit.commit()


## One rubber slat of the belt (they ride along it).
static func belt_slat(width: float) -> ArrayMesh:
	var kit := MeshKit.new()
	kit.box(Vector3(0.0, 0.0, 0.0), Vector3(width * 0.94, 0.012, 0.045), BELT_SLAT)
	return kit.commit()
