class_name Gear
extends RefCounted
## What the men hold: weapons and shields, each modelled in its own space (Men.GRIP is where the
## hand closes: +Y toward the point, -Z the edge or the face) and fixed to the bone that carries it.

const STEEL := Color(0.62, 0.65, 0.72)
const EDGE := Color(0.76, 0.79, 0.86)
const WOOD := Figures.WOOD
const GOLD := Figures.GOLD
const LEATHER := Figures.LEATHER
const DARK := Figures.DARK
const TEAM := Figures.TEAM
const ACCENT := Figures.ACCENT
const FACE := Transform3D(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(0, 1, 0))   # +Y looks out of the shield

static func _g(y: float, z := 0.0, x := 0.0) -> Vector3:
	return Vector3(x, 1.0 + y, z)

static func _thin(r: float) -> float:
	return r * [1.0, 1.15, 1.5][Figures.lv()]

## a blade: sections [low edge, high edge, half thickness], sharp on both sides, with flat faces.
## `out`: the way its thickness goes
static func fin(st: Sculpt, rows: Array, col := EDGE, out := Vector3.RIGHT) -> void:
	for j in rows.size() - 1:
		var a: Array = rows[j]
		var b: Array = rows[j + 1]
		var ma: Vector3 = (a[0] + a[1]) * 0.5
		var mb: Vector3 = (b[0] + b[1]) * 0.5
		for s: float in [1.0, -1.0]:
			var ca := ma + out * s * float(a[2])
			var cb := mb + out * s * float(b[2])
			for e in 2:
				var ea: Vector3 = a[e]
				var eb: Vector3 = b[e]
				var n := (cb - ca).cross(ea - ca)
				if n.length_squared() < 1e-12:
					n = (cb - ca).cross(eb - ca)
				n = n.normalized()
				if n.dot(out * s) < 0.0:
					n = -n
				var tone := col if e == 0 else col.darkened(0.10)
				Figures._tri(st, ca, cb, ea, n, n, n, tone, Vector2.ZERO)
				if ea.distance_squared_to(eb) > 1e-8:
					Figures._tri(st, cb, eb, ea, n, n, n, tone, Vector2.ZERO)

static func shaft(st: Sculpt, from: float, to: float, r := 0.0155, col := WOOD) -> void:
	r = _thin(r)
	Figures.prism(st, _g(from), _g(to), Vector2(r, r), Vector2(r * 0.86, r * 0.86), 8, col, Vector2.ZERO, false)

## a cord whose ends are held by two bones
static func cord(st: Sculpt, bone_a: String, a: Vector3, bone_b: String, b: Vector3, r := 0.0035, col := Color(0.88, 0.85, 0.76)) -> void:
	r = _thin(r)
	var ends: Array = []
	for e in 2:
		st.bone = Men.bone(bone_a if e == 0 else bone_b)
		var at := a if e == 0 else b
		var line := PackedInt32Array()
		for k in 3:
			var d := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0))
			line.append(st.vert(at + d * r, d, col))
		ends.append(line)
	for k in 3:
		var j := (k + 1) % 3
		st.face(ends[0][k], ends[0][j], ends[1][j])
		st.face(ends[0][k], ends[1][j], ends[1][k])
	st.bone = -1

# ---------------------------------------------------------------- blades

static func sword(st: Sculpt, long := 0.80, wide := 0.025, hilt := STEEL, grip := 0.0, guard := 0.095) -> void:
	Men.on(st, "weapon")
	var lv := Figures.lv()
	if lv < 2:
		Figures.prism(st, _g(-0.052 - grip), _g(0.055), Vector2(0.0125, 0.016), Vector2(0.0125, 0.016), 8, LEATHER.darkened(0.35))
		Figures.ellipsoid(st, _g(-0.073 - grip), Vector3(0.019, 0.022, 0.026), hilt, Vector2.ZERO, 9, 5)
	Figures.prism(st, _g(0.063, -guard), _g(0.063, guard), Vector2(0.008, 0.009), Vector2(0.008, 0.009), 6, hilt)
	var w: float = wide * [1.0, 1.1, 1.35][lv]
	var tip := 0.07 + long
	fin(st, [[_g(0.07, w), _g(0.07, -w), 0.0055], [_g(0.07 + long * 0.55, w * 0.86), _g(0.07 + long * 0.55, -w * 0.86), 0.0045], [_g(0.07 + long * 0.88, w * 0.66), _g(0.07 + long * 0.88, -w * 0.66), 0.0035], [_g(tip), _g(tip), 0.0]])
	Men.off(st)

