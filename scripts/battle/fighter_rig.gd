class_name FighterRig
extends Node3D
## A duellist with bones: the body of Men on a Skeleton3D. His stance, his steps and his falls are real
## movements (Men.pose); on top of them the trunk turns and the hands go where the blow or the guard
## wants them. `follow` reads the fighter from the rules (DuelSim) and bends him to match.

const REACH_TIP := {"spada": 0.90, "ascia": 0.60, "mazza": 0.52, "spadone": 1.20, "lancia": 1.55}

var spec := {}
var weapon := "spada"
var has_shield := true
var mirror := 1.0                # -1 for the one facing us: his right hand is on our left
var skel: Skeleton3D
var body: MeshInstance3D
var mat: ShaderMaterial
var trail: MeshInstance3D
var bones: Array[Transform3D] = []       # each takes a point at rest to where it is now
var _sway := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0])      # of what hangs from him (Men.hang)
var _set := 0
var _trail_pts: Array = []
var _cur := {}
var _walk := 0.0
var _gait := 0.0
var _last_pos := Vector3.ZERO
var _fall := 0.0
var _hurt := 0.0
var _t := 0.0

## spec: helm, armour ("cloth"|"mail"|"plate"), weapon, shield, team, accent, id, look
func build(p_spec: Dictionary) -> void:
	spec = p_spec
	weapon = str(spec.get("weapon", "spada"))
	has_shield = bool(spec.get("shield", true)) and weapon not in ["spadone", "lancia"]
	_set = Men.SETS["great" if weapon == "spadone" else "sword"]
	mat = material(spec.get("team", Color(0.16, 0.30, 0.80)), spec.get("accent", Color(0.92, 0.86, 0.7)), float(spec.get("id", 0.3)))
	var lo := Figures.lo
	var fine := Figures.fine
	Figures.lo = false
	Figures.fine = 2
	var st := Figures._st()
	st.set_id = _set
	var look: Dictionary = spec.get("look", {})
	if look.is_empty():
		_dress(st)
	else:
		HeroFigure._wear(st, look, true)          # the short cape: it must not hide what he does
	_arm(st, look)
	var mesh := st.commit()
	Figures.lo = lo
	Figures.fine = fine
	skel = Skeleton3D.new()
	for b in Men.BONES:
		skel.add_bone(b)
	add_child(skel)
	body = MeshInstance3D.new()
	body.mesh = Men.rigged(mesh if look.is_empty() else HeroFigure._finish(mesh, look))
	body.material_override = mat
	body.skin = skel.create_skin_from_rest_transforms()
	skel.add_child(body)
	body.skeleton = NodePath("..")
	body.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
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
		ink.set_shader_parameter("width", 0.006)
		m.next_pass = ink
	return m

func _dress(st: Sculpt) -> void:
	var o := {"helm": str(spec.get("helm", "kettle")), "coat": Figures.TEAM, "female": bool(spec.get("female", false))}
	if o["helm"] == "":
		o["helm"] = "none"
	match str(spec.get("armour", "mail")):
		"cloth":
			o.merge({"kit": "padded", "shirt": Figures.LEATHER.lightened(0.12), "scarf": Figures.ACCENT})
		"plate":
			o.merge({"kit": "plate"})
		_:
			o.merge({"kit": "half", "coif": o["helm"] in ["kettle", "sallet"]})
	if o["female"]:
		o["hair"] = "braid"
	Outfits.dress(st, o)
	Men.tuck(st)

