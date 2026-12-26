class_name Men
extends RefCounted
## People: a real human body with bones, dressed in parts cut to fit it (assets/models/men.res) and
## moved by real movements (assets/models/moves.res, read by shaders/men.gdshaderinc). Both are made
## by tools/men/make_men.py. Here the parts are put together in a Sculpt and dyed; what stands
## still (portraits, busts) is posed once and for all by `still`.

## the ways of being armed, in the order of the texture
const SETS := {"sword": 0, "spear": 1, "pike": 2, "pole": 3, "great": 4, "bow": 5, "gun": 6, "throw": 7, "pipe": 8,
	"plain": 9, "lancer": 10, "rider": 11, "horsebow": 12, "horsegun": 13}
enum Slot {READY, EASE, WALK, RUN, ACT_A, ACT_B, ACT_C, HIT, DOWN, BRACE, CHEER, PANIC, DEATH_BACK, DEATH_FRONT, DEATH_THROWN}
const BONES := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "clavicle_l", "upperarm_l", "lowerarm_l", "hand_l",
	"clavicle_r", "upperarm_r", "lowerarm_r", "hand_r", "thigh_l", "calf_l", "foot_l", "ball_l", "thigh_r", "calf_r", "foot_r", "ball_r",
	"weapon", "off", "nock", "arrow",
	"sk_fm", "sk_fl", "sk_sl", "sk_bl", "sk_bm", "sk_br", "sk_sr", "sk_fr", "cloak_a", "cloak_b", "hip"]     # the skirt in panels, the cloak, the scabbard
## a carried thing is modelled standing up, held at GRIP: +Y toward the point, -Z the edge
const GRIP := Vector3(0, 1, 0)
## the brow of the bare head at rest: helmets sit here
const BROW := Vector3(0, 1.664, -0.055)
## helmets were drawn for a bigger, rounder head
const CROWN := Vector3(0.715, 0.70, 0.86)

static var _pack: ModelPack
static var _img: Image
static var _joints := PackedVector3Array()
static var _fists := PackedVector3Array()     # left fist, the way of its thumb, right fist, the way of its thumb

static func bone(name: String) -> int:
	return BONES.find(name)

static func parts() -> Dictionary:
	if _pack == null:
		_pack = load("res://assets/models/men.res")
	return _pack.parts

static func level() -> int:
	return 3 if Figures.fine > 1 and Figures.lv() == 0 else Figures.lv()

## a part of the body or of the dress. `main` is its colour, `trim` its border, `lining` what shows
## inside; skin, lips and eyes know their own. `mat`: a material of Sculpt, or -1 (told by the colour)
static func put(st: Sculpt, name: String, main: Color, trim := Color(0, 0, 0, 0), mat := -1, lining := Color(0.20, 0.16, 0.13), eyes := Color(0.16, 0.10, 0.06), brows := Figures.HAIR) -> void:
	var arr: Array = parts()["%s/%d" % [name, level()]]
	var P: PackedVector3Array = arr[0]
	var N: PackedVector3Array = arr[1]
	var C: PackedColorArray = arr[2]
	var U: PackedVector2Array = arr[3]
	var I: PackedInt32Array = arr[4]
	var base := st.pos.size()
	st.marks.append([name, st.idx.size()])
	if trim.a == 0.0:
		trim = main
	var lips := Color(main.r * 0.86, main.g * 0.66, main.b * 0.66)
	var dye: Array[Color] = [main, trim, lining, lips, Color(0.90, 0.88, 0.84), eyes, brows, Color(0.10, 0.08, 0.07), main]
	var made: Array[float] = []
	var keep := st.mat
	st.mat = mat
	for c in dye:
		made.append(st._made(Color(c, 1.0)).a)
	made[3] = 1.0
	st.mat = keep
	var x := 2.0 + st.set_id
	for i in P.size():
		var k := C[i]
		var s := int(roundf(k.g * 8.5))
		var c := dye[s] * (k.r * 1.275)
		c.a = made[s]
		st.pos.append(P[i])
		st.nrm.append(N[i])
		st.col.append(c)
		# below -0.5 the ink leaves it alone; what is under -1 still sways with its cloth (the turned edge of a cloak)
		st.uvs.append(Vector2(x, k.a * 0.46 if s < 2 or s > 7 else -1.0 - k.a * 0.46))
		st.rig.append(Vector2(U[i].x, U[i].y + st.lift))
	for i in I.size():
		st.idx.append(base + I[i])
	if arr.size() > 5:
		st.layers.append([name, base, st.idx.size() - I.size(), st.idx.size(), arr[5]])

