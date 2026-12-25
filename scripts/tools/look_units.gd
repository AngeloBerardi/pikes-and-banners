extends Node3D
## Close-up of every soldier model and every tree in a row, saved as PNGs (to judge the look).
## xvfb-run godot --path . --rendering-driver opengl3 -- --units=/tmp/units

var out := "/tmp/units"
var frame := 0
var cam: Camera3D
var root3: Node3D

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	root3 = self
	root3.add_child(Look.environment("Sereno"))
	root3.add_child(Look.sun(80.0))
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.3, 0.42, 0.16)
	g.material_override = gm
	root3.add_child(g)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/soldier.gdshader")
	if "--only=troops" in OS.get_cmdline_user_args():
		_troops(mat)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only=men"):
			_cast(mat, a.trim_prefix("--only=men").trim_prefix(":"))
			return
		if a.begins_with("--only=round"):
			g.visible = false
			_round(mat, a.trim_prefix("--only=round").trim_prefix(":"))
			return
		if a.begins_with("--only=stride"):
			_strides(mat, a.get_slice(":", 1) if ":" in a else "horse,deer,tiger,elephant")
			return
		if a.begins_with("--only=film"):
			_film(mat, a.trim_prefix("--only=film").trim_prefix(":"))
			return
		if a.begins_with("--only=beasts"):
			_beasts()
			return
	var kinds := BattleView.MESHES
	for k in kinds.size():
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = MeshKit.soldier(kinds[k])
		m.instance_count = 2
		for q in 2:
			m.set_instance_transform(q, Transform3D(Basis(Vector3.UP, PI * 0.8 if q == 0 else PI * 1.15), Vector3(k * 2.2 - 10.0, 0, q * 3.0)))
			m.set_instance_color(q, Color.WHITE)
			m.set_instance_custom_data(q, Color(0.13 * k + q * 0.5, 0, 0, float(q)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		root3.add_child(mi)
	var fm := Flora.material()
	var trees := [Flora.oak(1), Flora.fir(2), Flora.cypress(3), Flora.stone_pine(4), Flora.olive(5), Flora.birch(6), Flora.poplar(7), Flora.bush(8), Flora.stone(9), Flora.tuft(1, true)]
	var rng := RandomNumberGenerator.new()
	for k in trees.size():
		Flora.scatter(root3, trees[k], [Vector3(k * 9.0 - 40.0, 0, -40.0)], rng, 1.0, 1.0, fm)
	# the places of the campaign map, side by side on flat ground at z = 60
	var am := Arch.material()
	var flat := func(_x: float, _z: float) -> float: return 0.0
	Places.prepare()
	var places := [Places.town(3, Color(0.2, 0.35, 0.8), true, 1.15, flat), Places.town(4, Color(0.7, 0.2, 0.15), false, 1.0, flat),
		Places.castle(5, Color(0.2, 0.5, 0.3), flat), Places.village(6, flat), Places.abbey(7, flat), Places.inn(8, flat), Places.ruin(9, flat, true),
		Places.work("miniera", 1, flat), Places.work("cava", 2, flat), Places.work("saline", 3, flat), Places.work("segheria", 4, flat), Places.work("mulino", 5, flat), Places.port(6, Color(0.7, 0.2, 0.15))]
	for k in places.size():
		var mi := MeshInstance3D.new()
		mi.mesh = Places.mesh(places[k])
		mi.material_override = am
		mi.position = Vector3(-60.0 + k * 22.0, 0, 60.0) if k < 7 else Vector3(-60.0 + (k - 7) * 14.0, 0, 120.0)
		add_child(mi)
	var pmat := MeshKit.material(false)
	var pkinds := ["player", "lord", "villagers", "caravan", "bandits"]
	for k in pkinds.size():
		var mi := MeshInstance3D.new()
		mi.mesh = Places.party(pkinds[k], Color(0.6, 0.2, 0.5))
		mi.material_override = pmat
		mi.position = Vector3(-8.0 + k * 4.5, 0, 90.0)
		add_child(mi)
	cam = Camera3D.new()
	cam.fov = 40
	root3.add_child(cam)
	cam.position = Vector3(0, 3.2, 9.5)
	cam.look_at(Vector3(0, 1.1, 0))

var stops: Array = []      # [name, eye, looked at] shots to take, one after the other
func _shoot() -> void:
	cam = Camera3D.new()
	cam.fov = 32
	add_child(cam)
	cam.position = stops[0][1]
	cam.look_at(stops[0][2])

## the men in action, from very near (--only=men, or --only=men:sword,cav,... for some models)
func _cast(mat: ShaderMaterial, list: String) -> void:
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/soldier_ink.gdshader")
	ink.set_shader_parameter("width", 0.020)
	mat.next_pass = ink
	var kinds := ["sword", "spear", "archer", "halberd", "recruit", "rotella", "zweihander", "knight", "cav", "captain"]
	if list != "":
		kinds = Array(list.split(","))
	# three rows: at ease, on guard, marching, running, braced; the three deeds, struck, knocked down;
	# cheering, running for his life and two deaths, sitting
	var on := 0.96
	var states := [Color(0.1, 0, 0, 0), Color(0.3, 0, 0, 1 + on), Color(0.5, 1.0, 0, on), Color(0.7, 1.6, 0, 1), Color(0.2, 0, 0, 4 + on),
		Color(0.4, 0, 0.32, on), Color(0.6, 0, 1.32, 1 + on), Color(0.8, 0, 2.60, on), Color(0.15, 0, 3.25, 1 + on), Color(0.35, 0, 4.30, on),
		Color(0.55, 0, 0, 9.95), Color(0.75, 1.6, 0, 12.95), Color(0.95, -1, 0, 0), Color(0.25, -1, 1, 1), Color(0.45, 0, 0, 16.95)]
	for k in kinds.size():
		var kind: String = kinds[k]
		var mounted := BattleView.MOUNTED.has(kind)
		var wide := 3.4 if mounted else 1.75
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = MeshKit.soldier(kind)
		m.instance_count = states.size()
		for q in states.size():
			var c: Color = states[q]
			c.r = fmod(c.r + k * 0.37, 1.0)
			var bs := Basis(Vector3.UP, PI * 0.80)
			if q >= 12 and mounted:
				bs = bs * Basis(Vector3.BACK, -PI * 0.5)
			m.set_instance_transform(q, Transform3D(bs, Vector3((q % 5) * wide, 0.32 if q >= 12 and mounted else 0.0, k * -90.0 - (q / 5) * 30.0)))
			m.set_instance_color(q, Color.WHITE)
			m.set_instance_custom_data(q, c)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-5, -2, k * -90.0 - 70.0), Vector3(30, 8, 80))
		add_child(mi)
		for row in 3 if list != "" else 1:
			var z := k * -90.0 - row * 30.0
			stops.append(["%s_%s" % [kind, "abc"[row]], Vector3(wide * 2.0, 1.9 if not mounted else 3.0, z + 4.7 * wide), Vector3(wide * 2.0, 0.95 if not mounted else 1.35, z)])
		if list != "" or k in [0, 7]:
			var z := k * -90.0
			stops.append(["%s_face" % kind, Vector3(wide - 0.45, 1.75 if not mounted else 2.6, z + 1.75), Vector3(wide, 1.42 if not mounted else 2.2, z)])
	_shoot()

