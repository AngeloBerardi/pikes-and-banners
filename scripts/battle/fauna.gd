class_name Fauna
extends RefCounted
## The wild beasts of the climates: deer, boar, wolves, goats, elk, bears, reindeer, wild horses,
## bison, camels, gazelles, elephants, lions, tigers come sculpted from Beasts; seals, vultures,
## parrots and monkeys are built here with the soft shapes of Figures. They face -z and stand on y = 0, sized in metres.
## UV marks what the shader moves (shaders/fauna.gdshader): LEG the legs, HEAD the neck and head.

const LEG := Vector2(0, 1)
const HEAD := Vector2(0.5, 0)
const WING := Vector2(1, 0)

## who lives in every climate (Mappa.biome): [kind, how many in a herd (least, most), weight]
const HERDS := [
	[["deer", 3, 7, 0.5], ["boar", 2, 5, 0.3], ["wolf", 2, 4, 0.2]],
	[["goat", 5, 11, 0.6], ["sheep", 8, 16, 0.4]],
	[["elk", 2, 4, 0.4], ["bear", 1, 2, 0.2], ["wolf", 3, 6, 0.4]],
	[["reindeer", 6, 14, 0.7], ["seal", 3, 8, 0.3]],
	[["wildhorse", 4, 10, 0.55], ["bison", 4, 10, 0.45]],
	[["camel", 2, 6, 0.65], ["vulture", 2, 5, 0.35]],
	[["gazelle", 6, 14, 0.5], ["elephant", 2, 5, 0.28], ["lion", 2, 5, 0.22]],
	[["parrot", 4, 9, 0.35], ["monkey", 3, 8, 0.4], ["tiger", 1, 2, 0.25]],
]
const KINDS := ["deer", "boar", "wolf", "goat", "sheep", "elk", "bear", "reindeer", "seal", "wildhorse", "bison",
	"camel", "vulture", "gazelle", "elephant", "lion", "parrot", "monkey", "tiger"]

## the herd for a climate, drawn with `r` in 0..1
static func pick(biome: int, r: float) -> Array:
	var rows: Array = HERDS[clampi(biome, 0, HERDS.size() - 1)]
	var left := r
	for row in rows:
		left -= float(row[3])
		if left <= 0.0:
			return row
	return rows[rows.size() - 1]

static func model(kind: String) -> ArrayMesh:
	match kind:
		"seal": return _seal()
		"vulture": return _bird(Color(0.17, 0.13, 0.11), Color(0.72, 0.52, 0.46), 1.0, 0.42)
		"parrot": return _bird(Color(0.82, 0.12, 0.08), Color(0.12, 0.34, 0.78), 0.46, 0.05)
		"monkey": return _monkey()
	var st := Figures._st()
	if kind == "wildhorse":
		st.limb = 7
		Figures.horse(st, Color(0.52, 0.33, 0.16), false, {"saddle": false})
		return st.commit()
	Beasts.put(st, kind if Beasts.has(kind) else "deer")
	return st.commit()

static func _seal() -> ArrayMesh:
	var st := Figures._st()
	var col := Color(0.34, 0.33, 0.35)
	Figures.loft(st, [[Vector3(0, 0.12, 0.85), 0.05, 0.05], [Vector3(0, 0.2, 0.45), 0.2, 0.18], [Vector3(0, 0.3, -0.05), 0.31, 0.3], [Vector3(0, 0.4, -0.45), 0.2, 0.22]], 9, col)
	Figures.ellipsoid(st, Vector3(0, 0.55, -0.62), Vector3(0.16, 0.15, 0.18), col.lightened(0.08), HEAD, 8, 5)
	Figures.ellipsoid(st, Vector3(0, 0.52, -0.8), Vector3(0.08, 0.06, 0.06), Color(0.55, 0.52, 0.5), HEAD, 6, 4)
	for sx in [-1.0, 1.0]:
		Figures.ellipsoid(st, Vector3(sx * 0.1, 0.62, -0.72), Vector3.ONE * 0.027, Color(0.03, 0.03, 0.03), HEAD, 5, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.32, 0.05, -0.2), Vector3(0.2, 0.04, 0.1), col.darkened(0.2), LEG, 6, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.12, 0.08, 0.95), Vector3(0.09, 0.03, 0.17), col.darkened(0.2), Vector2.ZERO, 6, 3)
	return st.commit()