## where a ray from outside first meets what he wears on the trunk: [point, normal, place in the rig], or
## nothing. It must be asked before `tuck`
static func touch(st: Sculpt, from: Vector3, way: Vector3, among := PackedInt32Array()) -> Array:
	var best := INF
	var out: Array = []
	if among.is_empty():
		among = _trunk(st)
	if not among.is_empty():
		for t in among:
			var a := st.idx[t]
			var b := st.idx[t + 1]
			var c := st.idx[t + 2]
			if (st.nrm[a] + st.nrm[b] + st.nrm[c]).dot(way) > 0.0:
				continue
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, st.pos[a], st.pos[b], st.pos[c])
			if hit == null:
				continue
			var d := from.distance_squared_to(hit)
			if d < best:
				best = d
				var w := Vector3(1.0 / (1e-5 + (hit as Vector3).distance_to(st.pos[a])), 1.0 / (1e-5 + (hit as Vector3).distance_to(st.pos[b])), 1.0 / (1e-5 + (hit as Vector3).distance_to(st.pos[c])))
				var near := a if w.x >= w.y and w.x >= w.z else (b if w.y >= w.z else c)
				out = [hit, ((st.nrm[a] * w.x + st.nrm[b] * w.y + st.nrm[c] * w.z)).normalized(), st.rig[near]]
	return out
## the triangles of what he wears on the trunk; with a plane, only those near it
static func _trunk(st: Sculpt, through := Vector3.ZERO, side := Vector3.ZERO, near := 1.0) -> PackedInt32Array:
	var out := PackedInt32Array()
	for l: Array in st.layers:
		if l[0] in TRUNK:
			for t in range(l[2], l[3], 3):
				if side != Vector3.ZERO:
					var a := (st.pos[st.idx[t]] - through).dot(side)
					var b := (st.pos[st.idx[t + 1]] - through).dot(side)
					var c := (st.pos[st.idx[t + 2]] - through).dot(side)
					if minf(a, minf(b, c)) > near or maxf(a, maxf(b, c)) < -near:
						continue
				out.append(t)
	return out
const TRUNK := ["trunk", "trunk_f", "tabard", "padded", "scales", "cuirass", "yoke", "bare", "hood", "coif", "fur", "under", "cape_tied"]

## a strap laid on what he wears, all round the trunk: `lean` +1 over the right shoulder, -1 over the left.
## Returns where it passes in front, for what hangs from it
static func sling(st: Sculpt, lean: float, col: Color, wide := 0.040, lift := 0.010) -> Array:
	var mid := Vector3(0, 1.275, -0.03)
	var up := Vector3(0.155 * lean, 0.20, 0.0).normalized()
	var side := up.cross(Vector3.FORWARD).normalized()
	var n := 28 if Figures.lv() == 0 else 14
	var front: Array = []
	var among := _trunk(st, mid, side, wide)
	var last := -1
	var mat := st.mat
	st.mat = Sculpt.HIDE
	var c := st._made(col)
	st.mat = mat
	st.marks.append(["strap", st.idx.size()])
	for k in n + 1:
		var a := TAU * k / n
		var way := Vector3.FORWARD * cos(a) + up * sin(a)
		var row: Array = []
		for e: float in [-0.5, 0.5]:
			row.append(touch(st, mid + side * wide * e + way * 0.6, -way, among))
		if row[0].is_empty() or row[1].is_empty():
			last = -1
			continue
		var base := st.pos.size()
		for q: Array in row:
			st.pos.append(q[0] + q[1] * lift)
			st.nrm.append(q[1])
			st.col.append(c)
			st.uvs.append(Vector2(2.0 + st.set_id, 0.0))
			st.rig.append(Vector2(q[2].x, q[2].y))
		if last >= 0 and st.pos[last].distance_squared_to(st.pos[base]) < 0.014:
			st.face(last, last + 1, base + 1)
			st.face(last, base + 1, base)
		last = base
		if cos(a) > 0.35:
			front.append([(row[0][0] + row[1][0]) * 0.5, row[0][1], row[0][2], sin(a)])
	st.marks.append(["body", st.idx.size()])
	front.sort_custom(func(x: Array, y: Array) -> bool: return x[3] > y[3])
	return front

