class_name Rays
extends Node
## The sun seen in the air: shafts of light standing over the field where the clouds open, and rays across the
## picture when one looks toward the sun. Both are cheap by design: a couple of dozen leaves of light, and a veil whose
## march is done on the nine hundred corners of a mesh. `Look.finish` hangs one on every 3D view.

const GRID := Vector2i(40, 23)
var svc: SubViewportContainer
var vp: SubViewport
var veil: MeshInstance2D
var shafts: MultiMeshInstance3D
var _veil_m: ShaderMaterial
var _shaft_m: ShaderMaterial
var _seen := 0.0                # eased, so that nothing blinks when the view turns

static func hang(on: SubViewportContainer, view: SubViewport) -> void:
	if not Settings.rays or Settings.pixel_art or on == null or view == null or float(on.get_meta("rays_cell", 1.0)) <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var r := Rays.new()
	r.name = "Rays"
	r.svc = on
	r.vp = view
	on.add_child.call_deferred(r)

func _ready() -> void:
	_veil_m = ShaderMaterial.new()
	_veil_m.shader = load("res://shaders/rays.gdshader")
	veil = MeshInstance2D.new()
	veil.mesh = _net()
	veil.material = _veil_m
	veil.visible = false
	add_child(veil)
	_shaft_m = ShaderMaterial.new()
	_shaft_m.shader = load("res://shaders/shaft.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.flip_faces = false
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	var reach: int = [1, 2, 3][clampi(Settings.quality, 0, 2)]
	mm.instance_count = (reach * 2 + 1) * (reach * 2 + 1)
	var k := 0
	for y in range(-reach, reach + 1):
		for x in range(-reach, reach + 1):
			mm.set_instance_transform(k, Transform3D.IDENTITY)
			mm.set_instance_custom_data(k, Color(x, y, 0, 0))
			k += 1
	_shaft_m.set_shader_parameter("share", [0.4, 0.5, 0.75][clampi(Settings.quality, 0, 2)])
	shafts = MultiMeshInstance3D.new()
	shafts.multimesh = mm
	shafts.material_override = _shaft_m
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shafts.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	shafts.sorting_offset = 50.0
	vp.add_child(shafts)

func _net() -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for y in GRID.y:
		for x in GRID.x:
			var p := Vector2(float(x) / (GRID.x - 1), float(y) / (GRID.y - 1))
			v.append(p)
			uv.append(p)
			if x < GRID.x - 1 and y < GRID.y - 1:
				var i := y * GRID.x + x
				ix.append_array([i, i + 1, i + GRID.x, i + 1, i + GRID.x + 1, i + GRID.x])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _process(delta: float) -> void:
	var cam := vp.get_camera_3d() if is_instance_valid(vp) else null
	if cam == null or not svc.is_visible_in_tree():
		veil.visible = false
		return
	var sun := Look.sun_to
	var force := Look.rays_force
	var fwd := -cam.global_basis.z
	# --- the shafts
	var eye := cam.global_position
	var deep := clampf((eye.y - _floor()) / maxf(-fwd.y, 0.12), 4.0, 900.0)
	var size := _size(deep)
	shafts.visible = force > 0.02 and size > 0.0 and cam.projection == Camera3D.PROJECTION_PERSPECTIVE
	if shafts.visible:
		var aim := eye + fwd * minf(deep, size * 3.0)
		_shaft_m.set_shader_parameter("focus", Vector3(aim.x, _floor(), aim.z))
		_shaft_m.set_shader_parameter("cell", size)
		_shaft_m.set_shader_parameter("thick", Vector2(size * 0.11, size * 0.27))
		_shaft_m.set_shader_parameter("tall", size * 1.8)
		_shaft_m.set_shader_parameter("tint", Look.rays_tint)
		_shaft_m.set_shader_parameter("power", force * 0.44 * _near(deep))
	# --- the veil: only when the sun is before the eye, or little out of the picture
	var ahead := fwd.dot(sun)
	var want := 0.0
	if ahead > 0.05:
		var at := cam.unproject_position(eye + sun * 1000.0) / Vector2(vp.size)
		var out := maxf(maxf(-at.x, at.x - 1.0), maxf(-at.y, at.y - 1.0))
		want = force * (1.0 - smoothstep(0.25, 1.5, out))
		_veil_m.set_shader_parameter("sun_uv", at.clamp(Vector2(-3, -3), Vector2(4, 4)))
	_seen = move_toward(_seen, want, delta * 1.5)
	veil.visible = _seen > 0.01
	if veil.visible:
		veil.scale = svc.size
		if _veil_m.get_shader_parameter("shot") == null:
			_veil_m.set_shader_parameter("shot", vp.get_texture())
		_veil_m.set_shader_parameter("aspect", svc.size.x / maxf(svc.size.y, 1.0))
		_veil_m.set_shader_parameter("tint", Look.rays_tint)
		_veil_m.set_shader_parameter("sky_luma", Look.sky_luma)
		_veil_m.set_shader_parameter("power", _seen * 1.1)

## how wide the net of the shafts is, for what is seen from here: metres in a battle, leagues on the map
func _size(deep: float) -> float:
	var s: float = svc.get_meta("rays_cell", 24.0)
	return s * maxf(1.0, pow(2.0, floorf(log(maxf(deep / (s * 3.0), 1.0)) / log(2.0))))

## they thin out as the net is about to change its measure
func _near(deep: float) -> float:
	var s: float = svc.get_meta("rays_cell", 24.0)
	var f := log(maxf(deep / (s * 3.0), 0.01)) / log(2.0)
	if f <= 0.0:
		return 1.0
	f = f - floorf(f)
	return smoothstep(0.0, 0.15, f) * (1.0 - smoothstep(0.85, 1.0, f))

func _floor() -> float:
	return svc.get_meta("rays_floor", 0.0)