## the long sword of the men who break pikes: two lugs above a long ricasso
static func great_sword(st: Sculpt) -> void:
	Men.on(st, "weapon")
	var lv := Figures.lv()
	Figures.prism(st, _g(-0.27), _g(0.06), Vector2(0.014, 0.018), Vector2(0.014, 0.018), 8, LEATHER.darkened(0.3))
	Figures.ellipsoid(st, _g(-0.295), Vector3(0.026, 0.030, 0.032), STEEL, Vector2.ZERO, 9, 5)
	Figures.prism(st, _g(0.075, -0.19), _g(0.075, 0.19), Vector2(0.010, 0.012), Vector2(0.010, 0.012), 6, STEEL.darkened(0.08))
	if lv < 2:
		for s: float in [-1.0, 1.0]:
			Figures.ellipsoid(st, _g(0.075, s * 0.20), Vector3(0.014, 0.018, 0.020), STEEL, Vector2.ZERO, 7, 4)
			fin(st, [[_g(0.21, s * 0.02), _g(0.27, s * 0.02), 0.004], [_g(0.285, s * 0.075), _g(0.29, s * 0.075), 0.0]])
	var w: float = 0.030 * [1.0, 1.1, 1.3][lv]
	fin(st, [[_g(0.08, w * 0.7), _g(0.08, -w * 0.7), 0.007], [_g(0.24, w * 0.7), _g(0.24, -w * 0.7), 0.007], [_g(0.26, w), _g(0.26, -w), 0.006], [_g(1.05, w * 0.82), _g(1.05, -w * 0.82), 0.0045], [_g(1.20), _g(1.20), 0.0]])
	Men.off(st)

## a curved sabre
static func sabre(st: Sculpt, long := 0.78, hilt := GOLD, wide := 0.021, broad := 0.030) -> void:
	Men.on(st, "weapon")
	if Figures.lv() < 2:
		Figures.prism(st, _g(-0.055), _g(0.055), Vector2(0.0125, 0.016), Vector2(0.0125, 0.016), 7, DARK.lightened(0.05))
		Figures.ellipsoid(st, _g(-0.068, -0.010), Vector3(0.018, 0.018, 0.026), hilt, Vector2.ZERO, 8, 4)
	Figures.prism(st, _g(0.060, -0.080), _g(0.060, 0.070), Vector2(0.008, 0.009), Vector2(0.008, 0.009), 6, hilt)
	var rows: Array = []
	var n := 6 if Figures.lv() == 0 else 3
	for k in n + 1:
		var u := float(k) / n
		var mid := 0.17 * u * u * long
		var w: float = lerpf(wide, broad, smoothstep(0.2, 0.72, u)) * (1.0 - smoothstep(0.78, 1.0, u)) * [1.0, 1.1, 1.35][Figures.lv()]
		rows.append([_g(0.065 + long * u, mid + w), _g(0.065 + long * u, mid - w), 0.0045 * (1.0 - u * 0.6)])
	fin(st, rows)
	Men.off(st)

static func machete(st: Sculpt) -> void:
	Men.on(st, "weapon")
	Figures.prism(st, _g(-0.06), _g(0.065), Vector2(0.015, 0.018), Vector2(0.015, 0.018), 6, WOOD)
	fin(st, [[_g(0.06, 0.018), _g(0.06, -0.022), 0.005], [_g(0.34, 0.020), _g(0.34, -0.040), 0.005], [_g(0.50, 0.022), _g(0.50, -0.050), 0.004], [_g(0.62, 0.020), _g(0.60, 0.012), 0.0]])
	Men.off(st)

## steel claws strapped to both fists
static func claws(st: Sculpt) -> void:
	for hand in ["r", "l"]:
		Men.on(st, "weapon" if hand == "r" else "nock")
		Figures.prism(st, _g(-0.05, -0.045), _g(0.05, -0.045), Vector2(0.012, 0.012), Vector2(0.012, 0.012), 5, LEATHER.darkened(0.3))
		for k in [-1, 0, 1]:
			fin(st, [[_g(k * 0.034 - 0.008, -0.05), _g(k * 0.034 + 0.008, -0.05), 0.004], [_g(k * 0.040 - 0.008, -0.17), _g(k * 0.040 + 0.006, -0.17), 0.003], [_g(k * 0.040 - 0.035, -0.27), _g(k * 0.040 - 0.035, -0.27), 0.0]])
	Men.off(st)

# ---------------------------------------------------------------- long arms

static func _socket(st: Sculpt, y: float, col := STEEL) -> void:
	if Figures.lv() < 2:
		Figures.prism(st, _g(y - 0.09), _g(y + 0.02), Vector2(0.0175, 0.0175), Vector2(0.020, 0.020), 7, col.darkened(0.12), Vector2.ZERO, false)

static func spearhead(st: Sculpt, y: float, long := 0.24, wide := 0.032, col := EDGE) -> void:
	_socket(st, y)
	var w: float = wide * [1.0, 1.15, 1.4][Figures.lv()]
	fin(st, [[_g(y, 0.012), _g(y, -0.012), 0.012], [_g(y + long * 0.30, w), _g(y + long * 0.30, -w), 0.009], [_g(y + long * 0.65, w * 0.62), _g(y + long * 0.65, -w * 0.62), 0.006], [_g(y + long), _g(y + long), 0.0]], col)

static func spear(st: Sculpt, below := -0.96, above := 1.30, head := 0.24, wide := 0.032, r := 0.0155, col := WOOD) -> void:
	Men.on(st, "weapon")
	shaft(st, below, above, r, col)
	spearhead(st, above, head, wide)
	if Figures.lv() == 0:
		Figures.prism(st, _g(below - 0.05), _g(below + 0.03), Vector2(0.004, 0.004), Vector2(0.018, 0.018), 7, STEEL.darkened(0.2))
	Men.off(st)

