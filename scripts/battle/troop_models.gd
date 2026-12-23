class_name TroopModels
extends RefCounted
## The soldiers of the far cultures (frozen north, steppe, mountains, desert, savannah, jungle,
## islands) and the glory of every realm. One builder drives them all from a table
## (`TroopSpecs.SPECS`: helmet, armour, weapon, shield, mount, extras); the weapons, mounts and
## helmets that Figures does not have are made here, with the same soft shapes and the same markers
## (TEAM magenta, ACCENT cyan, HAIR yellow) so that the shader dyes each man.

const FUR := Color(0.44, 0.31, 0.20)
const FUR_PALE := Color(0.84, 0.82, 0.78)
const BONE := Color(0.86, 0.82, 0.68)
const BAMBOO := Color(0.74, 0.68, 0.34)
const CLAY := Color(0.62, 0.33, 0.20)
const ARM := Vector2(1, 0)
const LEG := Vector2(0, 1)

static func has(kind: String) -> bool:
	return TroopSpecs.SPECS.has(kind)

static func _col(v, fallback: Color) -> Color:
	if v is Color:
		return v
	if v is String and v == "team":
		return Figures.TEAM
	return fallback

# ---------------------------------------------------------------- mounts

static func _camel(st: Sculpt, barded: bool, coat: Color) -> void:
	st.limb = 7
	Beasts.put(st, "camel", 1.10)
	# a saddle cloth between the humps, and a long cloth for the armoured ones
	var cy := 1.7 - 0.38 * 0.55
	Figures.loft(st, [[Vector3(0, cy + 0.34, -0.2), 0.36, 0.22], [Vector3(0, cy + 0.38, 0.0), 0.37, 0.24], [Vector3(0, cy + 0.34, 0.2), 0.36, 0.22]], 8, coat)
	if barded:
		for sx in [-1.0, 1.0]:
			var x: float = sx * 0.35
			# it comes from under the saddle, over the ribs
			Figures.cloth(st, [[Vector3(sx * 0.10, cy + 0.27, -0.55), Vector3(sx * 0.10, cy + 0.27, 0.7)], [Vector3(sx * 0.27, cy + 0.24, -0.55), Vector3(sx * 0.27, cy + 0.24, 0.7)], [Vector3(x, cy + 0.12, -0.55), Vector3(x, cy + 0.12, 0.7)], [Vector3(x * 1.1, cy - 0.5, -0.55), Vector3(x * 1.1, cy - 0.5, 0.7)]], coat, Vector2.ZERO, Vector3(sx, 0, 0))
			Figures.cloth(st, [[Vector3(x * 1.1, cy - 0.5, -0.55), Vector3(x * 1.1, cy - 0.5, 0.7)], [Vector3(x * 1.12, cy - 0.66, -0.55), Vector3(x * 1.12, cy - 0.66, 0.7)]], Figures.ACCENT, Vector2.ZERO, Vector3(sx, 0, 0))

static func _elephant(st: Sculpt, s: Dictionary) -> void:
	st.limb = 7
	Beasts.put(st, "elephant")
	var cy := 2.25 - 0.78 * 0.55
	# rings of iron on the tusks
	for sx in [-1.0, 1.0]:
		var a := Vector3(sx * 0.234, cy + 0.234 + 0.28 - 0.52 * 0.7, -1.2 - 0.28 - 0.52 * 0.7)
		Figures.lathe(st, a + Vector3(sx * 0.03, -0.08, -0.12), [Vector2(0.06, 0.0), Vector2(0.065, 0.05)], 8, Figures.STEEL.darkened(0.3), Vector2.ZERO)
	var cloth_col := Figures.TEAM
	var armoured: bool = s.get("armoured", false)
	for sx in [-1.0, 1.0]:
		var x: float = sx * 0.74
		Figures.cloth(st, [[Vector3(x, cy + 0.45, -0.85), Vector3(x, cy + 0.45, 1.0)], [Vector3(x * 1.08, cy - 0.45, -0.85), Vector3(x * 1.08, cy - 0.45, 1.0)]], cloth_col, Vector2.ZERO, Vector3(sx, 0, 0))
		Figures.cloth(st, [[Vector3(x * 1.08, cy - 0.45, -0.85), Vector3(x * 1.08, cy - 0.45, 1.0)], [Vector3(x * 1.1, cy - 0.65, -0.85), Vector3(x * 1.1, cy - 0.65, 1.0)]], Figures.ACCENT, Vector2.ZERO, Vector3(sx, 0, 0))
	Figures.loft(st, [[Vector3(0, cy + 0.68, -0.8), 0.6, 0.18], [Vector3(0, cy + 0.74, 0.1), 0.64, 0.26], [Vector3(0, cy + 0.68, 0.9), 0.6, 0.2]], 8, cloth_col)
	if armoured:
		# plates on the forehead and the trunk root
		var head := Vector3(0, cy + 0.78 * 0.3 + 0.28, -1.2 - 0.28)
		Figures.ellipsoid(st, head + Vector3(0, 0.18, -0.2), Vector3(0.33, 0.3, 0.22), Figures.STEEL.darkened(0.12), Vector2(0.5, 0), 8, 5)
		for k in 3:
			Figures.ellipsoid(st, Vector3(0, cy + 0.9, -0.5 + k * 0.5), Vector3(0.5, 0.06, 0.2), Figures.STEEL.darkened(0.2), Vector2.ZERO, 7, 3)