## one man at a time from six sides, in every deed: what goes through what is seen here
## (--only=round:sword,pike; four pictures each, four poses a picture; --resolution 1920x1600)
const ROUND := [[Color(0.1, 0, 0, 0), Color(0.3, 0, 0, 0.96), Color(0.5, 1.0, 0, 0.96), Color(0.7, 1.6, 0, 0.96)],
	[Color(0.4, 0, 0.22, 0.96), Color(0.4, 0, 0.45, 0.96), Color(0.6, 0, 1.22, 0.96), Color(0.6, 0, 1.45, 0.96)],
	[Color(0.8, 0, 2.22, 0.96), Color(0.8, 0, 2.45, 0.96), Color(0.15, 0, 3.35, 0.96), Color(0.2, 0, 0, 4.95)],
	[Color(0.55, 0, 0, 8.95), Color(0.75, 1.6, 0, 12.95), Color(0.35, 0, 4.45, 0.96), Color(0.45, 0, 0, 16.95)]]
func _round(mat: ShaderMaterial, list: String) -> void:
	for c in get_children():
		if c is WorldEnvironment:
			c.environment.background_mode = Environment.BG_COLOR
			c.environment.background_color = Color(0.55, 0.57, 0.60)
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/soldier_ink.gdshader")
	mat.next_pass = ink
	var kinds := Array(list.split(","))
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	for k in kinds.size():
		var mounted := BattleView.MOUNTED.has(kinds[k])
		var wide := 3.0 if mounted else 1.45
		var tall := 3.6 if mounted else 2.15
		for sheet in ROUND.size():
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_custom_data = true
			m.use_colors = true
			m.mesh = MeshKit.soldier(kinds[k])
			m.instance_count = 24
			var o := Vector3(k * 60.0, sheet * -40.0, 0)
			for q in 24:
				var row := q / 6
				m.set_instance_transform(q, Transform3D(Basis(Vector3.UP, PI + (q % 6) * TAU / 6.0), o + Vector3((q % 6 - 2.5) * wide, (1.5 - row) * tall, 0)))
				m.set_instance_color(q, Color.WHITE)
				m.set_instance_custom_data(q, ROUND[sheet][row])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = m
			mi.material_override = mat
			mi.custom_aabb = AABB(o - Vector3(15, 12, 5), Vector3(30, 24, 10))
			add_child(mi)
			var at := o + Vector3(0, 1.0 if not mounted else 1.45, 0)
			stops.append(["%s_%d" % [kinds[k], sheet], at + Vector3(0, 1.5, 9.0), at, tall * 4.0])
	cam.position = stops[0][1]
	cam.look_at(stops[0][2])
	cam.size = stops[0][3]