static func pennon(st: Sculpt, y: float, long := 0.42, tall := 0.24, col := TEAM, tip := ACCENT) -> void:
	Men.on(st, "weapon")
	var rows: Array = []
	for k in 4:
		var u := k / 3.0
		var h := tall * 0.5 * (1.0 - u * 0.75)
		# it hangs back along the shaft, whether the lance is up or down
		var drop := Vector3(0.014 * sin(u * 5.0), -0.60 * long * u, -0.012 - 0.76 * long * u)
		rows.append([_g(y + h) + drop, _g(y - h) + drop])
	for k in 3:
		Figures.cloth(st, [rows[k], rows[k + 1]], col if k < 2 else tip, Vector2(0, 0.10 + 0.12 * k), Vector3.RIGHT)
	Men.off(st)

## an axe blade to the front; `big` 1 = a hand axe
static func _axe(st: Sculpt, y: float, big := 1.0, col := EDGE, beard := 0.5) -> void:
	_socket(st, y + 0.07 * big, STEEL.darkened(0.15))
	fin(st, [[_g(y - 0.035 * big, -0.012), _g(y + 0.035 * big, -0.012), 0.013], [_g(y - 0.040 * big, -0.060 * big), _g(y + 0.042 * big, -0.060 * big), 0.008],
		[_g(y - (0.055 + 0.075 * beard) * big, -0.125 * big), _g(y + 0.075 * big, -0.125 * big), 0.004], [_g(y - (0.045 + 0.075 * beard) * big, -0.155 * big), _g(y + 0.062 * big, -0.152 * big), 0.0]], col)

static func axe(st: Sculpt, big := 1.0, long := 0.52, col := EDGE.darkened(0.12)) -> void:
	Men.on(st, "weapon")
	shaft(st, -0.13, long, 0.0150, WOOD.darkened(0.12))
	_axe(st, long - 0.06, big, col)
	Men.off(st)

## the long axe of the north, swung with both hands
static func long_axe(st: Sculpt) -> void:
	Men.on(st, "weapon")
	shaft(st, -0.62, 0.72, 0.0165, WOOD.darkened(0.12))
	_axe(st, 0.64, 1.45, EDGE.darkened(0.08), 0.8)
	Men.off(st)

## axe, point and hook on a tall pole
static func halberd(st: Sculpt, big := 1.0, spike := 0.34, col := EDGE) -> void:
	Men.on(st, "weapon")
	shaft(st, -1.18, 0.84, 0.0165)
	var y := 0.76
	_axe(st, y, 1.35 * big, col, 0.25)
	fin(st, [[_g(y - 0.03, 0.012), _g(y + 0.03, 0.012), 0.010], [_g(y - 0.045, 0.10 * big), _g(y - 0.015, 0.10 * big), 0.005], [_g(y - 0.085, 0.165 * big), _g(y - 0.085, 0.165 * big), 0.0]], col)
	spearhead(st, 0.86, spike, 0.018, col)
	if Figures.lv() == 0:
		for s: float in [-1.0, 1.0]:
			Figures.box(st, _g(0.55, 0, s * 0.0155), Vector3(0.004, 0.34, 0.014), STEEL.darkened(0.2))
	Men.off(st)

## hammer and beak on a stout pole
static func poleaxe(st: Sculpt) -> void:
	Men.on(st, "weapon")
	shaft(st, -1.05, 0.70, 0.0175)
	Figures.prism(st, _g(0.64, -0.02), _g(0.64, -0.125), Vector2(0.024, 0.024), Vector2(0.036, 0.036), 6, STEEL)
	fin(st, [[_g(0.615, 0.015), _g(0.665, 0.015), 0.012], [_g(0.60, 0.09), _g(0.63, 0.09), 0.006], [_g(0.565, 0.155), _g(0.565, 0.155), 0.0]])
	spearhead(st, 0.72, 0.26, 0.018)
	Men.off(st)

static func mace(st: Sculpt, col := STEEL) -> void:
	Men.on(st, "weapon")
	Figures.prism(st, _g(-0.16), _g(0.40), Vector2(0.013, 0.013), Vector2(0.013, 0.013), 7, STEEL.darkened(0.25))
	Figures.prism(st, _g(-0.09), _g(0.05), Vector2(0.017, 0.017), Vector2(0.017, 0.017), 7, LEATHER.darkened(0.3))
	for k in 7 if Figures.lv() == 0 else 4:
		var d := Vector3(cos(TAU * k / (7.0 if Figures.lv() == 0 else 4.0)), 0, sin(TAU * k / (7.0 if Figures.lv() == 0 else 4.0)))
		var o := d.cross(Vector3.UP)
		fin(st, [[_g(0.34) + d * 0.010, _g(0.36) + d * 0.010, 0.004], [_g(0.36) + d * 0.045, _g(0.44) + d * 0.045, 0.005], [_g(0.395) + d * 0.062, _g(0.43) + d * 0.062, 0.002]], col, o)
	Figures.ellipsoid(st, _g(0.475), Vector3(0.016, 0.026, 0.016), col, Vector2.ZERO, 7, 4)
	Men.off(st)

