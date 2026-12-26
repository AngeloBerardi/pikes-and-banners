class_name VistaLife
extends Node3D
## The people of a place seen behind its menu: your company marching in over the bridge when you arrive,
## the townsfolk going about the road, the men who sit in camp, the recruits who come out of the gate and
## take their place. Drawn with the soldiers' own shader, so they walk, breathe and cheer.

const S := 0.92
const MAX := 26                 # figures of one model at once

var vista: Vista
var folk: Array = []            # {g, k, id, mode, ...} see _process
var _groups := {}               # "kind/team" -> {mm, used}
var _way := PackedVector2Array()
var _len := PackedFloat32Array()
var _mat: ShaderMaterial
var _joined := 0

func setup(v: Vista, road: Array) -> void:
	vista = v
	var acc := 0.0
	for k in road.size():
		var p: Vector2 = road[k]
		if k > 0:
			acc += p.distance_to(road[k - 1])
		_way.append(p)
		_len.append(acc)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/soldier.gdshader")
	_mat.set_shader_parameter("steps", true)
	var look: Dictionary = v.spec.get("look", {})
	_mat.set_shader_parameter("team0", Aspetto.colour(look) if not look.is_empty() else v.spec.get("camp_col", Color(0.16, 0.3, 0.72)))
	if not look.is_empty():
		_mat.set_shader_parameter("accent0", Aspetto.accent(look))
	_mat.set_shader_parameter("team1", Color(0.55, 0.42, 0.28))
	if Settings.outline:
		var ink := ShaderMaterial.new()
		ink.shader = load("res://shaders/soldier_ink.gdshader")
		ink.set_shader_parameter("width", 0.025)
		ink.set_shader_parameter("steps", true)
		_mat.next_pass = ink

func _group(kind: String, lod: int) -> Dictionary:
	var key := "%s/%d" % [kind, lod]
	if not _groups.has(key):
		Figures.lo = Settings.quality == 0
		Figures.level = lod
		var mesh: ArrayMesh = HeroFigure.rider(vista.spec["look"], false) if kind == "hero" else MeshKit.soldier(kind)
		Figures.level = 0
		Figures.lo = false
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = MAX
		for k in MAX:
			mm.set_instance_color(k, Color.WHITE)
			mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -400, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat
		mi.custom_aabb = AABB(Vector3(-80, -10, -40), Vector3(160, 50, 140))
		add_child(mi)
		_groups[key] = {"mm": mm, "used": 0}
	return _groups[key]

func _one(kind: String, lod: int, f: Dictionary) -> Dictionary:
	var g := _group(kind, lod)
	if int(g["used"]) >= MAX:
		return {}
	f["g"] = g
	f["k"] = g["used"]
	f["id"] = fmod((folk.size() + 1) * 0.6180339, 1.0)
	f["foot"] = f["id"]
	f["strides"] = Gait.of(Outfits.rides(kind))
	g["used"] = int(g["used"]) + 1
	folk.append(f)
	return f

## a man who stays where he is
func stand(kind: String, p: Vector2, yaw: float, sits := false) -> void:
	_one(kind, 0, {"mode": "stand", "p": p, "yaw": yaw, "sits": sits})

## the company comes up the road and over the bridge; the first men fall out to the camp (`spots`: where
## each will stand and which way he looks), the others go in at the gate
func march_in(list: Array, spots: Array = []) -> void:
	var s := 27.0
	var k := 0
	var n := 0
	for m in list:
		if m[0] == "cart":
			continue
		var mounted: bool = m[1]
		var f := {"mode": "road", "s": s, "side": 0.0 if mounted else (-0.5 if k % 2 == 0 else 0.5), "v": 2.7, "way": -1.0, "once": true}
		if n < spots.size():
			f["off"] = spots[n]
		_one(m[0], 1, f)
		n += 1
		s += 2.4 if mounted else (0.0 if k % 2 == 0 else 1.5)
		if not mounted:
			k += 1
		if s > 27.0 + 26.0:
			break

## people on errands, up and down the road
func walkers(n: int) -> void:
	for k in n:
		_one("peasant", 1, {"mode": "road", "s": 6.0 + k * 13.0, "side": 0.85 if k % 2 == 0 else -0.85, "v": 1.15 + 0.12 * (k % 3), "way": 1.0 if k % 2 == 0 else -1.0, "team": 1.0})

## new men come out of the gate at a run and fall in before the tents, arms in the air
func join(kinds: Array) -> void:
	var tents := Vector2(-6.0, 11.0)
	var k := 0
	for kind in kinds:
		var q := _joined % 12
		_joined += 1
		var spot := tents + Vector2(-3.6 + (q % 6) * 1.25, 4.4 - (q / 6) * 1.3)
		while vista.height(spot.x, spot.y) < 0.55 and spot.y > tents.y:
			spot.y -= 0.4          # not in the river
		_one(kind, 1, {"mode": "path", "path": [Vector2(2.6, 9.5), Vector2(3.4, 12.6), Vector2(0.6, 14.4), spot], "at": 0, "p": Vector2(2.6, 9.5), "v": 4.0, "wait": k * 0.28, "yaw": 2.7})
		k += 1

