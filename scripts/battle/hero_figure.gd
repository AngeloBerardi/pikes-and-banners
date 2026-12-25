class_name HeroFigure
extends RefCounted
## The captain as the player made him: bust, on foot, on horseback and his banner, built from the
## numbers in `Aspetto`. All colours are written with alpha 0.5: shaders and tinting leave them be
## (the soldiers' colours, instead, change from man to man).

const STEEL := Figures.STEEL
const MAIL := Figures.MAIL
const LEATHER := Figures.LEATHER
const GOLD := Figures.GOLD
const DARK := Figures.DARK
const BOOT := Figures.BOOT
const HOSE := Color(0.34, 0.27, 0.21)
const ARM := Figures.ARM

## swap the team markers for the company's colours and mark every colour as final
static func _finish(src: ArrayMesh, look: Dictionary) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _final(src.surface_get_arrays(0), look))
	return m

static func _final(arr: Array, look: Dictionary) -> Array:
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var team := Aspetto.colour(look)
	var trim := Aspetto.accent(look)
	for k in cols.size():
		var c := cols[k]
		if c.r > 0.4 and c.g < 0.1 and c.b > 0.4:
			c = team * c.r
		elif c.r < 0.1 and c.g > 0.4 and c.b > 0.4:
			c = trim * c.g
		# final colours keep their material too, in the same steps below one half
		c.a = 0.502 - (1.0 - c.a) if c.a > 0.9 else 0.502
		cols[k] = c
	arr[Mesh.ARRAY_COLOR] = cols
	return arr

## a mesh built with the soldiers' markers, dressed as the captain: his colours and his skin
static func dress(src: ArrayMesh, look: Dictionary) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var skin: Color = Aspetto.SKINS[look["skin"]]
	for k in cols.size():
		var c := cols[k]
		# the soldiers' skin tone, plain or shaded (hose and leather are much darker)
		if c.a > 0.75 and c.r > 0.7 and c.b > 0.4 and absf(c.g / c.r - 0.79) < 0.04 and absf(c.b / c.r - 0.605) < 0.045:
			cols[k] = skin * (c.r / Figures.SKIN.r)
	arr[Mesh.ARRAY_COLOR] = cols
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _finish(m, look)

## the charge of the arms laid flat on a plane: `u` to the right and `v` up, as seen from outside
static func emblem(st: Sculpt, look: Dictionary, at: Vector3, u: Vector3, v: Vector3, w: float, h: float, col: Color, uv := Vector2.ZERO) -> void:
	var n := u.cross(v).normalized()
	for poly: PackedVector2Array in Aspetto.emblem_shapes(int(look.get("emblem", 0))):
		var idx := Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			var p: Array = []
			for k in 3:
				var q := poly[idx[i + k]]
				p.append(at + u * q.x * w + v * q.y * h)
			Figures._tri(st, p[0], p[1], p[2], n, n, n, col, uv)

# ---------------------------------------------------------------- the captain

const HAIRS := ["hair", "hair", "bob", "long", "tail", "braid", "curls", ""]
const BEARDS := ["", "moustache", "goatee", "beard", "beard_full", "beard_long"]
const HATS := ["none", "hood", "cap", "plumedhat", "bandana", "coif", "sallet", "barbute", "morion", "armet", "gilded"]
const KITS := ["padded", "mail", "brigandine", "plate"]

