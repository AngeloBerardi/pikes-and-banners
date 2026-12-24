class_name Figures
extends RefCounted
## People and animals for the soldier shader: lofted bodies with smooth normals, turned helmets,
## curved shields, and the horse sculpted with Blender (tools/make_horse.py). Faces -Z, a man is
## about 1.8 tall. Markers the shader recolours per man: magenta = team, cyan = team accent, skin
## tone, yellow = hair, orange = beard (some men have none), alpha 0.85 = a horse's hide.
## UV.x = 1 on the weapon and its arm (thrust); UV.y = 1 on animals' legs (simple swing); the rig
## of people and horses is in UV2 (see Sculpt and shaders/soldier_anim.gdshaderinc).
## `level` picks the detail: 0 near, 1 middle, 2 far.

const TEAM := Color(1, 0, 1)
const ACCENT := Color(0, 1, 1)
const SKIN := Color(0.86, 0.68, 0.52)
const HAIR := Color(1, 1, 0)
const BEARD := Color(1, 0.5, 0)
const STEEL := Color(0.60, 0.63, 0.70)
const MAIL := Color(0.52, 0.54, 0.57)
const DARK := Color(0.22, 0.2, 0.19)
const HOSE := Color(0.48, 0.39, 0.29)
const BOOT := Color(0.36, 0.24, 0.15)
const LEATHER := Color(0.42, 0.3, 0.2)
const WOOD := Color(0.48, 0.33, 0.2)
const GOLD := Color(0.92, 0.75, 0.3)
const CLOTH := Color(0.55, 0.5, 0.42)
const SLIT := Color(0.07, 0.06, 0.06)
const ARM := Vector2(1, 0)
const LEG := Vector2(0, 1)
## the helmets that hide the whole face
const CLOSED := ["great", "armet"]
## the helmets worn over a hood of mail
const COIFED := ["kettle", "sallet", "morion", "conical", "horned", "gilded", "tallcap", "crest"]

static var lo := false      # lightest quality: never the nearest detail
static var level := 0       # 0 near, 1 middle, 2 far
static var fine := 1        # 2 or 3 for portraits: rounder, seen from close
static var beardless := false
static var dyed := Color(0, 0, 0, 0)   # the cloth of caps, hats and kerchiefs, when their owner chose it

static var _horse_pack: ModelPack

static func lv() -> int:
	return maxi(level, 1 if lo else 0)

## sides of a rounded part that has `n` of them up close
static func sides(n: int) -> int:
	match lv():
		1: n = maxi(5, int(round(n * 0.52)))
		2: n = maxi(3, int(round(n * 0.38)))
	return n * fine if n > 4 else n

static func _st() -> Sculpt:
	return Sculpt.new()

# ---------------------------------------------------------------- the basic shapes

## a triangle wound so that it faces along the given normals
static func _tri(st: Sculpt, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, col: Color, uv: Vector2) -> void:
	var i := st.vert(a, na, col, uv)
	var j := st.vert(b, nb, col, uv)
	var k := st.vert(c, nc, col, uv)
	st.face(i, j, k)