## a standing bird: a drop-shaped body, folded wings in three rows of feathers, a hooked beak
## (vultures bald-headed with a ruff, parrots bright)
static func _bird(body: Color, trim: Color, size: float, bald: float) -> ArrayMesh:
	var st := Figures._st()
	var k := size
	var vulture := bald > 0.2
	var pale := body.lightened(0.16)
	Figures.loft(st, [[Vector3(0, 0.30, 0.34) * k, 0.045 * k, 0.05 * k], [Vector3(0, 0.38, 0.22) * k, 0.12 * k, 0.13 * k], [Vector3(0, 0.49, 0.04) * k, 0.165 * k, 0.19 * k],
		[Vector3(0, 0.62, -0.10) * k, 0.145 * k, 0.165 * k], [Vector3(0, 0.74, -0.18) * k, 0.085 * k, 0.095 * k]], Figures.sides(12), body)
	Figures.ellipsoid(st, Vector3(0, 0.50, -0.08) * k, Vector3(0.13, 0.17, 0.14) * k, pale, Vector2.ZERO, 10, 6)
	if vulture:
		Figures.ellipsoid(st, Vector3(0, 0.735, -0.17) * k, Vector3(0.125, 0.055, 0.115) * k, Color(0.86, 0.82, 0.74), Vector2.ZERO, 10, 5)
	Figures.loft(st, [[Vector3(0, 0.72, -0.18) * k, 0.055 * k, 0.06 * k], [Vector3(0, 0.82, -0.25) * k, (0.045 if vulture else 0.08) * k, (0.05 if vulture else 0.085) * k], [Vector3(0, 0.90, -0.29) * k, 0.065 * k, 0.07 * k]], 9, trim if vulture else body, HEAD)
	Figures.ellipsoid(st, Vector3(0, 0.92, -0.32) * k, Vector3(0.082, 0.082, 0.10) * k, trim if vulture else body, HEAD, 11, 7)
	# the beak: a strong hook above, a short scoop below
	var horn := Color(0.90, 0.76, 0.42) if not vulture else Color(0.80, 0.70, 0.52)
	Figures.loft(st, [[Vector3(0, 0.925, -0.395) * k, 0.040 * k, 0.040 * k], [Vector3(0, 0.915, -0.455) * k, 0.032 * k, 0.034 * k], [Vector3(0, 0.875, -0.490) * k, 0.018 * k, 0.018 * k], [Vector3(0, 0.835, -0.485) * k, 0.003 * k, 0.003 * k]], 8, horn, HEAD)
	Figures.loft(st, [[Vector3(0, 0.880, -0.385) * k, 0.028 * k, 0.018 * k], [Vector3(0, 0.865, -0.440) * k, 0.008 * k, 0.008 * k]], 6, horn.darkened(0.3), HEAD)
	for sx in [-1.0, 1.0]:
		if not vulture:
			Figures.ellipsoid(st, Vector3(sx * 0.062, 0.925, -0.352) * k, Vector3(0.026, 0.036, 0.036) * k, Color(0.95, 0.93, 0.88), HEAD, 7, 4)
		Figures.ellipsoid(st, Vector3(sx * 0.080, 0.935, -0.355) * k, Vector3.ONE * 0.014 * k, Color(0.02, 0.02, 0.02), HEAD, 6, 4)
		# folded wings: coverts, then two rows of long quills that cross over the tail
		Figures.ellipsoid(st, Vector3(sx * 0.155, 0.60, -0.02) * k, Vector3(0.050, 0.125, 0.150) * k, body.lightened(0.04), WING, 9, 5)
		var rows := [[0.0, body.darkened(0.10) if vulture else Color(0.92, 0.74, 0.12), 0.30], [0.035, trim if not vulture else body.darkened(0.30), 0.46], [0.06, (trim.darkened(0.3) if not vulture else body.darkened(0.45)), 0.60]]
		for r in rows.size():
			for q in 3:
				var y := 0.60 - r * 0.060 - q * 0.036
				var root := Vector3(sx * (0.172 - r * 0.012), y, 0.02 + r * 0.05) * k
				var tip := Vector3(sx * (0.12 - r * 0.025), y - 0.16 - q * 0.015, 0.02 + float(rows[r][2]) - q * 0.05) * k
				Figures.loft(st, [[root, 0.014 * k, 0.036 * k], [root.lerp(tip, 0.6), 0.012 * k, 0.034 * k], [tip, 0.003 * k, 0.006 * k]], 6, rows[r][1], WING)
		# legs and three toes
		Figures.loft(st, [[Vector3(sx * 0.075, 0.36, 0.03) * k, 0.055 * k, 0.06 * k], [Vector3(sx * 0.080, 0.22, 0.02) * k, 0.026 * k, 0.028 * k], [Vector3(sx * 0.080, 0.02, 0.0) * k, 0.016 * k, 0.018 * k]], 7, body.darkened(0.2) if vulture else body)
		for q in 3:
			Figures.prism(st, Vector3(sx * 0.080, 0.02, 0.0) * k, Vector3(sx * 0.080 + (q - 1) * 0.055, 0.006, -0.10) * k, Vector2(0.015, 0.013) * k, Vector2(0.006, 0.006) * k, 5, Color(0.42, 0.36, 0.30))
	for q in 4:
		var x := (q - 1.5) * 0.038
		var end := Vector3(x * 1.6, 0.05 if not vulture else 0.14, 0.72 if not vulture else 0.56) * k
		Figures.loft(st, [[Vector3(x * 0.6, 0.33, 0.28) * k, 0.030 * k, 0.012 * k], [Vector3(x, 0.24, 0.44) * k, 0.032 * k, 0.010 * k], [end, 0.008 * k, 0.004 * k]], 6, (trim if q % 2 == 0 else body.darkened(0.12)) if not vulture else body.darkened(0.2))
	return st.commit()