static func obsidian_club(st: Sculpt) -> void:
	Men.on(st, "weapon")
	Figures.prism(st, _g(-0.12), _g(0.14), Vector2(0.015, 0.018), Vector2(0.016, 0.022), 7, WOOD.darkened(0.25))
	Figures.prism(st, _g(0.12), _g(0.62), Vector2(0.014, 0.040), Vector2(0.014, 0.046), 6, WOOD.darkened(0.10))
	for s: float in [-1.0, 1.0]:
		for k in 5 if Figures.lv() < 2 else 2:
			var y := 0.18 + k * (0.095 if Figures.lv() < 2 else 0.24)
			fin(st, [[_g(y, s * 0.036), _g(y + 0.075, s * 0.036), 0.007], [_g(y + 0.012, s * 0.070), _g(y + 0.062, s * 0.070), 0.0]], Color(0.07, 0.07, 0.10))
	Men.off(st)

static func sickle_pole(st: Sculpt) -> void:
	Men.on(st, "weapon")
	shaft(st, -0.96, 0.92, 0.0165)
	_socket(st, 0.92, STEEL.darkened(0.2))
	fin(st, [[_g(0.90, 0.012), _g(0.90, -0.014), 0.008], [_g(1.05, 0.018), _g(1.07, -0.036), 0.006], [_g(1.20, -0.010), _g(1.18, -0.060), 0.004], [_g(1.30, -0.085), _g(1.29, -0.090), 0.0]], EDGE.darkened(0.12))
	fin(st, [[_g(0.98, 0.010), _g(1.02, 0.010), 0.006], [_g(1.00, 0.075), _g(1.00, 0.075), 0.0]], EDGE.darkened(0.12))
	Men.off(st)

static func crook(st: Sculpt) -> void:
	Men.on(st, "weapon")
	shaft(st, -1.02, 0.62, 0.016)
	var pts := [Vector2(0.62, 0.0), Vector2(0.74, -0.02), Vector2(0.82, -0.09), Vector2(0.80, -0.17), Vector2(0.72, -0.19)]
	for k in 4:
		Figures.prism(st, _g(pts[k].x, pts[k].y), _g(pts[k + 1].x, pts[k + 1].y), Vector2(0.015, 0.015), Vector2(0.014, 0.014), 6, WOOD, Vector2.ZERO, false)
	Men.off(st)

static func harpoon(st: Sculpt, trident := false) -> void:
	Men.on(st, "weapon")
	shaft(st, -0.72, 0.88, 0.0155)
	if trident:
		Figures.prism(st, _g(0.90, -0.11), _g(0.90, 0.11), Vector2(0.010, 0.010), Vector2(0.010, 0.010), 5, STEEL.darkened(0.1))
		for z: float in [-0.11, 0.0, 0.11]:
			fin(st, [[_g(0.90, z + 0.009), _g(0.90, z - 0.009), 0.008], [_g(1.08, z + 0.016), _g(1.08, z - 0.016), 0.005], [_g(1.16, z), _g(1.16, z), 0.0]])
	else:
		_socket(st, 0.88)
		fin(st, [[_g(0.88, 0.009), _g(0.88, -0.009), 0.009], [_g(1.02, 0.010), _g(1.02, -0.010), 0.007], [_g(1.00, 0.055), _g(1.04, -0.010), 0.004], [_g(1.20), _g(1.20), 0.0]])
	Men.off(st)

static func javelin(st: Sculpt, spare := true) -> void:
	Men.on(st, "weapon")
	shaft(st, -0.62, 0.70, 0.0110, WOOD.lightened(0.12))
	spearhead(st, 0.70, 0.17, 0.020)
	Men.off(st)
	if spare and Figures.lv() < 2:
		Men.on(st, "nock")
		for k in 2:
			var x := 0.016 if k == 0 else -0.012
			Figures.prism(st, _g(-0.60, 0.01 * k, x), _g(0.66, -0.03 + 0.05 * k, x * 2.0), Vector2(0.009, 0.009), Vector2(0.008, 0.008), 5, WOOD.lightened(0.12), Vector2.ZERO, false)
			fin(st, [[_g(0.66, 0.010 - 0.03 + 0.05 * k, x * 2.0), _g(0.66, -0.010 - 0.03 + 0.05 * k, x * 2.0), 0.006], [_g(0.80, -0.03 + 0.05 * k, x * 2.0), _g(0.80, -0.03 + 0.05 * k, x * 2.0), 0.0]])
		Men.off(st)

# ---------------------------------------------------------------- what flies

## `half`: from the grip to the tip; `back`: how far the tips come back toward the string
static func bow(st: Sculpt, half := 0.80, wood := WOOD, recurve := 0.0) -> void:
	Men.on(st, "off")
	var brace := 0.16
	var n := 6 if Figures.lv() == 0 else 3
	for s: float in [-1.0, 1.0]:
		var rings: Array = []
		for k in n + 1:
			var u := float(k) / n
			var z := brace * 0.98 * u * u - recurve * (0.35 * sin(u * PI) * 0.4 + smoothstep(0.72, 1.0, u) * 0.55 * brace)
			var r := lerpf(0.0155, 0.0065, u)
			rings.append([_g(s * half * u, z), _thin(r) * 0.86, _thin(r) * 1.05])
		Figures.loft(st, rings, Figures.sides(7), wood)
	if Figures.lv() < 2:
		Figures.prism(st, _g(-0.055), _g(0.055), Vector2(0.0185, 0.020), Vector2(0.0185, 0.020), 8, LEATHER.darkened(0.2))
	Men.off(st)
	if Figures.lv() < 2:
		var tip := brace * 0.98 - recurve * 0.55 * brace
		cord(st, "off", _g(half * 0.985, tip), "nock", Men.GRIP)
		cord(st, "off", _g(-half * 0.985, tip), "nock", Men.GRIP)
		Men.on(st, "arrow")
		_arrow(st, 0.74)
		Men.off(st)