## the beasts moment by moment, from the side (--only=stride:horse,wolf,cav,...: beasts or riders): walk, trot,
## gallop, strike, stumble, graze and rest, death
func _strides(mat: ShaderMaterial, list: String) -> void:
	for c in get_children():
		if c is WorldEnvironment:
			c.environment.background_mode = Environment.BG_COLOR
			c.environment.background_color = Color(0.55, 0.57, 0.60)
	for c in get_children():
		if c is MeshInstance3D:
			c.visible = false
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/soldier_ink.gdshader")
	mat.next_pass = ink
	var kinds := Array(list.split(","))
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(cam)
	for k in kinds.size():
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = MeshKit.soldier(kinds[k]) if BattleView.MESHES.has(kinds[k]) else Fauna.model("wildhorse" if kinds[k] == "horse" else kinds[k])
		var box := m.mesh.get_aabb()
		var wide := box.size.z * 1.18
		var tall := box.size.y * 1.22
		m.instance_count = 56
		var o := Vector3(k * 90.0, 0, 0)
		for q in 56:
			var row := q / 8
			var u := (q % 8) / 8.0
			var c: Color = [Color(u / 5.0, 0.36, 0, 0), Color(u / 5.0, 1.0, 0, 0), Color(u / 5.0, 1.6, 0, 0), Color(0.5, 0, 0.06 + u * 0.8, 0), Color(0.5, 0, 4.06 + u * 0.9, 0),
				Color(u * 0.3, 0, 0, 20.95 if q % 8 < 5 else 16.95), Color(0.5, -0.1 - u, 0, 0)][row]
			var bs := Basis(Vector3.UP, PI * 0.5 + 0.22)
			if row == 6:
				bs = bs * Basis(Vector3.BACK, -smoothstep(0.0, 0.8, u) * PI * 0.5)
			m.set_instance_transform(q, Transform3D(bs, o + Vector3((q % 8 - 3.5) * wide, (3 - row) * tall, 0)))
			m.set_instance_color(q, Color.WHITE)
			m.set_instance_custom_data(q, c)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		mi.custom_aabb = AABB(o - Vector3(40, 40, 9), Vector3(80, 80, 18))
		add_child(mi)
		var at := o + Vector3(0, tall * 0.42, 0)
		stops.append(["stride_%s" % kinds[k], at + Vector3(0, 1.5, 12.0), at, maxf(tall * 7.1, wide * 8.2)])
	cam.position = stops[0][1]
	cam.look_at(stops[0][2])
	cam.size = stops[0][3]

