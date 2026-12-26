class_name Sculpt
extends RefCounted
## An indexed mesh under construction for the figures (people, horses, arms): shared vertices, so
## the vertex shader works once per point, and each point carries its place in the rig
## (see shaders/soldier_anim.gdshaderinc). `commit()` gives the ArrayMesh.

var pos := PackedVector3Array()
var nrm := PackedVector3Array()
var col := PackedColorArray()
var uvs := PackedVector2Array()
var rig := PackedVector2Array()
var idx := PackedInt32Array()

## the part being built: 0 still, 7 the horse with its tack (see shaders/soldier_anim.gdshaderinc)
var limb := 0
## everything added is moved by this
var shift := Vector3.ZERO
## people with bones (Men): the way they are armed, the bone what is drawn now is fixed to (-1: none)
## with the space it is drawn in, and how far a tall mount lifts them (see shaders/men.gdshaderinc)
var set_id := 0
var bone := -1
var bone_xf := Transform3D.IDENTITY
var lift := 0.0
## when not zero, the place in the rig of what is drawn now (instead of one bone alone)
var fixed := Vector2.ZERO
## where each part begins: [name, first index]; a name with @ is a thing fixed to that bone
var marks: Array = []
## the parts put on, for Men.tuck: [name, first point, first index, last index, what may hide each point]
var layers: Array = []

## what the points are made of (see shaders/matter.gdshaderinc); -1 = told by the colour
const PLAIN := 0
const PLATE := 1
const MAILED := 2
const WOVEN := 3
const HIDE := 4
const WOODEN := 5
const HAIRY := 6
var mat := -1
## how much the ready-made parts added now flutter at their lower edge (long horse cloths)
var hang := 0.0
## the beast this figure rides, or is (Beasts.SETS; -1: none), where its back bends, and whether the long cloth covers it
var beast := -1
var back := PackedVector2Array()
var draped := false

static func matter(c: Color) -> int:
	var top := maxf(c.r, maxf(c.g, c.b))
	if top < 0.13:
		return PLAIN
	if (c.g < 0.1 * c.r and c.b > 0.8 * c.r) or (c.r < 0.1 * c.g and c.b > 0.8 * c.g):
		return WOVEN
	if c.b < 0.06 * c.r:
		return HAIRY
	var g := c.g / maxf(c.r, 0.001)
	var b := c.b / maxf(c.r, 0.001)
	if g > 0.74 and g < 0.84 and b > 0.55 and b < 0.66:
		return PLAIN
	if b >= 1.02 and b < 1.3 and top - minf(c.r, minf(c.g, c.b)) < 0.22 * top and top > 0.24:
		return PLATE
	if absf(g - 0.815) < 0.03 and b < 0.42 and c.r > 0.55:
		return PLATE       # gold
	if absf(g - 0.6875) < 0.013 and absf(b - 0.4167) < 0.03:
		return WOODEN
	if (absf(g - 0.714) < 0.014 and absf(b - 0.476) < 0.03) or (absf(g - 0.667) < 0.008 and absf(b - 0.4167) < 0.03):
		return HIDE
	return WOVEN

## the colour with its material written in the alpha
func _made(c: Color) -> Color:
	if c.a > 0.99:
		c.a = 1.0 - 4.0 * (mat if mat >= 0 and matter(c) != PLAIN else matter(c)) / 255.0
	return c

## packs limb and weights into UV2: x = limb + w1 / 2, y = int(w2 * 100) + w3 / 2
static func pack(l: int, w1: float, w2 := 0.0, w3 := 0.0) -> Vector2:
	return Vector2(l + clampf(w1, 0.0, 1.0) * 0.5, floorf(clampf(w2, 0.0, 1.0) * 100.0) + clampf(w3, 0.0, 1.0) * 0.5)

func _rig_for(_p: Vector3, uv: Vector2) -> Vector2:
	# UV.y = 1: the simple swing of small animals' legs
	return Vector2.ZERO if limb == 0 or uv.y > 0.5 else pack(limb, 0.0)

## a vertex; returns its index
func vert(p: Vector3, n: Vector3, c: Color, uv := Vector2.ZERO) -> int:
	if bone >= 0:
		pos.append(bone_xf * p)
		nrm.append((bone_xf.basis * n).normalized())
		col.append(_made(c))
		uvs.append(Vector2(2.0 + set_id, uv.y if uv.y < 0.49 else 0.0))
		rig.append(fixed if fixed != Vector2.ZERO else Vector2(bone * 65.0, lift))
		return pos.size() - 1
	p += shift
	pos.append(p)
	nrm.append(n)
	col.append(_made(c))
	if limb == 7 and beast >= 0:
		uvs.append(Vector2(-1.0 - beast, uv.y if uv.y < 0.49 else 0.0))
		rig.append(_mount_bones(p))
	else:
		uvs.append(uv)
		rig.append(_rig_for(p, uv))
	return pos.size() - 1