## the wooden turret of the living towers, over the armoured elephant's back
static func _howdah(st: Sculpt) -> void:
	var y := 1.2
	Figures.box(st, Vector3(0, y + 0.06, 0.02), Vector3(1.0, 0.1, 1.5), Figures.WOOD.darkened(0.1))
	for sx in [-1.0, 1.0]:
		Figures.cloth(st, [[Vector3(sx * 0.5, y + 0.1, -0.74), Vector3(sx * 0.5, y + 0.1, 0.78)], [Vector3(sx * 0.5, y + 0.62, -0.74), Vector3(sx * 0.5, y + 0.62, 0.78)]], Figures.TEAM, Vector2.ZERO, Vector3(sx, 0, 0))
	for sz in [-1.0, 1.0]:
		Figures.cloth(st, [[Vector3(-0.5, y + 0.1, sz * 0.76 + 0.02), Vector3(0.5, y + 0.1, sz * 0.76 + 0.02)], [Vector3(-0.5, y + 0.55, sz * 0.76 + 0.02), Vector3(0.5, y + 0.55, sz * 0.76 + 0.02)]], Figures.ACCENT, Vector2.ZERO, Vector3(0, 0, sz))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Figures.prism(st, Vector3(sx * 0.5, y + 0.05, sz * 0.74 + 0.02), Vector3(sx * 0.5, y + 0.72, sz * 0.74 + 0.02), Vector2(0.03, 0.03), Vector2(0.026, 0.026), 5, Figures.WOOD.darkened(0.15))

static func _buffalo(st: Sculpt) -> void:
	st.limb = 7
	var l := 0.9
	var t := 0.5
	var cy := 1.42 - t * 0.55
	var from := st.pos.size()
	Beasts.put(st, "buffalo", 1.13)
	# a leaner barrel, so that the rider's shins hang beside it and not in it (the head keeps its breadth)
	for i in range(from, st.pos.size()):
		st.pos[i].x *= lerpf(1.0, 0.86, smoothstep(-1.15, -0.75, st.pos[i].z))
	var head := Vector3(0, cy + t * 0.3 - 0.1, -l - 0.22)
	for sx in [-1.0, 1.0]:
		Figures.loft(st, [[head + Vector3(sx * 0.2, 0.2, 0.1), 0.05, 0.05], [head + Vector3(sx * 0.44, 0.22, 0.0), 0.04, 0.04], [head + Vector3(sx * 0.6, 0.38, -0.08), 0.03, 0.03],
			[head + Vector3(sx * 0.56, 0.56, -0.18), 0.012, 0.012]], 6, Color(0.82, 0.78, 0.62), Vector2(0.5, 0))
	Figures.loft(st, [[Vector3(0, cy + 0.34, -0.15), 0.35, 0.24], [Vector3(0, cy + 0.38, 0.12), 0.37, 0.26]], 8, Figures.TEAM)

# ---------------------------------------------------------------- headgear