## the same men in motion, a picture each frame, to be sewn into a film
## (--only=film or film:sword,pike,...; run it with --fixed-fps 24)
var film: Array = []       # [multimesh, kind] of who plays
var film_t := 0.0
var film_sides := false
func _film(mat: ShaderMaterial, list: String) -> void:
	if list.begins_with("beasts"):
		_zoo(mat, list.trim_prefix("beasts").trim_prefix(":"))
		return
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/soldier_ink.gdshader")
	mat.next_pass = ink
	# film:sides:sword = one man only, from four sides at once
	film_sides = list.begins_with("sides:")
	list = list.trim_prefix("sides:")
	var kinds: Array = Array(list.split(",")) if list != "" else ["sword", "pike", "archer", "zweihander", "spear"]
	var wide := 1.45
	if film_sides:
		kinds = [kinds[0], kinds[0], kinds[0], kinds[0]]
		wide = 3.1 if BattleView.MOUNTED.has(kinds[0]) else 1.9
	for k in kinds.size():
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = MeshKit.soldier(kinds[k])
		m.instance_count = 1
		m.set_instance_color(0, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		mi.position = Vector3((k - (kinds.size() - 1) * 0.5) * wide, 0, absf(k - (kinds.size() - 1) * 0.5) * (0.0 if film_sides else -0.5))
		mi.rotation.y = PI * 0.86 + (k * PI * 0.5 if film_sides else 0.0)
		mi.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 7, 8))
		add_child(mi)
		film.append([m, kinds[k]])
	cam = Camera3D.new()
	cam.fov = 30
	add_child(cam)
	cam.position = Vector3(0, 1.7, 1.42 * kinds.size() + 0.9)
	cam.look_at(Vector3(0, 1.08, 0))
	if film_sides:
		cam.position = Vector3(0, 1.3 + wide * 0.35, wide * 2.85)
		cam.look_at(Vector3(0, 0.62 + wide * 0.22, 0))

func _film_step(d: float) -> void:
	film_t += d
	for k in film.size():
		var m: MultiMesh = film[k][0]
		var t := film_t - (0.0 if film_sides else k * 0.12)
		var shoots := Outfits.shoots(film[k][1])
		var side := 0.0 if film_sides else float(k % 2)
		var c := Color(0.13 + (0.0 if film_sides else k * 0.21), 0.0, 0.0, side)
		# at ease, on guard, three deeds, a blow taken, a march, a run, the cheer
		if t < 11.0:
			c.a += 0.95 * smoothstep(1.2, 2.1, t)
		var order := [[2.6, 1.1, 2.0], [3.7, 2.4, 0.0], [6.3, 1.15, 1.0]] if shoots else [[2.6, 1.15, 0.0], [4.0, 1.2, 1.0], [5.5, 1.15, 2.0]]
		for o: Array in order:
			if t >= o[0] and t < o[0] + o[1]:
				c.b = o[2] + clampf((t - o[0]) / o[1], 0.002, 0.99)
		if t >= 7.6 and t < 8.15:
			c.b = 3.0 + clampf((t - 7.6) / 0.55, 0.002, 0.99)
		c.g = 1.0 * smoothstep(8.4, 8.7, t) + 0.6 * smoothstep(9.9, 10.2, t)
		if t > 11.6:
			c.g = 0.0
			c.a = side + 8.95
		if film_sides and t > 13.4:
			# knocked down and up again, then he rests on the grass
			c.a = side + (16.95 if t > 16.0 else 0.95)
			c.b = 4.0 + clampf((t - 13.4) / 2.3, 0.002, 0.99) if t < 15.7 else 0.0
		elif t > 11.2:
			c.g *= 1.0 - (t - 11.2) / 0.4
		m.set_instance_custom_data(0, c)
		m.set_instance_transform(0, Transform3D.IDENTITY)
	get_viewport().get_texture().get_image().save_jpg(out + "/f_%04d.jpg" % frame, 0.93)
	if film_t > (18.2 if film_sides else 13.4):
		get_tree().quit()