## his choices as an outfit (see Outfits.dress)
static func outfit(look: Dictionary) -> Dictionary:
	var skin: Color = Aspetto.SKINS[look["skin"]]
	var tint: Color = Aspetto.TINTS[look["tint"]]
	var coat := Aspetto.colour(look)
	var hat: String = HATS[look["hat"]]
	var hair := int(look["hair"])
	var o := {"tone": skin, "eyes": Aspetto.EYES[look["eyes"]], "brows": tint.darkened(0.15), "female": int(look["f"]) == 1,
		"hair": HAIRS[hair], "hair_col": tint if hair != 1 else tint.lerp(skin, 0.45), "beard": BEARDS[look["beard"]], "beard_col": tint,
		"helm": hat, "kit": KITS[look["armour"]], "coat": coat, "trim": Aspetto.accent(look), "hose": HOSE, "hood": coat.darkened(0.18),
		"cloth": coat.darkened(0.18), "shirt": coat.darkened(0.12), "final": true}
	if int(look["armour"]) == 0:
		o["scarf"] = LEATHER
	if hat == "gilded":
		o["extras"] = ["plume"]
	return o

static func _wear(st: Sculpt, look: Dictionary, rides: bool) -> void:
	var o := outfit(look)
	var fem := "_f" if o["female"] else ""
	if rides:
		o["mount"] = "his"
	if int(look["cloak"]) > 0:
		o["cape" if rides else "cloak"] = Aspetto.COLOURS[int(look["cloak"]) - 1].darkened(0.12)
	Outfits.dress(st, o)
	Outfits._extras(st, o)
	var skin: Color = o["tone"]
	if int(look["hat"]) != 9:
		match int(look["mark"]):
			1: Men.put(st, "scar" + fem, skin.lerp(Color(0.60, 0.20, 0.18), 0.55), Color(0, 0, 0, 0), Sculpt.PLAIN)
			2: Men.put(st, "patch" + fem, Color(0.08, 0.06, 0.05), Color(0, 0, 0, 0), Sculpt.PLAIN)
			3: Men.put(st, "freckles" + fem, skin.darkened(0.28), Color(0, 0, 0, 0), Sculpt.PLAIN)
	# his arms on the breast, laid on the cloth or on the plate
	if int(look["emblem"]) > 0 and Figures.lv() < 2:
		Men.on(st, "spine_03")
		var laid := {}
		emblem_on(st, look, func(q: Vector2) -> Vector3:
			var key := (q * 400.0).round()
			if not laid.has(key):
				var p := Vector3(-q.x * 0.17, 1.265 + q.y * 0.19, 0.0)
				var h := Men.touch(st, p + Vector3.FORWARD * 0.6, Vector3.BACK)
				laid[key] = (h[0] as Vector3) + Vector3.FORWARD * 0.004 if not h.is_empty() else p + Vector3.FORWARD * 0.19
			return laid[key], Vector3.FORWARD, Aspetto.accent(look))
		Men.off(st)
	Men.tuck(st)

## the charge laid on a curved surface: `place` turns a point of the square (-0.5 .. 0.5) into space
static func emblem_on(st: Sculpt, look: Dictionary, place: Callable, out: Vector3, col: Color, deep := 2) -> void:
	for poly: PackedVector2Array in Aspetto.emblem_shapes(int(look.get("emblem", 0))):
		var idx := Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			_lay(st, poly[idx[i]], poly[idx[i + 1]], poly[idx[i + 2]], place, out, col, deep)

static func _lay(st: Sculpt, a: Vector2, b: Vector2, c: Vector2, place: Callable, out: Vector3, col: Color, deep: int) -> void:
	if deep > 0:
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		for t in [[a, ab, ca], [ab, b, bc], [ca, bc, c], [ab, bc, ca]]:
			_lay(st, t[0], t[1], t[2], place, out, col, deep - 1)
		return
	Figures._tri(st, place.call(a), place.call(b), place.call(c), out, out, out, col, Vector2.ZERO)

## his shield: a heater in his colours with his charge
static func _shield(st: Sculpt, look: Dictionary, h := 0.66, w := 0.50) -> void:
	var coat := Aspetto.colour(look)
	var plain := int(look["emblem"]) == 0
	Gear.stand = 0.034 if KITS[look["armour"]] == "plate" else 0.012
	Gear.heater(st, h, w, coat, Aspetto.accent(look) if plain else coat)
	if not plain and Figures.lv() < 2:
		Gear._strapped(st, Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)))
		emblem_on(st, look, func(q: Vector2) -> Vector3:
			var x := -q.x * w * 0.70
			return Vector3(x, h * 0.06 + q.y * h * 0.60, w * 0.15 * pow(x / (w * 0.5), 2.0) - 0.006), Vector3.FORWARD, Aspetto.accent(look))
		Men.off(st)
	Gear.stand = 0.0

