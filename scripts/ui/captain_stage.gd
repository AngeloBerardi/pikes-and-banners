class_name CaptainStage
extends SubViewportContainer
## The little living stage where the captain is made: one camp at the edge of a meadow, and three
## places for the eye (his face by the fire at dusk, the whole man among tents and banner, the man on
## horseback in the evening light). He breathes, looks about, now and then lifts his sword; what is
## chosen is put on him from the top down, and he turns to show it. To ride, his horse comes to him
## and he jumps into the saddle: he is never taken off the stage.
##
## Figures are made aside (HeroFigure.figure, one at a time, in another thread) while the old one goes
## on living; only the last choice counts. The hour and the haze are the global ones of the shaders:
## while this is open Vista.holding keeps the map from touching them.

signal turned(yaw: float)

## what each view looks at: height of the middle, metres shown from top to bottom, width of the lens,
## the side the eye stands on, how much from above, the hour
const VIEWS := {
	"volto": [1.60, 0.53, 24.0, 0.42, 0.05, 20.3],
	"figura": [1.16, 2.62, 28.0, 0.20, 0.07, 16.2],
	"cavallo": [1.46, 3.55, 30.0, -0.25, 0.06, 18.1],
}
const ZOOM := Vector2(0.55, 1.25)
const ID := 0.13043716479167855      # who he is for the shaders: one whose horse rears when he strikes
const LANE := PI - 0.85 - 0.25       # the way the horse comes, stands and goes (its heading)
const GUARD := 0.95
const REST := Color(ID, 0, 0, 0)
const CHEER := Color(ID, 0, 0, 8.95)
const FIRE := Vector3(1.0, 0, 0.74)

var look := {}
var view := "volto"
var yaw := 0.35
var zoom := 1.0
var slow := 0.0                      # tools: seconds a figure takes at least, as on a slow phone

var vp: SubViewport
var world: Node3D
var cam: Camera3D
var man: Figure                      # on foot
var rider: Figure                    # in the saddle
var steed: Figure                    # the horse alone, when it comes and when it goes
var mounted := false
var scene := ""                      # "mount", "leave" or nothing
var _st := 0.0                       # seconds into the scene
var _t := 0.0
var _saddle := Vector3.ZERO          # where the horse stands: beyond him, he mounts from its left
var _way := Vector3.ZERO             # the way it looks
var _sun: DirectionalLight3D
var _env: WorldEnvironment
var _hour := 0.0
var _arms: Node3D                    # what wears his colours: banner, pavilion, shield on the rack
var _arms_key := ""
var _fire_glow: ShaderMaterial
var _dust: CPUParticles3D
var _blob: MeshInstance3D
# the eye: seven numbers and their speeds, each on a soft spring
var _eye: Array[float] = []
var _vel: Array[float] = []
# turning
var _spin := 0.0                     # speed left by the finger
var _goal := 0.0                     # the way he is turning by himself
var _turns := false
var _touches := {}
var _pinch := 0.0
var _was_yaw := 0.0
# what goes on in his head
var _rng := RandomNumberGenerator.new()
var _gaze := Vector3.ZERO
var _gaze_goal := Vector3.ZERO
var _glance := 1.5
var _gesture := 5.0
var _queue: Array = []               # answers to a choice: [seconds, what]
# the maker
var _meshes := {}
var _order: Array = []
var _job: Dictionary = {}
var _task := -1

## one figure: the dress he has on, the one he is taking off, and how he moves
class Figure extends Node3D:
	var now := MeshInstance3D.new()
	var old := MeshInstance3D.new()
	var mats: Array[ShaderMaterial] = []       # body and ink, now and old
	var key := ""
	var tall := 2.1
	var a := REST
	var b := REST
	var k := 1.0
	var next: Array = []
	var fade := 0.3
	var deed := -1.0
	var deed_time := 1.0
	var sweep := 1.0

	func _init(inked: bool, height: float, neck: float) -> void:
		tall = height
		for m: MeshInstance3D in [now, old]:
			var body := ShaderMaterial.new()
			body.shader = load("res://shaders/captain.gdshader")
			mats.append(body)
			if inked:
				var line := ShaderMaterial.new()
				line.shader = load("res://shaders/captain_ink.gdshader")
				body.next_pass = line
				mats.append(line)
			m.material_override = body
			m.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 6, 6))
			add_child(m)
		old.visible = false
		all("neck_y", neck)

	func all(what: String, v: Variant) -> void:
		for m in mats:
			m.set_shader_parameter(what, v)

	func _side(first: bool, what: String, v: Variant) -> void:
		var half := mats.size() / 2
		for i in half:
			mats[i if first else half + i].set_shader_parameter(what, v)

	## a new dress: it comes down over the old one if he is on show
	func wear(mesh: ArrayMesh, p_key: String) -> void:
		key = p_key
		if now.mesh != null and visible:
			old.mesh = now.mesh
			old.visible = true
			sweep = 0.0
			_side(true, "cut_side", 1.0)
			_side(false, "cut_side", -1.0)
			all("cut", tall)
		now.mesh = mesh

	func still_dressing() -> bool:
		return sweep < 1.0

	## pass from what he does to something else
	func go(to: Color, seconds := 0.3) -> void:
		if k < 1.0:
			next = [to, seconds]
			return
		if to.is_equal_approx(b):
			return
		a = b
		b = to
		k = 0.0
		fade = maxf(0.05, seconds)

	## he comes on: whatever he was in the middle of when he went off is forgotten
	func fresh(state := REST) -> void:
		a = state
		b = state
		k = 1.0
		next = []
		deed = -1.0

	func act(which: int, seconds: float) -> void:
		if deed < 0.0:
			deed = 0.0
			deed_time = seconds
			b.b = which + 0.002

	func tick(dt: float) -> void:
		if k < 1.0:
			k = minf(1.0, k + dt / fade)
			if k >= 1.0 and not next.is_empty():
				var n := next
				next = []
				go(n[0], n[1])
		if deed >= 0.0:
			deed += dt / deed_time
			b.b = floorf(b.b) + clampf(deed, 0.002, 0.995)
			if deed >= 1.0:
				deed = -1.0
				b.b = 0.0
		all("act_a", a)
		all("act_b", b)
		all("act_k", smoothstep(0.0, 1.0, k))
		if sweep < 1.0:
			sweep = minf(1.0, sweep + dt / 0.5)
			all("cut", global_position.y + lerpf(tall, -0.1, sweep))
			if sweep >= 1.0:
				_side(true, "cut_side", 0.0)
				old.visible = false
				old.mesh = null