## beasts and riders seen from the side, each going its way over ground that runs under it: standing, grazing, walk,
## trot, gallop, the blow, the halt (--only=film:beasts or film:beasts:horse,cav,wolf,... up to eight)
var zoo: Array = []        # [multimesh, strides, pebbles, half width, how far in the stride, pace now, speeds]
func _zoo(mat: ShaderMaterial, list: String) -> void:
	for c in get_children():
		if c is MeshInstance3D:
			c.visible = false
	mat.set_shader_parameter("steps", true)
	var ink := ShaderMaterial.new()
	ink.shader = load("res://shaders/soldier_ink.gdshader")
	ink.set_shader_parameter("steps", true)
	mat.next_pass = ink
	var kinds := Array(list.split(",")) if list != "" else ["horse", "knight", "wolf", "tiger", "elephant", "camel", "deer", "bear"]
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.36, 0.50, 0.20)
	grass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.25, 0.37, 0.14)
	stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	const W := 5.4
	const H := 3.5
	for k in kinds.size():
		var kind: String = kinds[k]
		var rides := BattleView.MESHES.has(kind)
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = MeshKit.soldier(kind) if rides else Fauna.model("wildhorse" if kind == "horse" else kind)
		m.instance_count = 1
		m.set_instance_color(0, Color.WHITE)
		var tall := m.mesh.get_aabb().size.y
		var long := m.mesh.get_aabb().size.z
		var size := minf(2.75 / tall, 4.3 / long)
		var at := Vector3((k % 4 - 1.5) * W, (0.5 - k / 4) * H - 1.3, 0)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		mi.position = at
		mi.rotation.y = PI * 0.5 + 0.16
		mi.scale = Vector3.ONE * size
		mi.custom_aabb = AABB(Vector3(-9, -3, -9), Vector3(18, 14, 18))
		add_child(mi)
		var strip := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(W - 0.12, 0.05, 2.4)
		strip.mesh = box
		strip.material_override = grass
		strip.position = at + Vector3(0, -0.03, 0)
		add_child(strip)
		var pebbles := MultiMesh.new()
		pebbles.transform_format = MultiMesh.TRANSFORM_3D
		var ball := BoxMesh.new()
		ball.size = Vector3(0.34, 0.012, 0.09)
		pebbles.mesh = ball
		pebbles.instance_count = 14
		var pi_ := MultiMeshInstance3D.new()
		pi_.multimesh = pebbles
		pi_.material_override = stone
		pi_.position = at
		pi_.custom_aabb = AABB(Vector3(-W, -1, -3), Vector3(W * 2, 2, 6))
		add_child(pi_)
		var s := Gait.of(Outfits.rides(kind) if rides else kind)
		var c43 := Gait._cards()
		var row := Beasts.set_of(Outfits.rides(kind) if rides else kind)
		var v := []
		for q in 3:
			v.append(s[q] / absf(c43.get_pixel(3 + q, row).a))
		zoo.append([m, s, pebbles, W * 0.5 - 0.25, 0.2 * k, 0.0, v, size, 0.0, 0.0])
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = H * 2.0 + 0.3
	add_child(cam)
	cam.position = Vector3(0, 2.4, 14)
	cam.look_at(Vector3(0, 0, 0))