func _arm(st: Sculpt, look: Dictionary) -> void:
	match weapon:
		"ascia": Gear.axe(st, 1.25, 0.60)
		"mazza": Gear.mace(st)
		"spadone": Gear.great_sword(st)
		"lancia": Gear.spear(st, -0.80, 1.28, 0.26, 0.034)
		_: Gear.sword(st, 0.86, 0.026, Figures.GOLD)
	if has_shield:
		Gear.stand = 0.034 if str(spec.get("armour", "mail")) == "plate" else 0.010
		if str(spec.get("armour", "mail")) == "cloth" and look.is_empty():
			Gear.round_shield(st, 0.24)
		elif look.is_empty():
			Gear.heater(st, 0.62, 0.46)
		else:
			HeroFigure._shield(st, look, 0.62, 0.46)
		Gear.stand = 0.0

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
	var ahead := Vector2(position.x - _last_pos.x, position.z - _last_pos.z)
	var moved := ahead.length()
	_last_pos = position
	if m.state != DuelSim.S.DODGE and m.state != DuelSim.S.DOWN:
		# a stride and a half of ground for a whole step of both feet, forward or back
		_walk += moved * 0.72 * (1.0 if ahead.dot(m.face) >= 0.0 else -1.0)
	_gait = move_toward(_gait, clampf(moved / maxf(0.001, delta) / 1.1, 0.0, 1.0), delta * 6.0)
	_fall = move_toward(_fall, 1.0 if m.state == DuelSim.S.DOWN else 0.0, delta * 0.8)
	_hurt = move_toward(_hurt, 0.0, delta * 4.0)
	mat.set_shader_parameter("flash", _hurt)
	_apply()
	_update_trail(swinging, m.heavy)

func hurt() -> void:
	_hurt = 1.0