# ---------------------------------------------------------------- the stage is set

func setup(p_look: Dictionary, p_view: String, p_yaw: float) -> void:
	look = p_look.duplicate()
	view = p_view
	yaw = p_yaw

func _ready() -> void:
	stretch = true
	Vista.holding += 1
	_rng.randomize()
	_was_yaw = yaw
	_way = -Basis(Vector3.UP, LANE).z
	_saddle = -Vector3.UP.cross(_way) * 1.0
	vp = SubViewport.new()
	vp.own_world_3d = true
	set_meta("rays_cell", 0.0)      # by the fire, at evening: no sun to see
	Look.finish(self, vp)
	if Settings.pixel_art:
		vp.msaa_3d = Viewport.MSAA_2X
	else:
		material = PixelArt.finish_material()
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	for g in ["curve", "focus", "sight", "presence_rect"]:
		RenderingServer.global_shader_parameter_set(g, Vector4.ZERO)
	_hour = VIEWS[view][5]
	_env = Look.environment("Sereno", false, _hour)
	vp.add_child(_env)
	_sun = Look.sun(16.0, "Sereno", _hour)
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	vp.add_child(_sun)
	_place()
	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 400.0
	vp.add_child(cam)
	HeroFigure.prepare()
	man = Figure.new(Settings.outline, 2.05, 1.50)
	rider = Figure.new(Settings.outline, 2.75, 2.235)
	steed = Figure.new(Settings.outline, 2.4, 1.5)
	for f: Figure in [man, rider, steed]:
		f.visible = false
		world.add_child(f)
	mounted = view == "cavallo"
	var first := "rider" if mounted else "foot"
	_store(_key_of(first), HeroFigure.figure(look, first))
	_dress()
	(rider if mounted else man).visible = true
	_stand()
	_eye = _aim()
	_vel.resize(_eye.size())
	_vel.fill(0.0)
	_look(0.0)

func _exit_tree() -> void:
	Vista.holding = maxi(0, Vista.holding - 1)
	if _task >= 0:
		# pure arithmetic, it does not wait for this thread: it ends by itself in a moment
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		HeroFigure.busy = false