## the helmets and hats of the far cultures (Figures.helmet sends here what it does not know)
static func helmet(st: Sculpt, kind: String, c: Vector3) -> void:
	match kind:
		"fur":
			Figures.lathe(st, c, [Vector2(0.15, 0.0), Vector2(0.162, 0.045), Vector2(0.145, 0.105), Vector2(0.085, 0.155), Vector2(0.0, 0.165)], 12, FUR)
			Figures.lathe(st, c, [Vector2(0.165, -0.005), Vector2(0.165, 0.045)], 12, FUR.lightened(0.15))
			for sx in [-1.0, 1.0]:
				Figures.ellipsoid(st, c + Vector3(sx * 0.14, -0.06, 0.03), Vector3(0.04, 0.08, 0.06), FUR.darkened(0.1), Vector2.ZERO, 6, 4)
		"coif":
			Figures.lathe(st, c + Vector3(0, -0.01, 0.01), [Vector2(0.124, -0.1), Vector2(0.142, 0.02), Vector2(0.13, 0.095), Vector2(0.07, 0.15), Vector2(0.0, 0.158)], 14, Figures.MAIL.darkened(0.04), Vector2.ZERO, 1.05, -PI * 0.5 + 0.62, TAU - 1.24)
		"horned":
			Figures.lathe(st, c, [Vector2(0.134, 0.0), Vector2(0.138, 0.05), Vector2(0.114, 0.115), Vector2(0.06, 0.155), Vector2(0.0, 0.165)], 14, Figures.STEEL)
			Figures.lathe(st, c, [Vector2(0.14, 0.012), Vector2(0.14, 0.036)], 14, Figures.GOLD.darkened(0.2))
			Figures.prism(st, c + Vector3(0, 0.1, -0.13), c + Vector3(0, -0.04, -0.128), Vector2(0.012, 0.008), Vector2(0.012, 0.006), 4, Figures.STEEL.darkened(0.1))
			for sx in [-1.0, 1.0]:
				Figures.loft(st, [[c + Vector3(sx * 0.13, 0.08, 0.0), 0.024, 0.024], [c + Vector3(sx * 0.21, 0.12, 0.0), 0.022, 0.022], [c + Vector3(sx * 0.27, 0.22, 0.0), 0.014, 0.014],
					[c + Vector3(sx * 0.26, 0.31, 0.0), 0.004, 0.004]], 6, BONE)
		"bear":
			var fur := Color(0.28, 0.19, 0.13)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.01), [Vector2(0.15, -0.05), Vector2(0.17, 0.04), Vector2(0.15, 0.115), Vector2(0.085, 0.17), Vector2(0.0, 0.18)], 12, fur, Vector2.ZERO, 1.08)
			Figures.ellipsoid(st, c + Vector3(0, 0.1, -0.16), Vector3(0.07, 0.05, 0.1), fur.lightened(0.05), Vector2.ZERO, 7, 4)
			Figures.ellipsoid(st, c + Vector3(0, 0.1, -0.25), Vector3(0.03, 0.025, 0.02), Color(0.06, 0.05, 0.05), Vector2.ZERO, 5, 3)
			for sx in [-1.0, 1.0]:
				Figures.ellipsoid(st, c + Vector3(sx * 0.11, 0.18, 0.02), Vector3(0.045, 0.045, 0.03), fur.darkened(0.1), Vector2.ZERO, 6, 4)
		"wolf":
			var fur := Color(0.5, 0.5, 0.52)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.01), [Vector2(0.15, -0.05), Vector2(0.165, 0.04), Vector2(0.145, 0.115), Vector2(0.08, 0.165), Vector2(0.0, 0.172)], 12, fur, Vector2.ZERO, 1.08)
			Figures.prism(st, c + Vector3(0, 0.13, -0.1), c + Vector3(0, 0.08, -0.27), Vector2(0.05, 0.04), Vector2(0.025, 0.02), 6, fur.lightened(0.06))
			for sx in [-1.0, 1.0]:
				Figures.prism(st, c + Vector3(sx * 0.1, 0.15, 0.03), c + Vector3(sx * 0.12, 0.3, 0.05), Vector2(0.04, 0.02), Vector2(0.004, 0.004), 4, fur.darkened(0.15))
		"conical":
			Figures.lathe(st, c, [Vector2(0.14, 0.0), Vector2(0.132, 0.08), Vector2(0.095, 0.18), Vector2(0.04, 0.27), Vector2(0.0, 0.31)], 12, Figures.STEEL.darkened(0.12))
			Figures.lathe(st, c, [Vector2(0.15, -0.012), Vector2(0.15, 0.048)], 12, FUR)
			Figures.prism(st, c + Vector3(0, 0.3, 0), c + Vector3(0, 0.37, 0), Vector2(0.012, 0.012), Vector2(0.003, 0.003), 4, Figures.GOLD)
		"felt":
			Figures.lathe(st, c, [Vector2(0.13, 0.0), Vector2(0.142, 0.05), Vector2(0.118, 0.115), Vector2(0.07, 0.15), Vector2(0.0, 0.152)], 12, Color(0.52, 0.5, 0.44))
			Figures.lathe(st, c, [Vector2(0.15, -0.005), Vector2(0.14, 0.03)], 12, Color(0.52, 0.5, 0.44).darkened(0.15))
		"turban":
			_turban(st, c)
		"veil":
			_turban(st, c)
			Figures.lathe(st, c + Vector3(0, -0.01, 0.0), [Vector2(0.15, -0.115), Vector2(0.152, -0.03)], 10, Color(0.9, 0.87, 0.78), Vector2.ZERO, 1.0, -PI * 0.5 - 1.25, 2.5)
		"headband":
			Figures.lathe(st, c, [Vector2(0.136, 0.05), Vector2(0.136, 0.085)], 12, Figures.ACCENT)
		"feather":
			Figures.lathe(st, c, [Vector2(0.136, 0.05), Vector2(0.136, 0.085)], 12, Figures.ACCENT)
			Figures.loft(st, [[c + Vector3(0.1, 0.08, 0.04), 0.012, 0.02], [c + Vector3(0.14, 0.2, 0.06), 0.02, 0.03], [c + Vector3(0.16, 0.32, 0.08), 0.004, 0.006]], 5, Color(0.78, 0.16, 0.1))
		"mane":
			var mane := Color(0.46, 0.25, 0.1)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.02), [Vector2(0.19, -0.09), Vector2(0.23, 0.0), Vector2(0.2, 0.11), Vector2(0.12, 0.18), Vector2(0.0, 0.2)], 12, mane, Vector2.ZERO, 1.05, -PI * 0.5 + 0.8, TAU - 1.6)
			Figures.lathe(st, c + Vector3(0, -0.02, 0.02), [Vector2(0.13, 0.09), Vector2(0.1, 0.17), Vector2(0.0, 0.19)], 10, mane.darkened(0.1))
		"leaf":
			var green := Color(0.28, 0.46, 0.2)
			Figures.lathe(st, c, [Vector2(0.138, 0.04), Vector2(0.14, 0.09), Vector2(0.09, 0.14), Vector2(0.0, 0.15)], 10, green)
			for k in 7:
				var a := TAU * k / 7.0
				Figures.prism(st, c + Vector3(cos(a) * 0.12, 0.1, sin(a) * 0.12), c + Vector3(cos(a) * 0.19, 0.2, sin(a) * 0.19), Vector2(0.03, 0.005), Vector2(0.004, 0.003), 4, green.lightened(0.1 * (k % 2)))
		"panther":
			var fur := Color(0.12, 0.12, 0.14)
			Figures.lathe(st, c + Vector3(0, -0.01, 0.01), [Vector2(0.14, -0.04), Vector2(0.155, 0.04), Vector2(0.14, 0.11), Vector2(0.08, 0.16), Vector2(0.0, 0.17)], 12, fur, Vector2.ZERO, 1.06)
			Figures.prism(st, c + Vector3(0, 0.12, -0.1), c + Vector3(0, 0.07, -0.25), Vector2(0.05, 0.04), Vector2(0.03, 0.025), 6, fur.lightened(0.05))
			for sx in [-1.0, 1.0]:
				Figures.ellipsoid(st, c + Vector3(sx * 0.1, 0.17, 0.0), Vector3(0.035, 0.04, 0.025), fur, Vector2.ZERO, 5, 3)
				Figures.ellipsoid(st, c + Vector3(sx * 0.055, 0.1, -0.22), Vector3(0.012, 0.008, 0.006), Color(0.9, 0.8, 0.2), Vector2.ZERO, 4, 3)
		"jade":
			var jade := Color(0.2, 0.62, 0.5)
			Figures.lathe(st, c, [Vector2(0.136, 0.0), Vector2(0.14, 0.06), Vector2(0.12, 0.12), Vector2(0.07, 0.16), Vector2(0.0, 0.17)], 12, jade.darkened(0.2))
			Figures.box(st, c + Vector3(0, -0.03, -0.12), Vector3(0.2, 0.22, 0.04), jade)
			for sx in [-1.0, 1.0]:
				Figures.box(st, c + Vector3(sx * 0.045, 0.0, -0.142), Vector3(0.05, 0.02, 0.01), Figures.SLIT)
			Figures.box(st, c + Vector3(0, -0.07, -0.142), Vector3(0.06, 0.03, 0.01), Figures.SLIT)
			Figures.loft(st, [[c + Vector3(0, 0.12, 0.0), 0.05, 0.05], [c + Vector3(0, 0.3, 0.05), 0.09, 0.06], [c + Vector3(0, 0.4, 0.14), 0.07, 0.05], [c + Vector3(0, 0.3, 0.25), 0.02, 0.02]], 7, Figures.ACCENT)
		"shell":
			var shell := Color(0.92, 0.85, 0.8)
			Figures.lathe(st, c, [Vector2(0.138, 0.02), Vector2(0.142, 0.07), Vector2(0.11, 0.13), Vector2(0.0, 0.15)], 12, shell)
			for k in 5:
				var a := -PI * 0.5 + (k - 2) * 0.32
				Figures.prism(st, c + Vector3(cos(a) * 0.05, 0.15, sin(a) * 0.05), c + Vector3(cos(a) * 0.14, 0.04, sin(a) * 0.14), Vector2(0.012, 0.012), Vector2(0.01, 0.01), 4, shell.darkened(0.2))
		"tricorn":
			var felt := Color(0.16, 0.13, 0.13)
			Figures.lathe(st, c, [Vector2(0.222, -0.01), Vector2(0.21, 0.02), Vector2(0.132, 0.034), Vector2(0.122, 0.1), Vector2(0.07, 0.124), Vector2(0.0, 0.124)], 14, felt)
			for k in 3:
				var a := -PI * 0.5 + TAU * k / 3.0
				Figures.ellipsoid(st, c + Vector3(cos(a) * 0.2, 0.03, sin(a) * 0.2), Vector3(0.075, 0.03, 0.075), felt.lightened(0.03), Vector2.ZERO, 6, 3)
			Figures.lathe(st, c, [Vector2(0.128, 0.034), Vector2(0.124, 0.06)], 14, Figures.ACCENT)
			Figures.plume(st, c + Vector3(0.1, 0.05, -0.02), Color(0.9, 0.88, 0.8))
		"crest":
			Figures.lathe(st, c, [Vector2(0.136, 0.0), Vector2(0.138, 0.06), Vector2(0.112, 0.13), Vector2(0.06, 0.17), Vector2(0.0, 0.18)], 14, Figures.GOLD.darkened(0.15))
			Figures.lathe(st, c + Vector3(0, -0.005, 0), [Vector2(0.118, -0.12), Vector2(0.134, -0.05), Vector2(0.138, 0.016)], 12, Figures.GOLD.darkened(0.2), Vector2.ZERO, 1.0, -PI * 0.5 + 0.52, TAU - 1.04)
			Figures.prism(st, c + Vector3(0, 0.15, -0.05), c + Vector3(0, 0.22, 0.06), Vector2(0.02, 0.02), Vector2(0.03, 0.03), 5, Figures.GOLD)
			Figures.loft(st, [[c + Vector3(0, 0.2, 0.0), 0.012, 0.03], [c + Vector3(0, 0.3, 0.06), 0.014, 0.06], [c + Vector3(0, 0.26, 0.2), 0.012, 0.07], [c + Vector3(0, 0.1, 0.3), 0.006, 0.03]], 6, Figures.ACCENT)
		_:
			pass

static func _turban(st: Sculpt, c: Vector3) -> void:
	var cream := Color(0.9, 0.87, 0.78)
	Figures.lathe(st, c, [Vector2(0.14, -0.005), Vector2(0.172, 0.05), Vector2(0.162, 0.125), Vector2(0.1, 0.18), Vector2(0.0, 0.2)], 12, cream)
	Figures.lathe(st, c, [Vector2(0.176, 0.045), Vector2(0.176, 0.082)], 12, Figures.ACCENT)