## a skin stretched over cross sections: each ring is [centre, half width, half depth, colour?],
## its width along X, set square to the path. The normals are smooth.
static func loft(st: Sculpt, rings: Array, seg: int, col: Color, uv := Vector2.ZERO, caps := true) -> void:
	if lv() == 2 and rings.size() > 3:
		var thin: Array = [rings[0]]
		for i in range(2, rings.size() - 1, 2):
			thin.append(rings[i])
		thin.append(rings[-1])
		rings = thin
	var n := rings.size()
	if n < 2:
		return
	var pts: Array = []
	var tans: Array = []
	for i in n:
		var c: Vector3 = rings[i][0]
		var tan: Vector3 = ((rings[mini(n - 1, i + 1)][0] as Vector3) - (rings[maxi(0, i - 1)][0] as Vector3)).normalized()
		if tan.length_squared() < 0.5:
			tan = Vector3.UP
		var side := Vector3.RIGHT if absf(tan.x) < 0.95 else Vector3.BACK
		var other := tan.cross(side).normalized()
		side = other.cross(tan).normalized()
		var row := PackedVector3Array()
		row.resize(seg)
		var rx: float = rings[i][1]
		var rz: float = rings[i][2]
		for k in seg:
			var t := TAU * k / seg
			row[k] = c + side * (cos(t) * rx) + other * (sin(t) * rz)
		pts.append(row)
		tans.append(tan)
	var ids: Array = []
	for i in n:
		var row: PackedVector3Array = pts[i]
		var c: Vector3 = rings[i][0]
		var colr: Color = rings[i][3] if (rings[i] as Array).size() > 3 else col
		var line := PackedInt32Array()
		line.resize(seg)
		for k in seg:
			var du: Vector3 = row[(k + 1) % seg] - row[(k + seg - 1) % seg]
			var dv: Vector3 = (pts[mini(n - 1, i + 1)] as PackedVector3Array)[k] - (pts[maxi(0, i - 1)] as PackedVector3Array)[k]
			var nor := du.cross(dv)
			var radial := row[k] - c
			if nor.length_squared() < 1e-10:
				nor = radial
			if nor.dot(radial) < 0.0:
				nor = -nor
			line[k] = st.vert(row[k], nor.normalized(), colr, uv)
		ids.append(line)
	for i in n - 1:
		for k in seg:
			var a: int = ids[i][k]
			var b: int = ids[i][(k + 1) % seg]
			var c: int = ids[i + 1][(k + 1) % seg]
			var d: int = ids[i + 1][k]
			st.face(a, b, c)
			st.face(a, c, d)
	if caps and lv() < 2:
		for e in 2:
			var i := 0 if e == 0 else n - 1
			var out: Vector3 = (tans[i] as Vector3) * (-1.0 if e == 0 else 1.0)
			var colr: Color = rings[i][3] if (rings[i] as Array).size() > 3 else col
			var mid := st.vert(rings[i][0], out, colr, uv)
			var line := PackedInt32Array()
			for k in seg:
				line.append(st.vert((pts[i] as PackedVector3Array)[k], out, colr, uv))
			for k in seg:
				st.face(mid, line[k], line[(k + 1) % seg])

## a tapered tube from a to b with elliptical ends (rx, rz) — shafts, straps, small parts
static func prism(st: Sculpt, a: Vector3, b: Vector3, ra: Vector2, rb: Vector2, seg: int, col: Color, uv := Vector2.ZERO, caps := true, col_b := Color(-1, 0, 0)) -> void:
	if lv() == 2:
		seg = 3 if maxf(ra.x, ra.y) < 0.06 else maxi(4, seg / 2)
		caps = false
	elif lv() == 1:
		seg = maxi(4, seg - 2)
		caps = caps and seg > 4
	if seg > 4:
		seg *= fine
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis).normalized()
	var cb := col if col_b.r < 0.0 else col_b
	var ia := PackedInt32Array()
	var ib := PackedInt32Array()
	for i in seg:
		var t := TAU * float(i) / seg
		var n := (side * cos(t) / maxf(ra.x, 0.001) + up * sin(t) / maxf(ra.y, 0.001)).normalized()
		ia.append(st.vert(a + side * cos(t) * ra.x + up * sin(t) * ra.y, n, col, uv))
		ib.append(st.vert(b + side * cos(t) * rb.x + up * sin(t) * rb.y, n, cb, uv))
	for i in seg:
		var j := (i + 1) % seg
		st.face(ia[i], ia[j], ib[j])
		st.face(ia[i], ib[j], ib[i])
	if caps:
		for e in 2:
			var at := a if e == 0 else b
			var out := -axis if e == 0 else axis
			var r := ra if e == 0 else rb
			var c := col if e == 0 else cb
			var mid := st.vert(at, out, c, uv)
			var line := PackedInt32Array()
			for i in seg:
				var t := TAU * float(i) / seg
				line.append(st.vert(at + side * cos(t) * r.x + up * sin(t) * r.y, out, c, uv))
			for i in seg:
				st.face(mid, line[i], line[(i + 1) % seg])