static func _arrow(st: Sculpt, long: float, from := Vector3(0, 1, 0), way := Vector3.UP) -> void:
	Figures.prism(st, from, from + way * long, Vector2(0.0042, 0.0042), Vector2(0.0042, 0.0042), 4, WOOD.lightened(0.2), Vector2.ZERO, false)
	if Figures.lv() == 0:
		var side := way.cross(Vector3(0.3, 0.2, 0.9)).normalized()
		for k in 3:
			var d := side.rotated(way, TAU * k / 3.0)
			Figures.cloth(st, [[from + way * 0.02, from + way * 0.02 + d * 0.016], [from + way * 0.13, from + way * 0.11 + d * 0.016]], Color(0.90, 0.87, 0.80), Vector2.ZERO, way.cross(d))
		fin(st, [[from + way * long - side * 0.008, from + way * long + side * 0.008, 0.004], [from + way * (long + 0.05), from + way * (long + 0.05), 0.0]], EDGE, way.cross(side))

## arrows on the back (or at the saddle: `at` and the bone)
static func quiver(st: Sculpt, col := LEATHER, bone := "spine_03", at := Vector3(0.085, 1.045, 0.205), top := Vector3(0.215, 1.475, 0.245)) -> void:
	Men.on(st, bone)
	Figures.loft(st, [[at, 0.036, 0.030], [at.lerp(top, 0.5), 0.046, 0.038], [top, 0.054, 0.045]], Figures.sides(9), col, Vector2.ZERO, true)
	if Figures.lv() < 2:
		var way := (top - at).normalized()
		Figures.loft(st, [[top - way * 0.035, 0.058, 0.049], [top + way * 0.004, 0.058, 0.049]], Figures.sides(9), col.darkened(0.3), Vector2.ZERO, true)
		if Figures.lv() == 0:
			for k in 6:
				var o := Vector3(cos(k * 1.9) * 0.026, 0, sin(k * 1.9) * 0.020)
				var q := top + o
				Figures.prism(st, q, q + way * (0.13 + 0.02 * (k % 3)), Vector2(0.004, 0.004), Vector2(0.004, 0.004), 4, WOOD.lightened(0.2), Vector2.ZERO, false)
				Figures.cloth(st, [[q + way * 0.045, q + way * 0.055 + o.normalized() * 0.018], [q + way * 0.12, q + way * 0.115 + o.normalized() * 0.018]], Color(0.90, 0.87, 0.80) if k % 2 == 0 else TEAM, Vector2.ZERO, way.cross(o))
		if bone == "spine_03":
			# the strap across the breast
			Figures.cloth(st, [[Vector3(0.115, 1.452, -0.030), Vector3(0.085, 1.462, -0.030)], [Vector3(0.080, 1.375, -0.122), Vector3(0.050, 1.390, -0.120)], [Vector3(-0.030, 1.255, -0.156), Vector3(-0.055, 1.272, -0.153)], [Vector3(-0.135, 1.130, -0.118), Vector3(-0.155, 1.150, -0.108)]], col.darkened(0.25), Vector2.ZERO, Vector3.FORWARD)
		else:
			Figures.prism(st, at + Vector3(0, 0.1, 0), at + Vector3(-0.05, 0.4, 0), Vector2(0.01, 0.006), Vector2(0.01, 0.006), 4, col.darkened(0.3))
	Men.off(st)

static func crossbow(st: Sculpt, heavy := false) -> void:
	Men.on(st, "weapon")
	var wood := WOOD.darkened(0.12 if heavy else 0.0)
	Figures.loft(st, [[_g(-0.24, -0.030), 0.018, 0.030], [_g(-0.10, -0.016), 0.019, 0.026], [_g(0.02, -0.004), 0.017, 0.019], [_g(0.20, 0.0), 0.021, 0.024], [_g(0.47, 0.004), 0.018, 0.020]], Figures.sides(8), wood)
	var half := 0.36 if heavy else 0.31
	var lath := STEEL.darkened(0.15) if heavy else WOOD.darkened(0.35)
	for s: float in [-1.0, 1.0]:
		var rings: Array = []
		for k in 4:
			var u := k / 3.0
			rings.append([Vector3(s * half * u, 1.45 - 0.085 * u * u, 0.012), _thin(lerpf(0.017, 0.008, u)), _thin(lerpf(0.017, 0.009, u))])
		Figures.loft(st, rings, Figures.sides(6), lath)
	if Figures.lv() < 2:
		# stirrup, nut and tickler
		Figures.prism(st, _g(0.47, 0.0, -0.035), _g(0.56, 0.0, -0.030), Vector2(0.006, 0.006), Vector2(0.006, 0.006), 5, STEEL.darkened(0.2))
		Figures.prism(st, _g(0.47, 0.0, 0.035), _g(0.56, 0.0, 0.030), Vector2(0.006, 0.006), Vector2(0.006, 0.006), 5, STEEL.darkened(0.2))
		Figures.prism(st, _g(0.56, 0.0, -0.033), _g(0.56, 0.0, 0.033), Vector2(0.007, 0.007), Vector2(0.007, 0.007), 5, STEEL.darkened(0.2))
		Figures.prism(st, _g(0.13, -0.02), _g(-0.05, -0.055), Vector2(0.005, 0.007), Vector2(0.005, 0.005), 4, STEEL.darkened(0.25))
		_arrow(st, 0.30, _g(0.21, 0.030))
	Men.off(st)
	if Figures.lv() < 2:
		for s: float in [-1.0, 1.0]:
			cord(st, "weapon", Vector3(s * half * 0.97, 1.37, 0.014), "nock", Vector3(0, 1.20, 0.030), 0.004)