func _on_road(s: float) -> Array:
	var k := 0
	while k < _len.size() - 2 and _len[k + 1] < s:
		k += 1
	var u := clampf((s - _len[k]) / maxf(0.001, _len[k + 1] - _len[k]), 0.0, 1.0)
	return [_way[k].lerp(_way[k + 1], u), (_way[k + 1] - _way[k]).normalized()]

## where the feet go: on the ground, or on the deck of the bridge
func _ground(p: Vector2) -> Vector3:
	var z := (p.y - vista.river_z(4.6)) / 8.0
	if absf(z) < 1.0 and absf(p.x - 4.6) < 3.0:
		var x := lerpf(p.x, clampf(p.x, 3.7, 5.5), smoothstep(1.0, 0.85, absf(z)))
		return Vector3(x, maxf(0.55 + 0.75 * (1.0 - z * z), vista.height(p.x, p.y)) + 0.03, p.y)
	return Vector3(p.x, vista.height(p.x, p.y) + 0.05, p.y)

func _process(delta: float) -> void:
	var dt := minf(delta, 0.1)
	for f in folk:
		if f["mode"] == "still":
			continue
		var p := Vector2.ZERO
		var yaw := 0.0
		var mv := 0.0
		var cheer := 0.0
		match f["mode"]:
			"stand":
				# once he has settled he is not written any more: the shader keeps him breathing
				p = f["p"]
				yaw = f["yaw"]
				if float(f.get("gait", 0.0)) <= 0.0 and float(f.get("in", 1.0)) == (1.0 if f.get("sits", false) else 0.0):
					f["mode"] = "still"
			"road":
				if float(f.get("wait", 0.0)) > 0.0:
					f["wait"] = float(f["wait"]) - dt
					continue
				f["s"] = float(f["s"]) + float(f["way"]) * float(f["v"]) * dt
				var s: float = f["s"]
				if s < 1.6 or s > _len[_len.size() - 1] - 2.0:
					_hide(f)
					if f.get("once", false):
						f["mode"] = "still"
					else:
						f["way"] = -float(f["way"])
						f["s"] = clampf(s, 1.7, _len[_len.size() - 1] - 2.1)
						f["wait"] = 2.0 + 5.0 * float(f["id"])
					continue
				var r := _on_road(s)
				var d: Vector2 = r[1] * float(f["way"])
				p = r[0] + (r[1] as Vector2).orthogonal() * float(f["side"])
				yaw = atan2(-d.x, -d.y)
				mv = 1.0
				if f.has("off") and p.y < 12.9:
					# off the road, to his place among the tents
					f["mode"] = "path"
					f["path"] = [f["off"][0]]
					f["at"] = 0
					f["p"] = p
					f["yaw"] = f["off"][1]
					f["calm"] = true
			"path":
				if float(f.get("wait", 0.0)) > 0.0:
					f["wait"] = float(f["wait"]) - dt
					continue
				p = f["p"]
				var path: Array = f["path"]
				var to: Vector2 = path[int(f["at"])]
				if p.distance_to(to) < 0.12:
					if int(f["at"]) >= path.size() - 1:
						f["mode"] = "stand" if f.has("calm") else "cheer"
						f["t"] = 2.2
						continue
					else:
						f["at"] = int(f["at"]) + 1
				var d := (to - p).normalized()
				p = p.move_toward(to, float(f["v"]) * dt)
				f["p"] = p
				yaw = atan2(-d.x, -d.y)
				mv = 1.0 if f.has("calm") else 1.6
			"cheer":
				p = f["p"]
				yaw = f["yaw"]
				f["t"] = float(f["t"]) - dt
				cheer = 8.0
				if float(f["t"]) <= 0.0:
					f["mode"] = "stand"
		# his steps go by the ground he covers; he stops, sits, turns and cheers by degrees
		var spot := _ground(p)
		var first: bool = not f.has("gait")
		var gone: float = 0.0 if first else minf(Vector2(spot.x - f["spot"].x, spot.z - f["spot"].z).length(), 0.5)
		var strides: PackedFloat32Array = f["strides"]
		var fast := float(f.get("v", 0.0)) / S if mv > 0.0 else 0.0
		var gait: float = Gait.pace(fast, strides, float(f.get("gait", 0.0)))
		if not first:
			gait = move_toward(float(f["gait"]), gait, dt * 3.0)
			yaw = lerp_angle(float(f["faced"]), yaw, 1.0 - exp(-9.0 * dt))
		f["gait"] = gait
		f["spot"] = spot
		f["faced"] = yaw
		f["foot"] = fposmod(float(f["foot"]) + Gait.stride(gone / S, fast, gait, strides), 1.0)
		var state := 16.0 if f.get("sits", false) and mv < 0.05 else cheer
		var into: float = (1.0 if state > 0.0 else 0.0) if first else move_toward(float(f["in"]), 1.0 if state > 0.0 and gait < 0.3 else 0.0, dt * 2.6)
		if state > 0.0:
			f["state"] = state
		f["in"] = into
		var mm: MultiMesh = f["g"]["mm"]
		mm.set_instance_transform(int(f["k"]), Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * S), spot))
		mm.set_instance_custom_data(int(f["k"]), Color(f["foot"], gait, 0.0, float(f.get("team", 0.0)) + (float(f["state"]) + into * 0.95 if into > 0.0 else 0.0)))

func _hide(f: Dictionary) -> void:
	(f["g"]["mm"] as MultiMesh).set_instance_transform(int(f["k"]), Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -400, 0)))