static func ellipsoid(st: Sculpt, c: Vector3, r: Vector3, col: Color, uv := Vector2.ZERO, seg := 8, rings := 5) -> void:
	if lv() == 1:
		seg = maxi(5, seg - 2)
		rings = maxi(3, rings - 1)
	elif lv() == 2:
		seg = maxi(4, seg / 2)
		rings = maxi(2, rings / 2)
	seg *= fine
	rings *= fine
	var ids: Array = []
	for j in rings + 1:
		var phi := PI * float(j) / rings
		var line := PackedInt32Array()
		var count := 1 if (j == 0 or j == rings) else seg
		for i in count:
			var th := TAU * float(i) / seg
			var u := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			line.append(st.vert(c + Vector3(u.x * r.x, u.y * r.y, u.z * r.z), Vector3(u.x / r.x, u.y / r.y, u.z / r.z).normalized(), col, uv))
		ids.append(line)
	for j in rings:
		for i in seg:
			var i2 := (i + 1) % seg
			if j == 0:
				st.face(ids[0][0], ids[1][i], ids[1][i2])
			elif j == rings - 1:
				st.face(ids[j][i], ids[j][i2], ids[rings][0])
			else:
				st.face(ids[j][i], ids[j][i2], ids[j + 1][i2])
				st.face(ids[j][i], ids[j + 1][i2], ids[j + 1][i])

## a turned shape from a profile of (radius, height) pairs (helmets, hats, bucklers).
## `from` and `span` (radians) leave an opening; the front is at -PI / 2.
static func lathe(st: Sculpt, c: Vector3, prof: Array, seg: int, col: Color, uv := Vector2.ZERO, sq := 1.0, from := 0.0, span := TAU) -> void:
	if lv() == 1:
		seg = maxi(6, seg - 3)
	elif lv() == 2:
		seg = maxi(5, seg / 2)
		if prof.size() > 3:
			prof = [prof[0], prof[prof.size() / 2], prof[-1]]
	elif seg >= 12:
		seg += 4
	seg *= fine
	if lv() == 0:
		prof = _rounded(prof)
	var full := span >= TAU - 0.01
	var count := seg if full else seg + 1
	# the slope of each band; bands that meet gently share their light, sharp ones keep an edge
	var slopes: Array[Vector2] = []
	for j in prof.size() - 1:
		var p0: Vector2 = prof[j]
		var p1: Vector2 = prof[j + 1]
		slopes.append(Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized())
	for j in prof.size() - 1:
		var p0: Vector2 = prof[j]
		var p1: Vector2 = prof[j + 1]
		var s0 := slopes[j]
		var s1 := slopes[j]
		if j > 0 and slopes[j - 1].dot(s0) > 0.55:
			s0 = (s0 + slopes[j - 1]).normalized()
		if j < slopes.size() - 1 and slopes[j + 1].dot(s1) > 0.55:
			s1 = (s1 + slopes[j + 1]).normalized()
		var a := PackedInt32Array()
		var b := PackedInt32Array()
		for i in count:
			var t := from + span * float(i) / seg
			for e in 2:
				var p := p0 if e == 0 else p1
				var sl := s0 if e == 0 else s1
				var n := Vector3(cos(t) * sl.x, sl.y, sin(t) * sl.x / sq).normalized()
				if n.length_squared() < 0.5 or p.x < 0.0005:
					n = Vector3(0, 1.0 if sl.y >= 0.0 else -1.0, 0)
				var id := st.vert(c + Vector3(cos(t) * p.x, p.y, sin(t) * p.x * sq), n, col, uv)
				if e == 0:
					a.append(id)
				else:
					b.append(id)
		for i in seg:
			var k := (i + 1) % count
			if p0.x > 0.0005:
				st.face(a[i], a[k], b[k])
			if p1.x > 0.0005:
				st.face(a[i], b[k], b[i])

## a profile with its gentle bends rounded (each long band cut in two along a curve)
static func _rounded(prof: Array) -> Array:
	if prof.size() < 4:
		return prof
	var out: Array = [prof[0]]
	for j in prof.size() - 1:
		var a: Vector2 = prof[j]
		var b: Vector2 = prof[j + 1]
		var before: Vector2 = prof[j - 1] if j > 0 else a
		var after: Vector2 = prof[j + 2] if j < prof.size() - 2 else b
		var d := (b - a).normalized()
		var soft := (j == 0 or (a - before).normalized().dot(d) > 0.55) and (j == prof.size() - 2 or (after - b).normalized().dot(d) > 0.55)
		if soft and a.distance_to(b) > 0.02:
			out.append(a.cubic_interpolate(b, before, after, 0.5))
		out.append(b)
	return out