## head and shoulders
static func bust(look: Dictionary) -> ArrayMesh:
	var st := Figures._st()
	st.set_id = Men.SETS["plain"]
	_wear(st, look, false)
	return _finish(Men.still(st.commit(), Men.Slot.EASE, 0.1), look)

## standing, sword in hand and shield on the arm
static func foot(look: Dictionary, pose := true) -> ArrayMesh:
	var m := _foot(look).commit()
	return _finish(Men.still(m, Men.Slot.EASE, 0.1) if pose else m, look)

static func _foot(look: Dictionary) -> Sculpt:
	var st := Figures._st()
	st.set_id = Men.SETS["sword"]
	_wear(st, look, false)
	Gear.sword(st, 0.86, 0.025, GOLD)
	Gear.hip(st)
	_shield(st, look)
	return st

## in the saddle of his own horse
static func rider(look: Dictionary, pose := true) -> ArrayMesh:
	var m := _rider(look).commit()
	return _finish(Men.still(m, Men.Slot.READY, 0.0) if pose else m, look)

## his horse, with nobody in the saddle
static func _steed(look: Dictionary) -> Sculpt:
	var st := Figures._st()
	var hc: Color = Aspetto.COATS[look["horse"]]
	var bard := int(look["bard"])
	var o := {"plate": bard == 2}
	if int(look["horse"]) == 5:
		o["pinto"] = Color(0.42, 0.24, 0.13)
	var trim := Aspetto.accent(look)
	Figures.horse(st, hc, bard == 1, o)
	st.limb = 7
	if bard == 1 and int(look["emblem"]) > 0:
		emblem(st, look, Vector3(0.408, 0.96, 0.48), Vector3.FORWARD, Vector3.UP, 0.32, 0.34, trim)
		emblem(st, look, Vector3(-0.408, 0.96, 0.48), Vector3.BACK, Vector3.UP, 0.32, 0.34, trim)
	return st

static func _rider(look: Dictionary) -> Sculpt:
	var st := _steed(look)
	st.set_id = Men.SETS["rider"]
	Outfits.room(st)
	_wear(st, look, true)
	Gear.sword(st, 0.92, 0.026, GOLD)
	_shield(st, look, 0.54, 0.42)
	return st

# ---------------------------------------------------------------- made aside, while he is on show

static var busy := false     # a figure is being made in another thread: whoever makes others waits (Portraits)

## what `figure` needs from the disk, loaded beforehand
static func prepare() -> void:
	Men.joints()
	Men.parts()
	Figures.horse_part("body")

## the arrays of a figure with its bones still in it ("foot", "rider", "steed"). It never speaks to the
## renderer, so it can run in another thread; only one at a time (the makers keep notes in static variables)
static func figure(look: Dictionary, kind: String) -> Array:
	var fine := Figures.fine
	var lo := Figures.lo
	Figures.fine = 2
	Figures.lo = false
	var st := _foot(look) if kind == "foot" else (_rider(look) if kind == "rider" else _steed(look))
	Figures.fine = fine
	Figures.lo = lo
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = st.pos
	arr[Mesh.ARRAY_NORMAL] = st.nrm
	arr[Mesh.ARRAY_COLOR] = st.col
	arr[Mesh.ARRAY_TEX_UV] = st.uvs
	arr[Mesh.ARRAY_TEX_UV2] = st.rig
	arr[Mesh.ARRAY_INDEX] = st.idx
	return _final(arr, look)