## indices of a triangle, wound so that it faces along its vertex normals
func face(a: int, b: int, c: int) -> void:
	var n := nrm[a] + nrm[b] + nrm[c]
	if (pos[b] - pos[a]).cross(pos[c] - pos[a]).dot(n) > 0.0:
		idx.append(a); idx.append(c); idx.append(b)
	else:
		idx.append(a); idx.append(b); idx.append(c)

## ready-made arrays (a part from a ModelPack), recoloured point by point by `paint`
func add_arrays(arr: Array, paint := Callable()) -> void:
	var P: PackedVector3Array = arr[0]
	var N: PackedVector3Array = arr[1]
	var C: PackedColorArray = arr[2]
	var U: PackedVector2Array = arr[3]
	var I: PackedInt32Array = arr[4]
	var base := pos.size()
	for i in P.size():
		pos.append(P[i] + shift)
		nrm.append(N[i])
		col.append(_made(paint.call(C[i], P[i]) if paint.is_valid() else C[i]))
		uvs.append(Vector2(-1.0 - maxi(beast, 0), hang * 0.45 * smoothstep(1.35, 0.6, P[i].y) if hang > 0.0 else 0.0))
		rig.append(U[i])
	for i in I.size():
		idx.append(base + I[i])

## a beast of the pack (Beasts), `size` times as large
func add_beast(arr: Array, size := 1.0, paint := Callable()) -> void:
	var P: PackedVector3Array = arr[0]
	var N: PackedVector3Array = arr[1]
	var C: PackedColorArray = arr[2]
	var U: PackedVector2Array = arr[3]
	var I: PackedInt32Array = arr[4]
	var base := pos.size()
	for i in P.size():
		pos.append(P[i] * size + shift)
		nrm.append(N[i])
		col.append(paint.call(C[i], P[i]) if paint.is_valid() else C[i])
		uvs.append(Vector2(-1.0 - beast, 0.0))
		rig.append(U[i])
	for i in I.size():
		idx.append(base + I[i])

## what is set on the back of a mount goes with the nearest bones of its trunk, what is on its head with the
## head; on a horse in its long cloth, with the quarter of the cloth it is sewn on (tools/beasts/rig.py)
func _mount_bones(p: Vector3) -> Vector2:
	if back.size() < 3:
		return Vector2(65.0, 0.0)
	if beast == 0 and draped and p.y < 1.24:
		var w := smoothstep(1.24, 0.74, p.y) * smoothstep(0.0, 0.30, absf(p.z - 0.02)) * smoothstep(0.01, 0.13, absf(p.x)) * 0.94
		return Vector2((2 if p.z < 0.02 else 0) + 64 * ((27 if p.x < 0.0 else 28) if p.z < 0.02 else (29 if p.x < 0.0 else 30)), w)
	if p.z < back[2].y * 2.6 - 0.1:
		return Vector2(5 * 65.0, 0.0)
	var a := (back[0].y + back[1].y) * 0.5
	var b := (back[1].y + back[2].y) * 0.5
	var r := (back[0].y - back[2].y) * 0.42
	if p.z > (a + b) * 0.5:
		return Vector2(1.0, smoothstep(a - r, a + r, p.z))
	return Vector2(1.0 + 64.0 * 2.0, smoothstep(b + r, b - r, p.z))

## another figure's mesh, moved by `xf` (indexed or not)
func append_mesh(src: ArrayMesh, xf := Transform3D.IDENTITY) -> void:
	for s in src.get_surface_count():
		var arr := src.surface_get_arrays(s)
		var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var N: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var C: Variant = arr[Mesh.ARRAY_COLOR]
		var U: Variant = arr[Mesh.ARRAY_TEX_UV]
		var U2: Variant = arr[Mesh.ARRAY_TEX_UV2]
		var I: Variant = arr[Mesh.ARRAY_INDEX]
		var base := pos.size()
		var nb := xf.basis.inverse().transposed()
		for i in P.size():
			pos.append(xf * P[i])
			nrm.append((nb * N[i]).normalized())
			col.append((C as PackedColorArray)[i] if C != null and (C as PackedColorArray).size() > i else Color.WHITE)
			uvs.append((U as PackedVector2Array)[i] if U != null and (U as PackedVector2Array).size() > i else Vector2.ZERO)
			rig.append((U2 as PackedVector2Array)[i] if U2 != null and (U2 as PackedVector2Array).size() > i else Vector2.ZERO)
		if I != null and (I as PackedInt32Array).size() > 0:
			for i in (I as PackedInt32Array):
				idx.append(base + i)
		else:
			for i in P.size():
				idx.append(base + i)

func triangles() -> int:
	return idx.size() / 3

func commit() -> ArrayMesh:
	# a rider carries the mark of his mount: the shader sets him on its back
	if beast >= 0:
		for i in uvs.size():
			if uvs[i].x > 11.5 and uvs[i].x < 17.5:
				uvs[i].x += 16.0 * (beast + 1)
	var m := ArrayMesh.new()
	if pos.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = rig
	arr[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