static func box(st: Sculpt, c: Vector3, s: Vector3, col: Color, uv := Vector2.ZERO, b := Basis.IDENTITY) -> void:
	var h := s * 0.5
	var faces := [[Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 1, 0)], [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)], [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)], [Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)]]
	for f in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = f[1]
		var w: Vector3 = f[2]
		var o := Vector3(n.x * h.x, n.y * h.y, n.z * h.z)
		var uu := Vector3(u.x * h.x, u.y * h.y, u.z * h.z)
		var ww := Vector3(w.x * h.x, w.y * h.y, w.z * h.z)
		var p := [o - uu - ww, o + uu - ww, o + uu + ww, o - uu + ww]
		var nn: Vector3 = b * n
		var q := PackedInt32Array()
		for k in 4:
			q.append(st.vert(c + b * (p[k] as Vector3), nn, col, uv))
		st.face(q[0], q[1], q[2])
		st.face(q[0], q[2], q[3])

## a cloth or plate surface through rows of points (all the same length), seen from both sides
static func cloth(st: Sculpt, rows: Array, col: Color, uv := Vector2.ZERO, out := Vector3.BACK) -> void:
	var ids: Array = []
	var nr := rows.size()
	var nc: int = (rows[0] as Array).size()
	for j in nr:
		var line := PackedInt32Array()
		for i in nc:
			var du: Vector3 = (rows[j][mini(nc - 1, i + 1)] as Vector3) - (rows[j][maxi(0, i - 1)] as Vector3)
			var dv: Vector3 = (rows[mini(nr - 1, j + 1)][i] as Vector3) - (rows[maxi(0, j - 1)][i] as Vector3)
			var n := du.cross(dv).normalized()
			if n.dot(out) < 0.0:
				n = -n
			line.append(st.vert(rows[j][i], n, col, uv))
		ids.append(line)
	for j in nr - 1:
		for i in nc - 1:
			st.face(ids[j][i], ids[j][i + 1], ids[j + 1][i + 1])
			st.face(ids[j][i], ids[j + 1][i + 1], ids[j + 1][i])

static func _metal(c: Color) -> bool:
	return Sculpt.matter(c) == Sculpt.PLATE

## a garment that hangs from the belt: it opens in folds toward the hem, is split in front and
## behind so that a man can stride, and ends in a border. The lower it gets the more it flutters.
## `rows`: [y, half width, half depth] from the belt down; `trim`: the border (alpha 0 = none)
static func skirt(st: Sculpt, off: Vector3, rows: Array, col: Color, trim := Color(0, 0, 0, 0), folds := 9, deep := 0.10, slit := 0.05) -> void:
	var seg: int = [folds * 3, 12, 6][lv()]
	if fine > 1:
		seg *= 2
	var nr := rows.size()
	var ids: Array = []
	var pts: Array = []
	var all: Array = rows.duplicate()
	var last: Array = rows[nr - 1]
	if trim.a > 0.0 and lv() < 2:
		var before: Array = rows[nr - 2]
		var u := 0.055 / maxf(0.01, float(before[0]) - float(last[0]))
		all[nr - 1] = [lerpf(last[0], before[0], u), lerpf(last[1], before[1], u), lerpf(last[2], before[2], u)]
		all.append(all[nr - 1])
		all.append(last)
	for j in all.size():
		var r: Array = all[j]
		var t := clampf((float(rows[0][0]) - float(r[0])) / maxf(0.01, float(rows[0][0]) - float(last[0])), 0.0, 1.0)
		var line := PackedVector3Array()
		for k in seg:
			var a := TAU * k / seg
			var side := absf(cos(a))
			var wave := sin(a * folds + 0.6) * deep * t * smoothstep(0.12, 0.45, side)
			var lift := slit * t * t * smoothstep(0.30, 0.0, side)
			line.append(off + Vector3(cos(a) * float(r[1]) * (1.0 + wave), float(r[0]) + lift, sin(a) * float(r[2]) * (1.0 + wave)))
		pts.append(line)
	for j in all.size():
		var t := clampf((float(rows[0][0]) - float(all[j][0])) / maxf(0.01, float(rows[0][0]) - float(last[0])), 0.0, 1.0)
		var c := trim if j >= nr else col
		var up: PackedVector3Array = pts[maxi(0, j - 1)] if j != nr else pts[j]
		var dn: PackedVector3Array = pts[mini(all.size() - 1, j + 1)] if j != nr - 1 or all.size() == nr else pts[j]
		var here: PackedVector3Array = pts[j]
		if j == nr:
			dn = pts[j + 1]
		if j == nr - 1 and all.size() > nr:
			up = pts[j - 1]
		var row := PackedInt32Array()
		for k in seg:
			var du := here[(k + 1) % seg] - here[(k + seg - 1) % seg]
			var dv := dn[k] - up[k]
			var n := du.cross(dv)
			var out := here[k] - off
			out.y = 0.0
			if n.length_squared() < 1e-10:
				n = out
			if n.dot(out) < 0.0:
				n = -n
			row.append(st.vert(here[k], n.normalized(), c, Vector2(0, 0.02 + 0.40 * t)))
		ids.append(row)
	for j in all.size() - 1:
		if j == nr - 1 and all.size() > nr:
			continue
		for k in seg:
			st.face(ids[j][k], ids[j][(k + 1) % seg], ids[j + 1][(k + 1) % seg])
			st.face(ids[j][k], ids[j + 1][(k + 1) % seg], ids[j + 1][k])