## tents, fire, weapons, a fence and the meadow beyond it
func _place() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var rich := Settings.quality > 0
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.02
	var ground := func(x: float, z: float) -> float:
		var d := Vector2(x, z).length()
		return (noise.get_noise_2d(x, z) * 5.0 + 1.2) * smoothstep(16.0, 60.0, d) + 9.0 * smoothstep(60.0, 130.0, d) * (0.7 + noise.get_noise_2d(x * 0.7, z * 0.7))
	# --- the land: rings that widen with distance
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 40
	var rings := [0.0, 2.0, 4.0, 7.0, 11.0, 16.0, 23.0, 32.0, 44.0, 60.0, 80.0, 105.0, 140.0]
	for r: float in rings:
		for i in seg + 1:
			var a := TAU * i / seg
			var p := Vector2(cos(a), sin(a)) * r
			var y: float = ground.call(p.x, p.y)
			st.set_color(Color(0.62 * (1.0 - smoothstep(2.0, 7.0, r)), clampf(y / 9.0, 0.0, 1.0), 0))
			st.add_vertex(Vector3(p.x, y, p.y))
	for j in rings.size() - 1:
		for i in seg:
			var a := j * (seg + 1) + i
			for q in [a, a + seg + 1, a + 1, a + 1, a + seg + 1, a + seg + 2]:
				st.add_index(q)
	st.generate_normals()
	var gm := ShaderMaterial.new()
	gm.shader = load("res://shaders/ground.gdshader")
	var pal: Array = Look.grass("meadow")
	for k in 3:
		gm.set_shader_parameter(["grass_a", "grass_b", "grass_dry"][k], pal[k])
	gm.set_shader_parameter("detail", 1.0 if rich else 0.0)
	_mesh(st.commit(), gm, false)
	# --- grass that moves, not where people walk
	if rich:
		var n := 40
		var data := PackedFloat32Array()
		for j in n:
			for i in n:
				var p := Vector2(-15.0 + 30.0 * (i + 0.5) / n, -15.0 + 30.0 * (j + 0.5) / n)
				data.append(0.0)
				var worn := minf(p.length() - 1.2, p.distance_to(Vector2(FIRE.x, FIRE.z)) - 0.7)
				worn = minf(worn, p.distance_to(Vector2(-2.6, -4.4)) - 1.7)
				data.append(clampf(worn * 0.5, 0.0, 0.62))
		var tex := ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGF, data.to_byte_array()))
		var mead := Meadow.new()
		mead.radius = 12.0
		world.add_child(mead)
		var rect := Vector4(-15, -15, 1.0 / 30.0, 1.0 / 30.0)
		mead._patch(Meadow.tuft_mesh(rng), mead._material(tex, rect, pal, 0.2, 0.0, false), 0.72, rng)
		mead._patch(Meadow.flower_mesh(rng), mead._material(tex, rect, pal, 0.2, 0.0, true), 1.7, rng)
		for m in mead.mats:
			m.set_shader_parameter("center", Vector2(0, -3.0))
	# --- trees: a few near, woods beyond
	var fm := Flora.material()
	var at := func(p: Vector2) -> Vector3: return Vector3(p.x, float(ground.call(p.x, p.y)) - 0.15, p.y)
	Flora.scatter(world, Flora.oak(1, 0 if rich else 1), [Vector2(4.6, -13.0), Vector2(-9.5, -13.5)].map(at), rng, 1.0, 1.2, fm, rich)
	Flora.scatter(world, Flora.birch(6, 1), [Vector2(9.0, -15.0), Vector2(1.2, -18.0), Vector2(-3.8, -16.0)].map(at), rng, 0.9, 1.1, fm)
	Flora.scatter(world, Flora.bush(8), [Vector2(7.6, -9.6), Vector2(-7.0, -8.0), Vector2(1.7, -10.4), Vector2(11.0, -11.0)].map(at), rng, 0.8, 1.2, fm)
	var woods: Array = []
	var firs: Array = []
	for k in 80 if rich else 40:
		var a := rng.randf() * TAU
		var p := Vector2(cos(a), sin(a)) * rng.randf_range(27.0, 95.0)
		if noise.get_noise_2d(p.x * 1.6 + 50.0, p.y * 1.6) > -0.12:
			(woods if k % 3 else firs).append(at.call(p))
	Flora.scatter(world, Flora.far("broad"), woods, rng, 1.0, 1.5, fm)
	Flora.scatter(world, Flora.far("column"), firs, rng, 0.9, 1.3, fm)
	# --- the camp
	var wd := Arch.begin()
	for f in [[Vector3(1.9, 0, -7.4), Vector3(10.5, 0, -5.0)], [Vector3(10.5, 0, -5.0), Vector3(13.0, 0, 3.0)]]:
		Arch.fence(wd, f[0], f[1])
	# hay for the horse, a trough, barrels, a chest
	Arch.block(wd, Vector3(6.2, 0, -5.4), Vector3(1.5, 0.75, 1.1), Basis(Vector3.UP, 0.4), Color(0.86, 0.70, 0.34), Arch.STRAW, Arch.STRAW)
	Arch.block(wd, Vector3(6.4, 0.75, -5.5), Vector3(0.9, 0.45, 0.8), Basis(Vector3.UP, 0.1), Color(0.90, 0.74, 0.38), Arch.STRAW, Arch.STRAW)
	Arch.block(wd, Vector3(3.6, 0, -6.0), Vector3(1.6, 0.45, 0.55), Basis(Vector3.UP, 0.3), Arch.C_WOOD, Arch.WOOD, Arch.PLAIN, Color(0.25, 0.42, 0.50))
	Arch.barrel(wd, Vector3(-0.2, 0, -4.9), 2.0)
	Arch.barrel(wd, Vector3(0.4, 0, -5.3), 2.0)
	Arch.block(wd, Vector3(-1.05, 0, -3.35), Vector3(0.85, 0.42, 0.5), Basis(Vector3.UP, 0.25), Arch.C_WOOD, Arch.WOOD, Arch.WOOD)
	# stones and logs of the fire
	for k in 9:
		var a := TAU * k / 9.0
		Arch.block(wd, FIRE + Vector3(cos(a) * 0.33, -0.03, sin(a) * 0.33), Vector3(0.17, 0.13, 0.13), Basis(Vector3.UP, a * 1.3), Color(0.52, 0.49, 0.45), Arch.RUBBLE, Arch.PLAIN)
	for k in 3:
		var b := Basis(Vector3.UP, k * 1.05 + 0.2)
		Arch.block(wd, FIRE + Vector3(0, 0.04 + k * 0.05, 0), Vector3(0.52, 0.08, 0.09), b, Color(0.20, 0.13, 0.09), Arch.PLAIN, Arch.PLAIN)
	_mesh(Arch.commit(wd), Arch.material(), rich)
	_fire()
	_dust = _specks(16, 0.9, Color(0.78, 0.68, 0.5, 0.55))
	_dust.one_shot = true
	_dust.emitting = false
	_dust.explosiveness = 0.9
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(0.6, 0.05, 0.6)
	_dust.direction = Vector3.UP
	_dust.spread = 80.0
	_dust.gravity = Vector3(0.2, 0.3, 0)
	_dust.initial_velocity_min = 0.5
	_dust.initial_velocity_max = 1.3
	_dust.scale_amount_min = 0.5
	_dust.scale_amount_max = 1.1
	if not Settings.shadows:
		# without shadows, a soft dark spot keeps his feet on the ground
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		g.gradient = Gradient.new()
		g.gradient.set_color(0, Color(0.05, 0.06, 0.02, 0.6))
		g.gradient.set_color(1, Color(0.05, 0.06, 0.02, 0.0))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = g
		var q := PlaneMesh.new()
		q.size = Vector2.ONE
		_blob = _mesh(q, m, false)