func _apply() -> void:
	var p := _cur
	if _fall > 0.001:
		bones = Men.pose(_set, Men.Slot.DEATH_BACK, _fall)
		_set_bones()
		return
	var J := Men.joints()
	var F := Men.fists()
	# the stance of the clip, and the steps under it as he moves
	var base := Men.blend(Men.pose(_set, Men.Slot.READY, fposmod(_t / 2.6, 1.0)), Men.pose(_set, Men.Slot.WALK, fposmod(_walk, 1.0)), _gait)
	var turn: Array[Basis] = []
	for b in base:
		turn.append(b.basis)
	var at := func(b: int) -> Vector3: return base[b] * J[b]
	var hip: Vector3 = at.call(0)
	var lunge := clampf(float(p["ll"]) - 0.28, -0.4, 0.5)
	hip += Vector3(0, -float(p["c"]) - absf(lunge) * 0.10, -lunge * 0.22)
	var pts := PackedVector3Array()
	pts.resize(Men.BONES.size())
	pts[0] = hip
	# the trunk turns and leans a third at each joint
	var lean := Basis(Vector3.UP, float(p["ty"]) * 0.5) * Basis(Vector3.RIGHT, float(p["tp"]) * 0.45)
	var sum := Basis.IDENTITY
	for b: int in [1, 2, 3]:
		sum = lean * sum
		turn[b] = sum * turn[b]
	var face := Basis(Vector3.UP, float(p["ty"]) * 0.45) * Basis(Vector3.RIGHT, float(p["tp"]) * 0.3)
	for b: int in [4, 5]:
		turn[b] = face * turn[b]
	for b: int in [6, 7, 8, 9, 10, 11, 12, 13]:
		turn[b] = sum * turn[b]
	for link: Array in [[1, 0], [2, 1], [3, 2], [4, 3], [5, 4], [6, 3], [7, 6], [8, 7], [9, 8], [10, 3], [11, 10], [12, 11], [13, 12]]:
		pts[link[0]] = pts[link[1]] + turn[link[1]] * (J[link[0]] - J[link[1]])
	# the feet stay on the ground: the front one goes with the lunge, a kick lifts the right one
	var kick := maxf(0.0, float(p["lr"]) - 0.5)
	for side in 2:
		var th := 14 + side * 4
		pts[th] = hip + turn[0] * (J[th] - J[0])
		var foot: Vector3 = at.call(th + 2)
		if side == 0:
			foot.z -= lunge * 0.62
		elif kick > 0.0:
			foot = foot.lerp(pts[th] + Vector3(-0.05, 0.06, -0.80), minf(1.0, kick * 1.3))
			turn[th + 2] = Basis(Vector3.RIGHT, minf(1.0, kick) * 0.9) * turn[th + 2]
		else:
			foot.z -= clampf(float(p["lr"]) + 0.2, -0.3, 0.2) * 0.5
		_limb(turn, pts, th, th + 1, th + 2, foot, Vector3(0.0, 0.05, -1.0))
		pts[th + 3] = pts[th + 2] + turn[th + 2] * (J[th + 3] - J[th + 2])
	# the hands: where the pose wants them, in the space of the chest
	var chest := Transform3D(Basis(Vector3.UP, float(p["ty"])) * Basis(Vector3.RIGHT, float(p["tp"])), hip + Vector3(0, -0.03, 0))
	var w: Vector3 = (chest.basis * (p["w"] as Vector3)).normalized()
	var right: Vector3 = chest * (p["hr"] as Vector3)
	# neither the fist nor what it holds goes through his own head
	var brow: Vector3 = pts[5] + turn[5] * Vector3(0, 0.06, -0.01)
	var near := Geometry3D.get_closest_point_to_segment(brow, right - w * 0.12, right + w * 0.5)
	var gap := brow.distance_to(near)
	if gap < 0.20:
		right += ((near - brow).normalized() if gap > 0.01 else chest.basis.x) * (0.20 - gap)
	_fist(turn, pts, 1, right, w, chest.basis * Vector3(0.75, -0.7, 0.35))
	var grip: Vector3 = pts[13] + turn[13] * (F[2] - J[13])
	var left: Vector3 = chest * (p["hl"] as Vector3)
	var hold: Vector3 = Vector3.ZERO
	if weapon == "spadone":
		left = grip - w * 0.17
		hold = w
	elif weapon == "lancia":
		left = grip + w * 0.44
		hold = w
	_fist(turn, pts, 0, left, hold, chest.basis * Vector3(-0.75, -0.7, 0.35))
	bones.resize(Men.BONES.size())
	for b in 22:
		bones[b] = Transform3D(turn[b], pts[b] - turn[b] * J[b])
	# the edge follows the blow: down and forward
	bones[22] = _held(grip, w, chest.basis * Vector3(0, -0.6, -1.0))
	var sf: Vector3 = (chest.basis * (p["sf"] as Vector3)).normalized()
	var up := (Vector3.UP - sf * sf.y).normalized() if absf(sf.y) < 0.97 else Vector3.FORWARD
	var hand_l: Vector3 = pts[9] + turn[9] * (F[0] - J[9])
	# strapped along the forearm: the elbow stays behind it
	var fore := (pts[8] - hand_l).normalized() * 0.155
	bones[23] = _held(hand_l + fore + sf * (maxf(0.108, (pts[8] - hand_l).dot(sf) + 0.095) - fore.dot(sf)), up, sf)
	bones[24] = bones[22]
	bones[25] = bones[22]
	Men.hang(bones, _sway, 0.45 * _gait)
	_set_bones()

func _set_bones() -> void:
	for b in bones.size():
		skel.set_bone_pose_position(b, bones[b].origin)
		skel.set_bone_pose_rotation(b, bones[b].basis.get_rotation_quaternion())

## a carried thing: its grip at `at`, +Y along `y`, -Z as near as may be to `edge`
static func _held(at: Vector3, y: Vector3, edge: Vector3) -> Transform3D:
	y = y.normalized()
	var z := -(edge - y * edge.dot(y))
	if z.length_squared() < 1e-6:
		z = Vector3.RIGHT.cross(y)
	z = z.normalized()
	var bs := Basis(y.cross(z), y, z)
	return Transform3D(bs, at - bs * Men.GRIP)

static func _arc(from: Vector3, to: Vector3) -> Basis:
	var a := from.normalized()
	var b := to.normalized()
	if a.dot(b) < -0.9999:
		return Basis(Vector3.RIGHT if absf(a.x) < 0.9 else Vector3.UP, PI)
	return Basis(Quaternion(a, b))