# ---------------------------------------------------------------- the head

static func helmet(st: Sculpt, kind: String, c: Vector3) -> void:
	match kind:
		"kettle":
			lathe(st, c, [Vector2(0.245, -0.012), Vector2(0.240, 0.006), Vector2(0.135, 0.030), Vector2(0.126, 0.090), Vector2(0.095, 0.145), Vector2(0.045, 0.172), Vector2(0.0, 0.178)], 14, STEEL)
			lathe(st, c, [Vector2(0.132, 0.034), Vector2(0.132, 0.056)], 14, STEEL.darkened(0.2))
		"sallet":
			lathe(st, c + Vector3(0, 0, 0.014), [Vector2(0.128, -0.025), Vector2(0.134, 0.040), Vector2(0.112, 0.108), Vector2(0.062, 0.150), Vector2(0.0, 0.164)], 14, STEEL, Vector2.ZERO, 1.16)
			# the tail that guards the neck
			lathe(st, c + Vector3(0, 0, 0.02), [Vector2(0.188, -0.090), Vector2(0.140, -0.012)], 10, STEEL.darkened(0.08), Vector2.ZERO, 1.2, PI * 0.12, PI * 0.76)
			lathe(st, c + Vector3(0, 0, 0.014), [Vector2(0.137, 0.022), Vector2(0.137, 0.040)], 14, STEEL.darkened(0.25), Vector2.ZERO, 1.16)
		"barbute":
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.134, 0.015), Vector2(0.130, 0.075), Vector2(0.105, 0.130), Vector2(0.055, 0.162), Vector2(0.0, 0.172)], 14, STEEL)
			# cheeks and neck, open in front so the eyes and mouth show
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.118, -0.130), Vector2(0.132, -0.060), Vector2(0.136, 0.016)], 12, STEEL.darkened(0.04), Vector2.ZERO, 1.0, -PI * 0.5 + 0.52, TAU - 1.04)
			prism(st, c + Vector3(0, 0.030, -0.134), c + Vector3(0, -0.040, -0.128), Vector2(0.012, 0.008), Vector2(0.010, 0.006), 4, STEEL.darkened(0.1))
		"great":
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.128, -0.125), Vector2(0.138, 0.060), Vector2(0.126, 0.110), Vector2(0.070, 0.148), Vector2(0.0, 0.162)], 14, STEEL.lightened(0.05))
			lathe(st, c, [Vector2(0.142, 0.006), Vector2(0.142, 0.026)], 8, SLIT, Vector2.ZERO, 1.0, -PI * 0.5 - 0.75, 1.5)
			prism(st, c + Vector3(0, 0.162, -0.02), c + Vector3(0, -0.11, -0.142), Vector2(0.010, 0.006), Vector2(0.008, 0.004), 4, GOLD)
			if lv() == 0:
				for k in 6:
					box(st, c + Vector3((k % 3 - 1) * 0.028 + 0.045, -0.045 - int(k / 3) * 0.03, -0.134), Vector3(0.011, 0.011, 0.006), SLIT)
			ellipsoid(st, c + Vector3(0, 0.185, 0.03), Vector3(0.032, 0.075, 0.095), ACCENT, Vector2.ZERO, 8, 4)
		"cap":
			lathe(st, c, [Vector2(0.126, 0.006), Vector2(0.134, 0.050), Vector2(0.118, 0.095), Vector2(0.070, 0.128), Vector2(0.0, 0.136)], 12, dyed if dyed.a > 0.0 else LEATHER)
			lathe(st, c, [Vector2(0.134, 0.000), Vector2(0.134, 0.030)], 12, LEATHER.darkened(0.3))
		"hood":
			var green := Color(0.46, 0.55, 0.27)
			lathe(st, c + Vector3(0, -0.02, 0.012), [Vector2(0.126, -0.075), Vector2(0.144, 0.020), Vector2(0.126, 0.110), Vector2(0.060, 0.152), Vector2(0.0, 0.160)], 14, green, Vector2.ZERO, 1.06, -PI * 0.5 + 0.7, TAU - 1.4)
			lathe(st, c + Vector3(0, -0.02, 0.012), [Vector2(0.144, 0.040), Vector2(0.126, 0.110), Vector2(0.060, 0.152), Vector2(0.0, 0.160)], 6, green, Vector2.ZERO, 1.06, -PI * 0.5 - 0.7, 1.4)
			prism(st, c + Vector3(0, 0.11, 0.13), c + Vector3(0, -0.05, 0.23), Vector2(0.040, 0.030), Vector2(0.006, 0.006), 6, green.darkened(0.08))
			lathe(st, c + Vector3(0, -0.215, 0.012), [Vector2(0.235, -0.02), Vector2(0.175, 0.045), Vector2(0.122, 0.115)], 14, green.darkened(0.1), Vector2.ZERO, 0.8)
		"straw":
			var straw := Color(0.85, 0.74, 0.44)
			lathe(st, c, [Vector2(0.285, -0.006), Vector2(0.270, 0.014), Vector2(0.130, 0.034), Vector2(0.118, 0.100), Vector2(0.080, 0.130), Vector2(0.0, 0.136)], 14, straw)
			lathe(st, c, [Vector2(0.128, 0.036), Vector2(0.124, 0.064)], 14, LEATHER.darkened(0.1))
		"morion":
			lathe(st, c, [Vector2(0.232, -0.030), Vector2(0.205, 0.018), Vector2(0.134, 0.036), Vector2(0.124, 0.105), Vector2(0.080, 0.158), Vector2(0.0, 0.176)], 14, STEEL.lightened(0.04), Vector2.ZERO, 1.28)
			ellipsoid(st, c + Vector3(0, 0.155, 0.0), Vector3(0.012, 0.070, 0.175), STEEL, Vector2.ZERO, 8, 6)
		"armet":
			lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.095, -0.140), Vector2(0.138, -0.040), Vector2(0.138, 0.060), Vector2(0.105, 0.130), Vector2(0.055, 0.164), Vector2(0.0, 0.172)], 14, STEEL.darkened(0.1))
			lathe(st, c, [Vector2(0.143, -0.002), Vector2(0.143, 0.016)], 8, SLIT, Vector2.ZERO, 1.0, -PI * 0.5 - 0.7, 1.4)
			lathe(st, c + Vector3(0, -0.012, -0.012), [Vector2(0.105, -0.115), Vector2(0.150, -0.050), Vector2(0.146, -0.012)], 8, STEEL.darkened(0.02), Vector2.ZERO, 1.05, -PI * 0.5 - 0.9, 1.8)
			prism(st, c + Vector3(0, 0.168, -0.03), c + Vector3(0, 0.10, 0.115), Vector2(0.014, 0.014), Vector2(0.010, 0.010), 4, STEEL)
		"gilded":
			lathe(st, c, [Vector2(0.182, -0.026), Vector2(0.146, 0.026), Vector2(0.128, 0.100), Vector2(0.075, 0.150), Vector2(0.0, 0.178)], 14, GOLD)
			lathe(st, c, [Vector2(0.136, 0.040), Vector2(0.134, 0.060)], 14, GOLD.darkened(0.3))
		"tallcap":
			lathe(st, c + Vector3(0, -0.02, 0), [Vector2(0.134, 0.0), Vector2(0.130, 0.06), Vector2(0.118, 0.27), Vector2(0.092, 0.308), Vector2(0.0, 0.318)], 12, Color(0.62, 0.13, 0.11))
			lathe(st, c + Vector3(0, -0.035, 0), [Vector2(0.142, 0.0), Vector2(0.142, 0.055)], 12, DARK)
		"bandana":
			var red := dyed if dyed.a > 0.0 else Color(0.66, 0.16, 0.12)
			lathe(st, c, [Vector2(0.130, 0.022), Vector2(0.126, 0.078), Vector2(0.082, 0.124), Vector2(0.0, 0.138)], 12, red, Vector2.ZERO, 1.06)
			prism(st, c + Vector3(0.02, 0.04, 0.13), c + Vector3(0.075, -0.12, 0.19), Vector2(0.032, 0.012), Vector2(0.006, 0.003), 4, red.darkened(0.1))
		"sailor":
			lathe(st, c, [Vector2(0.132, 0.018), Vector2(0.140, 0.062), Vector2(0.105, 0.110), Vector2(0.0, 0.128)], 12, ACCENT, Vector2.ZERO, 1.06)
			loft(st, [[c + Vector3(0, 0.09, 0.09), 0.06, 0.04], [c + Vector3(0, 0.06, 0.17), 0.04, 0.032], [c + Vector3(0, -0.03, 0.22), 0.016, 0.016]], 6, ACCENT)
		"plumedhat":
			var felt := dyed if dyed.a > 0.0 else Color(0.2, 0.26, 0.14)
			lathe(st, c, [Vector2(0.250, -0.012), Vector2(0.235, 0.016), Vector2(0.135, 0.030), Vector2(0.116, 0.095), Vector2(0.070, 0.120), Vector2(0.0, 0.124)], 14, felt, Vector2.ZERO, 1.1)
			lathe(st, c, [Vector2(0.130, 0.032), Vector2(0.124, 0.058)], 14, GOLD.darkened(0.15), Vector2.ZERO, 1.1)
			plume(st, c + Vector3(0.09, 0.06, 0.0), Color(0.92, 0.9, 0.82))
		_:
			TroopModels.helmet(st, kind, c)