func _zoo_step(d: float) -> void:
	film_t += d
	for k in zoo.size():
		var z: Array = zoo[k]
		var t := film_t - (k % 4) * 0.15
		var v: Array = z[6]
		# metres of the model a second
		var fast := 0.0
		if t > 4.4:
			fast = lerpf(fast, v[0], smoothstep(4.4, 5.0, t))
			fast = lerpf(fast, v[1], smoothstep(7.2, 7.8, t))
			fast = lerpf(fast, v[2], smoothstep(9.8, 10.6, t))
			fast = lerpf(fast, 0.0, smoothstep(12.8, 13.8, t))
		var want := 0.0 if fast < v[0] * 0.2 else (0.36 if fast < v[0] * 1.3 else (1.0 if fast < v[1] * 1.12 else 1.6))
		z[5] = move_toward(z[5], want, d * (1.6 if want > 0.4 or z[5] > 0.4 else 1.0))
		var ground := fast * d
		z[4] = fposmod(z[4] + Gait.stride(ground, fast, z[5], z[1]), 1.0)
		z[8] += ground * z[7]
		var c := Color(z[4], z[5], 0.0, 0.0)
		var eats := smoothstep(1.2, 1.8, t) * (1.0 - smoothstep(3.6, 4.2, t))
		if eats > 0.0:
			c.a = 20.0 + 0.95 * eats
		if t > 14.2 and t < 15.6:
			c.b = clampf((t - 14.2) / 1.4, 0.002, 0.99)
		var m: MultiMesh = z[0]
		m.set_instance_transform(0, Transform3D.IDENTITY)
		m.set_instance_custom_data(0, c)
		var pebbles: MultiMesh = z[2]
		var wide: float = z[3] * 2.0
		for q in pebbles.instance_count:
			var x := fposmod(q * wide / 7.0 * 1.0 + (q % 3) * 0.23 + z[8], wide) - wide * 0.5
			pebbles.set_instance_transform(q, Transform3D(Basis.IDENTITY, Vector3(x, 0.006, -0.9 + 1.8 * fmod(q * 0.618, 1.0))))
	get_viewport().get_texture().get_image().save_jpg(out + "/f_%04d.jpg" % frame, 0.93)
	if film_t > 16.4:
		get_tree().quit()

## every wild beast, two by two (--only=beasts)
func _beasts() -> void:
	var kinds := Fauna.KINDS
	for k in kinds.size():
		var m := Fauna.model(kinds[k])
		var size := m.get_aabb().size
		var far := maxf(1.2, maxf(size.z, size.y) * 1.9)
		for q in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = Fauna.material(true, 0.02)
			mi.rotation.y = PI * 0.5 if q == 0 else PI * 0.86
			mi.position = Vector3(q * maxf(size.z, 0.8) * 1.15, 0, k * -60.0)
			add_child(mi)
		var mid := Vector3(maxf(size.z, 0.8) * 0.55, size.y * 0.48, k * -60.0)
		stops.append([kinds[k], mid + Vector3(0, size.y * 0.35, far * 1.9), mid])
	_shoot()

## the soldiers of the far cultures, one row each, in a 3/4 view (--only=troops)
var rows_at: Array = []
func _troops(mat: ShaderMaterial) -> void:
	var cults := ["boreali", "steppa", "monti", "deserto", "savana", "foresta", "isole"]
	var k := 0
	for ci in cults.size():
		var kinds: Array = []
		for t in DB.CULTURES[cults[ci]]:
			kinds.append(String(DB.unit(t)["mesh"]))
		kinds.append_array(GLORIES[cults[ci]])
		rows_at.append(kinds.size())
		for i in kinds.size():
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.use_custom_data = true
			m.use_colors = true
			m.mesh = MeshKit.soldier(kinds[i])
			m.instance_count = 1
			m.set_instance_transform(0, Transform3D(Basis(Vector3.UP, PI * 0.82), Vector3(i * 3.6, 0, ci * 24.0)))
			m.set_instance_color(0, Color.WHITE)
			m.set_instance_custom_data(0, Color(0.13 * (k + 1), 0, 0, 0.0))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = m
			mi.material_override = mat
			root3.add_child(mi)
			k += 1
	cam = Camera3D.new()
	cam.fov = 40
	root3.add_child(cam)
	cam.position = Vector3(0, 3.2, 9.5)
	cam.look_at(Vector3(0, 1.1, 0))
	troop_mode = true