static func _monkey() -> ArrayMesh:
	var st := Figures._st()
	var fur := Color(0.34, 0.22, 0.12)
	var face := Color(0.86, 0.64, 0.46)
	Figures.loft(st, [[Vector3(0, 0.18, 0.1), 0.13, 0.12], [Vector3(0, 0.38, 0.02), 0.15, 0.14], [Vector3(0, 0.58, -0.06), 0.11, 0.1]], 8, fur)
	Figures.ellipsoid(st, Vector3(0, 0.72, -0.1), Vector3(0.12, 0.12, 0.11), fur, HEAD, 8, 5)
	Figures.ellipsoid(st, Vector3(0, 0.7, -0.19), Vector3(0.08, 0.075, 0.04), face, HEAD, 7, 4)
	for sx in [-1.0, 1.0]:
		Figures.ellipsoid(st, Vector3(sx * 0.03, 0.73, -0.23), Vector3.ONE * 0.014, Color(0.03, 0.02, 0.02), HEAD, 4, 3)
		Figures.ellipsoid(st, Vector3(sx * 0.13, 0.74, -0.08), Vector3(0.035, 0.05, 0.025), face, HEAD, 6, 3)
		Figures.prism(st, Vector3(sx * 0.12, 0.52, -0.04), Vector3(sx * 0.2, 0.28, -0.14), Vector2(0.04, 0.04), Vector2(0.03, 0.03), 5, fur, LEG)
		Figures.prism(st, Vector3(sx * 0.2, 0.28, -0.14), Vector3(sx * 0.17, 0.02, -0.18), Vector2(0.03, 0.03), Vector2(0.027, 0.027), 5, fur, LEG)
		Figures.prism(st, Vector3(sx * 0.1, 0.2, 0.06), Vector3(sx * 0.2, 0.22, -0.14), Vector2(0.06, 0.06), Vector2(0.04, 0.04), 5, fur)
		Figures.prism(st, Vector3(sx * 0.2, 0.22, -0.14), Vector3(sx * 0.18, 0.02, -0.04), Vector2(0.04, 0.04), Vector2(0.025, 0.025), 5, fur, LEG)
	Figures.prism(st, Vector3(0, 0.16, 0.2), Vector3(0, 0.34, 0.52), Vector2(0.032, 0.032), Vector2(0.026, 0.026), 5, fur)
	Figures.prism(st, Vector3(0, 0.34, 0.52), Vector3(0.06, 0.66, 0.5), Vector2(0.026, 0.026), Vector2(0.02, 0.02), 5, fur)
	Figures.prism(st, Vector3(0.06, 0.66, 0.5), Vector3(0.12, 0.62, 0.34), Vector2(0.02, 0.02), Vector2(0.012, 0.012), 5, fur)
	return st.commit()

## the material that makes a herd breathe: heads bend to graze, legs shift, wings stir
static func material(ink := true, width := 0.07) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fauna.gdshader")
	if ink and Settings.outline:
		var o := ShaderMaterial.new()
		o.shader = load("res://shaders/fauna_ink.gdshader")
		o.set_shader_parameter("width", width)
		m.next_pass = o
	return m