# ---------------------------------------------------------------- the horse

## a coat the shader picks for each animal: 0 any, 0.5 dark ones, 1 light ones
static func herd(family := 0.0) -> Color:
	return Color(0, family, 0, 0)

static func horse_part(name: String) -> Array:
	if _horse_pack == null:
		_horse_pack = load("res://assets/models/horse.res")
	return _horse_pack.parts["%s/%d" % [name, lv()]]

## the horse and its tack. `hc` is a coat colour, or `herd()`. `barded` adds the long cloth.
## `o`: "plate" steel, "saddle" (default true), "cloth_col"/"hem_col" to dye the long cloth,
## "pinto" a second colour in patches.
static func horse(st: Sculpt, hc: Color, barded: bool, o := {}) -> void:
	var keep := st.limb
	var mixed := hc.a == 0.0
	var patch: Color = o.get("pinto", Color(0, 0, 0, 0))
	var paint := func(c: Color, p: Vector3) -> Color:
		if c.a > 0.9 or c.a < 0.8:
			return c
		var shade := c.r
		var kind := c.g
		if mixed:
			return Color(shade, kind, hc.g, 0.85)
		var base := hc
		if patch.a > 0.0 and sin(p.z * 6.3 + 1.2) + sin(p.y * 7.9 - p.x * 5.0) + sin(p.z * 3.1 + p.x * 9.0) > 0.9:
			base = patch
		var points := base.darkened(0.55) if base.get_luminance() < 0.6 else base.darkened(0.28)
		var out := base.lerp(points, clampf(kind * 2.0, 0.0, 1.0)) if kind < 0.75 else base
		out *= shade
		out.a = 0.5
		return out
	st.beast = 0
	st.back = PackedVector2Array([Vector2(1.32, 0.36), Vector2(1.26, 0.05), Vector2(1.26, -0.26)])
	st.draped = barded
	st.add_arrays(horse_part("body"), paint)
	st.add_arrays(horse_part("mane"), paint)
	if o.get("saddle", true):
		st.add_arrays(horse_part("saddle"), paint)
		if not barded:
			st.add_arrays(horse_part("blanket"), paint)
		if lv() == 0:
			if not barded:
				st.add_arrays(horse_part("straps"), paint)
			st.add_arrays(horse_part("bridle"), paint)
	if barded:
		var cc: Color = o.get("cloth_col", TEAM)
		var hem: Color = o.get("hem_col", ACCENT)
		st.hang = 1.0
		st.add_arrays(horse_part("caparison"), func(c: Color, _p: Vector3) -> Color:
			if c.r > 0.9 and c.g < 0.1 and c.b > 0.9:
				return cc
			if c.r < 0.1 and c.g > 0.9 and c.b > 0.9:
				return hem
			return c)
		st.hang = 0.0
	if o.get("plate", false):
		st.add_arrays(horse_part("headplate"))
		if not barded:
			st.add_arrays(horse_part("plate"))
	st.limb = keep