func _mesh(m: Mesh, mat: Material, casts: bool, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else world).add_child(mi)
	return mi

func _specks(n: int, life: float, col: Color) -> CPUParticles3D:
	var fx := CPUParticles3D.new()
	var q := QuadMesh.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/puff.gdshader")
	q.material = m
	fx.mesh = q
	fx.amount = n
	fx.lifetime = life
	fx.color = col
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE)
	ramp.set_color(1, Color(1, 1, 1, 0) if col.a < 0.9 else Color.WHITE)
	fx.color_ramp = ramp
	world.add_child(fx)
	return fx

func _fire() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flame.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(0.80, 0.72)
	q.center_offset = Vector3(0, 0.36, 0)
	var fl := _mesh(q, mat, false)
	fl.position = FIRE + Vector3(0, 0.08, 0)
	fl.extra_cull_margin = 1.0
	_fire_glow = ShaderMaterial.new()
	_fire_glow.shader = mat.shader
	_fire_glow.set_shader_parameter("glow", 1.0)
	var p := PlaneMesh.new()
	p.size = Vector2(5.2, 5.2)
	_mesh(p, _fire_glow, false).position = FIRE + Vector3(0, 0.03, 0)
	var sparks := _specks(14 if Settings.dust() else 7, 2.4, Color(1.0, 0.72, 0.32, 1.0))
	sparks.position = FIRE + Vector3(0, 0.45, 0)
	sparks.direction = Vector3(-0.25, 1, 0.1)
	sparks.spread = 22.0
	sparks.gravity = Vector3(-0.12, 0.25, 0.05)
	sparks.initial_velocity_min = 0.35
	sparks.initial_velocity_max = 0.95
	sparks.scale_amount_min = 0.012
	sparks.scale_amount_max = 0.018
	sparks.preprocess = 2.0
	var smoke := _specks(7, 4.0, Color(0.72, 0.70, 0.72, 0.16))
	smoke.position = FIRE + Vector3(0, 1.0, 0)
	smoke.direction = Vector3.UP
	smoke.spread = 8.0
	smoke.gravity = Vector3(0.18, 0.05, -0.08)
	smoke.initial_velocity_min = 0.35
	smoke.initial_velocity_max = 0.55
	smoke.scale_amount_min = 0.35
	smoke.scale_amount_max = 0.8
	smoke.preprocess = 4.0

