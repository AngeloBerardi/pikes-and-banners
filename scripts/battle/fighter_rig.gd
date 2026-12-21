class_name FighterRig
extends Node3D
## A duellist with joints: hips, torso, head, two arms that reach where the hands must go, legs and
## the weapon in hand. `follow` reads the fighter from the rules (DuelSim) and bends him to match.

const HIP := 0.9
const SHOULDER := Vector3(0.27, 0.46, 0.0)
const UPPER := 0.29
const FORE := 0.29
const REACH_TIP := {"spada": 0.92, "ascia": 0.78, "mazza": 0.7, "spadone": 1.28, "lancia": 1.5}

var spec := {}
var weapon := "spada"
var has_shield := true
var mirror := 1.0                # -1 for the one facing us: his right hand is on our left
var hips: Node3D
var torso: Node3D
var head: MeshInstance3D
var leg_l: MeshInstance3D
var leg_r: MeshInstance3D
var up_r: MeshInstance3D
var fo_r: MeshInstance3D
var up_l: MeshInstance3D
var fo_l: MeshInstance3D
var arm_w: MeshInstance3D        # the weapon
var shield: MeshInstance3D
var mat: ShaderMaterial
var trail: MeshInstance3D
var _trail_pts: Array = []
var _cur := {}
var _walk := 0.0
var _last_pos := Vector3.ZERO
var _fall := 0.0
var _hurt := 0.0
var _t := 0.0

## spec: helm, armour ("cloth"|"mail"|"plate"), weapon, shield, team, accent, id, size
func build(p_spec: Dictionary) -> void:
	spec = p_spec
	weapon = str(spec.get("weapon", "spada"))
	has_shield = bool(spec.get("shield", true))
	mat = material(spec.get("team", Color(0.16, 0.30, 0.80)), spec.get("accent", Color(0.92, 0.86, 0.7)), float(spec.get("id", 0.3)))
	var lo := Figures.lo
	var fine := Figures.fine
	Figures.lo = false
	Figures.fine = 2
	hips = Node3D.new()
	hips.position.y = HIP
	add_child(hips)
	leg_l = _part(_leg(), hips, Vector3(-0.11, 0, 0))
	leg_r = _part(_leg(), hips, Vector3(0.11, 0, 0))
	torso = Node3D.new()
	hips.add_child(torso)
	_part(_torso(), torso, Vector3.ZERO)
	head = _part(_head(), torso, Vector3(0, 0.62, 0))
	up_r = _part(_upper(), torso, Vector3.ZERO)
	fo_r = _part(_forearm(), torso, Vector3.ZERO)
	up_l = _part(_upper(), torso, Vector3.ZERO)
	fo_l = _part(_forearm(), torso, Vector3.ZERO)
	arm_w = _part(weapon_mesh(weapon), torso, Vector3.ZERO)
	if has_shield:
		shield = _part(_shield(), torso, Vector3.ZERO)
	Figures.lo = lo
	Figures.fine = fine
	trail = MeshInstance3D.new()
	trail.mesh = ImmediateMesh.new()
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.vertex_color_use_as_albedo = true
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	trail.material_override = tm
	trail.top_level = true
	add_child(trail)
	_cur = _idle()
	_apply()