const GLORIES := {"boreali": ["jarlguard", "bearskins", "greywolves"], "steppa": ["hordeguard", "khaneagles"], "monti": ["ironsquare"],
	"deserto": ["sapphirelances", "sultanbows"], "savana": ["livingtowers", "hidewall"], "foresta": ["templeguard", "poisonmasters"],
	"isole": ["admiralguard", "pearldivers", "hoplites"]}

var troop_mode := false
var troop_shot := 0
func _process(_d: float) -> void:
	frame += 1
	if not zoo.is_empty():
		_zoo_step(_d)
		return
	if not film.is_empty():
		_film_step(_d)
		return
	if not stops.is_empty():
		var i := frame / 5
		if frame % 5 == 4:
			get_viewport().get_texture().get_image().save_png(out + "/%s.png" % stops[i][0])
			if i + 1 >= stops.size():
				get_tree().quit()
				return
			cam.position = stops[i + 1][1]
			cam.look_at(stops[i + 1][2])
			if (stops[i + 1] as Array).size() > 3:
				cam.size = stops[i + 1][3]
		return
	if troop_mode:
		if frame % 12 == 0:
			var ci := troop_shot / 2
			if ci >= rows_at.size():
				get_tree().quit()
				return
			var half := troop_shot % 2
			var n: int = rows_at[ci]
			var x0 := (0.0 if half == 0 else 4.0) * 3.6
			cam.position = Vector3(x0 + 9.0, 3.4, ci * 24.0 + 13.0)
			cam.look_at(Vector3(x0 + 9.0, 1.5, ci * 24.0))
			if troop_shot > 0 or frame > 12:
				pass
			troop_shot += 1
		if frame % 12 == 6 and troop_shot > 0:
			get_viewport().get_texture().get_image().save_png(out + "/troops_%d_%d.png" % [(troop_shot - 1) / 2, (troop_shot - 1) % 2])
		return
	if frame == 6:
		get_viewport().get_texture().get_image().save_png(out + "/units.png")
		cam.position = Vector3(0, 9, 8)
		cam.look_at(Vector3(0, 4, -40))
	if frame == 12:
		get_viewport().get_texture().get_image().save_png(out + "/trees.png")
		cam.position = Vector3(8.0, 3.0, 7.5)
		cam.look_at(Vector3(7.0, 1.4, 0))
	if frame == 18:
		get_viewport().get_texture().get_image().save_png(out + "/horses.png")
		cam.position = Vector3(-49, 14, 76)
		cam.look_at(Vector3(-49, 1, 60))
	if frame == 24:
		get_viewport().get_texture().get_image().save_png(out + "/town.png")
		cam.position = Vector3(-38, 16, 80)
		cam.look_at(Vector3(-20, 1, 60))
	if frame == 30:
		get_viewport().get_texture().get_image().save_png(out + "/towns.png")
		cam.position = Vector3(38, 13, 74)
		cam.look_at(Vector3(40, 0, 60))
	if frame == 36:
		get_viewport().get_texture().get_image().save_png(out + "/sites.png")
		cam.position = Vector3(1, 6, 100)
		cam.look_at(Vector3(1, 1, 90))
	if frame == 42:
		get_viewport().get_texture().get_image().save_png(out + "/parties.png")
		cam.position = Vector3(-22, 14, 140)
		cam.look_at(Vector3(-24, 0, 120))
	if frame == 48:
		get_viewport().get_texture().get_image().save_png(out + "/works.png")
		get_tree().quit()