## an early gun: an iron barrel with bands on a wooden stock, the match smoking
static func handgun(st: Sculpt, long := 0.62, bands := DARK) -> void:
	Men.on(st, "weapon")
	Figures.loft(st, [[_g(-0.30, -0.035), 0.016, 0.036], [_g(-0.12, -0.020), 0.017, 0.026], [_g(0.02, -0.004), 0.016, 0.019], [_g(0.40, -0.002), 0.018, 0.018], [_g(0.40 + long * 0.35, 0.0), 0.014, 0.014]], Figures.sides(8), WOOD)
	Figures.prism(st, _g(0.06, 0.022), _g(0.10 + long, 0.024), Vector2(0.0185, 0.0185), Vector2(0.0155, 0.0155), 9, DARK.lightened(0.18))
	if Figures.lv() < 2:
		for k in 4:
			var y := 0.12 + (long - 0.04) * k / 3.0
			Figures.prism(st, _g(y, 0.018), _g(y + 0.022, 0.018), Vector2(0.024, 0.026), Vector2(0.024, 0.026), 9, bands)
		Figures.prism(st, _g(0.09, 0.03, 0.02), _g(0.02, 0.065, 0.025), Vector2(0.005, 0.005), Vector2(0.005, 0.005), 4, STEEL.darkened(0.3))
		Figures.ellipsoid(st, _g(0.02, 0.068, 0.025), Vector3(0.009, 0.009, 0.009), Color(1.0, 0.55, 0.2), Vector2.ZERO, 5, 3)
	Men.off(st)

static func blowpipe(st: Sculpt) -> void:
	Men.on(st, "weapon")
	Figures.prism(st, _g(-0.03), _g(1.05), Vector2(0.0125, 0.0125), Vector2(0.0105, 0.0105), 7, TroopModels.BAMBOO, Vector2.ZERO, false)
	if Figures.lv() == 0:
		for k in 5:
			Figures.prism(st, _g(0.10 + k * 0.21), _g(0.112 + k * 0.21), Vector2(0.0145, 0.0145), Vector2(0.0145, 0.0145), 7, TroopModels.BAMBOO.darkened(0.3))
	Men.off(st)

static func sling(st: Sculpt) -> void:
	Men.on(st, "weapon")
	var pouch := _g(-0.40, 0.06)
	for x: float in [-0.006, 0.006]:
		Figures.prism(st, _g(0.0, 0.0, x), pouch + Vector3(x * 3.0, 0, 0), Vector2(0.004, 0.004), Vector2(0.004, 0.004), 3, LEATHER.lightened(0.2), Vector2.ZERO, false)
	Figures.ellipsoid(st, pouch, Vector3(0.036, 0.026, 0.030), LEATHER, Vector2.ZERO, 7, 4)
	Men.off(st)

## a clay pot of fire, its wick burning
static func firepot(st: Sculpt) -> void:
	for hand in ["weapon", "nock"] if Figures.lv() < 2 else ["weapon"]:
		Men.on(st, hand)
		Figures.ellipsoid(st, _g(0.05, -0.02), Vector3(0.062, 0.066, 0.062), TroopModels.CLAY, Vector2.ZERO, 10, 6)
		Figures.prism(st, _g(0.10, -0.02), _g(0.15, -0.02), Vector2(0.022, 0.022), Vector2(0.018, 0.018), 7, TroopModels.CLAY.darkened(0.2))
		if Figures.lv() < 2:
			Figures.ellipsoid(st, _g(0.175, -0.02), Vector3(0.014, 0.028, 0.014), Color(1.0, 0.55, 0.2), Vector2.ZERO, 6, 4)
	Men.off(st)

# ---------------------------------------------------------------- shields

