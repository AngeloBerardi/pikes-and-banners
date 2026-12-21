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
	ink.set_shader_parameter("width", 0.03)
	mat.next_pass = ink
	var kinds := ["sword", "spear", "archer", "halberd", "recruit", "rotella", "zweihander", "knight", "cav", "captain"]
	if list != "":
		kinds = Array(list.split(","))
	# rows: standing, marching, the blow drawn back, the blow struck, bracing, cheering, fallen
	var states := [Color(0.1, 0, 0, 0), Color(0.3, 1.0, 0, 1), Color(0.5, 0, 0.19, 0), Color(0.7, 0, 0.42, 1), Color(0.2, 0, 0, 4), Color(0.4, 0, 0, 9), Color(0.6, -1, 0, 0)]
	for k in kinds.size():
		var kind: String = kinds[k]
		var wide := 3.2 if BattleView.MOUNTED.has(kind) else 1.7
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = true
		m.mesh = MeshKit.soldier(kind)
		m.instance_count = states.size()
		for q in states.size():
			var c: Color = states[q]
			c.r = fmod(c.r + k * 0.37, 1.0)
			c.b += BattleView.blow_style(kind)
			var bs := Basis(Vector3.UP, PI * 0.82)
			var y := 0.0
			if q == 6:
				bs = bs * (Basis(Vector3.BACK, -PI * 0.5) if BattleView.MOUNTED.has(kind) else Basis(Vector3.RIGHT, PI * 0.5))
				y = 0.32 if BattleView.MOUNTED.has(kind) else 0.12
			m.set_instance_transform(q, Transform3D(bs, Vector3(q * wide, y, k * -40.0)))
			m.set_instance_color(q, Color.WHITE)
			m.set_instance_custom_data(q, c)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.material_override = mat
		add_child(mi)
		var z := k * -40.0
		stops.append(["%s_a" % kind, Vector3(wide * 1.0, 1.7 * wide / 1.7, z + 4.6 * wide), Vector3(wide * 1.5, 1.0 if wide < 3 else 1.3, z)])
		if list != "" or k in [0, 7]:
			stops.append(["%s_b" % kind, Vector3(wide * 4.6, 1.7 * wide / 1.7, z + 4.6 * wide), Vector3(wide * 5.0, 1.0 if wide < 3 else 1.3, z)])
			stops.append(["%s_face" % kind, Vector3(-0.35, 1.75 if wide < 3 else 2.5, z + 1.9), Vector3(0, 1.45 if wide < 3 else 2.15, z)])
	_shoot()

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
	if not stops.is_empty():
		var i := frame / 5
		if frame % 5 == 4:
			get_viewport().get_texture().get_image().save_png(out + "/%s.png" % stops[i][0])
			if i + 1 >= stops.size():
				get_tree().quit()
				return
			cam.position = stops[i + 1][1]
			cam.look_at(stops[i + 1][2])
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