## banner, pavilion and the shield on the rack, in his colours
func _heraldry() -> void:
	var key := "%d.%d.%d" % [look["color"], look["accent"], look["emblem"]]
	if key == _arms_key:
		return
	_arms_key = key
	if _arms:
		_arms.queue_free()
	_arms = Node3D.new()
	world.add_child(_arms)
	var coat := Aspetto.colour(look)
	var trim := Aspetto.accent(look)
	var canvas := Color(0.90, 0.84, 0.70)
	var flag := _mesh(HeroFigure.flag(look), MeshKit.material(false, 0.0, 0.8, true), Settings.quality > 0, _arms)
	flag.scale = Vector3.ONE * 0.42
	flag.position = Vector3(-1.38, 0, -1.95)
	flag.rotation.y = 0.12
	# the pavilion: a round wall in two colours, a pointed roof with a scalloped edge
	var st := Arch.begin()
	var c := Vector3(-3.1, 0, -5.2)
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var col: Color = coat.lerp(canvas, 0.12) if i % 2 else canvas
		var low := Vector3(0, 1.55, 0)
		var top := c + Vector3(0, 3.0, 0)
		Arch.quad(st, c + d1 * 1.62, c + d0 * 1.62, c + d0 * 1.5 + low, c + d1 * 1.5 + low, col, Arch.PLAIN)
		Arch.tri3(st, c + d1 * 1.75 + low, c + d0 * 1.75 + low, top, col.lightened(0.05), Arch.PLAIN, Color(0, 0, 1, 1), Color(1, 0, 1, 1), Color(0.5, 1, 1, 1))
		Arch.tri3(st, c + d0 * 1.75 + low, c + d1 * 1.75 + low, c + (d0 + d1) * 0.885 + low - Vector3(0, 0.26, 0), trim if i % 2 else coat.lerp(canvas, 0.12), Arch.PLAIN, Color(0, 0, 1, 1), Color(1, 0, 1, 1), Color(0.5, 1, 1, 1))
	Arch.flag(st, c + Vector3(0, 2.95, 0), 0.42, coat)
	Arch.tent(st, Vector3(-6.4, 0, -6.6), 0.9, canvas)
	Arch.tent(st, Vector3(-0.4, 0, -8.6), 0.3, canvas.darkened(0.05))
	_mesh(Arch.commit(st), Arch.material(), Settings.quality > 0, _arms)
	# the rack: spears, a halberd, his other shield
	var rk := Figures._st()
	var wood := Color(0.44, 0.31, 0.20)
	var steel := Figures.STEEL
	var o := Vector3(0.95, 0, -3.0)
	for sx in [-0.62, 0.62]:
		Figures.prism(rk, o + Vector3(sx, 0, 0), o + Vector3(sx, 1.12, 0), Vector2(0.045, 0.045), Vector2(0.04, 0.04), 6, wood)
	for y in [0.35, 1.06]:
		Figures.prism(rk, o + Vector3(-0.72, y, 0), o + Vector3(0.72, y, 0), Vector2(0.035, 0.035), Vector2(0.035, 0.035), 6, wood.lightened(0.06))
	for k in 4:
		var x := -0.45 + k * 0.3
		var foot := o + Vector3(x, 0, 0.26)
		var tip := o + Vector3(x + 0.03 * (k - 1), 1.95 + 0.12 * (k % 2), -0.16)
		var up := (tip - foot).normalized()
		Figures.prism(rk, foot, tip, Vector2(0.018, 0.018), Vector2(0.016, 0.016), 6, wood.lightened(0.12))
		Figures.prism(rk, tip, tip + up * 0.10, Vector2(0.020, 0.020), Vector2(0.048, 0.012), 4, steel)
		Figures.prism(rk, tip + up * 0.10, tip + up * 0.36, Vector2(0.048, 0.012), Vector2(0.003, 0.003), 4, steel)
		if k % 2:
			Figures.prism(rk, tip - up * 0.05, tip - up * 0.05 + Vector3(0.17, 0, 0), Vector2(0.045, 0.008), Vector2(0.12, 0.004), 4, steel)
	var board := PackedVector2Array([Vector2(-0.24, 0.31), Vector2(0.24, 0.31), Vector2(0.24, 0.02), Vector2(0.15, -0.19), Vector2(0, -0.35), Vector2(-0.15, -0.19), Vector2(-0.24, 0.02)])
	var lean := Basis(Vector3.RIGHT, -0.22)
	var hub := o + Vector3(0.16, 0.52, 0.40)
	for grow: Array in [[1.0, trim, 0.0], [0.88, coat, 0.006]]:
		for i in range(1, board.size() - 1):
			var tri: Array = [board[0], board[i], board[i + 1]].map(func(q: Vector2): return hub + lean * Vector3(q.x * grow[0], q.y * grow[0], grow[2]))
			Figures._tri(rk, tri[0], tri[1], tri[2], lean.z, lean.z, lean.z, grow[1], Vector2.ZERO)
	HeroFigure.emblem(rk, look, hub + lean * Vector3(0, 0.04, 0.012), Vector3.RIGHT, lean.y, 0.32, 0.36, trim)
	_mesh(rk.commit(), MeshKit.material(Settings.outline, 0.008, 0.0, true), Settings.quality > 0, _arms)

# ---------------------------------------------------------------- the maker of figures

## what of the look a figure shows: the rest changes nothing in it
func _key_of(kind: String) -> String:
	var l := look.duplicate()
	if kind == "foot":
		l["horse"] = 0
		l["bard"] = 0
	elif kind == "steed":
		return "steed|%d.%d.%d.%d.%d" % [l["horse"], l["bard"], l["color"], l["accent"], l["emblem"]]
	return kind + "|" + Aspetto.key(l)

func _store(key: String, arr: Array) -> void:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = m
	_order.append(key)
	while _order.size() > 9:
		_meshes.erase(_order.pop_front())

func _make() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task) or _t < float(_job["until"]):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		HeroFigure.busy = false
		_store(_job["key"], _job["arr"])
	# first who is on show, then who may be called next
	var kinds := ["rider", "foot", "steed"] if view == "cavallo" else ["foot", "rider", "steed"]
	for kind: String in kinds:
		var key := _key_of(kind)
		if _meshes.has(key):
			_order.erase(key)
			_order.append(key)
			continue
		_job = {"key": key, "look": look.duplicate(), "kind": kind, "until": _t + slow}
		HeroFigure.busy = true
		_task = WorkerThreadPool.add_task(CaptainStage._work.bind(_job), kind == kinds[0], "captain")
		return

static func _work(job: Dictionary) -> void:
	job["arr"] = HeroFigure.figure(job["look"], job["kind"])

func _dress() -> void:
	_heraldry()
	for p: Array in [[man, "foot"], [rider, "rider"], [steed, "steed"]]:
		var f: Figure = p[0]
		var key := _key_of(p[1])
		if f.key != key and _meshes.has(key) and not f.still_dressing():
			f.wear(_meshes[key], key)

func _ready_for(kinds: Array) -> bool:
	var figs := {"foot": man, "rider": rider, "steed": steed}
	return kinds.all(func(k: String): return (figs[k] as Figure).key == _key_of(k))

# ---------------------------------------------------------------- what the editor asks

## a view, a way to face; `now` = without the journey (tools)
func see(p_view: String, p_yaw: float) -> void:
	if p_view != view:
		zoom = 1.0
		_queue.clear()
	view = p_view
	turn_to(p_yaw)