## a heater: curved round the body, pointed below, with a stripe, an iron rim and a boss of nails
static func heater(st: Sculpt, h := 0.66, w := 0.50, field := TEAM, pale := ACCENT, back := LEATHER) -> void:
	Men.on(st, "off", Transform3D(Basis.IDENTITY, Vector3(0, 1.0, 0)))
	var rows := [[0.50, 0.50], [0.30, 0.50], [0.10, 0.495], [-0.08, 0.46], [-0.24, 0.375], [-0.38, 0.235], [-0.47, 0.085], [-0.50, 0.0]]
	var cols := [-1.0, -0.62, -0.26, 0.26, 0.62, 1.0]
	if Figures.lv() == 1:
		rows = [[0.50, 0.50], [0.10, 0.495], [-0.24, 0.375], [-0.50, 0.0]]
		cols = [-1.0, -0.28, 0.28, 1.0]
	elif Figures.lv() == 2:
		rows = [[0.50, 0.50], [-0.10, 0.45], [-0.50, 0.0]]
		cols = [-1.0, 0.0, 1.0]
	var bend := w * 0.24
	var at := func(r: Array, u: float, z: float) -> Vector3:
		var x := u * float(r[1]) * w
		return Vector3(x, float(r[0]) * h, bend * pow(x / (w * 0.5), 2.0) + z)
	for side in 2 if Figures.lv() < 2 else 1:
		for k in cols.size() - 1:
			var grid: Array = []
			for r in rows:
				grid.append([at.call(r, cols[k], 0.0 if side == 0 else 0.014), at.call(r, cols[k + 1], 0.0 if side == 0 else 0.014)])
			var mid: float = (cols[k] + cols[k + 1]) * 0.5
			Figures.cloth(st, grid, back if side == 1 else (pale if absf(mid) < 0.1 and Figures.lv() < 2 else field), Vector2.ZERO, Vector3.FORWARD if side == 0 else Vector3.BACK)
	if Figures.lv() < 2:
		var rim: Array = []
		for k in cols.size():
			rim.append(at.call(rows[0], cols[k], 0.006))
		for r in range(1, rows.size()):
			rim.append(at.call(rows[r], 1.0, 0.006))
		for r in range(rows.size() - 2, 0, -1):
			rim.append(at.call(rows[r], -1.0, 0.006))
		for k in rim.size():
			Figures.prism(st, rim[k], rim[(k + 1) % rim.size()], Vector2(0.0125, 0.0125), Vector2(0.0125, 0.0125), 5, STEEL.darkened(0.12), Vector2.ZERO, false)
	if Figures.lv() == 0:
		for y: float in [0.13, -0.05]:
			Figures.prism(st, Vector3(-0.07, y * h * 2.0, 0.025), Vector3(0.07, y * h * 2.0, 0.025), Vector2(0.004, 0.016), Vector2(0.004, 0.016), 4, LEATHER.darkened(0.35))
	Men.off(st)

## a round shield: domed, quartered in the two colours, an iron rim and boss
static func round_shield(st: Sculpt, r := 0.30, dome := 0.055, boss := STEEL, field := TEAM, other := ACCENT) -> void:
	Men.on(st, "off", FACE)
	var prof := [Vector2(r * 0.985, 0.0), Vector2(r * 0.72, dome * 0.55), Vector2(r * 0.40, dome * 0.90), Vector2(r * 0.17, dome)]
	if Figures.lv() == 2:
		Figures.lathe(st, Vector3.ZERO, [Vector2(r, 0.0), Vector2(0.0, dome)], 12, field)
	else:
		for k in 4:
			Figures.lathe(st, Vector3.ZERO, prof, 5, field if k % 2 == 0 else other, Vector2.ZERO, 1.0, TAU * (k * 0.25 + 0.125), TAU * 0.25)
		Figures.lathe(st, Vector3.ZERO, [Vector2(r * 1.012, -0.012), Vector2(r * 1.02, 0.004), Vector2(r * 0.94, 0.020)], 14, STEEL.darkened(0.1))
		Figures.lathe(st, Vector3.ZERO, [Vector2(r * 0.19, dome - 0.004), Vector2(r * 0.185, dome + 0.014), Vector2(r * 0.12, dome + 0.038), Vector2(0.0, dome + 0.050)], 12, boss)
		Figures.lathe(st, Vector3(0, -0.012, 0), [Vector2(0.0, 0.0), Vector2(r, 0.0)], 14, LEATHER)
		if Figures.lv() == 0:
			for k in 8:
				var a := TAU * (k + 0.5) / 8.0
				Figures.ellipsoid(st, Vector3(cos(a) * r * 0.86, dome * 0.30 + 0.006, sin(a) * r * 0.86), Vector3(0.008, 0.006, 0.008), boss, Vector2.ZERO, 6, 3)
	Men.off(st)