## how far an edge that goes under another part turns inward
const TUCK := [0.020, 0.026, 0.038]

## once he is dressed: what is hidden under something else is left out, and the edge that goes under
## turns inward, so that no layer can show through the one above it when he moves
static func tuck(st: Sculpt) -> void:
	var covers: PackedStringArray = parts().get("covers", PackedStringArray())
	var worn := 0
	for l: Array in st.layers:
		var bit := covers.find(l[0])
		if bit >= 0:
			worn |= 1 << bit
	if worn == 0:
		return
	var from := st.idx
	var keep := PackedByteArray()        # 1 = this index goes away
	keep.resize(from.size())
	for l: Array in st.layers:
		var base: int = l[1]
		var hid: PackedInt64Array = l[4]
		var moved := {}
		for t in range(l[2], l[3], 3):
			var a := from[t]
			var b := from[t + 1]
			var c := from[t + 2]
			var ha := hid[a - base] & worn
			var hb := hid[b - base] & worn
			var hc := hid[c - base] & worn
			if ha != 0 and hb != 0 and hc != 0:
				keep[t] = 1
				continue
			if ha != 0:
				moved[a] = true
			if hb != 0:
				moved[b] = true
			if hc != 0:
				moved[c] = true
		for v: int in moved:
			st.pos[v] -= st.nrm[v] * TUCK[Figures.lv()]
	_sweep(st, keep)
	st.layers.clear()

## takes out the triangles marked in `gone` and the points nobody uses any more
static func _sweep(st: Sculpt, gone: PackedByteArray) -> void:
	var from := st.idx
	var idx := PackedInt32Array()
	var place := PackedInt32Array()
	place.resize(st.pos.size())
	place.fill(-1)
	var used := PackedInt32Array()
	var m := 0
	for t in range(0, from.size(), 3):
		while m < st.marks.size() and int(st.marks[m][1]) <= t:
			st.marks[m][1] = idx.size()
			m += 1
		if gone[t] == 1:
			continue
		for k in 3:
			var v := from[t + k]
			if place[v] < 0:
				place[v] = used.size()
				used.append(v)
			idx.append(place[v])
	while m < st.marks.size():
		st.marks[m][1] = idx.size()
		m += 1
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var uvs := PackedVector2Array()
	var rig := PackedVector2Array()
	for v in used:
		pos.append(st.pos[v])
		nrm.append(st.nrm[v])
		col.append(st.col[v])
		uvs.append(st.uvs[v])
		rig.append(st.rig[v])
	st.pos = pos
	st.nrm = nrm
	st.col = col
	st.uvs = uvs
	st.rig = rig
	st.idx = idx

## what follows (prisms, lathes, cloths) is fixed to a bone, drawn in the space of `xf`
static func on(st: Sculpt, name: String, xf := Transform3D.IDENTITY) -> void:
	st.bone = bone(name)
	st.bone_xf = xf
	st.marks.append(["@" + name, st.idx.size()])

static func off(st: Sculpt) -> void:
	st.bone = -1
	st.bone_xf = Transform3D.IDENTITY
	st.fixed = Vector2.ZERO

## the helmets of Figures, brought to the size of a real head
static func helmet(st: Sculpt, kind: String, size := Vector3.ONE) -> void:
	on(st, "head", Transform3D(Basis.from_scale(CROWN * size), BROW))
	Figures.helmet(st, kind, Vector3.ZERO)
	off(st)

# ---------------------------------------------------------------- standing still

static func _moves() -> Image:
	if _img == null:
		_img = (load("res://assets/models/moves.res") as ImageTexture).get_image()
		for b in BONES.size():
			var c := _img.get_pixel(b, 15)
			_joints.append(Vector3(c.r, c.g, c.b))
		for k in 4:
			var c := _img.get_pixel(BONES.size() + k, 15)
			_fists.append(Vector3(c.r, c.g, c.b))
	return _img

static func joints() -> PackedVector3Array:
	_moves()
	return _joints

static func fists() -> PackedVector3Array:
	_moves()
	return _fists