func turn_to(y: float) -> void:
	# by the shorter side, however many times he has gone round
	var laps := TAU * roundf((y - yaw) / TAU)
	yaw += laps
	_was_yaw += laps
	_goal = y
	_turns = true
	_spin = 0.0

## a new look, and which choice brought it
func put_on(p_look: Dictionary, choice := "") -> void:
	look = p_look.duplicate()
	_queue.clear()
	_gesture = _rng.randf_range(5.0, 9.0)
	match choice:
		"armour", "cloak":
			# once around, to show it all
			_queue = [[0.25, "around"]]
		"hair", "tint", "hat":
			_queue = [[0.2, "profile"], [1.9, "front"]]
		"color", "accent", "emblem":
			_queue = [[0.1, "shield"], [0.8, "salute"]]
		"horse", "bard":
			_queue = [[0.9, "rear"]]
		"dice":
			_queue = [[0.6, "salute"]]
		"beard", "skin", "eyes", "mark", "f":
			_queue = [[0.1, "front"], [0.5, "nod"]]

## nothing is on its way any more: for tools that take one picture
func settle() -> void:
	for k in 400:
		if _task >= 0:
			while not WorkerThreadPool.is_task_completed(_task):
				OS.delay_msec(5)
		_step(0.05)
		if _task < 0 and scene == "" and mounted == (view == "cavallo") and not _turns and not man.still_dressing() and not rider.still_dressing() and k > 60:
			break

# ---------------------------------------------------------------- every moment

func _process(delta: float) -> void:
	if is_visible_in_tree():
		_step(minf(delta, 0.12))

func _step(dt: float) -> void:
	_t += dt
	_make()
	_dress()
	_think(dt)
	_turn(dt)
	_play(dt)
	_stand(dt)
	for f: Figure in [man, rider, steed]:
		if f.visible:
			f.tick(dt)
	_look(dt)

## the finger's push dies away; by himself he turns with a start and an end
func _turn(dt: float) -> void:
	if _turns:
		var left := _goal - yaw
		yaw += signf(left) * minf(absf(left), dt * clampf(absf(left) * 3.4, 0.35, 4.6))
		if absf(_goal - yaw) < 0.004:
			_turns = false
	elif _touches.is_empty():
		yaw += _spin * dt
		_spin *= exp(-3.2 * dt)
	var speed := absf(yaw - _was_yaw) / maxf(dt, 0.001)
	_was_yaw = yaw
	# who turns moves his feet; the horse too
	if scene == "":
		var steps := speed > (0.55 if mounted else 0.4)
		var f := rider if mounted else man
		if f.deed < 0.0 and f.b.a < 1.0:
			f.go(Color(ID, (0.45 if mounted else 0.30) if steps else 0.0, 0, 0), 0.25)
	turned.emit(yaw)

func _think(dt: float) -> void:
	if not _queue.is_empty() and scene == "" and mounted == (view == "cavallo"):
		_queue[0][0] -= dt
		if _queue[0][0] <= 0.0:
			_do(_queue.pop_front()[1])
	_glance -= dt
	if _glance <= 0.0:
		_glance = _rng.randf_range(1.4, 4.2)
		if _rng.randf() < 0.55:
			_gaze_goal = Vector3.ZERO           # back to who is looking at him
		else:
			_gaze_goal = Vector3(_rng.randf_range(-0.65, 0.65), _rng.randf_range(-0.14, 0.12), _rng.randf_range(-0.07, 0.07))
	if scene == "" and _queue.is_empty() and _touches.is_empty():
		_gesture -= dt
		if _gesture <= 0.0:
			_gesture = _rng.randf_range(6.0, 11.0)
			if view == "volto":
				_do(["nod", "sway"][_rng.randi() % 2])
			elif mounted:
				_do(["rear", "salute", "sway", "blow"][_rng.randi() % 4])
			else:
				_do(["salute", "blow", "guard", "sway"][_rng.randi() % 4])

func _do(what: String) -> void:
	var f := rider if mounted else man
	match what:
		"around":
			turn_to(LookEditor._facing(view))
			yaw -= TAU
			_was_yaw -= TAU
		"profile": turn_to(LookEditor._facing(view) + 1.0)
		"front": turn_to(LookEditor._facing(view))
		"shield": turn_to({"volto": 0.35, "figura": -0.62, "cavallo": -1.0}[view])
		"sway": turn_to(yaw + _rng.randf_range(0.18, 0.36) * (1.0 if yaw < LookEditor._facing(view) else -1.0))
		"nod":
			_gaze_goal = Vector3(0, -0.22, 0.05)
			_glance = 0.45
		"salute":
			f.go(CHEER, 0.35)
			_queue.push_front([1.7, "rest"])
		"guard":
			f.go(Color(ID, 0, 0, GUARD), 0.4)
			_queue.push_front([2.4, "rest"])
		"rest": f.go(REST, 0.4)
		"blow":
			if f.k >= 1.0:
				f.act(_rng.randi() % 3, 1.25)
		"rear":
			if f.k >= 1.0:
				f.act(0, 1.35)