## two bones from the root of a limb to where its end must be, the joint bending toward `pole`
func _limb(turn: Array[Basis], pts: PackedVector3Array, a: int, b: int, c: int, to: Vector3, pole: Vector3) -> void:
	var J := Men.joints()
	var la := J[a].distance_to(J[b])
	var lb := J[b].distance_to(J[c])
	var d := to - pts[a]
	var len := clampf(d.length(), 0.10, la + lb - 0.003)
	var u := d.normalized()
	var v := (pole - u * pole.dot(u)).normalized()
	var ca := clampf((la * la + len * len - lb * lb) / (2.0 * la * len), -1.0, 1.0)
	var mid := pts[a] + (u * ca + v * sqrt(1.0 - ca * ca)) * la
	var end := pts[a] + u * len
	turn[a] = _arc(turn[a] * (J[b] - J[a]), mid - pts[a]) * turn[a]
	turn[b] = _arc(turn[b] * (J[c] - J[b]), end - mid) * turn[b]
	pts[b] = mid
	pts[c] = end

## brings a fist (0 left, 1 right) to a point, closed round a shaft that runs along `along` (or empty, in line with
## the arm). The arm is a real one (as in tools/men/anatomy.py): the elbow is a hinge and folds one way only, the
## forearm takes half of the turn of the hand, the fist turns round what it holds until the wrist is straightest
func _fist(turn: Array[Basis], pts: PackedVector3Array, side: int, to: Vector3, along: Vector3, pole: Vector3) -> void:
	var J := Men.joints()
	var F := Men.fists()
	var h := 9 + side * 4
	var fore0 := (J[h] - J[h - 1]).normalized()
	var upper0 := (J[h - 1] - J[h - 2]).normalized()
	var hinge0 := upper0.cross(fore0).normalized()
	if along != Vector3.ZERO:
		turn[h] = _arc(turn[h] * F[side * 2 + 1], along) * turn[h]
	for k in 3:
		_limb(turn, pts, h - 2, h - 1, h, to - turn[h] * (F[side * 2] - J[h]), pole)
		var fore := (pts[h] - pts[h - 1]).normalized()
		var reach := (pts[h] - pts[h - 2]).normalized()
		var hinge := (pole - reach * pole.dot(reach)).cross(reach).normalized()
		turn[h - 2] = _along((pts[h - 1] - pts[h - 2]).normalized(), hinge) * _along(upper0, hinge0).inverse()
		var straight := _along(fore, hinge) * _along(fore0, hinge0).inverse()
		if along == Vector3.ZERO:
			turn[h] = straight
		elif k < 2:
			var a := along.normalized()
			var has := turn[h] * fore0
			has -= a * has.dot(a)
			var wants := fore - a * fore.dot(a)
			var sure := smoothstep(0.05, 0.35, minf(has.length(), wants.length()))
			if sure > 0.0:
				turn[h] = Basis(a, has.signed_angle_to(wants, a) * sure) * turn[h]
		var q := (turn[h] * straight.inverse()).get_rotation_quaternion()
		turn[h - 1] = Basis(fore, wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(fore), q.w), -PI, PI) * 0.5) * straight

## the turn that has a bone along `d` and its hinge along `hinge`
static func _along(d: Vector3, hinge: Vector3) -> Basis:
	var n := (hinge - d * hinge.dot(d)).normalized()
	return Basis(d, n, d.cross(n))

# ---------------------------------------------------------------- the arc left by the blade
func _update_trail(on: bool, heavy: bool) -> void:
	if not is_inside_tree():
		return
	if on:
		var long: float = REACH_TIP.get(weapon, 0.9)
		var g := skel.global_transform * bones[22]
		_trail_pts.push_front([g * Vector3(0, 1.0 + long * 0.45, 0), g * Vector3(0, 1.0 + long, 0), heavy])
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