## the place of every bone at a moment (0..1) of a clip
static func pose(set_id: int, slot: int, u: float) -> Array[Transform3D]:
	var img := _moves()
	var card := img.get_pixel(slot, set_id)
	var f := int(roundf(clampf(u, 0.0, 1.0) * (card.b - 1.0)))
	var out: Array[Transform3D] = []
	for b in BONES.size():
		var q := img.get_pixel(int(card.r) + b * 2, int(card.g) + f)
		var t := img.get_pixel(int(card.r) + b * 2 + 1, int(card.g) + f)
		var bs := Basis(Quaternion(q.r, q.g, q.b, q.a).normalized())
		out.append(Transform3D(bs, Vector3(t.r, t.g, t.b) - bs * _joints[b]))
	# the weapon is told from the hand, the shield from the forearm (the bow from the hand)
	out[22] = out[13] * out[22]
	out[23] = out[9 if set_id in [SETS["bow"], SETS["horsebow"]] else 8] * out[23]
	return out

## between two poses
static func blend(a: Array[Transform3D], b: Array[Transform3D], k: float) -> Array[Transform3D]:
	if k <= 0.001:
		return a
	var out: Array[Transform3D] = []
	for i in a.size():
		# joints travel straight, bones turn
		var q := a[i].basis.get_rotation_quaternion().slerp(b[i].basis.get_rotation_quaternion(), k)
		var at := (a[i] * _joints[i]).lerp(b[i] * _joints[i], k)
		var bs := Basis(q)
		out.append(Transform3D(bs, at - bs * _joints[i]))
	return out

## the same figure for a Skeleton3D of loose bones (one or two people seen from close, bent by hand)
static func rigged(src: ArrayMesh) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var R: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var U: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	B.resize(R.size() * 4)
	W.resize(R.size() * 4)
	for i in R.size():
		var pair := int(R[i].x + 0.1)
		var w := clampf(R[i].y - floorf(R[i].y + 0.0005), 0.0, 1.0)
		B[i * 4] = pair % 64
		B[i * 4 + 1] = pair / 64
		W[i * 4] = 1.0 - w
		W[i * 4 + 1] = w
		U[i] = Vector2(0, U[i].y)
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = null
	arr[Mesh.ARRAY_BONES] = B
	arr[Mesh.ARRAY_WEIGHTS] = W
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## the skirt, the cloak and the scabbard of one who is bent by hand, after his body (the clips carry their own,
## worked out by tools/men/clear.py): the legs push the panels, the weight brings them back.
## `swing` keeps the angles from one moment to the next: eight panels, then the cloak
static func hang(bones: Array[Transform3D], swing: PackedFloat32Array, back := 0.0) -> void:
	var j := joints()
	var hip := bones[0]
	var down := hip.basis.transposed() * Vector3.DOWN
	var legs: Array = []
	for s in 2:
		var x := -1.0 if s == 0 else 1.0
		var t := 14 + s * 4
		var knee := bones[t] * (j[t + 1] + Vector3(-0.003 * x, 0, -0.004))
		legs.append([bones[t] * (j[t] + Vector3(-0.018 * x, -0.03, -0.022)), knee, 0.102, 0.098])
		legs.append([bones[t + 1] * (j[t + 1] + Vector3(0.007 * x, 0, 0.018)), bones[t + 1] * j[t + 2], 0.090, 0.060])
	var axes: Array[Vector3] = []
	var rests := PackedFloat32Array()
	for k in 8:
		var way: Vector3 = WAYS[k]
		axes.append(way.cross(Vector3.UP).normalized())
		rests.append(clampf(atan2(down.dot(way), maxf(-down.y, 0.05)) * 0.75 - 0.10, -0.24, 1.0))
		swing[k] = lerpf(swing[k], rests[k], 0.15)
	for it in 3:
		var turns: Array[Basis] = []
		var more := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
		for k in 8:
			turns.append(Basis(axes[k], swing[k]))
		for q: Array in _hem_points():
			var a: int = q[1]
			var b: int = q[2]
			var w: float = q[3]
			var ra: Vector3 = turns[a] * ((q[0] as Vector3) - j[26 + a])
			var rb: Vector3 = turns[b] * ((q[0] as Vector3) - j[26 + b])
			var p := hip * (ra + j[26 + a]).lerp(rb + j[26 + b], w)
			for l: Array in legs:
				var c := Geometry3D.get_closest_point_to_segment(p, l[0], l[1])
				var d := lerpf(l[2], l[3], (l[0] as Vector3).distance_to(c) / (l[0] as Vector3).distance_to(l[1])) - p.distance_to(c)
				if d <= 0.0:
					continue
				var n := hip.basis.transposed() * (p - c).normalized()
				var ga := maxf(0.0, axes[a].cross(ra).dot(n)) * (1.0 - w)
				var gb := maxf(0.0, axes[b].cross(rb).dot(n)) * w
				var k := d / maxf(ga * ga + gb * gb, 0.012)
				more[a] = maxf(more[a], minf(k * ga, 0.3))
				more[b] = maxf(more[b], minf(k * gb, 0.3))
		for k in 8:
			swing[k] = minf(swing[k] + more[k] * 0.9, 1.6)
	for k in 8:
		var turn := Basis(axes[k], swing[k])
		bones[26 + k] = hip * Transform3D(turn, j[26 + k] - turn * j[26 + k])
	var trunk := bones[3]
	var sag := trunk.basis.transposed() * Vector3.DOWN
	swing[8] = lerpf(swing[8], clampf(atan2(sag.z, maxf(-sag.y, 0.05)) * 0.85, -0.15, 1.1) + 0.10 + back, 0.18)
	var up := Basis(Vector3.LEFT, swing[8])
	bones[34] = trunk * Transform3D(up, j[34] - up * j[34])
	var low := Basis(Vector3.LEFT, swing[8] * 0.6)
	bones[35] = bones[34] * Transform3D(low, j[35] - low * j[35])
	var side := Basis(Vector3.BACK, -0.6 * maxf(0.0, swing[2]) - 0.05)
	bones[36] = hip * Transform3D(side, j[36] - side * j[36])