## he mounts, or he comes down
func _play(dt: float) -> void:
	var up := view == "cavallo"
	if scene == "":
		if up == mounted:
			return
		if up and _ready_for(["rider", "steed"]):
			scene = "mount"
		elif not up and _ready_for(["foot", "steed"]) and absf(wrapf(rider.rotation.y - LANE, -PI, PI)) < 0.5:
			scene = "leave"
		elif not up:
			turn_to(LANE - PI - _eye[3])
			return
		else:
			return
		_st = 0.0
		_queue = _queue.filter(func(q: Array): return q[1] != "rest")
		man.go(REST, 0.2)
		if scene == "leave":
			man.position = _saddle + Vector3(0, 0.735, 0)
			man.rotation.y = rider.rotation.y
			steed.rotation.y = rider.rotation.y
			steed.position = _saddle
			steed.visible = true
			steed.fresh()
			man.visible = true
			man.fresh()
			rider.visible = false
			mounted = false
			turn_to(LookEditor._facing(view))
	# whoever changes his mind does not wait for the whole scene
	var before := _st
	_st += dt * (1.7 if up != (scene == "mount") else 1.0)
	if scene == "mount":
		_mount(before)
	else:
		_leave(before)

func _passed(before: float, at: float) -> bool:
	return before < at and _st >= at

const COME := 1.25        # the horse is there
const JUMP := 1.20        # he leaves the ground
const SEAT := 1.68        # he is in the saddle

func _mount(before: float) -> void:
	if before == 0.0:
		steed.visible = true
		steed.fresh(Color(ID, 1.0, 0, 0))
		Sfx.play("whoosh", 0.3)
	# it comes at a trot, slows down and stops beyond him
	var left := pow(clampf(1.0 - _st / COME, 0.0, 1.0), 1.7)
	steed.position = _saddle - _way * 8.5 * left
	steed.rotation.y = LANE
	if _passed(before, COME * 0.72):
		steed.go(Color(ID, 0.5, 0, 0), 0.2)
	if _passed(before, COME):
		steed.go(REST, 0.25)
	# he sees it come, turns, leaps
	_gaze_goal = Vector3(-0.75, 0.05, 0) if _st < 0.75 else Vector3.ZERO
	_glance = 0.8
	var face := PI + yaw + _eye[3]
	var turn := smoothstep(0.55, JUMP + 0.25, _st)
	man.rotation.y = lerp_angle(face, LANE, turn)
	if _passed(before, 0.7):
		man.go(Color(ID, 0.8, 0, 0), 0.2)
	if _passed(before, JUMP):
		man.go(Color(ID, 1.6, 0, 0), 0.2)
		Sfx.play("whoosh", 0.5)
	var u := clampf((_st - JUMP) / (SEAT - JUMP), 0.0, 1.0)
	man.position = Vector3(_saddle.x * u, 0.735 * u + 2.0 * u * (1.0 - u), _saddle.z * u)
	if _passed(before, SEAT):
		mounted = true
		rider.visible = true
		rider.position = _saddle
		rider.rotation.y = LANE
		rider.fresh()
		steed.visible = false
		_puff(_saddle)
	# the one who leapt melts into the one who sits
	var seen := 1.0 - clampf((_st - SEAT) / 0.16, 0.0, 1.0)
	man.all("seen", seen)
	if seen <= 0.0:
		man.visible = false
	if _passed(before, SEAT + 0.22):
		rider.act(0, 1.35)
	if _st > SEAT + 1.2:
		man.all("seen", 1.0)
		man.position = Vector3.ZERO
		man.go(REST, 0.1)
		scene = ""

func _leave(before: float) -> void:
	var u := clampf(_st / 0.5, 0.0, 1.0)
	man.position = Vector3(_saddle.x * (1.0 - u), 0.735 * (1.0 - u) + 1.5 * u * (1.0 - u), _saddle.z * (1.0 - u))
	man.rotation.y = lerp_angle(LANE, PI + yaw + _eye[3], smoothstep(0.1, 0.95, _st))
	man.all("seen", clampf(0.35 + _st / 0.12, 0.0, 1.0))
	if _passed(before, 0.5):
		_puff(Vector3.ZERO)
		man.go(REST, 0.25)
	# the horse goes off by itself
	if _passed(before, 0.55):
		steed.go(Color(ID, 0.5, 0, 0), 0.25)
	if _passed(before, 1.1):
		steed.go(Color(ID, 1.0, 0, 0), 0.25)
	var g := maxf(0.0, _st - 0.6)
	steed.position = _saddle + _way * (0.9 * g + 2.6 * g * g)
	steed.rotation.y = LANE
	if _st > 2.3:
		steed.visible = false
		scene = ""

func _puff(at: Vector3) -> void:
	if Settings.dust():
		_dust.position = at + Vector3(0, 0.1, 0)
		_dust.restart()

## where he stands, which way, where he looks
func _stand(dt := 0.0) -> void:
	var face := PI + yaw + (_eye[3] if not _eye.is_empty() else float(VIEWS[view][3]))
	if scene == "":
		man.position = Vector3.ZERO
		man.rotation.y = face
		rider.position = _saddle
		rider.rotation.y = face
	elif scene == "mount" and _st > SEAT:
		rider.rotation.y = lerp_angle(LANE, face, smoothstep(SEAT, SEAT + 1.2, _st))
	var f := rider if mounted else man
	# his eyes find who looks at him, as far as a neck can turn
	var to := wrapf(PI + (_eye[3] if not _eye.is_empty() else 0.0) - f.rotation.y, -PI, PI)
	var meet := clampf(to * 0.7, -0.62, 0.62) if absf(to) < 1.9 else 0.0
	var g := _gaze_goal
	g.x = clampf(meet + g.x, -0.8, 0.8)
	_gaze = _gaze.lerp(g, 1.0 - exp(-4.5 * dt))
	for q: Figure in [man, rider]:
		q.all("gaze", _gaze)
	if _blob:
		_blob.position = Vector3(f.position.x, 0.02, f.position.z)
		_blob.rotation.y = f.rotation.y
		_blob.scale = Vector3(1.3, 1, 2.9) if mounted else Vector3(1.1, 1, 1.1)