static func material(team: Color, accent: Color, id: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/fighter.gdshader")
	m.set_shader_parameter("team", team)
	m.set_shader_parameter("accent", accent)
	m.set_shader_parameter("man_id", id)
	if Settings.outline:
		var ink := ShaderMaterial.new()
		ink.shader = load("res://shaders/ink.gdshader")
		ink.set_shader_parameter("width", 0.012)
		m.next_pass = ink
	return m

func _part(mesh: ArrayMesh, parent: Node3D, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var look: Dictionary = spec.get("look", {})
	mi.mesh = mesh if look.is_empty() else HeroFigure.dress(mesh, look)
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------- the parts
func _cloth() -> Color:
	match str(spec.get("armour", "mail")):
		"cloth":
			return Figures.LEATHER.lightened(0.12)
		"plate":
			return Figures.STEEL
	return Figures.MAIL

func _leg() -> ArrayMesh:
	var st := Figures._st()
	var plate := str(spec.get("armour", "mail")) == "plate"
	var hose := Figures.HOSE.darkened(0.12) if plate else Figures.HOSE
	var steel := Figures.STEEL.darkened(0.04)
	Figures.loft(st, [[Vector3(0, 0.05, 0), 0.105, 0.120], [Vector3(0, -0.10, 0), 0.100, 0.112], [Vector3(0, -0.29, -0.004), 0.074, 0.083], [Vector3(0, -0.40, -0.010), 0.065, 0.075],
		[Vector3(0, -0.52, 0.014), 0.071, 0.087], [Vector3(0, -0.68, 0.008), 0.053, 0.060], [Vector3(0, -0.81, 0), 0.048, 0.053]], 12, hose)
	if plate:
		Figures.loft(st, [[Vector3(0, -0.12, -0.012), 0.102, 0.112], [Vector3(0, -0.25, -0.014), 0.086, 0.097], [Vector3(0, -0.34, -0.014), 0.077, 0.088]], 12, steel, Vector2.ZERO, false)
		Figures.ellipsoid(st, Vector3(0, -0.40, -0.036), Vector3(0.080, 0.074, 0.082), Figures.STEEL.lightened(0.08), Vector2.ZERO, 12, 6)
		Figures.ellipsoid(st, Vector3(0.076, -0.40, 0), Vector3(0.012, 0.056, 0.052), steel, Vector2.ZERO, 8, 4)
		Figures.ellipsoid(st, Vector3(-0.076, -0.40, 0), Vector3(0.012, 0.056, 0.052), steel, Vector2.ZERO, 8, 4)
		Figures.loft(st, [[Vector3(0, -0.455, -0.004), 0.074, 0.082], [Vector3(0, -0.54, 0.016), 0.082, 0.098], [Vector3(0, -0.68, 0.006), 0.062, 0.070], [Vector3(0, -0.83, 0), 0.062, 0.071]], 12, steel, Vector2.ZERO, false)
	else:
		Figures.loft(st, [[Vector3(0, -0.52, 0.012), 0.094, 0.109], [Vector3(0, -0.57, 0.012), 0.088, 0.103], [Vector3(0, -0.58, 0.012), 0.076, 0.092], [Vector3(0, -0.72, 0.004), 0.062, 0.071], [Vector3(0, -0.87, 0.004), 0.064, 0.074]], 12, Figures.BOOT.lightened(0.05), Vector2.ZERO, false)
		Figures.lathe(st, Vector3(0, -0.82, 0), [Vector2(0.068, 0.0), Vector2(0.067, 0.026)], 10, Figures.LEATHER.darkened(0.35), Vector2.ZERO, 1.12)
	Figures.loft(st, [[Vector3(0, -0.857, 0.074), 0.046, 0.044], [Vector3(0, -0.845, 0.012), 0.066, 0.064], [Vector3(0, -0.855, -0.085), 0.066, 0.054], [Vector3(0, -0.872, -0.152), 0.055, 0.037],
		[Vector3(0, -0.878, -0.196), 0.024, 0.021]], 10, steel.darkened(0.1) if plate else Figures.BOOT)
	return st.commit()

func _torso() -> ArrayMesh:
	var st := Figures._st()
	var arm := str(spec.get("armour", "mail"))
	var under := _cloth()
	var worn: Dictionary = spec.get("look", {})
	Figures.plain_coat = not worn.is_empty() and int(worn["emblem"]) > 0
	# the same trunk as the men of the field, the hips at the joint of the legs
	Figures.torso(st, Vector3(0, -0.895, 0), Figures.MAIL if arm == "plate" else under, arm == "plate", true, Figures.TEAM)
	Figures.plain_coat = false
	var look: Dictionary = spec.get("look", {})
	if not look.is_empty() and int(look["emblem"]) > 0:
		# his arms on the breast and on the back, which is what the player sees
		if arm == "plate":
			Figures.box(st, Vector3(0, 0.3, -0.212), Vector3(0.19, 0.22, 0.01), Figures.TEAM)
		HeroFigure.emblem(st, look, Vector3(0, 0.3, -0.220 if arm == "plate" else -0.178), Vector3.LEFT, Vector3.UP, 0.18, 0.22, Figures.ACCENT)
		var aside := 0.055 if int(look["cloak"]) > 0 else 0.0
		HeroFigure.emblem(st, look, Vector3(aside, 0.27, 0.186 if arm == "plate" else 0.170), Vector3.RIGHT, Vector3.UP, 0.21 - aside, 0.27, Figures.ACCENT)
	if bool(spec.get("cloak", false)) and (look.is_empty() or int(look["cloak"]) > 0):
		# the captain's short cape, thrown over the left shoulder: it must not hide what he does
		var red: Color = Color(0.56, 0.1, 0.08) if look.is_empty() else Aspetto.COLOURS[int(look["cloak"]) - 1].darkened(0.12)
		Figures.prism(st, Vector3(-0.12, 0.54, 0.11), Vector3(-0.17, 0.24, 0.21), Vector2(0.15, 0.028), Vector2(0.17, 0.028), 8, red)
		Figures.prism(st, Vector3(-0.17, 0.24, 0.21), Vector3(-0.23, -0.02, 0.24), Vector2(0.17, 0.028), Vector2(0.11, 0.02), 8, red.darkened(0.08))
		Figures.ellipsoid(st, Vector3(-0.2, 0.53, -0.1), Vector3(0.035, 0.035, 0.02), Figures.GOLD)
	return st.commit()

func _head() -> ArrayMesh:
	var st := Figures._st()
	var helm := str(spec.get("helm", "kettle"))
	var female := bool(spec.get("female", false))
	st.swell = 1.18
	st.swell_at = Vector3(0, -0.02, 0)
	if spec.has("look"):
		HeroFigure.head(st, Vector3(0, 0.1, 0), spec["look"])
		st.swell = 1.0
		return st.commit()
	Figures.beardless = female
	Figures.head(st, Vector3(0, 0.1, 0), helm == "")
	Figures.helmet(st, helm, Vector3(0, 0.16, 0))
	if female:
		var top := Vector3(0, 0.13, 0)
		for sx in [-0.115, 0.115]:
			Figures.ellipsoid(st, top + Vector3(sx, -0.08, 0.03), Vector3(0.05, 0.16, 0.09), Figures.HAIR)
		Figures.ellipsoid(st, top + Vector3(0, -0.1, 0.11), Vector3(0.13, 0.22, 0.08), Figures.HAIR)
		Figures.ellipsoid(st, top + Vector3(0, 0.07, 0.01), Vector3(0.135, 0.085, 0.14), Figures.HAIR)
	Figures.beardless = false
	st.swell = 1.0
	return st.commit()

func _upper() -> ArrayMesh:
	var st := Figures._st()
	var c := _cloth()
	var plate := c == Figures.STEEL
	if c == Figures.MAIL:
		st.mat = Sculpt.MAILED
	Figures.loft(st, [[Vector3(0, 0.04, 0), 0.048, 0.048], [Vector3(0, -UPPER * 0.20, 0), 0.074, 0.074], [Vector3(0, -UPPER * 0.62, 0), 0.061, 0.064], [Vector3(0, -UPPER, 0), 0.052, 0.054]], 11, c)
	st.mat = -1
	if plate:
		for k in 2:
			Figures.lathe(st, Vector3(0, -0.075 - k * 0.055, 0), [Vector2(0.092 - k * 0.006, 0.0), Vector2(0.090 - k * 0.006, 0.058)], 12, Figures.STEEL.darkened(0.05 + 0.07 * k))
	Figures.ellipsoid(st, Vector3(0, -UPPER, 0.010), Vector3(0.063, 0.058, 0.063), Figures.STEEL.lightened(0.05) if c != Figures.LEATHER.lightened(0.12) else c, Vector2.ZERO, 11, 6)
	return st.commit()

func _forearm() -> ArrayMesh:
	var st := Figures._st()
	var plate := str(spec.get("armour", "mail")) == "plate"
	Figures.loft(st, [[Vector3(0, 0, 0), 0.054, 0.054], [Vector3(0, -FORE * 0.28, 0), 0.061, 0.061], [Vector3(0, -FORE * 0.72, 0), 0.047, 0.048], [Vector3(0, -FORE + 0.03, 0), 0.038, 0.039]], 11, Figures.STEEL if plate else Figures.TEAM)
	Figures.loft(st, [[Vector3(0, -FORE * 0.50, 0), 0.058, 0.058], [Vector3(0, -FORE * 0.72, 0), 0.053, 0.053], [Vector3(0, -FORE + 0.035, 0), 0.048, 0.048]], 11, Figures.STEEL.darkened(0.08) if plate else Figures.LEATHER, Vector2.ZERO, false)
	var glove := Figures.STEEL.darkened(0.15) if plate else Figures.LEATHER.lightened(0.10)
	Figures.ellipsoid(st, Vector3(0, -FORE, 0), Vector3(0.050, 0.056, 0.053), glove, Vector2.ZERO, 10, 6)
	for k in 4:
		Figures.ellipsoid(st, Vector3((k - 1.5) * 0.021, -FORE - 0.020, -0.040), Vector3(0.0115, 0.026, 0.017), glove.darkened(0.05 * (k % 2)), Vector2.ZERO, 6, 4)
	return st.commit()

## weapons stand along +Y with the grip at the origin
static func weapon_mesh(kind: String) -> ArrayMesh:
	var st := Figures._st()
	var steel := Figures.STEEL.lightened(0.2)
	match kind:
		"spada", "spadone":
			var big := kind == "spadone"
			var long := 1.18 if big else 0.82
			Figures.prism(st, Vector3(0, -0.24 if big else -0.09, 0), Vector3(0, 0.09, 0), Vector2(0.022, 0.022), Vector2(0.022, 0.022), 6, Figures.DARK)
			Figures.ellipsoid(st, Vector3(0, -0.26 if big else -0.11, 0), Vector3(0.034, 0.034, 0.034), Figures.GOLD, Vector2.ZERO, 6, 4)
			Figures.box(st, Vector3(0, 0.1, 0), Vector3(0.3 if big else 0.2, 0.032, 0.036), Figures.STEEL)
			Figures.prism(st, Vector3(0, 0.11, 0), Vector3(0, 0.1 + long * 0.86, 0), Vector2(0.036 if big else 0.03, 0.009), Vector2(0.026 if big else 0.022, 0.006), 4, steel)
			Figures.prism(st, Vector3(0, 0.1 + long * 0.86, 0), Vector3(0, 0.1 + long, 0), Vector2(0.026 if big else 0.022, 0.006), Vector2(0.001, 0.001), 4, steel)
		"ascia":
			Figures.prism(st, Vector3(0, -0.14, 0), Vector3(0, 0.72, 0), Vector2(0.022, 0.022), Vector2(0.02, 0.02), 6, Figures.WOOD)
			Figures.box(st, Vector3(0.1, 0.62, 0), Vector3(0.17, 0.2, 0.024), Figures.STEEL)
			Figures.box(st, Vector3(0.2, 0.62, 0), Vector3(0.04, 0.28, 0.018), steel)
			Figures.prism(st, Vector3(0, 0.62, 0), Vector3(-0.13, 0.62, 0), Vector2(0.028, 0.028), Vector2(0.004, 0.004), 4, Figures.STEEL)
		"mazza":
			Figures.prism(st, Vector3(0, -0.12, 0), Vector3(0, 0.6, 0), Vector2(0.024, 0.024), Vector2(0.022, 0.022), 6, Figures.WOOD.darkened(0.15))
			Figures.ellipsoid(st, Vector3(0, 0.66, 0), Vector3(0.062, 0.09, 0.062), Figures.STEEL, Vector2.ZERO, 8, 5)
			for k in 6:
				var a := TAU * k / 6.0
				var out := Vector3(cos(a), 0, sin(a))
				Figures.prism(st, Vector3(0, 0.66, 0) + out * 0.045, Vector3(0, 0.66, 0) + out * 0.11, Vector2(0.014, 0.045), Vector2(0.004, 0.012), 4, steel)
		"lancia":
			Figures.prism(st, Vector3(0, -0.8, 0), Vector3(0, 1.28, 0), Vector2(0.022, 0.022), Vector2(0.018, 0.018), 6, Figures.WOOD)
			Figures.prism(st, Vector3(0, 1.26, 0), Vector3(0, 1.36, 0), Vector2(0.026, 0.026), Vector2(0.045, 0.012), 4, Figures.STEEL)
			Figures.prism(st, Vector3(0, 1.36, 0), Vector3(0, 1.56, 0), Vector2(0.045, 0.012), Vector2(0.001, 0.001), 4, steel)
	return st.commit()

func _shield() -> ArrayMesh:
	var st := Figures._st()
	if str(spec.get("armour", "mail")) == "cloth":
		Figures.rotella(st, Vector3.ZERO, 0.24)
	elif spec.has("look"):
		HeroFigure._shield(st, spec["look"], Vector3.ZERO, 0.66, 0.46)
	else:
		Figures.shield(st, Vector3.ZERO, 0.66, 0.46)
	return st.commit()

# ---------------------------------------------------------------- poses
## right hand, weapon direction, left hand, shield facing, torso yaw and lean, crouch, legs
static func _pose(hr: Vector3, w: Vector3, hl: Vector3, sf: Vector3, ty := 0.0, tp := 0.0, crouch := 0.0, ll := 0.28, lr := -0.2) -> Dictionary:
	return {"hr": hr, "w": w.normalized(), "hl": hl, "sf": sf.normalized(), "ty": ty, "tp": tp, "c": crouch, "ll": ll, "lr": lr}

func _idle() -> Dictionary:
	var p: Dictionary
	match weapon:
		"spadone":
			p = _pose(Vector3(0.16, 0.14, -0.36), Vector3(-0.1, 0.8, -0.6), Vector3.ZERO, Vector3(0, 0, -1), 0.1, -0.06)
		"lancia":
			p = _pose(Vector3(0.3, 0.1, -0.08), Vector3(-0.14, 0.14, -1.0), Vector3.ZERO, Vector3(0, 0, -1), -0.25, -0.08)
		_:
			p = _pose(Vector3(0.36, 0.14, -0.28), Vector3(-0.12, 0.72, -0.68), Vector3(-0.2, 0.2, -0.38), Vector3(-0.2, 0, -1), 0.12, -0.05)
	p["tp"] += sin(_t * 2.2) * 0.012
	return p

## `s` is the side of the blow in the fighter's own space: +1 his right, -1 his left
func _wind(dir: int, s: float) -> Dictionary:
	match dir:
		DuelSim.HIGH:
			return _pose(Vector3(0.2, 0.86, 0.06), Vector3(0.1, 0.3, 0.95), Vector3(-0.24, 0.24, -0.34), Vector3(-0.2, 0, -1), -0.15, 0.1)
		DuelSim.THRUST:
			return _pose(Vector3(0.34, 0.2, 0.14), Vector3(-0.08, 0.06, -1.0), Vector3(-0.2, 0.3, -0.4), Vector3(-0.1, 0, -1), -0.55, 0.06, 0.06)
	if s > 0.0:
		return _pose(Vector3(0.62, 0.46, 0.04), Vector3(0.75, 0.25, 0.62), Vector3(-0.14, 0.26, -0.4), Vector3(0, 0, -1), -0.65, 0.04)
	return _pose(Vector3(-0.16, 0.48, -0.14), Vector3(-0.8, 0.25, 0.55), Vector3(-0.34, 0.1, -0.2), Vector3(-0.8, 0, -0.6), 0.65, 0.04)

func _swing(dir: int, s: float) -> Dictionary:
	match dir:
		DuelSim.HIGH:
			return _pose(Vector3(0.14, 0.22, -0.56), Vector3(-0.05, -0.42, -0.9), Vector3(-0.32, 0.18, -0.2), Vector3(-0.6, 0, -0.8), 0.1, -0.34, 0.1, 0.45, -0.35)
		DuelSim.THRUST:
			return _pose(Vector3(0.18, 0.34, -0.66), Vector3(-0.02, 0.02, -1.0), Vector3(-0.38, 0.2, -0.14), Vector3(-0.8, 0, -0.5), 0.3, -0.3, 0.12, 0.6, -0.45)
	if s > 0.0:
		return _pose(Vector3(-0.08, 0.32, -0.5), Vector3(-0.9, -0.05, -0.45), Vector3(-0.4, 0.14, -0.14), Vector3(-0.9, 0, -0.4), 0.6, -0.18, 0.08, 0.4, -0.3)
	return _pose(Vector3(0.56, 0.32, -0.4), Vector3(0.9, -0.05, -0.45), Vector3(-0.2, 0.18, -0.4), Vector3(-0.1, 0, -1), -0.6, -0.18, 0.08, 0.4, -0.3)

func _guard(dir: int, s: float) -> Dictionary:
	match dir:
		DuelSim.HIGH:
			return _pose(Vector3(0.28, 0.74, -0.34), Vector3(-1.0, 0.14, -0.14), Vector3(-0.14, 0.76, -0.34), Vector3(0, 0.78, -0.62), 0.0, 0.04, 0.08)
		DuelSim.THRUST:
			return _pose(Vector3(0.2, 0.06, -0.46), Vector3(-0.75, 0.55, -0.4), Vector3(-0.08, 0.14, -0.47), Vector3(0, -0.12, -1.0), 0.0, -0.12, 0.12)
	if s > 0.0:
		return _pose(Vector3(0.48, 0.24, -0.34), Vector3(0.14, 1.0, -0.14), Vector3(0.04, 0.22, -0.46), Vector3(0.6, 0, -0.8), -0.34, 0.0, 0.06)
	return _pose(Vector3(-0.06, 0.2, -0.44), Vector3(-0.28, 1.0, -0.12), Vector3(-0.46, 0.28, -0.28), Vector3(-0.82, 0, -0.58), 0.34, 0.0, 0.06)

static func _mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var o := {}
	for key in a:
		var va = a[key]
		o[key] = (va as Vector3).lerp(b[key], k) if va is Vector3 else lerpf(va, b[key], k)
	return o

# ---------------------------------------------------------------- every frame
## `side` of a blow or guard as the sim names it, turned into this man's own left or right
func _side(dir: int) -> float:
	if dir == DuelSim.LEFT:
		return -mirror
	if dir == DuelSim.RIGHT:
		return mirror
	return 1.0

func follow(m: DuelSim.Fighter, delta: float, frac: float) -> void:
	_t += delta
	var s := _side(m.dir)
	var p := 1.0 - clampf((float(m.t) - frac) / float(maxi(1, m.length)), 0.0, 1.0)
	var target := _idle()
	var speed := 16.0
	var swinging := false
	match m.state:
		DuelSim.S.WINDUP:
			var up := _wind(m.dir, s)
			if p < 0.8:
				target = _mix(target, up, smoothstep(0.0, 0.5, p))
				# a heavy blow trembles with the strain of it
				if m.heavy and p > 0.45:
					target["hr"] += Vector3(sin(_t * 47.0), cos(_t * 53.0), 0) * 0.018
					target["tp"] += 0.1
			else:
				target = _mix(up, _swing(m.dir, s), smoothstep(0.8, 1.0, p))
				speed = 40.0
				swinging = true
		DuelSim.S.RECOVER:
			target = _mix(_swing(m.dir, s), target, smoothstep(0.35, 1.0, p))
			speed = 28.0
			swinging = p < 0.25
		DuelSim.S.BLOCK:
			target = _guard(m.dir, s)
			speed = 30.0
		DuelSim.S.STAGGER:
			target = _pose(Vector3(0.62, 0.08, 0.1), Vector3(0.55, 0.15, 0.8), Vector3(-0.56, 0.16, 0.02), Vector3(-1, 0, -0.2), -0.25, 0.34 * (1.0 - p * 0.6), 0.1, -0.1, -0.4)
			speed = 22.0
		DuelSim.S.DODGE:
			target = _pose(Vector3(0.45, 0.1, -0.24), Vector3(0.2, 0.7, -0.7), Vector3(-0.34, 0.14, -0.3), Vector3(-0.4, 0, -0.9), 0.3, -0.22, 0.26 * sin(p * PI), 0.6, -0.5)
		DuelSim.S.KICK:
			target = _pose(Vector3(0.46, 0.2, -0.2), Vector3(0.25, 0.9, -0.35), Vector3(-0.4, 0.3, -0.3), Vector3(-0.3, 0, -1), -0.2, 0.28, 0.0, -0.05, 1.35 * sin(minf(1.0, p * 1.25) * PI * 0.5))
			speed = 30.0
		DuelSim.S.DOWN:
			target = _pose(Vector3(0.62, 0.3, 0.0), Vector3(1.0, 0.1, 0.0), Vector3(-0.62, 0.3, 0.0), Vector3(-1, 0, -0.2), 0.0, 0.1, 0.0, 0.2, -0.1)
	var k := 1.0 - exp(-speed * delta)
	_cur = _mix(_cur, target, k)
	# walking: the legs swing with the ground covered
	var moved := Vector2(position.x - _last_pos.x, position.z - _last_pos.z).length()
	_last_pos = position
	if m.state != DuelSim.S.DODGE and m.state != DuelSim.S.DOWN:
		_walk += moved * 5.2
	var gait := clampf(moved / maxf(0.001, delta) / 2.4, 0.0, 1.0)
	_fall = move_toward(_fall, 1.0 if m.state == DuelSim.S.DOWN else 0.0, delta * 1.7)
	_hurt = move_toward(_hurt, 0.0, delta * 4.0)
	mat.set_shader_parameter("flash", _hurt)
	_apply(sin(_walk) * 0.42 * gait)
	_update_trail(swinging, m.heavy)

func hurt() -> void:
	_hurt = 1.0

func _apply(stride := 0.0) -> void:
	var p := _cur
	var ll: float = p["ll"] + stride
	var lr: float = p["lr"] - stride
	var drop := (1.0 - cos(minf(1.0, maxf(absf(ll), absf(minf(lr, 0.6)))))) * 0.7
	var f := _fall * _fall
	hips.position = Vector3(0, lerpf(HIP - float(p["c"]) - drop, 0.17, f), f * 0.55)
	hips.rotation = Vector3(f * PI * 0.48, 0, 0)
	leg_l.rotation = Vector3(ll, 0, -0.07)
	leg_r.rotation = Vector3(lr, 0, 0.07)
	torso.rotation = Vector3(float(p["tp"]), float(p["ty"]), 0)
	head.rotation = Vector3(-float(p["tp"]) * 0.5, -float(p["ty"]) * 0.7, 0)
	var w: Vector3 = (p["w"] as Vector3).normalized()
	var hand_r := _arm(up_r, fo_r, Vector3(SHOULDER.x, SHOULDER.y, 0), p["hr"], Vector3(0.7, -0.7, 0.35))
	arm_w.transform = Transform3D(Basis(_arc(Vector3.UP, w)), hand_r)
	var left: Vector3 = p["hl"]
	if weapon == "spadone":
		left = hand_r - w * 0.18
	elif weapon == "lancia":
		left = hand_r + w * 0.44
	var hand_l := _arm(up_l, fo_l, Vector3(-SHOULDER.x, SHOULDER.y, 0), left, Vector3(-0.7, -0.7, 0.35))
	if shield:
		var face: Vector3 = (p["sf"] as Vector3).normalized()
		var up := (Vector3.UP - face * face.y).normalized() if absf(face.y) < 0.97 else Vector3.FORWARD
		var x := -face
		shield.transform = Transform3D(Basis(x, up, x.cross(up)), hand_l + face * 0.08)

static func _arc(from: Vector3, to: Vector3) -> Quaternion:
	var t := to.normalized()
	if from.dot(t) < -0.999:
		return Quaternion(Vector3.RIGHT, PI)
	return Quaternion(from, t)

## two bones from the shoulder to the hand, the elbow pointing toward `pole`. Returns the hand
func _arm(upper: MeshInstance3D, fore: MeshInstance3D, from: Vector3, to: Vector3, pole: Vector3) -> Vector3:
	var d := to - from
	var len := clampf(d.length(), 0.08, UPPER + FORE - 0.002)
	var u := d.normalized()
	var v := (pole - u * pole.dot(u)).normalized()
	var ca := clampf((UPPER * UPPER + len * len - FORE * FORE) / (2.0 * UPPER * len), -1.0, 1.0)
	var elbow := from + (u * ca + v * sqrt(1.0 - ca * ca)) * UPPER
	var hand := from + u * len
	upper.transform = Transform3D(Basis(_arc(Vector3.DOWN, elbow - from)), from)
	fore.transform = Transform3D(Basis(_arc(Vector3.DOWN, hand - elbow)), elbow)
	return hand

# ---------------------------------------------------------------- the arc left by the blade
func _update_trail(on: bool, heavy: bool) -> void:
	if not is_inside_tree():
		return
	if on:
		var long: float = REACH_TIP.get(weapon, 0.9)
		var g := arm_w.global_transform
		_trail_pts.push_front([g * Vector3(0, long * 0.45, 0), g * Vector3(0, long, 0), heavy])
	elif not _trail_pts.is_empty():
		_trail_pts.pop_back()
	while _trail_pts.size() > 8:
		_trail_pts.pop_back()
	var im: ImmediateMesh = trail.mesh
	im.clear_surfaces()
	trail.global_transform = Transform3D.IDENTITY
	if _trail_pts.size() < 2:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _trail_pts.size():
		var a := 0.55 * (1.0 - float(i) / _trail_pts.size())
		var col := Color(1.0, 0.62, 0.25, a) if _trail_pts[i][2] else Color(0.9, 0.95, 1.0, a * 0.8)
		im.surface_set_color(Color(col, 0.0))
		im.surface_add_vertex(_trail_pts[i][0])
		im.surface_set_color(col)
		im.surface_add_vertex(_trail_pts[i][1])
	im.surface_end()
