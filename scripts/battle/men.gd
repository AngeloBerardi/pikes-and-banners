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
	"weapon", "off", "nock", "arrow"]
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
		st.uvs.append(Vector2(x, k.a * 0.46 if s < 3 or s > 7 else -1.0))
		st.rig.append(Vector2(U[i].x, U[i].y + st.lift))
	for i in I.size():
		st.idx.append(base + I[i])

## what follows (prisms, lathes, cloths) is fixed to a bone, drawn in the space of `xf`
static func on(st: Sculpt, name: String, xf := Transform3D.IDENTITY) -> void:
	st.bone = bone(name)
	st.bone_xf = xf

static func off(st: Sculpt) -> void:
	st.bone = -1
	st.bone_xf = Transform3D.IDENTITY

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
		B[i * 4] = pair % 32
		B[i * 4 + 1] = pair / 32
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
			bones = pose(int(U[i].x - 1.5), slot, u)
		var pair := int(R[i].x + 0.1)
		var lift := floorf(R[i].y + 0.0005)
		var w := clampf(R[i].y - lift, 0.0, 1.0)
		var a := bones[pair % 32]
		var v := a * P[i]
		var n := a.basis * N[i]
		if w > 0.004:
			var b := bones[pair / 32]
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