## a long shield of hide on a stick, with its lacing
static func hide_shield(st: Sculpt, h := 0.92, w := 0.48, col := Color(0.55, 0.40, 0.26), pale := Color(0.88, 0.82, 0.68)) -> void:
	Men.on(st, "off")
	var n := 7 if Figures.lv() == 0 else 4
	var c := 7 if Figures.lv() == 0 else 3
	var rows: Array = []
	for j in n:
		var v := -1.0 + 2.0 * j / (n - 1)
		var half := w * 0.5 * pow(maxf(0.0, 1.0 - pow(absf(v), 2.6)), 0.5)
		var line: Array = []
		for i in c:
			var u := -1.0 + 2.0 * i / (c - 1)
			line.append(_g(v * h * 0.5, 0.07 * u * u - 0.02 * (1.0 - v * v), u * half))
		rows.append(line)
	Figures.cloth(st, rows, col, Vector2.ZERO, Vector3.FORWARD)
	if Figures.lv() < 2:
		for x: float in [-0.055, 0.055]:
			Figures.cloth(st, [[_g(h * 0.40, -0.024, x - 0.016), _g(h * 0.40, -0.024, x + 0.016)], [_g(0.0, -0.028, x - 0.016), _g(0.0, -0.028, x + 0.016)], [_g(-h * 0.40, -0.024, x - 0.016), _g(-h * 0.40, -0.024, x + 0.016)]], pale, Vector2.ZERO, Vector3.FORWARD)
		Figures.prism(st, _g(-h * 0.56, 0.03), _g(h * 0.56, 0.03), Vector2(0.011, 0.011), Vector2(0.011, 0.011), 6, WOOD)
	Men.off(st)

## the great shield of the crossbowmen, slung on the back
static func pavise(st: Sculpt, bone := "spine_02", field := TEAM, pale := ACCENT) -> void:
	Men.on(st, bone)
	var rows: Array = []
	var ys := [1.52, 1.46, 1.05, 0.64] if Figures.lv() < 2 else [1.50, 0.64]
	for y: float in ys:
		var w := 0.235 if y < 1.5 else 0.17
		var line: Array = []
		for k in 7 if Figures.lv() == 0 else 3:
			var u := -1.0 + 2.0 * k / (6.0 if Figures.lv() == 0 else 2.0)
			line.append(Vector3(u * w, y, 0.235 + 0.035 * (1.0 - u * u) - 0.02 * absf(y - 1.05)))
		rows.append(line)
	Figures.cloth(st, rows, field, Vector2.ZERO, Vector3.BACK)
	if Figures.lv() < 2:
		Figures.cloth(st, [[Vector3(-0.05, 1.50, 0.268), Vector3(0.05, 1.50, 0.268)], [Vector3(-0.05, 1.05, 0.277), Vector3(0.05, 1.05, 0.277)], [Vector3(-0.05, 0.655, 0.268), Vector3(0.05, 0.655, 0.268)]], pale, Vector2.ZERO, Vector3.BACK)
		for s: float in [-1.0, 1.0]:
			Figures.prism(st, Vector3(s * 0.235, 1.46, 0.232), Vector3(s * 0.235, 0.64, 0.226), Vector2(0.010, 0.010), Vector2(0.010, 0.010), 5, STEEL.darkened(0.2), Vector2.ZERO, false)
	Men.off(st)

# ---------------------------------------------------------------- what hangs from a man

## sword in its scabbard and a purse
static func hip(st: Sculpt, scabbard := true, purse := true, col := DARK.lerp(LEATHER, 0.55)) -> void:
	if Figures.lv() > 1:
		return
	if scabbard:
		Men.on(st, "pelvis")
		Figures.prism(st, Vector3(-0.215, 1.030, -0.055), Vector3(-0.300, 0.500, 0.230), Vector2(0.011, 0.026), Vector2(0.008, 0.017), 6, col)
		Figures.prism(st, Vector3(-0.300, 0.500, 0.230), Vector3(-0.312, 0.430, 0.268), Vector2(0.010, 0.018), Vector2(0.002, 0.003), 6, GOLD.darkened(0.2))
		if Figures.lv() == 0:
			Figures.prism(st, Vector3(-0.213, 1.040, -0.060), Vector3(-0.206, 1.085, -0.084), Vector2(0.014, 0.028), Vector2(0.014, 0.028), 6, GOLD.darkened(0.2))
		Men.off(st)
	if purse and Figures.lv() == 0:
		Men.on(st, "pelvis")
		Figures.loft(st, [[Vector3(0.185, 1.022, -0.050), 0.026, 0.020], [Vector3(0.205, 0.975, -0.050), 0.036, 0.034], [Vector3(0.208, 0.930, -0.050), 0.034, 0.032], [Vector3(0.206, 0.908, -0.050), 0.016, 0.016]], 8, LEATHER.darkened(0.15))
		Men.off(st)

static func bandolier(st: Sculpt, pots := GOLD) -> void:
	Men.on(st, "spine_03")
	Figures.cloth(st, [[Vector3(-0.115, 1.458, -0.030), Vector3(-0.080, 1.466, -0.030)], [Vector3(-0.080, 1.375, -0.126), Vector3(-0.045, 1.392, -0.126)], [Vector3(0.030, 1.255, -0.162), Vector3(0.062, 1.275, -0.158)], [Vector3(0.135, 1.120, -0.124), Vector3(0.160, 1.145, -0.112)]], LEATHER.darkened(0.3), Vector2.ZERO, Vector3.FORWARD)
	if Figures.lv() == 0:
		for k in 5:
			var u := k / 4.0
			var p := Vector3(lerpf(-0.075, 0.135, u), lerpf(1.355, 1.105, u), -0.142 - 0.026 * sin(u * PI))
			Figures.prism(st, p + Vector3(0, 0.022, 0), p - Vector3(0, 0.030, 0), Vector2(0.012, 0.012), Vector2(0.012, 0.012), 7, pots)
	Men.off(st)