## the company's banner: its colour, its arms on both faces
## a war banner on its pole: a woven cloth that waves (shaders/solid*.gdshader), cut in two tails,
## bordered, fringed at the ends, with a gilded finial and tassels
static func banner_cloth(st: Sculpt, coat: Color, trim: Color, wood: Color) -> void:
	Figures.prism(st, Vector3(0, 0, 0), Vector3(0, 6.02, 0), Vector2(0.055, 0.055), Vector2(0.045, 0.045), 8, wood)
	for y in [1.1, 2.6, 4.0]:
		Figures.prism(st, Vector3(0, y, 0), Vector3(0, y + 0.07, 0), Vector2(0.066, 0.066), Vector2(0.066, 0.066), 8, GOLD.darkened(0.2))
	Figures.prism(st, Vector3(-0.12, 5.80, 0), Vector3(1.52, 5.80, 0), Vector2(0.032, 0.032), Vector2(0.032, 0.032), 6, wood.darkened(0.1))
	Figures.ellipsoid(st, Vector3(1.55, 5.80, 0), Vector3(0.06, 0.06, 0.06), GOLD, Vector2.ZERO, 7, 4)
	Figures.ellipsoid(st, Vector3(0, 6.10, 0), Vector3(0.12, 0.12, 0.12), GOLD, Vector2.ZERO, 9, 6)
	Figures.prism(st, Vector3(0, 6.18, 0), Vector3(0, 6.62, 0), Vector2(0.075, 0.02), Vector2(0.004, 0.004), 4, GOLD)
	var nx := 12
	var ny := 10
	for i in nx:
		var u0 := float(i) / nx
		var u1 := float(i + 1) / nx
		# two pointed tails
		var low := func(u: float) -> float: return 4.42 - 0.62 * (1.0 - absf(fmod(u * 2.0, 1.0) * 2.0 - 1.0) if u < 1.0 else 0.0)
		for j in ny:
			var row: Array = []
			for q in [[u0, j], [u1, j], [u0, j + 1], [u1, j + 1]]:
				var v := float(q[1]) / ny
				row.append(Vector3(0.06 + float(q[0]) * 1.40, lerpf(5.76, low.call(float(q[0])), v), 0.0))
			var edge := i == 0 or i == nx - 1 or j == ny - 1 or j == 0
			for side in [-1.0, 1.0]:
				var o := Vector3(0, 0, 0.014 * side)
				Figures.cloth(st, [[row[0] + o, row[1] + o], [row[2] + o, row[3] + o]], trim if edge else coat, Vector2.ZERO, Vector3(0, 0, side))
	for x in [0.0, 1.5]:
		Figures.prism(st, Vector3(x, 5.78, 0.05), Vector3(x + 0.05, 5.28, 0.06), Vector2(0.012, 0.012), Vector2(0.012, 0.012), 4, GOLD)
		Figures.prism(st, Vector3(x + 0.05, 5.30, 0.06), Vector3(x + 0.05, 5.12, 0.06), Vector2(0.03, 0.03), Vector2(0.05, 0.05), 6, GOLD.darkened(0.1))

static func flag(look: Dictionary) -> ArrayMesh:
	var st := Figures._st()
	var coat := Aspetto.colour(look)
	var trim := Aspetto.accent(look)
	var wood := Color(0.48, 0.33, 0.2)
	banner_cloth(st, coat, trim, wood)
	if int(look["emblem"]) > 0:
		# cut fine, so that it waves with the cloth it lies on
		for side: float in [1.0, -1.0]:
			emblem_on(st, look, func(q: Vector2) -> Vector3: return Vector3(0.75 + q.x * side * 1.06, 5.08 + q.y, 0.031 * side), Vector3.BACK * side, trim, 3)
	else:
		Figures.box(st, Vector3(0.75, 5.1, 0.0), Vector3(1.4, 0.24, 0.06), trim)
	return _finish(st.commit(), look)