# ---------------------------------------------------------------- the eye

## [x, y, z of the middle, side, height above, metres shown, lens, hour]
func _aim() -> Array[float]:
	var v: Array = VIEWS[view]
	var mid := Vector3(0, v[0], 0)
	var high: float = v[1]
	if view == "cavallo":
		mid += _saddle + _way * 0.28
		if not mounted:
			mid = mid.lerp(Vector3(0, 1.2, 0), 0.4)
	else:
		mid += _saddle + Vector3(0, 0.735, 0) if mounted else man.position
		if view == "volto":
			# the head stands a little forward of the feet
			mid -= Basis(Vector3.UP, PI + yaw + float(v[3])).z * 0.07
		else:
			mid += Vector3(-0.12, 0, 0)
			# coming closer the eye climbs from the belt to the face
			mid.y += 0.36 * clampf((1.0 - zoom) / 0.45, 0.0, 1.0)
		if mounted or (scene != "" and _st < 0.45):
			# still coming down from the saddle: wait for him from farther off
			high = maxf(high, 2.4)
	return [mid.x, mid.y, mid.z, v[3], v[4], high * zoom, v[2], v[5]]

func _look(dt: float) -> void:
	var goal := _aim()
	for i in _eye.size():
		# a spring that never overshoots: soft at both ends
		var w := 4.6 if i < 7 else 3.4
		var e := _eye[i] - goal[i]
		var tmp := (_vel[i] + w * e) * dt
		var x := exp(-w * dt)
		_vel[i] = (_vel[i] - w * tmp) * x
		_eye[i] = goal[i] + (e + tmp) * x
	var side := _eye[3] + 0.018 * sin(_t * 0.43)
	var up := _eye[4] + 0.006 * sin(_t * 0.61)
	var dist := _eye[5] * 0.5 / tan(deg_to_rad(_eye[6] * 0.5))
	# a narrow window steps back, so that nothing is cut at the sides
	if size.y > 0.0 and view != "volto":
		dist *= maxf(1.0, 0.84 / (size.x / size.y))
	var mid := Vector3(_eye[0], _eye[1], _eye[2])
	cam.fov = _eye[6]
	cam.position = mid + Vector3(sin(side) * cos(up), sin(up), cos(side) * cos(up)) * dist
	cam.look_at(mid, Vector3.UP)
	if absf(_eye[7] - _hour) > 0.002 or dt == 0.0:
		_hour = _eye[7]
		Look.apply(_hour, "Sereno", false, _sun, _env.environment)
	# close to the face the camp behind melts into the evening air
	var near := smoothstep(2.4, 1.0, _eye[5])
	RenderingServer.global_shader_parameter_set("fog_par", Vector4(dist + lerpf(14.0, 1.2, near), lerpf(0.006, 0.050, near), lerpf(0.75, 0.62, near), 0.012))
	# the lower the sun, the more the fire counts
	var dusk := smoothstep(16.0, 20.0, _hour)
	var flick := 0.88 + 0.10 * sin(_t * 9.0) * sin(_t * 5.3) + 0.06 * sin(_t * 17.0)
	_fire_glow.set_shader_parameter("strength", lerpf(0.25, 1.35, dusk) * flick)
	for f: Figure in [man, rider, steed]:
		f.all("fire", lerpf(0.10, 1.25, dusk) * flick)
		f.all("fire_at", FIRE + Vector3(0.03 * sin(_t * 7.0), 0.85, 0.35))

# ---------------------------------------------------------------- the fingers

func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_touches[e.index] = e.position
			_spin = 0.0
			_turns = false
			_queue = _queue.filter(func(q: Array): return q[1] == "rest")
		else:
			_touches.erase(e.index)
		_pinch = _spread()
		accept_event()
	elif e is InputEventScreenDrag and _touches.has(e.index):
		_touches[e.index] = e.position
		if _touches.size() == 1:
			var by: float = e.relative.x * 0.012
			yaw += by
			_spin = lerpf(_spin, clampf(e.velocity.x * 0.012, -7.0, 7.0), 0.5)
		elif _touches.size() == 2:
			var d := _spread()
			if _pinch > 10.0 and d > 10.0:
				zoom_by(_pinch / d)
			_pinch = d
			_spin = 0.0
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_by(0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.9)
		accept_event()
	elif e is InputEventMagnifyGesture:
		zoom_by(1.0 / maxf(0.2, e.factor))
		accept_event()

func zoom_by(k: float) -> void:
	zoom = clampf(zoom * k, ZOOM.x, ZOOM.y)

func _spread() -> float:
	if _touches.size() < 2:
		return 0.0
	var p := _touches.values()
	return (p[0] as Vector2).distance_to(p[1])