# ---------------------------------------------------------------- soldiers

## a crest of feathers on a helmet
static func plume(st: Sculpt, at: Vector3, col: Color) -> void:
	loft(st, [[at + Vector3(0, 0.0, -0.01), 0.018, 0.024], [at + Vector3(0, 0.13, 0.03), 0.040, 0.060], [at + Vector3(0, 0.16, 0.12), 0.046, 0.070],
		[at + Vector3(0, 0.10, 0.22), 0.034, 0.052], [at + Vector3(0, 0.0, 0.27), 0.006, 0.010]], sides(8), col, Vector2(0, 0.10))
	if lv() == 0:
		for k in 5:
			var u := (k + 1) / 6.0
			var q := at + Vector3(0, 0.05 + 0.14 * sin(u * PI * 0.8), 0.02 + 0.20 * u)
			loft(st, [[q, 0.014, 0.022], [q + Vector3((k % 2 - 0.5) * 0.10, 0.045, 0.055), 0.020, 0.026], [q + Vector3((k % 2 - 0.5) * 0.15, 0.010, 0.115), 0.004, 0.006]], 6, col.lightened(0.06 * (k % 2)), Vector2(0, 0.16))

## `pose`: standing still for his picture, or cut out of the field (no bones, no movement)
static func soldier(kind: String, pose := false) -> ArrayMesh:
	var st := _st()
	if Outfits.has(kind):
		Outfits.soldier(st, kind)
	var m := st.commit()
	if not pose:
		return m
	var how := Men.sitting(Outfits.set_of(kind))
	return Men.still(m, how[0], how[1])