## a few points along the lower half of the skirt: [point, panel, other panel, share of the other]
static func _hem_points() -> Array:
	if _hem.is_empty():
		var arr: Array = parts()["skirt/1"]
		var P: PackedVector3Array = arr[0]
		var U: PackedVector2Array = arr[3]
		for y: float in [0.67, 0.79]:
			for k in 14:
				var to := Vector3(cos(TAU * k / 14.0) * 0.22, y, sin(TAU * k / 14.0) * 0.20)
				var best := -1
				for i in P.size():
					if int(U[i].x) % 64 > 25 and (best < 0 or P[i].distance_squared_to(to) < P[best].distance_squared_to(to)):
						best = i
				_hem.append([P[best], int(U[best].x + 0.1) % 64 - 26, maxi(0, int(U[best].x + 0.1) / 64 - 26), U[best].y])
	return _hem
static var _hem: Array = []
const WAYS := [Vector3(0, 0, -1), Vector3(-0.26, 0, -0.966), Vector3(-1, 0, 0), Vector3(-0.26, 0, 0.966), Vector3(0, 0, 1), Vector3(0.26, 0, 0.966), Vector3(1, 0, 0), Vector3(0.26, 0, -0.966)]

## a figure caught in a pose: a plain mesh with no bones left
static func still(src: ArrayMesh, slot := Slot.EASE, u := 0.0, bones: Array[Transform3D] = []) -> ArrayMesh:
	if src.get_surface_count() == 0:
		return src
	var arr := src.surface_get_arrays(0)
	var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var U: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var R: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	for i in P.size():
		if U[i].x < 1.5:
			continue
		if bones.is_empty():
			bones = pose(int(U[i].x - 1.5) % 16, slot, u)
		var pair := int(R[i].x + 0.1)
		var lift := floorf(R[i].y + 0.0005)
		var w := clampf(R[i].y - lift, 0.0, 1.0)
		var a := bones[pair % 64]
		var v := a * P[i]
		var n := a.basis * N[i]
		if w > 0.004:
			var b := bones[pair / 64]
			v = v.lerp(b * P[i], w)
			n = n.lerp(b.basis * N[i], w)
		if lift > 0.0:
			v += Vector3(0, fmod(lift, 128.0) * 0.02, -floorf(lift / 128.0) * 0.06)
		P[i] = v
		N[i] = n.normalized()
		U[i] = Vector2(0, U[i].y)
		R[i] = Vector2.ZERO
	arr[Mesh.ARRAY_VERTEX] = P
	arr[Mesh.ARRAY_NORMAL] = N
	arr[Mesh.ARRAY_TEX_UV] = U
	arr[Mesh.ARRAY_TEX_UV2] = R
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## how a figure of this set stands for its picture
static func sitting(set_id: int) -> Array:
	match set_id:
		0, 6, 8, 11, 13:
			return [Slot.READY, 0.0]
		5, 12:
			return [Slot.ACT_C, 0.62]
		4:
			return [Slot.READY, 0.0]
	return [Slot.EASE, 0.2]