## how the people of the portraits dress
const FOLK := {
	"captain": {"helm": "none", "kit": "plate", "coat": TEAM, "cape": Color(0.50, 0.09, 0.07)},
	"soldier": {"helm": "sallet", "kit": "half", "coat": TEAM},
	"guard": {"helm": "barbute", "kit": "half", "coat": TEAM},
	"merchant": {"helm": "cap", "kit": "cloth", "shirt": Color(0.72, 0.62, 0.44), "coat": TEAM, "sash": Color(0.55, 0.40, 0.22)},
	"scout": {"helm": "hood", "kit": "padded", "shirt": Color(0.42, 0.44, 0.30), "coat": TEAM, "extras": ["strap"]},
	"friar": {"helm": "none", "kit": "robe", "long": true, "shirt": Color(0.38, 0.28, 0.19), "scarf": Color(0.32, 0.23, 0.15), "sash": Color(0.80, 0.74, 0.60), "beard": "beard_full"},
	"farmer": {"helm": "straw", "kit": "cloth", "shirt": Color(0.66, 0.58, 0.43)},
	"noble": {"helm": "none", "kit": "robe", "long": true, "shirt": TEAM, "coat": TEAM, "trim": GOLD, "fur_col": Color(0.86, 0.82, 0.74), "hair": "bob"},
}

## a person for a portrait: shoulders and head; `look` picks the headgear and the dress
static func bust(look: String, female := false) -> ArrayMesh:
	var st := _st()
	var o: Dictionary = (FOLK.get(look, FOLK["noble"]) as Dictionary).duplicate()
	if female or look == "young":
		o["beard"] = ""
	if female:
		o["female"] = true
		o["hair"] = {"soldier": "braid", "farmer": "tail"}.get(look, "long")
		if look == "soldier":
			o["helm"] = "none"
	st.set_id = Men.SETS["plain"]
	Outfits.dress(st, o)
	Outfits._extras(st, o)
	if look == "noble" or not FOLK.has(look):
		Men.put(st, "fur", o["fur_col"], Color(0, 0, 0, 0), Sculpt.HAIRY)
		# the chain of office
		Men.on(st, "spine_03")
		for k in 9:
			var a := PI * (0.10 + 0.80 * k / 8.0)
			ellipsoid(st, Vector3(cos(a) * 0.105, 1.385 - sin(a) * 0.135, -0.150 - 0.052 * sin(a)), Vector3(0.012, 0.012, 0.006), GOLD, Vector2.ZERO, 6, 3)
		Men.off(st)
	Men.tuck(st)
	return Men.still(st.commit(), Men.Slot.EASE, 0.1)

# ---------------------------------------------------------------- animals for the countryside

static func sheep() -> ArrayMesh:
	var st := _st()
	Beasts.put(st, "sheep")
	return st.commit()

static func cow() -> ArrayMesh:
	var st := _st()
	Beasts.put(st, "cow")
	return st.commit()
