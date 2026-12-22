extends Control
## Battle screen: the 3D field, general's camera, platoon cards, orders, and the captain in person.
## Gestures: tap a platoon = select; tap ground = move; drag with a selection = draw the battle line
## (length = width of the front, facing = forward); tap an enemy = attack; one finger with nothing
## selected = pan; two fingers = pan, pinch to zoom, twist to rotate.

var sim: BattleSim
var cfg: Dictionary
var view: BattleView
var svc: SubViewportContainer
var svp: SubViewport
var cam: Camera3D
var acc := 0.0
var speed := 1.0
var paused := false

# camera rig
var pivot := Vector3(120, 0, 200)
var yaw := 0.0
var dist := 70.0
var intro := 1.0           # < 1 while the camera sweeps in at the start (a touch hurries it)
var intro_speed := 0.3
const DIST_MIN := 14.0
const DIST_MAX := 240.0

# input
var touches := {}
var drag_start := Vector2.ZERO
var drag_world := Vector2.ZERO
var dragging := false
var drag_mode := ""          # pan | line | move
var press_time := 0
var pinch0 := 0.0
var twist0 := 0.0
var sel: Array = []          # selected regiment ids (side 0)
var run_mode := false

# hud
var hud: Control
var cards_box: HBoxContainer
var cards: Array = []
var top_time: Label
var top_msg: Label
var balance: Control
var start_btn: Button
var cap_btn: Control             # the captain: the last card of the row, or, in the saddle, the way back
var cap_card: Control
var cap_back: Control
var joy: Control
var joy_center := Vector2.ZERO
var joy_vec := Vector2.ZERO
var joy_touch := -1
var direct_box: Control
var end_panel: Control
var speed_btn: Button
var pause_btn: Button
var toast: Label
var toast_t := 0.0
var clash_t := 0.0
var tags: Control
var tag_pos := {}        # reg id -> screen position of its tag
var cmd_bar: CommandBar
var pad: CaptainPad
var foe_box: Control
var foe_extra: Array = []
var foe_desc: Label
var said := {}           # event kind -> tick of the last notice, so sieges do not flood the screen
const SPEEDS := [0.5, 1.0, 2.0, 4.0]
var undo_stack: Array = []      # [{reg id: its orders}] of the last things you ordered
var groups := {}                # 1..9 -> reg ids (saved with Ctrl+number, or a long press on a chip)
var swap_mode := false          # deployment: tap two platoons to swap their places
var last_pick := -9             # double tap on a platoon = all of its type
var last_pick_t := 0
var box_on := false             # the selection box of the mouse
var box_a := Vector2.ZERO
var box_b := Vector2.ZERO
var rc_down := false            # right button (mouse): a click orders, a drag draws the line
var rc_start := Vector2.ZERO
var rc_drag := false
var hover_id := -1
var hover_t := 0.0
var held_tag := -1              # touch: a banner held down shows its card
var info: RegInfo
var quick: QuickBar
var deploy_panel: DeployPanel
var undo_btn: Button
var menu: Control               # overview, how to play, leave
var foe_open := false
var slow_t := 0.0               # real seconds of slow time left after an order was started
var flying := false             # the camera is gliding to goal_pivot / goal_dist
var goal_pivot := Vector3.ZERO
var goal_dist := 105.0
var ov_on := false
var ov_back := {}
var help_card: Control
var long_ready := false         # touch: the press has lasted long enough to draw a line
var carrying := false           # a card pulled out of the strip, onto the field
var cards_scroll: ScrollContainer
var tray: PanelContainer         # the cards, at the bottom: who
var moment: MomentBanner
var hurt := {}                  # reg id -> [men a moment ago, real time of the last loss]: the banner flashes
var drama_t := 0.0              # real seconds of slow motion left after a great moment
var moment_cd := 0.0

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Settings.crumb("battaglia: apertura, renderer %s, gpu %s, qualità %d, figure max %d" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), Settings.quality, Settings.max_per_side])
	cfg = Game.pending_battle
	sim = BattleSim.new()
	sim.setup(cfg)
	Settings.crumb("simulazione pronta: %d figure, meteo %s, assedio %s" % [sim.n, sim.weather, str(sim.siege)])
	sim.event.connect(_on_event)
	_build_world()
	Settings.crumb("mondo 3D costruito")
	_build_hud()
	Settings.crumb("interfaccia costruita")
	RenderingServer.frame_post_draw.connect(_frame_drawn)
	RenderingServer.frame_pre_draw.connect(_frame_start)
	# deploying, there must be room around them to choose from; the battle then begins closer
	dist = _home_dist(1.5, 86.0)
	pivot = _home()
	yaw = 0.0
	ov_back = {"p": pivot, "d": dist}
	if sim.siege and sim.def_side == 0:
		# from inside the town, looking out over our own walls
		pivot = Vector3(sim.W * 0.5, 0, sim.wall_y + 10.0)
		dist = 92.0
	# tools that take pictures start straight at the general's view
	if OS.get_cmdline_user_args().is_empty():
		intro = 0.0
	_cam_update()
	if not Settings.lean_battle:
		Sfx.music("battle")
		_toast(L.t("In guardia!"))
	if cfg.get("lesson", false):
		Lessons.battle(self)
	elif cfg.get("first", false):
		Lessons.first(self)

## where the view opens: your men in the free part of the screen, between the top bar, the orders on the
## left and the cards. As near as the size of the army allows: a company of thirty is seen in the face,
## a host fills the same frame from higher up (from 185 metres thirty men were thirty dots)
const HOME_DIST := 185.0
const NEAR_DIST := 44.0

## the ground your platoons stand on
func _host() -> Rect2:
	var box := Rect2()
	var first := true
	for r in sim.regs:
		if r.side != 0 or r.ally or r.alive <= 0:
			continue
		var half := maxf(r.front_width() * 0.5, 1.5)
		var one := Rect2(r.pos - Vector2(half, 1.0), Vector2(half * 2.0, r.depth() + 2.0))
		box = one if first else box.merge(one)
		first = false
	return box if not first else sim.deploy_zone(0)

## `wide`: how much ground around them is wanted too
func _home_dist(wide_by := 1.0, near := NEAR_DIST) -> float:
	var box := _host()
	var aspect := 1.78
	if is_inside_tree():
		var s := get_viewport_rect().size
		aspect = s.x / maxf(1.0, s.y)
	# the orders and the margins take almost half of the width; the depth is seen foreshortened
	var wide := box.size.x / (2.0 * tan(deg_to_rad(20.0)) * aspect * 0.52)
	var deep := box.size.y * 0.6 / (2.0 * tan(deg_to_rad(20.0)) * 0.42)
	return clampf((maxf(wide, deep) + 8.0) * wide_by, near, HOME_DIST)

func _home() -> Vector3:
	var box := _host()
	var d := dist
	# a little to the left and towards us: the orders cover the left side, the cards the bottom
	return Vector3(box.get_center().x - d * 0.09, 0, box.get_center().y + d * 0.05)

func _exit_tree() -> void:
	Sfx.music("")
	if RenderingServer.frame_post_draw.is_connected(_frame_drawn):
		RenderingServer.frame_post_draw.disconnect(_frame_drawn)
	if RenderingServer.frame_pre_draw.is_connected(_frame_start):
		RenderingServer.frame_pre_draw.disconnect(_frame_start)

# ---------------------------------------------------------------- world
func _build_world() -> void:
	svc = SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.stretch_shrink = PixelArt.shrink()
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	PixelArt.apply(svc)
	svp = SubViewport.new()
	Look.finish(svc, svp)
	svp.handle_input_locally = false
	svc.add_child(svp)
	view = BattleView.new()
	view.hour = float(cfg.get("hour", -1.0))
	view.hero_look = cfg.get("hero_look", {})
	svp.add_child(view)
	view.build(sim)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.far = 1500.0
	svp.add_child(cam)
	cam.current = true

func _cam_update() -> void:
	if sim.direct and sim.captain_reg[0] >= 0 and not sim.captain_dead[0]:
		var c: Regiment = sim.regs[sim.captain_reg[0]]
		var i := c.members[0]
		var p := view.world(lerpf(view.px[i], sim.sx[i], acc / BattleSim.DT), lerpf(view.py[i], sim.sy[i], acc / BattleSim.DT))
		pivot = pivot.lerp(p, 0.25)
		var hd := Vector2(sim.sfx[i], sim.sfy[i])
		if joy_vec.length() > 0.2:
			var want := atan2(hd.x, hd.y)
			yaw = lerp_angle(yaw, want, 0.04)
		dist = lerpf(dist, 26.0, 0.1)
	pivot.x = clampf(pivot.x, -20, sim.W + 20)
	pivot.z = clampf(pivot.z, -20, sim.H + 20)
	pivot.y = sim.terrain.height(clampf(pivot.x, 0, sim.W), clampf(pivot.z, 0, sim.H))
	# close in, the eye comes down among the men and the sky opens; far out, it looks down like a general
	# the opening: from among the men, with the hills behind, up to the general's view
	var e := smoothstep(0.0, 1.0, intro)
	var d := lerpf(24.0, dist, e)
	var turn := yaw + (1.0 - e) * 0.8
	var k := clampf((d - DIST_MIN) / (DIST_MAX - DIST_MIN), 0.0, 1.0)
	var pitch := deg_to_rad(lerpf(11.0, 56.0, pow(k, 0.66)))
	var off := Vector3(sin(turn) * cos(pitch), sin(pitch), cos(turn) * cos(pitch)) * d
	cam.position = pivot + off + Vector3(0, 2.0, 0)
	var gh := sim.terrain.height(clampf(cam.position.x, 0, sim.W), clampf(cam.position.z, 0, sim.H))
	if cam.position.y < gh + 3.0:
		cam.position.y = gh + 3.0
	var aim := pivot + Vector3(0, 1.5 + 2.6 * (1.0 - smoothstep(0.0, 0.3, k)), 0)
	cam.look_at(aim, Vector3.UP)
	# stones landing and walls coming down are felt
	var jolt := view.shake * view.shake * 0.5
	var t := Time.get_ticks_msec() * 0.001
	cam.h_offset = sin(t * 61.0) * jolt
	cam.v_offset = cos(t * 47.0) * jolt
	view.eye = cam.position
	view.follow(pivot, d, turn)
	PixelArt.snap(cam, svc, cam.position.distance_to(aim))

# ---------------------------------------------------------------- loop
var trace_t := 0.0
var frames_drawn := 0

func _frame_start() -> void:
	Settings.stage("il telefono sta disegnando")

func _frame_drawn() -> void:
	frames_drawn += 1
	Settings.stage("fotogramma disegnato (%d)" % frames_drawn)
	if frames_drawn <= 3 or frames_drawn == 30 or frames_drawn == 120:
		Settings.crumb("fotogramma %d disegnato" % frames_drawn)

## a line a second in user://battle_trace.txt (opened and closed each time, so it survives a hard crash)
func _trace(delta: float) -> void:
	if not Settings.stage_on:
		return
	trace_t -= delta
	if trace_t > 0.0:
		return
	trace_t = 1.0
	var down := 0
	var fight := 0
	for i in sim.n:
		if sim.sst[i] == 1:
			down += 1
		elif sim.sst[i] == 0 and sim.tick - sim.satk[i] < 10:
			fight += 1
	var line := "t=%.1f %s fps=%d mem=%dMB caduti=%d mischia=%d frecce=%d polvere=%d vista=%d%s%s\n" % [sim.tick * BattleSim.DT, sim.phase, Engine.get_frames_per_second(),
		OS.get_static_memory_usage() / 1048576, down, fight, view.arrows_used, view.fx_used, int(dist), " capitano" if sim.direct else "", " essenziale" if Settings.lean_battle else ""]
	var f := FileAccess.open("user://battle_trace.txt", FileAccess.READ_WRITE if FileAccess.file_exists("user://battle_trace.txt") else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string(line)
		f.close()

func _input(e: InputEvent) -> void:
	if intro < 1.0 and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		intro_speed = 2.5
	if e is InputEventKey and not (e as InputEventKey).echo and end_panel == null:
		_key(e as InputEventKey)

## the keyboard: the same on a computer and on a phone with keys
func _key(ev: InputEventKey) -> void:
	if not ev.pressed:
		return
	var k := int(ev.physical_keycode)
	var ctrl := ev.ctrl_pressed or ev.meta_pressed
	if k == KEY_SPACE:
		_toggle_pause()
	elif k == KEY_ESCAPE:
		if help_card != null:
			_toggle_help()
		elif menu.visible:
			menu.visible = false
		elif quick.visible and quick.cat != "":
			quick.open(quick.cat)
		elif not sel.is_empty():
			sel.clear()
		else:
			_ask_quit()
	elif k == KEY_TAB:
		_toggle_overview()
	elif k == KEY_Z and ctrl or k == KEY_BACKSPACE:
		_undo()
	elif k == KEY_A and ctrl:
		sel = _mine()
	elif k >= KEY_1 and k <= KEY_9:
		var g := k - KEY_0
		if ctrl:
			groups[g] = sel.duplicate()
			_toast(L.t("Gruppo %d salvato") % g)
		elif groups.has(g):
			_call_group(g)
	elif k == KEY_EQUAL or k == KEY_PLUS or k == KEY_KP_ADD:
		_step_speed(1)
	elif k == KEY_MINUS or k == KEY_KP_SUBTRACT:
		_step_speed(-1)
	elif k == KEY_ENTER or k == KEY_KP_ENTER:
		if sim.phase == "deploy":
			_start()
	elif k == KEY_Q:
		yaw += 0.2
	elif k == KEY_E:
		yaw -= 0.2
	elif k == KEY_F1 or (k == KEY_SLASH and ev.shift_pressed):
		_toggle_help()
	elif k == KEY_T and not ctrl:
		_next_hour()
	elif k == KEY_P and not ctrl:
		PixelArt.toggle_paint(svc)
		_toast(L.t("Finitura dipinta: sì") if Settings.paint else L.t("Finitura dipinta: no"))
	elif sim.phase == "deploy" and not sel.is_empty():
		match k:
			KEY_COMMA: _d_turn(-1)
			KEY_PERIOD: _d_turn(1)
			KEY_F: quick.open("forms")
	elif sim.phase == "battle" and not sim.direct and not sel.is_empty():
		match k:
			KEY_R:
				_o_run()
			KEY_O:
				_toggle_fan()
			KEY_C:
				_o_charge()
				slow_orders_now()
			KEY_H:
				_o_hold()
			KEY_V:
				_o_step(22.0)
			KEY_B:
				_o_step(-18.0)
			KEY_X:
				_o_retreat()
			KEY_F:
				quick.open("forms")

## T: the four painted hours of the day, in turn
const HOURS := [[13.0, "Mezzogiorno"], [16.5, "Pomeriggio"], [18.4, "Ora d'oro"], [19.7, "Tramonto"]]
var _hour_i := -1

func _next_hour() -> void:
	_hour_i = (_hour_i + 1) % HOURS.size()
	view.set_hour(float(HOURS[_hour_i][0]))
	_toast(L.t(str(HOURS[_hour_i][1])))

## held keys move the view (WASD, arrows)
func _keys_pan(delta: float) -> void:
	if end_panel != null or sim.direct:
		return
	var v := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		v.y += 1.0
	if v == Vector2.ZERO or Input.is_key_pressed(KEY_CTRL):
		return
	_by_hand()
	ov_on = false
	hands_t = 0.0
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	pivot += (rt * v.x - fwd * v.y) * delta * dist * 0.9

func _process(delta: float) -> void:
	Settings.stage("inizio del fotogramma")
	_trace(delta)
	if sim.phase == "battle" and not paused:
		acc += delta * speed * Settings.battle_speed * (0.25 if slow_t > 0.0 else 1.0) * (0.3 if drama_t > 0.0 else 1.0)
		var steps := 0
		while acc >= BattleSim.DT and steps < 4:
			view.snapshot()
			if sim.direct:
				sim.direct_dir = _joy_field()
			Settings.stage("simulazione, turno %d" % sim.tick)
			sim.step(1)
			acc -= BattleSim.DT
			steps += 1
			Settings.stage("suoni della mischia")
			_battle_sounds()
		if steps == 4:
			acc = 0.0
	slow_t = maxf(0.0, slow_t - delta)
	drama_t = maxf(0.0, drama_t - delta)
	moment_cd = maxf(0.0, moment_cd - delta)
	_keys_pan(delta)
	_peek(delta)
	_edge_pan(delta)
	_follow_men(delta)
	if ended and end_panel == null:
		yaw += delta * 0.16
	if flying:
		var k := 1.0 - exp(-delta * 5.0)
		pivot = pivot.lerp(goal_pivot, k)
		dist = lerpf(dist, goal_dist, k)
		# (the height is the ground's business: compared too, a flight over a hill never ended)
		if Vector2(pivot.x - goal_pivot.x, pivot.z - goal_pivot.z).length() < 0.6 and absf(dist - goal_dist) < 0.8:
			flying = false
	_hover(delta)
	view.selected = {}
	for id in sel:
		view.selected[id] = true
	Settings.stage("figure 3D")
	view.update(clampf(acc / BattleSim.DT, 0.0, 1.0))
	Settings.stage("camera")
	intro = minf(1.0, intro + delta * intro_speed)
	_cam_update()
	Settings.stage("interfaccia")
	_hud_update(delta)
	Settings.stage("fine del codice, ora disegna il telefono")

func _joy_field() -> Vector2:
	if joy_vec.length() < 0.15:
		return Vector2.ZERO
	# joystick is relative to the camera
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var rt := Vector2(cos(yaw), -sin(yaw))
	return (rt * joy_vec.x - fwd * joy_vec.y).limit_length(1.0)

func _battle_sounds() -> void:
	clash_t -= BattleSim.DT
	if clash_t > 0.0:
		return
	var near := 0
	var p := Vector2(pivot.x, pivot.z)
	for i in range(0, sim.n, 3):
		if sim.sst[i] == 0 and sim.satk[i] == sim.tick and sim.regs[sim.sreg[i]].kind() != "archer":
			if absf(sim.sx[i] - p.x) < dist and absf(sim.sy[i] - p.y) < dist:
				near += 1
	if near > 0:
		Sfx.play("clash", clampf(near / 6.0, 0.25, 1.0) * clampf(60.0 / dist, 0.3, 1.0))
		clash_t = 0.12

var first_events := {}
var first_rout := [false, false]
var clashed := false
var moment_last := {}            # kind -> real time of its last ribbon

## a great moment: the ribbon in the middle, and (if it is a big one) a second of slow motion
func _moment(kind: String, title: String, line: String, tint: Color, glyph := "", slow := false, every := 4.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if not slow and (moment_cd > 0.0 or now - float(moment_last.get(kind, -99.0)) < every):
		return
	moment_last[kind] = now
	moment_cd = 2.2
	if moment == null or Settings.lean_battle:
		_toast(title + "  " + line)
		return
	moment.show_moment(title, line, tint, glyph)
	if slow and Settings.drama and not paused:
		drama_t = 1.2

## the eye goes in among the men for a moment, then back where it was; never while a finger is on the
## field, never if the player has just moved the view himself
var peek_t := 0.0               # real seconds before the eye goes back
var peek_back := {}
var peek_auto := false
var hands_t := 9.0              # real seconds since the player last touched the field

func _look_at_fight(at: Vector2, secs: float) -> void:
	if not Settings.drama or Settings.lean_battle or sim.direct or paused or hands_t < 2.0 or not touches.is_empty() or peek_t > 0.0 or ov_on:
		return
	if sim.siege or Game.tool_mode:
		return
	var close := clampf(dist * 0.55, 24.0, 44.0)
	if dist < close * 1.25:
		return
	peek_back = {"p": pivot, "d": dist}
	peek_auto = auto_eye
	peek_t = secs
	_fly_to(Vector3(at.x, 0, at.y + 2.0), close)

## Until you move the view yourself, the eye goes with your men and closes in on those who fight: you give
## an order and you see what comes of it. Choosing All when they are out of sight gives the view back to it.
var auto_eye := false

func _by_hand() -> void:
	flying = false
	auto_eye = false

func _follow_men(delta: float) -> void:
	if not auto_eye or sim.phase != "battle" or sim.direct or flying or peek_t > 0.0 or ov_on or ended or not touches.is_empty() or hands_t < 0.8:
		return
	var c := Vector2.ZERO
	var w := 0.0
	var busy := false
	var those: Array = []
	for id in _mine():
		var r: Regiment = sim.regs[id]
		if not r.is_active() or r.captain or r.mstate == Regiment.M.ROUTING:
			continue
		var k := float(r.alive) * (4.0 if r.engaged else 1.0)
		busy = busy or r.engaged
		c += view.centroid(r) * k
		w += k
		those.append(r)
	if w <= 0.0:
		return
	c /= w
	var far := 0.0
	for r in those:
		if r.engaged or not busy:
			far = maxf(far, view.centroid(r).distance_to(c) + r.front_width() * 0.5)
	var want := clampf(far * 1.7 + (26.0 if busy else 34.0), 34.0, 125.0)
	var to := Vector3(c.x - dist * 0.05, 0, c.y - dist * (0.02 if busy else 0.1))
	var step := (to - Vector3(pivot.x, 0, pivot.z)) * (1.0 - exp(-delta * 1.1))
	pivot += step.limit_length(10.0 * maxf(1.0, speed) * delta)
	dist = move_toward(dist, want, delta * 7.0)

func _peek(delta: float) -> void:
	hands_t += delta
	if not touches.is_empty():
		hands_t = 0.0
	if peek_t <= 0.0:
		return
	if hands_t < 0.1:
		peek_t = 0.0            # he took the view back: it is his
		return
	peek_t -= delta
	if peek_t <= 0.0 and end_panel == null and not ended and not peek_auto:
		_fly_to(peek_back["p"], peek_back["d"])

## the field is decided: a last look at those who hold it, then the reckoning. A tap goes straight there
var ended := false

func _finale() -> void:
	ended = true
	var won := sim.winner == 0
	Sfx.play("cheer" if won else "drum", 1.0)
	if Settings.lean_battle or Game.tool_mode:
		_show_end()
		return
	if sim.direct:
		_set_direct(false)
	sel.clear()
	var best: Regiment = null
	for r in sim.regs:
		if r.side == sim.winner and r.is_active() and not r.captain and r.machine == "" and (best == null or r.alive > best.alive):
			best = r
	for w in [tray, quick, minimap, foe_box, start_btn]:
		if w:
			var tw: Tween = (w as Control).create_tween()
			tw.tween_property(w, "modulate:a", 0.0, 0.3)
	drama_t = 0.0
	peek_t = 0.0
	if best:
		var c := view.centroid(best)
		_fly_to(Vector3(c.x, 0, c.y), 21.0)
	var skip := Control.new()
	skip.set_anchors_preset(Control.PRESET_FULL_RECT)
	skip.gui_input.connect(func(e: InputEvent):
		if e is InputEventScreenTouch and e.pressed or e is InputEventMouseButton and e.pressed:
			_show_end()
			skip.queue_free())
	add_child(skip)
	if moment:
		moment.show_moment(L.t("Vittoria!") if won else L.t("Sconfitta"), L.t("Il campo è vostro") if won else L.t("Il campo è del nemico"), UI.BRASS if won else UI.RED.lightened(0.2), "flag" if won else "skull")
	get_tree().create_timer(3.4 if won else 2.4).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			_show_end()
			if is_instance_valid(skip):
				skip.queue_free())

## a notice at most once every few seconds for the same kind of thing
func _say(kind: String, text: String, every := 60) -> void:
	if sim.tick - int(said.get(kind, -1000)) >= every:
		said[kind] = sim.tick
		_toast(text)

func _on_event(kind: String, d: Dictionary) -> void:
	if not first_events.has(kind):
		first_events[kind] = true
		Settings.crumb("primo evento: " + kind)
	var ours := sim.siege and sim.def_side == 0   # the walls are ours
	match kind:
		"volley":
			if sim.regs[d["reg"]].pos.distance_to(Vector2(pivot.x, pivot.z)) < dist * 1.5:
				Sfx.play("volley", 0.6)
		"charge":
			var who: Regiment = sim.regs[d["reg"]]
			var on: Regiment = sim.regs[int(d.get("on", d["reg"]))]
			var hard: bool = d.get("shock", false)
			view.shock(who, on, hard)
			Sfx.play("charge", 1.0 if hard else 0.6)
			if hard and who.kind() == "cav":
				_look_at_fight(who.pos.lerp(on.pos, 0.6), 1.5)
			if who.side == 0:
				Sfx.play("horn", 0.7)
				_moment("charge", L.t("Carica!"), L.unit_name(sim.regs[d["reg"]].type), UI.BRASS, "charge", false, 6.0)
		"flank":
			var r: Regiment = sim.regs[d["reg"]]
			if r.side == 1:
				_moment("flank1", L.t("Alle spalle!") if d["rear"] else L.t("Di fianco!"), L.t("%s presi sul fianco scoperto") % L.unit_name(r.type), UI.GREEN.lightened(0.2), "charge", false, 7.0)
			else:
				_moment("flank0", L.t("Ci aggirano!"), L.t("%s attaccati sul fianco: aiutali o girali") % L.unit_name(r.type), UI.RED.lightened(0.2), "shield", false, 7.0)
		"objective":
			var who := int(d["side"])
			if who == 0:
				_moment("hill", L.t("Il colle è nostro!"), L.t("Gli uomini prendono coraggio, il nemico lo perde"), UI.GREEN.lightened(0.2), "flag", true)
				Sfx.play("horn", 1.0)
			elif who == 1:
				_moment("hill", L.t("Hanno preso il colle!"), L.t("Riprendetelo, o il morale crollerà"), UI.RED.lightened(0.2), "flag", true)
				Sfx.play("drum", 0.9)
			else:
				_toast(L.t("Il colle è di nuovo conteso"))
		"rout":
			var r: Regiment = sim.regs[d["reg"]]
			if r.side == 1:
				_moment("rout1", L.t("Fuggono!"), L.t("In rotta: ") + L.unit_name(r.type) + L.t(" (nemici)"), UI.GREEN.lightened(0.2), "flag", not first_rout[1])
			else:
				_moment("rout0", L.t("Cedono!"), L.t("In rotta: ") + L.unit_name(r.type), UI.RED.lightened(0.2), "flag", not first_rout[0])
			first_rout[r.side] = true
		"rally":
			_toast(L.t("Si riorganizzano: ") + L.unit_name(sim.regs[d["reg"]].type))
		"ability":
			if d["side"] == 1:
				var r: Regiment = sim.regs[d["reg"]]
				_say("ability", L.t("Il nemico: ") + L.t(DB.ABILITIES[d["ab"]]["name"]) + "  (" + L.unit_name(r.type) + ")", 40)
		"captain_down":
			if d["side"] == 0:
				_moment("cap", L.t("Il capitano è caduto!"), L.t("Gli uomini vacillano"), UI.RED.lightened(0.2), "captain", true, 0.0)
			else:
				_moment("cap", L.t("Il condottiero nemico è caduto!"), L.t("I suoi uomini vacillano"), UI.GREEN.lightened(0.2), "captain", true, 0.0)
			if d["side"] == 0 and sim.direct:
				_set_direct(false)
		"cry":
			Sfx.play("horn", 1.0)
		"gate":
			_toast(L.t("La nostra porta è sfondata!") if ours else L.t("La porta è sfondata!"))
			Sfx.play("drum", 1.0)
		"breach":
			_toast(L.t("Le nostre mura crollano: c'è una breccia!") if ours else L.t("Le mura crollano: c'è una breccia!"))
			Sfx.play("boom", 1.0)
		"ladder":
			_say("ladder", L.t("Scale alle nostre mura!") if ours else L.t("Le scale sono alle mura!"), 90)
		"ladder_down":
			_say("ladder_down", L.t("Una scala è stata rovesciata"), 60)
		"tower":
			_toast(L.t("La torre d'assedio ha calato il ponte!"))
			Sfx.play("drum", 0.9)
		"ram":
			Sfx.play("boom", 0.6)
		"engine_fire":
			var r: Regiment = sim.regs[d["reg"]]
			if r.pos.distance_to(Vector2(pivot.x, pivot.z)) < dist * 1.8:
				Sfx.play("volley" if d["machine"] == "ballista" else "whoosh", 0.7)
		"engine_lost":
			_toast((L.t("Distrutta: ") if d["side"] == 1 else L.t("Abbiamo perso: ")) + L.unit_name(d["machine"]))
			Sfx.play("boom", 0.9)
		"sortie":
			_toast(L.t("Porta aperta: fuori per la sortita!") if d["open"] else L.t("Porta richiusa"))
			Sfx.play("drum", 0.7)
		"oil":
			_toast(L.t("Olio bollente sulla porta!"))
			Sfx.play("volley", 1.0)
		"swing":
			Sfx.play("whoosh", 0.55 if not d["heavy"] else 0.85)
		"swing_hit":
			if int(d["hits"]) > 0:
				Sfx.play("clash", 0.9)
				if d["heavy"]:
					view.shake = maxf(view.shake, 0.35)
		"parry":
			Sfx.play("clang", 1.0)
			_say("parry", L.t("Parata!"), 15)
		"over":
			_finale()

# ---------------------------------------------------------------- hud
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.gui_input.connect(_on_field_input)
	add_child(hud)
	tags = Control.new()
	tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.draw.connect(_draw_tags)
	hud.add_child(tags)
	# top bar
	var top := UI.hbox(8)
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 12; top.offset_right = -12; top.offset_top = 10
	hud.add_child(top)
	balance = Control.new()
	balance.custom_minimum_size = Vector2(260, 22)
	balance.draw.connect(_draw_balance)
	balance.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(balance)
	top_time = UI.label("", 22)
	top_time.custom_minimum_size = Vector2(80, 0)
	top_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(top_time)
	top_msg = UI.label("", 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	for l in [top_msg, top_time]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 6)
	top_msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_msg)
	undo_btn = UI.icon_button("back", _undo, 52, L.t("Annulla l'ultimo ordine"))
	top.add_child(undo_btn)
	pause_btn = UI.icon_button("pause", _toggle_pause, 52, L.t("Pausa"))
	top.add_child(pause_btn)
	speed_btn = UI.button("x1", _cycle_speed, 76, 52)
	top.add_child(speed_btn)
	top.add_child(UI.icon_button("gear", func(): menu.visible = not menu.visible, 52, L.t("Menu")))
	# toast
	toast = UI.label("", 24, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.offset_top = 124
	toast.offset_left = -300; toast.offset_right = 300
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	toast.add_theme_constant_override("outline_size", 6)
	hud.add_child(toast)
	# the great moments of the fight: a ribbon under the top bar, off the fighting
	moment = MomentBanner.new()
	moment.set_anchors_preset(Control.PRESET_CENTER_TOP)
	moment.offset_left = -270; moment.offset_right = 270
	moment.offset_top = 68; moment.offset_bottom = 122
	hud.add_child(moment)
	# who: the cards at the bottom. What: the orders on the left (QuickBar)
	tray = PanelContainer.new()
	tray.add_theme_stylebox_override("panel", UI.sb(Color(0.06, 0.05, 0.045, 0.88), UI.BRASS_D, 2, 6, 6))
	tray.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hud.add_child(tray)
	quick = QuickBar.new()
	quick.setup(self)
	hud.add_child(quick)
	cmd_bar = CommandBar.new()
	cmd_bar.setup(self)
	var moves := UI.vbox(6)
	quick.moves_box.get_parent().add_child(moves)
	moves.add_child(cmd_bar)
	quick.moves_box.reparent(moves)
	quick.moves_box.visible = true
	quick.pages["moves"] = moves
	deploy_panel = DeployPanel.new()
	deploy_panel.setup(self)
	moves.get_parent().add_child(deploy_panel)
	quick.pages["plans"] = deploy_panel
	start_btn = UI.primary(L.t("Alla battaglia!"), _start, 250, 60)
	start_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	start_btn.offset_left = -262; start_btn.offset_right = -12
	start_btn.offset_top = -184; start_btn.offset_bottom = -124
	hud.add_child(start_btn)
	_build_cards()
	_build_minimap()
	_build_direct()
	_build_foe()
	info = RegInfo.new()
	info.sim = sim
	info.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	info.offset_left = -324; info.offset_right = -12; info.offset_top = -40; info.offset_bottom = 196
	hud.add_child(info)
	_build_menu()

## the cards, by arm: foot, shooters, horse, engines, each arm in its own frame; where an arm has more
## than one platoon, the frame opens with the key that takes them all. The captain closes the row
func _build_cards() -> void:
	cards_scroll = ScrollContainer.new()
	cards_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	cards_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tray.add_child(cards_scroll)
	cards_box = UI.hbox(6)
	cards_scroll.add_child(cards_box)
	var arms := {-2: [], -3: [], -4: [], 0: []}
	for r in sim.regs:
		if r.side == 0 and not r.captain and not r.ally:
			var arm := 0
			if r.machine == "":
				for g in RegCard.KINDS:
					if RegCard.KINDS[g] == r.kind():
						arm = g
			arms[arm].append(r.id)
	var n := _mine().size()
	if n > 1:
		_add_card(-1, cards_box)
	for g in arms:
		var ids: Array = arms[g]
		if ids.is_empty():
			continue
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UI.sb(Color(0, 0, 0, 0.45), Color(UI.BRASS_D, 0.7), 1, 5, 4))
		frame.mouse_filter = Control.MOUSE_FILTER_PASS
		cards_box.add_child(frame)
		var row := UI.hbox(4)
		frame.add_child(row)
		if ids.size() > 1 and ids.size() < n and g != 0:
			_add_card(g, row)
		for id in ids:
			_add_card(id, row)
	cap_card = _medallion("captain", L.t("Capitano"), func(): _set_direct(true))
	cap_card.custom_minimum_size = Vector2(84, 96)
	cap_back = _medallion("back", L.t("Al comando"), func(): _set_direct(false))
	cap_back.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cap_back.offset_left = -104; cap_back.offset_top = -100; cap_back.offset_right = -8; cap_back.offset_bottom = -4
	cap_back.visible = false
	cards_box.add_child(cap_card)
	hud.add_child(cap_back)
	cap_btn = cap_card
	cap_card.visible = sim.captain_reg[0] >= 0
	if not view.hero_look.is_empty():
		# his own face on the button that puts you in his saddle
		cap_card.get_child(0).visible = false
		var face := Portraits.round_of(Portraits.captain(view.hero_look, 128), 58)
		face.position = Vector2(13, 6)
		face.size = Vector2(58, 58)
		cap_card.add_child(face)
	_fit_cards()
	get_viewport().size_changed.connect(_fit_cards)

## many platoons: the cards narrow until all of them fit; only past that does the row scroll
func _fit_cards() -> void:
	var room := get_viewport_rect().size.x - 40.0
	var w := 76.0
	while true:
		for c in cards:
			c.custom_minimum_size.x = w if c.reg_id >= 0 else minf(w, 62.0)
		if cards_box.get_combined_minimum_size().x <= room or w <= 50.0:
			break
		w -= 2.0
	cards_scroll.custom_minimum_size = Vector2(minf(room, cards_box.get_combined_minimum_size().x), 96)
	var m := tray.get_combined_minimum_size()
	tray.offset_left = -m.x * 0.5; tray.offset_right = m.x * 0.5
	tray.offset_top = -4.0 - m.y; tray.offset_bottom = -4.0

## what is not needed to fight, behind one key
func _build_menu() -> void:
	menu = UI.card(10, Color(0.06, 0.05, 0.045, 0.96))
	menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu.offset_left = -290; menu.offset_right = -12; menu.offset_top = 70; menu.offset_bottom = 70
	menu.visible = false
	hud.add_child(menu)
	var v := UI.vbox(8)
	menu.add_child(v)
	for it in [["Vista d'insieme", _toggle_overview], ["Comandi di battaglia", _toggle_help], ["Lascia la battaglia", _ask_quit]]:
		var cb: Callable = it[1]
		v.add_child(UI.button(L.t(it[0]), func():
			menu.visible = false
			cb.call(), 250, 54))

func _save_group(g: int) -> void:
	if sel.is_empty():
		_toast(L.t("Prima scegli i reparti, poi tieni premuto per salvare il gruppo"))
		return
	groups[g] = sel.duplicate()
	Sfx.play("order")
	_toast(L.t("Gruppo %d salvato") % g)

func _call_group(g: int) -> void:
	if not groups.has(g):
		_toast(L.t("Prima scegli i reparti, poi tieni premuto per salvare il gruppo"))
		return
	sel = (groups[g] as Array).filter(func(id): return sim.regs[id].is_active())
	_show_sel()

func _medallion(glyph: String, tip: String, cb: Callable) -> Control:
	var m := Button.new()
	m.custom_minimum_size = Vector2(96, 96)
	m.tooltip_text = tip
	var st := UI.sb(UI.WOOD_L, UI.BRASS, 4, 48, 0)
	m.add_theme_stylebox_override("normal", st)
	m.add_theme_stylebox_override("hover", st)
	m.add_theme_stylebox_override("pressed", UI.sb(UI.BRASS_D, UI.BRASS, 4, 48, 0))
	m.pressed.connect(func():
		Sfx.play("click")
		cb.call())
	var g := Glyph.new()
	g.kind = glyph
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.offset_left = 24; g.offset_top = 14; g.offset_right = -24; g.offset_bottom = -30
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(g)
	var l := UI.label(tip, 14, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -28; l.offset_bottom = -8
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(l)
	return m

var minimap: Control

func _build_minimap() -> void:
	# the whole field at a glance, top right
	minimap = Control.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	var mw := 190.0
	var mh := mw * sim.H / sim.W
	minimap.offset_left = -mw - 14; minimap.offset_right = -14; minimap.offset_top = 72; minimap.offset_bottom = 72 + mh
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.draw.connect(_draw_minimap)
	minimap.gui_input.connect(func(e: InputEvent):
		var pos := Vector2(-1, -1)
		if e is InputEventScreenTouch and e.pressed:
			pos = e.position
		elif e is InputEventScreenDrag:
			pos = e.position
		elif e is InputEventMouseButton and e.pressed:
			pos = e.position
		if pos.x >= 0.0:
			_by_hand()
			pivot.x = pos.x / minimap.size.x * sim.W
			pivot.z = pos.y / minimap.size.y * sim.H
			minimap.accept_event())
	hud.add_child(minimap)

## the platoons an order goes to: the selection, or all of yours
func _targets(include_ai := false) -> Array:
	var a: Array = sel.duplicate() if not sel.is_empty() else _mine()
	return a.filter(func(id): return include_ai or not sim.regs[id].ai_ctrl)

func _o_step(m: float) -> void:
	_remember(_targets())
	for id in _targets():
		sim.order_advance(id, m)

func _o_follow() -> void:
	_remember(_targets())
	for id in _targets():
		sim.order_follow(id)

func _o_face_enemy() -> void:
	_remember(_targets())
	for id in _targets():
		var r: Regiment = sim.regs[id]
		var t := _nearest_enemy(r.pos)
		if t >= 0:
			sim.order_face(id, sim.regs[t].pos - r.pos)

func _o_turn(a: float) -> void:
	_remember(_targets())
	for id in _targets():
		sim.order_face(id, sim.regs[id].face.rotated(a))

## a wider (+1) or narrower (-1) front for the chosen platoons
func _o_width(d: int) -> void:
	_remember(_targets())
	for id in _targets():
		var w: int = mini(sim.regs[id].width, sim.regs[id].alive)
		sim.order_width(id, w + d * maxi(2, int(w * 0.15)))
	Sfx.play("order")

## deployment: the chosen platoons turn on the spot, about their middle
func _d_turn(d: int) -> void:
	_remember(sel)
	for id in sel:
		var r: Regiment = sim.regs[id]
		var mid := r.pos - r.face * r.depth() * 0.5
		var f := r.face.rotated(d * PI / 12.0)
		sim.deploy_move(id, mid + f * r.depth() * 0.5, f)
	Sfx.play("order")

func _o_fire_mode(on: bool) -> void:
	_remember(_targets())
	for id in _targets():
		sim.regs[id].fire_at_will = on
	_toast(L.t("Tiro a volontà") if on else L.t("Si tira solo a comando"))

func _o_ai(on: bool) -> void:
	_remember(_targets(true))
	for id in _targets(true):
		sim.delegate(id, on)
	_toast(L.t("I reparti scelti combattono da soli") if on else L.t("Di nuovo ai vostri ordini"))

func _form(f: String) -> void:
	_remember(_targets())
	for id in _targets():
		sim.order_form(id, f)
	_toast(L.t("Formazione: ") + L.t(f.capitalize()))

func _draw_minimap() -> void:
	Settings.stage("mappa piccola")
	var s := minimap.size
	var k := Vector2(s.x / sim.W, s.y / sim.H)
	minimap.draw_rect(Rect2(Vector2.ZERO, s), Color(0.12, 0.16, 0.08, 0.82))
	if sim.phase == "deploy":
		var z := sim.deploy_zone(0)
		minimap.draw_rect(Rect2(z.position * k, z.size * k), Color(UI.BRASS, 0.18))
	if sim.siege:
		minimap.draw_line(Vector2(0, sim.wall_y * k.y), Vector2(s.x, sim.wall_y * k.y), UI.PARCH, 2.0)
	var c0: Color = view.soldier_mat.get_shader_parameter("team0")
	var c1: Color = view.soldier_mat.get_shader_parameter("team1")
	if sim.obj.x >= 0.0:
		var hc := UI.BRASS if sim.obj_hold < 0 else (c0 if sim.obj_hold == 0 else c1)
		minimap.draw_arc(sim.obj * k, BattleSim.OBJ_R * k.x, 0, TAU, 16, hc, 2.0)
	for r in sim.regs:
		if r.alive <= 0 or r.mstate == Regiment.M.GONE:
			continue
		var p := view.centroid(r) * k
		var col := c0 if r.side == 0 else c1
		if r.mstate == Regiment.M.ROUTING:
			col = col.darkened(0.5)
		var rad := 3.0 if r.captain else clampf(sqrt(float(r.alive)) * 0.7, 3.0, 7.0)
		minimap.draw_circle(p, rad + 1.0, Color(0, 0, 0, 0.7))
		minimap.draw_circle(p, rad, col)
		if sel.has(r.id):
			minimap.draw_arc(p, rad + 3.0, 0, TAU, 12, UI.BRASS, 2.0)
	minimap.draw_arc(Vector2(pivot.x, pivot.z) * k, maxf(6.0, dist * k.x * 0.5), 0, TAU, 16, Color(1, 1, 1, 0.6), 1.5)
	minimap.draw_rect(Rect2(Vector2.ZERO, s), UI.LINE, false, 1.5)

func _build_direct() -> void:
	direct_box = Control.new()
	direct_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	direct_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	direct_box.visible = false
	hud.add_child(direct_box)
	joy = Control.new()
	joy.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy.offset_left = 150; joy.offset_top = -250; joy.offset_right = 350; joy.offset_bottom = -50
	joy.mouse_filter = Control.MOUSE_FILTER_STOP
	joy.draw.connect(func():
		var c := joy.size * 0.5
		joy.draw_circle(c, 92, Color(0, 0, 0, 0.3))
		joy.draw_arc(c, 92, 0, TAU, 32, UI.BRASS_D, 3)
		joy.draw_circle(c + joy_vec * 70.0, 36, Color(UI.BRASS, 0.85)))
	joy.gui_input.connect(_on_joy)
	direct_box.add_child(joy)
	pad = CaptainPad.new()
	pad.setup(self)
	direct_box.add_child(pad)

## who commands the other side, and how he likes to fight
func _build_foe() -> void:
	var g: AiGeneral = sim.ai[1]
	if g == null:
		return
	foe_box = UI.card(8, Color(0.06, 0.05, 0.045, 0.85))
	foe_box.position = Vector2(12, 68)
	foe_box.mouse_filter = Control.MOUSE_FILTER_STOP
	foe_box.gui_input.connect(func(e: InputEvent):
		if e is InputEventScreenTouch and e.pressed:
			foe_open = not foe_open
		foe_box.accept_event())
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foe_box.add_child(v)
	var h := UI.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(UI.engraved("helm", 22))
	var doc: Dictionary = AiGeneral.DOCTRINES[g.doctrine]
	h.add_child(UI.label(L.t(doc["name"]) + "  ·  " + L.t(AiGeneral.SKILLS[g.level]), 17))
	v.add_child(h)
	foe_desc = UI.label(L.t(doc["desc"]), 14, UI.MUTED)
	foe_desc.custom_minimum_size = Vector2(300, 0)
	foe_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(foe_desc)
	# what is in front of you, and what to do about it
	var n_foot := 0
	var n_arc := 0
	var n_cav := 0
	var n_eng := 0
	var mine_cav := 0
	for r in sim.regs:
		if r.captain or r.alive <= 0:
			continue
		if r.side == 1:
			if r.machine != "":
				n_eng += 1
			else:
				match r.kind():
					"archer": n_arc += 1
					"cav": n_cav += 1
					_: n_foot += 1
		elif r.kind() == "cav":
			mine_cav += 1
	var line := L.t("Davanti a voi: %d fanti, %d tiratori, %d cavalieri") % [n_foot, n_arc, n_cav]
	if n_eng > 0:
		line += "  ·  " + L.t("%d macchine") % n_eng
	foe_extra.append(UI.wrap(line, 14, UI.PARCH))
	var total := maxi(1, n_foot + n_arc + n_cav)
	var advice := L.t("Un nemico equilibrato: lo schieramento classico va bene.")
	if float(n_cav) / total >= 0.25:
		advice = L.t("Molta cavalleria: picche e fanti pesanti sui lati, tiratori protetti dietro.")
	elif float(n_arc) / total >= 0.3:
		advice = L.t("Molti tiratori: avanza in fretta o tieni la cavalleria pronta a caricarli.")
	elif n_eng > 0:
		advice = L.t("Macchine d'assedio: colpiscile con la cavalleria prima che arrivino.")
	elif mine_cav == 0 and n_cav > 0:
		advice = L.t("Hanno cavalli e tu no: stringi le file e usa le picche.")
	foe_extra.append(UI.wrap(advice, 14, UI.BRASS))
	for l in foe_extra:
		l.custom_minimum_size = Vector2(300, 0)
		v.add_child(l)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(foe_box)

func _add_card(id: int, where: Control) -> void:
	var c := RegCard.new()
	c.sim = sim
	c.reg_id = id
	c.tapped.connect(_on_card)
	c.carried.connect(_on_carry)
	c.added.connect(func(x): _on_card(x, true))
	c.brushed.connect(_on_brush)
	where.add_child(c)
	cards.append(c)

func _draw_balance() -> void:
	var p0 := sim.side_power(0)
	var p1 := sim.side_power(1)
	var k := p0 / maxf(1.0, p0 + p1)
	var r := Rect2(Vector2.ZERO, balance.size)
	balance.draw_rect(r, Color(0, 0, 0, 0.5))
	balance.draw_rect(Rect2(2, 2, (r.size.x - 4) * k, r.size.y - 4), DB.faction_color(sim.factions[0]))
	balance.draw_rect(Rect2(2 + (r.size.x - 4) * k, 2, (r.size.x - 4) * (1.0 - k), r.size.y - 4), view.soldier_mat.get_shader_parameter("team1"))
	balance.draw_rect(r, UI.BRASS_D, false, 2.0)

## A small standard above every platoon: team colour, troop icon, morale; selected ones in brass.
func _draw_tags() -> void:
	if not Settings.lean_battle:
		_draw_orders()
	_draw_tags_core()
	if not Settings.lean_battle:
		_draw_overlays()

## where a point of the ground shows on the screen (null when it is behind the camera)
func _gp(p: Vector2) -> Variant:
	var w := view.world(p.x, p.y) + Vector3(0, 0.4, 0)
	if cam.is_position_behind(w):
		return null
	return PixelArt.to_screen(svc, cam.unproject_position(w))

## the orders given, drawn on the field: the march with its flag and the front it will take, the
## attack with its target; the platoons not chosen keep only a thin trace of their marches
func _draw_orders() -> void:
	for r in sim.regs:
		if r.side != 0 or r.ally or not r.is_active():
			continue
		var chosen := sel.has(r.id)
		if not chosen and r.order != "move":
			continue
		var a = _gp(view.centroid(r))
		if a == null:
			continue
		var al := 0.95 if chosen else 0.3
		match r.order:
			"move":
				if r.pos.distance_to(r.tpos) < 3.0:
					continue
				var b = _gp(r.tpos)
				if b == null:
					continue
				tags.draw_dashed_line(a, b, Color(UI.BRASS, al), 2.5 if chosen else 1.0, 8.0)
				if chosen:
					var half := r.front_width() * 0.5
					var perp := Vector2(-r.tface.y, r.tface.x)
					var e1 = _gp(r.tpos + perp * half)
					var e2 = _gp(r.tpos - perp * half)
					if e1 != null and e2 != null:
						tags.draw_line(e1, e2, Color(0, 0, 0, 0.6), 7.0)
						tags.draw_line(e1, e2, Color(UI.BRASS, 0.9), 4.0)
					Glyph.paint(tags, "flag", (b as Vector2) - Vector2(11, 26), 24.0, UI.BRASS)
			"attack":
				if not chosen or r.target < 0:
					continue
				var tg: Regiment = sim.regs[r.target]
				var b = _gp(view.centroid(tg))
				if b == null:
					continue
				tags.draw_dashed_line(a, b, Color(UI.RED, 0.95), 3.0, 6.0)
				Glyph.paint(tags, "target", (b as Vector2) - Vector2(15, 15), 30.0, UI.RED)
			"retreat":
				if chosen:
					Glyph.paint(tags, "retreat", (a as Vector2) + Vector2(-10, 4), 20.0, UI.RED)
			"hold":
				if chosen and sim.phase == "battle":
					Glyph.paint(tags, "shield", (a as Vector2) + Vector2(-10, 6), 20.0, Color(UI.PARCH, 0.85))

## rings where orders were given, the selection box, the press that is ready to draw a line,
## the frame of the tactical pause, the ground of the deployment (woods and heights)
func _draw_overlays() -> void:
	for pg in pings:
		var q = _gp(pg["p"])
		if q == null:
			continue
		var u := clampf(float(pg["t"]) / 0.9, 0.0, 1.0)
		var col: Color = pg["col"]
		tags.draw_arc(q, 8.0 + 34.0 * u, 0, TAU, 28, Color(col, 1.0 - u), 3.0)
	if box_on:
		var rr := Rect2(box_a, Vector2.ZERO).expand(box_b)
		tags.draw_rect(rr, Color(UI.BRASS, 0.15))
		tags.draw_rect(rr, UI.BRASS, false, 2.0)
	if long_ready and touches.size() == 1 and not dragging:
		tags.draw_arc(drag_start, 38.0, 0, TAU, 32, UI.BRASS, 4.0)
		tags.draw_circle(drag_start, 38.0, Color(UI.BRASS, 0.15))
	if paused and sim.phase == "battle":
		tags.draw_rect(Rect2(Vector2(3, 3), tags.size - Vector2(6, 6)), Color(UI.BRASS, 0.7), false, 6.0)
	elif slow_t > 0.0 and sim.phase == "battle":
		tags.draw_rect(Rect2(Vector2(3, 3), tags.size - Vector2(6, 6)), Color(UI.PARCH, 0.25), false, 4.0)
	if sim.phase == "deploy" and dist < 200.0 and not sim.siege:
		var z := sim.deploy_zone(0)
		var base := 0.0
		var cnt := 0
		var x := z.position.x + 6.0
		while x < z.end.x:
			var y := z.position.y + 6.0
			while y < z.end.y:
				base += sim.terrain.height(x, y)
				cnt += 1
				y += 10.0
			x += 10.0
		base /= maxf(1.0, float(cnt))
		x = z.position.x + 6.0
		while x < z.end.x:
			var y := z.position.y + 6.0
			while y < z.end.y:
				var q = _gp(Vector2(x, y))
				if q != null:
					if sim.terrain.is_forest(x, y):
						tags.draw_circle(q, 4.0, Color(0.15, 0.45, 0.2, 0.85))
					elif sim.terrain.height(x, y) > base + 1.6:
						var qq: Vector2 = q
						tags.draw_colored_polygon(PackedVector2Array([qq + Vector2(0, -6), qq + Vector2(6, 4), qq + Vector2(-6, 4)]), Color(UI.BRASS, 0.8))
				y += 10.0
			x += 10.0

func _draw_tags_core() -> void:
	tag_pos.clear()
	if Settings.lean_battle:
		return
	Settings.stage("stendardi sopra i plotoni")
	if sim.siege:
		_draw_siege_marks()
	var f := get_theme_default_font()
	var c1: Color = view.soldier_mat.get_shader_parameter("team1")
	var c0: Color = view.soldier_mat.get_shader_parameter("team0")
	_draw_hill(f, c0, c1)
	var now := Time.get_ticks_msec()
	for r in sim.regs:
		if r.alive <= 0 or r.mstate == Regiment.M.GONE:
			continue
		var c := view.centroid(r)
		var w := view.world(c.x, c.y) + Vector3(0, 6.5 if not r.captain else 4.5, 0)
		if cam.is_position_behind(w):
			continue
		var p := PixelArt.to_screen(svc, cam.unproject_position(w))
		tag_pos[r.id] = p
		var big := sel.has(r.id)
		var s := 42.0 if dist < 140.0 else 32.0
		if r.captain:
			s *= 0.8
		var rect := Rect2(p - Vector2(s * 0.5, s), Vector2(s, s))
		var team := (c0.lightened(0.35) if r.ally else c0) if r.side == 0 else c1
		var border := UI.BRASS if big else Color(0.1, 0.07, 0.05)
		# men lost just now: the standard flashes red
		var was: Array = hurt.get(r.id, [r.alive, -9999])
		if r.alive < int(was[0]):
			was = [r.alive, now]
			hurt[r.id] = was
		elif not hurt.has(r.id):
			hurt[r.id] = was
		if now - int(was[1]) < 380:
			border = UI.RED
		if r.mstate == Regiment.M.ROUTING:
			border = UI.RED if (Time.get_ticks_msec() / 250) % 2 == 0 else Color(0.1, 0.07, 0.05)
		tags.draw_rect(rect.grow(2.0 if big else 1.0), border)
		tags.draw_rect(rect, team.darkened(0.15))
		Glyph.paint(tags, "captain" if r.captain else Glyph.for_unit(r.type), rect.position + Vector2(4, 4), s - 8, UI.PARCH)
		# pennant point
		tags.draw_primitive(PackedVector2Array([rect.position + Vector2(0, s), rect.position + Vector2(s, s), p + Vector2(0, 7)]), PackedColorArray([border, border, border]), PackedVector2Array())
		# an ability at work shows its sign beside the standard
		if r.boost_t > 0 and DB.ABILITIES.has(r.boost):
			var at := rect.position + Vector2(-15, s * 0.4)
			tags.draw_circle(at, 11, Color(0.08, 0.06, 0.04, 0.9))
			tags.draw_arc(at, 11, 0, TAU, 16, UI.BRASS, 1.5)
			Glyph.paint(tags, DB.ABILITIES[r.boost]["icon"], at - Vector2(8, 8), 16.0, UI.PARCH)
		if r.machine != "":
			var part := clampf(r.mhp / maxf(1.0, r.mmax), 0.0, 1.0)
			tags.draw_rect(Rect2(rect.position + Vector2(0, -12), Vector2(s, 4)), Color(0, 0, 0, 0.6))
			tags.draw_rect(Rect2(rect.position + Vector2(0, -12), Vector2(s * part, 4)), UI.PARCH)
		var m := clampf(r.morale / maxf(1.0, float(r.u["morale"]) + r.xp * 4), 0.0, 1.0)
		var mc := UI.GREEN if r.mstate == Regiment.M.OK else (UI.BRASS if r.mstate == Regiment.M.SHAKEN else UI.RED)
		tags.draw_rect(Rect2(rect.position + Vector2(0, -6), Vector2(s, 4)), Color(0, 0, 0, 0.6))
		tags.draw_rect(Rect2(rect.position + Vector2(0, -6), Vector2(s * m, 4)), mc)
		if (big or dist < 120.0) and not r.captain:
			var men := str(int(round(r.alive * r.ratio)))
			var fs := 17 if big else 14
			tags.draw_string_outline(f, rect.position + Vector2(s + 5, s * 0.7), men, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
			tags.draw_string(f, rect.position + Vector2(s + 5, s * 0.7), men, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.PARCH if r.side == 0 else Color(UI.PARCH, 0.8))

func _tag_at(screen: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for id in tag_pos:
		var p: Vector2 = tag_pos[id]
		if Rect2(p - Vector2(26, 48), Vector2(52, 54)).has_point(screen):
			var d := screen.distance_to(p - Vector2(0, 22))
			if d < bd:
				bd = d
				best = id
	return best

## the hill in the middle: a ring on the ground in the colour of who holds it, the flag, how far taken
func _draw_hill(f: Font, c0: Color, c1: Color) -> void:
	if sim.obj.x < 0.0:
		return
	var col := UI.BRASS if sim.obj_hold < 0 else (c0 if sim.obj_hold == 0 else c1)
	var pts := PackedVector2Array()
	for k in 33:
		var a := TAU * k / 32.0
		var q := sim.obj + Vector2(cos(a), sin(a)) * BattleSim.OBJ_R
		var w := view.world(q.x, q.y) + Vector3(0, 0.4, 0)
		if cam.is_position_behind(w):
			return
		pts.append(PixelArt.to_screen(svc, cam.unproject_position(w)))
	tags.draw_polyline(pts, Color(0, 0, 0, 0.45), 6.0, true)
	tags.draw_polyline(pts, Color(col, 0.9), 3.0, true)
	var top := view.world(sim.obj.x, sim.obj.y) + Vector3(0, 9.0, 0)
	if cam.is_position_behind(top):
		return
	var c := PixelArt.to_screen(svc, cam.unproject_position(top))
	var r := 22.0
	tags.draw_circle(c, r + 3.0, Color(0.07, 0.055, 0.045, 0.88))
	var k := sim.obj_prog / float(BattleSim.OBJ_NEED)
	if absf(k) > 0.01:
		var who := c0 if k > 0.0 else c1
		tags.draw_arc(c, r + 1.0, -PI * 0.5, -PI * 0.5 + TAU * absf(k), 32, who, 4.0, true)
	tags.draw_arc(c, r + 3.0, 0, TAU, 32, Color(col, 0.9), 1.5, true)
	Glyph.paint(tags, "flag", c - Vector2(14, 14), 28.0, col.lightened(0.2))
	if sim.phase == "deploy" or sim.obj_hold < 0:
		var tx := L.t("Il colle")
		tags.draw_string_outline(f, c + Vector2(-80, r + 22), tx, HORIZONTAL_ALIGNMENT_CENTER, 160, 16, 4, Color(0, 0, 0, 0.85))
		tags.draw_string(f, c + Vector2(-80, r + 22), tx, HORIZONTAL_ALIGNMENT_CENTER, 160, 16, UI.PARCH)

func _hud_update(delta: float) -> void:
	if not clashed and sim.phase == "battle" and sim.tick % 5 == 0:
		for r in sim.regs:
			if r.engaged and r.fight_t > 0 and not r.is_ranged() and not r.captain:
				clashed = true
				_moment("clash", L.t("Lo scontro!"), L.t("Le prime file sono alle mani"), UI.BRASS, "swords", true)
				Sfx.play("charge", 0.7)
				_look_at_fight(r.pos, 1.6)
				break
	for pg in pings:
		pg["t"] = float(pg["t"]) + delta
	pings = pings.filter(func(x): return float(x["t"]) < 0.9)
	balance.queue_redraw()
	tags.queue_redraw()
	var secs := sim.tick / 10
	top_time.text = "%d:%02d" % [secs / 60, secs % 60]
	if paused and sim.phase == "battle":
		top_msg.text = L.t("Pausa tattica: il tempo è fermo, dai pure i tuoi ordini")
	elif slow_t > 0.0 and sim.phase == "battle":
		top_msg.text = L.t("Tempo rallentato mentre dai gli ordini")
	elif sim.phase == "deploy":
		if _pc():
			top_msg.text = L.t("Trascina un reparto per spostarlo; col tasto destro disegni la linea")
		elif sel.is_empty():
			top_msg.text = L.t("Trascina un reparto o la sua carta dove lo vuoi")
		elif Settings.line_mode == "drag":
			top_msg.text = L.t("Tocca il campo per piazzarlo, trascina sul vuoto per la linea")
		else:
			top_msg.text = L.t("Tocca il campo per piazzarlo; tieni premuto e trascina per la linea")
	elif sim.siege and sim.keep_t > 0:
		top_msg.text = L.t("La piazza sta cadendo: %d%%") % mini(100, sim.keep_t * 100 / 250)
	elif sim.direct:
		top_msg.text = L.t("Al comando del capitano")
	elif not cmd_bar._throwers().is_empty() and sim.siege and sim.def_side == 1:
		top_msg.text = L.t("Tocca le mura o un nemico per bersagliarlo")
	elif sel.is_empty() and undo_stack.is_empty() and sim.winner < 0:
		top_msg.text = L.t("Scegli un reparto, poi indica dove mandarlo")
	else:
		top_msg.text = ""
	cmd_bar.refresh()
	if foe_box:
		# who he is and what to do about it; a tap opens the rest. In battle he is out of the way
		foe_box.visible = sim.phase == "deploy" and not cfg.get("first", false)      # the first battle has its guide there
		if foe_box.visible and foe_desc.visible != foe_open:
			foe_desc.visible = foe_open
			foe_extra[0].visible = foe_open
			foe_box.reset_size()
	start_btn.visible = sim.phase == "deploy"
	quick.refresh()
	undo_btn.visible = not undo_stack.is_empty() and not sim.direct
	for c in cards:
		c.selected = (c.reg_id >= 0 and sel.has(c.reg_id)) or (c.reg_id == -1 and sel.size() > 1 and sel.size() == _mine().size()) \
			or (RegCard.KINDS.has(c.reg_id) and not sel.is_empty() and _same(sel, _of_kind(RegCard.KINDS[c.reg_id])))
	if toast_t > 0.0:
		toast_t -= delta
		toast.modulate.a = clampf(toast_t, 0.0, 1.0)
	if minimap and not Settings.lean_battle:
		minimap.queue_redraw()
	if direct_box.visible:
		joy.queue_redraw()
	if sim.captain_reg[0] >= 0 and sim.captain_dead[0]:
		cap_card.modulate = Color(0.5, 0.5, 0.5)

func _toast(t: String) -> void:
	Settings.crumb("avviso: " + t)
	toast.text = t
	toast_t = 3.0

# ---------------------------------------------------------------- commands
func _mine() -> Array:
	var a: Array = []
	for r in sim.regs:
		if r.side == 0 and not r.captain and not r.ally and r.is_active():
			a.append(r.id)
	return a

func _start() -> void:
	Settings.crumb("ordine di battaglia: si parte")
	sim.start()
	quick.cat = "move"
	sel.clear()
	swap_mode = false
	undo_stack.clear()
	var c := Vector2.ZERO
	var n := 0
	for id in _mine():
		c += view.centroid(sim.regs[id])
		n += 1
	if n > 0 and not sim.siege:
		ov_on = false
		c /= n
		# as near as your men allow, but with the nearest enemy in sight: he is the next thing to touch
		var foe := Vector2(c.x, c.y - 60.0)
		var fd := INF
		for r in sim.regs:
			if r.side == 1 and not r.captain and r.is_active() and r.pos.distance_to(c) < fd:
				fd = r.pos.distance_to(c)
				foe = r.pos
		var near := clampf(maxf(_home_dist() * 0.85, minf(fd, 120.0) * 0.62), 38.0, 105.0)
		var look := c.lerp(foe, 0.22 if fd < 140.0 else 0.08)
		_fly_to(Vector3(look.x - near * 0.06, 0, look.y), near)
		auto_eye = not Game.tool_mode
	Sfx.play("horn", 1.0)
	if sim.obj.x >= 0.0:
		_moment("start", L.t("Avanti!"), L.t("Prendete il colle al centro: chi lo tiene toglie il coraggio al nemico"), UI.BRASS, "flag")
	else:
		_toast(L.t("Avanti!"))

func _toggle_pause() -> void:
	paused = not paused
	var pg = pause_btn.get_child(0)
	if pg is Glyph or pg is Medal:
		pg.kind = "play" if paused else "pause"

func _cycle_speed() -> void:
	var i := SPEEDS.find(speed)
	_set_speed(SPEEDS[(i + 1) % SPEEDS.size()] if i >= 0 else 1.0)

func _step_speed(d: int) -> void:
	_set_speed(SPEEDS[clampi(maxi(0, SPEEDS.find(speed)) + d, 0, SPEEDS.size() - 1)])

func _set_speed(v: float) -> void:
	speed = v
	speed_btn.text = "x0.5" if v == 0.5 else "x%d" % int(v)

## a few seconds of slow time when the player starts giving an order
func slow_orders_now() -> void:
	if Settings.slow_orders and sim.phase == "battle" and not paused:
		slow_t = 3.0

func _toggle_fan() -> void:
	quick.open("move")

func _o_charge() -> void:
	_remember(_targets())
	for id in _targets():
		var r: Regiment = sim.regs[id]
		var t := _nearest_enemy(r.pos)
		if t >= 0:
			sim.order_attack(id, t, true)
	Sfx.play("horn", 0.6)

func _o_hold() -> void:
	_remember(_targets())
	for id in _targets():
		sim.order_hold(id)

func _o_run() -> void:
	_remember(_targets())
	run_mode = not run_mode
	for id in _targets():
		sim.regs[id].run = run_mode
	_toast(L.t("Di corsa") if run_mode else L.t("Al passo"))

func _o_loose() -> void:
	var on := true
	for id in sel:
		if sim.regs[id].loose:
			on = false
	for id in sel:
		sim.order_loose(id, on)
	_toast(L.t("Formazione larga") if on else L.t("Formazione serrata"))

func _o_fire() -> void:
	var on := true
	for id in sel:
		if sim.regs[id].fire_at_will:
			on = false
	for id in sel:
		sim.regs[id].fire_at_will = on
	_toast(L.t("Tiro libero") if on else L.t("Tiro a comando"))

func _o_retreat() -> void:
	_remember(_targets())
	for id in _targets():
		sim.order_retreat(id)

func _nearest_enemy(p: Vector2) -> int:
	var best := -1
	var bd := 1e9
	for r in sim.regs:
		if r.side == 1 and r.is_active():
			var d := r.pos.distance_to(p)
			if d < bd:
				bd = d
				best = r.id
	return best

func _of_kind(kd: String) -> Array:
	return _mine().filter(func(x): return sim.regs[x].kind() == kd)

func _same(a: Array, b: Array) -> bool:
	return a.size() == b.size() and a.all(func(x): return b.has(x))

func _on_card(id: int, add := false) -> void:
	if sim.phase == "battle":
		slow_orders_now()
	if id < 0:
		# all, or one arm: a second tap lets them go
		Sfx.play("click")
		var those: Array = _mine() if id == -1 else _of_kind(RegCard.KINDS[id])
		if _same(sel, those):
			sel = []
		elif add or _adding():
			for x in those:
				if not sel.has(x):
					sel.append(x)
		else:
			sel = those
		return
	if sim.regs[id].is_active():
		_select_own(id, add or _adding())
		if sim.phase == "battle":
			_show_sel()

## a finger that runs along the cards takes all the platoons it passes over
func _on_brush(from: int, at: Vector2, dx: float, first: bool) -> void:
	if cards_box.size.x > cards_scroll.size.x + 1.0:
		cards_scroll.scroll_horizontal -= int(dx)     # more platoons than room: the row scrolls
		return
	if swap_mode:
		return
	if first:
		sel = []
		slow_orders_now()
		_brush(from)
	for c in cards:
		var rc: Rect2 = c.get_global_rect()
		if at.x >= rc.position.x and at.x <= rc.end.x:
			_brush(c.reg_id)

func _brush(id: int) -> void:
	if id >= 0 and not sel.has(id) and sim.regs[id].is_active():
		sel.append(id)
		Sfx.play("click")

## Shift or Ctrl held: add to the choice
func _adding() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL)

## the view goes to the chosen platoons only when they are out of sight
func _show_sel() -> void:
	if sel.is_empty():
		return
	var area := Rect2(Vector2(60, 90), hud.size - Vector2(120, 300))
	for id in sel:
		var c := view.centroid(sim.regs[id])
		var w := view.world(c.x, c.y)
		if not cam.is_position_behind(w) and area.has_point(PixelArt.to_screen(svc, cam.unproject_position(w))):
			return
	_center_on_sel()

## a card pulled onto the field: its platoon stands (or marches) where the finger lets it go
func _on_carry(id: int, at: Vector2, phase: int) -> void:
	if sim.direct or sim.winner >= 0:
		return
	if phase == 0:
		var those: Array = [id]
		if id == -1:
			those = _mine()
		elif id < 0:
			those = _of_kind(RegCard.KINDS[id])
		if id < 0 or not sel.has(id):
			sel = those.filter(func(x): return sim.regs[x].is_active())
		carrying = not sel.is_empty()
		swap_mode = false
		slow_orders_now()
	if not carrying:
		return
	drag_mode = "carry"
	var out := at.y < tray.global_position.y
	_finger = at if out else size * 0.5          # still among the cards: the view stays
	if phase < 2:
		if out:
			_preview(at)
		else:
			view.draw_ghost([], [])
		return
	if out:
		_drag_end(at)
	carrying = false
	drag_mode = ""
	view.draw_ghost([], [])

func _set_direct(on: bool) -> void:
	if on and (sim.captain_reg[0] < 0 or sim.captain_dead[0]):
		return
	sim.direct = on
	if not on:
		sim.direct_block(false)
	direct_box.visible = on
	cap_back.visible = on
	tray.visible = not on
	cap_btn = cap_back if on else cap_card
	quick.refresh()
	if not on:
		dist = 100.0
		joy_vec = Vector2.ZERO

func _on_joy(e: InputEvent) -> void:
	Settings.stage("joystick del capitano")
	var pos := Vector2.ZERO
	var down := false
	var moved := false
	if e is InputEventScreenTouch:
		pos = e.position; down = e.pressed
	elif e is InputEventScreenDrag:
		pos = e.position; moved = true
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position; down = e.pressed
	elif e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		pos = e.position; moved = true
	else:
		return
	if down or moved:
		joy_vec = ((pos - joy.size * 0.5) / 70.0).limit_length(1.0)
	else:
		joy_vec = Vector2.ZERO
	accept_event()

# ---------------------------------------------------------------- field input
func _field_point(screen: Vector2) -> Vector2:
	var vp := PixelArt.to_view(svc, screen)
	var o := cam.project_ray_origin(vp)
	var d := cam.project_ray_normal(vp)
	# march along the ray to meet the terrain
	var t := 0.0
	var p := o
	for k in 200:
		p = o + d * t
		var h := sim.terrain.height(clampf(p.x, 0, sim.W), clampf(p.z, 0, sim.H))
		if p.y <= h:
			break
		t += maxf(0.5, (p.y - h) * 0.7)
	return Vector2(p.x, p.z)

## the platoon standing at a point: its real footprint, turned as it is turned, with a little margin
func _reg_at(p: Vector2, captain := false) -> int:
	var best := -1
	var bd := 1e9
	var pad := clampf(dist * 0.014, 1.0, 2.5)
	for r in sim.regs:
		if r.alive <= 0 or r.mstate == Regiment.M.GONE or (r.captain and not captain):
			continue
		var d := p - view.centroid(r)
		var x := absf(d.dot(r.right()))
		var y := absf(d.dot(r.face))
		if x < maxf(2.0, r.front_width() * 0.5) + pad and y < maxf(1.5, r.depth() * 0.5) + pad and d.length() < bd:
			bd = d.length()
			best = r.id
	return best

## the platoon of yours a drag takes hold of, or -1. While you deploy: any of them, the captain too;
## in battle only the chosen ones, so that looking around never moves anybody
func _grab(screen: Vector2) -> int:
	var on := _tag_at(screen)
	if on < 0 or sim.regs[on].side != 0:
		on = _reg_at(_field_point(screen), sim.phase == "deploy")
	if on < 0 or sim.regs[on].side != 0 or sim.regs[on].ally:
		return -1
	return on if sim.phase == "deploy" or sel.has(on) else -1

func _pc() -> bool:
	match Settings.controls:
		"mouse": return true
		"touch": return false
	return not DisplayServer.is_touchscreen_available()

## with the mouse the left button is the finger (the engine sends it as a touch); the right button
## orders, the middle one moves the view
func _on_field_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed:
		menu.visible = false
	Settings.stage("tocco sul campo")
	var pc := _pc()
	if e is InputEventMouseButton:
		hands_t = 0.0
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_by_hand()
			dist = clampf(dist * 0.9, DIST_MIN, DIST_MAX)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_by_hand()
			dist = clampf(dist * 1.1, DIST_MIN, DIST_MAX)
		elif pc and mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				rc_down = true
				rc_drag = false
				rc_start = mb.position
				drag_world = _field_point(mb.position)
			elif rc_down:
				rc_down = false
				if rc_drag:
					_drag_end(mb.position)
				else:
					_order_tap(mb.position, _pick(mb.position))
				rc_drag = false
				drag_mode = ""
				view.draw_ghost([], [])
		return
	if e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if mm.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			if pc:
				if rc_down and not rc_drag and mm.position.distance_to(rc_start) > 14.0 and not sel.is_empty():
					rc_drag = true
					drag_mode = "line"
					slow_orders_now()
				if rc_drag:
					_preview(mm.position)
			else:
				yaw -= mm.relative.x * 0.008
		elif mm.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			_by_hand()
			ov_on = false
			if Input.is_key_pressed(KEY_SHIFT):
				yaw -= mm.relative.x * 0.008
			else:
				_pan(mm.relative)
		return
	if e is InputEventScreenTouch:
		var st := e as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
			if touches.size() == 1:
				drag_start = st.position
				drag_world = _field_point(st.position)
				dragging = false
				press_time = Time.get_ticks_msec()
				drag_mode = ""
				long_ready = false
				held_tag = _tag_at(st.position) if not pc else -1
			elif touches.size() == 2:
				_two_start()
				view.draw_ghost([], [])
				drag_mode = "two"
				box_on = false
		else:
			var was_two := drag_mode == "two"
			touches.erase(st.index)
			if touches.is_empty():
				var shown := held_tag >= 0 and info.visible
				if not was_two and not shown:
					if dragging:
						if drag_mode == "box":
							_box_end()
						elif drag_mode in ["line", "move"]:
							_drag_end(st.position)
					else:
						_tap(st.position)
				dragging = false
				drag_mode = ""
				box_on = false
				long_ready = false
				if held_tag >= 0:
					info.show_for(-1)
				held_tag = -1
				view.draw_ghost([], [])
			elif touches.size() == 1:
				drag_mode = "two"
	elif e is InputEventScreenDrag:
		var sd := e as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() >= 2:
			_two_move()
			_pan(sd.relative / touches.size())
			return
		if drag_mode == "two":
			return
		if not dragging and sd.position.distance_to(drag_start) > 14.0:
			dragging = true
			if held_tag >= 0:
				info.show_for(-1)
			held_tag = -1
			var held_ms := Time.get_ticks_msec() - press_time
			var on := _grab(drag_start) if not sim.direct else -1
			if on >= 0 and (not pc or sim.phase == "deploy"):
				drag_mode = "move"
				if not sel.has(on):
					sel = [on]
			elif pc:
				drag_mode = "box"
				box_on = true
				box_a = drag_start
			elif sel.is_empty() or sim.direct:
				drag_mode = "pan"
			elif Settings.line_mode == "drag" or held_ms >= 350:
				drag_mode = "line"
			else:
				drag_mode = "pan"
			if drag_mode in ["line", "move"]:
				slow_orders_now()
		if dragging:
			match drag_mode:
				"pan":
					ov_on = false
					_pan(sd.relative)
				"box":
					box_b = sd.position
				_:
					_preview(sd.position)

## a banner held down (touch) or hovered (mouse) shows the platoon's card; a press that lasts
## says "draw a line now"
func _hover(delta: float) -> void:
	if _pc():
		var hov := get_viewport().gui_get_hovered_control()
		var id := -1
		if hov == hud and not rc_down and not box_on:
			id = _tag_at(get_viewport().get_mouse_position())
		if id == hover_id:
			hover_t += delta
		else:
			hover_id = id
			hover_t = 0.0
		info.show_for(hover_id if hover_id >= 0 and hover_t > 0.3 else -1)
		return
	if touches.size() == 1 and not dragging and drag_mode == "":
		var held := Time.get_ticks_msec() - press_time
		if held_tag >= 0 and held > 450:
			info.show_for(held_tag)
		elif held_tag < 0 and held > 350 and not sel.is_empty() and Settings.line_mode == "press" and not long_ready:
			long_ready = true
			Input.vibrate_handheld(18)

func _pan(rel: Vector2) -> void:
	_by_hand()
	var k := dist / 600.0
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	pivot += (-rt * rel.x + fwd * rel.y) * k * float(svc.stretch_shrink) * 0.5

func _two_start() -> void:
	_by_hand()
	var p := touches.values()
	pinch0 = (p[0] as Vector2).distance_to(p[1])
	twist0 = ((p[1] as Vector2) - (p[0] as Vector2)).angle()

func _two_move() -> void:
	var p := touches.values()
	var a: Vector2 = p[0]
	var b: Vector2 = p[1]
	var d := a.distance_to(b)
	var ang := (b - a).angle()
	if pinch0 > 10.0:
		dist = clampf(dist * pinch0 / maxf(10.0, d), DIST_MIN, DIST_MAX)
	yaw += wrapf(ang - twist0, -PI, PI) * (-1.0 if Settings.camera_invert else 1.0)
	pinch0 = d
	twist0 = ang

## the platoon under a finger (its banner first), never the captain
func _pick(screen: Vector2) -> int:
	var on := _tag_at(screen)
	if on < 0:
		on = _reg_at(_field_point(screen))
	if on >= 0 and sim.regs[on].captain:
		on = -1
	return on

func _tap(screen: Vector2) -> void:
	if sim.direct:
		return
	var on := _pick(screen)
	if on >= 0 and sim.regs[on].side == 0:
		if sim.regs[on].ally:
			_toast(L.t("Alleati: li guida il loro signore."))
		else:
			_select_own(on, _adding())
		return
	if _pc():
		# the left button only chooses: empty ground lets go of the choice, orders are the right button
		if not (Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL)):
			sel.clear()
		return
	_order_tap(screen, on)

## choose a platoon of yours: add (Shift), swap places (deployment), a second tap in a row
## chooses all of its type
func _select_own(id: int, add: bool) -> void:
	Sfx.play("click")
	if swap_mode and sim.phase == "deploy":
		if sel.size() == 1 and sel[0] != id:
			_swap(sel[0], id)
			sel.clear()
			swap_mode = false
			deploy_panel._sync()
		else:
			sel = [id]
		return
	var now := Time.get_ticks_msec()
	if id == last_pick and now - last_pick_t < 420:
		var t: String = sim.regs[id].type
		sel = _mine().filter(func(x): return sim.regs[x].type == t)
		last_pick = -9
		return
	last_pick = id
	last_pick_t = now
	sel = sel.filter(func(x): return not sim.regs[x].captain)
	if add:
		if sel.has(id):
			sel.erase(id)
		else:
			sel.append(id)
	elif sel.size() == 1 and sel[0] == id:
		sel.clear()
	else:
		sel = [id]

## orders of the chosen platoons at a point: a stretch of wall, an enemy, or open ground
func _order_tap(screen: Vector2, on: int) -> void:
	if sim.direct:
		return
	var p := _field_point(screen)
	if on < 0 and sim.siege and sim.def_side == 1 and sim.phase == "battle":
		var throwers: Array = sel.filter(func(id): return sim.regs[id].machine in ["catapult", "trebuchet", "ballista"])
		var seg := _wall_at(screen)
		if seg >= 0 and not throwers.is_empty():
			for id in throwers:
				sim.order_bombard(id, seg)
			_toast(L.t("Le macchine battono la porta") if seg == sim.gate_i else L.t("Le macchine battono quel tratto di mura"))
			Sfx.play("order")
			return
	if sel.is_empty():
		return
	if on >= 0 and sim.regs[on].side == 1 and sim.phase == "battle":
		_remember(sel)
		for id in sel:
			sim.order_attack(id, on, run_mode or sim.regs[id].kind() == "cav")
		_ping(view.centroid(sim.regs[on]), UI.RED)
		Sfx.play("order")
		return
	if sim.phase == "deploy":
		drag_mode = "carry"
		_drag_end(screen)
		drag_mode = ""
		_ping(p, UI.BRASS)
		return
	# move keeping the group's shape
	_remember(sel)
	var c := Vector2.ZERO
	for id in sel:
		c += sim.regs[id].pos
	c /= sel.size()
	var f := (p - c).normalized() if p.distance_to(c) > 6.0 else sim.regs[sel[0]].face
	for id in sel:
		var r: Regiment = sim.regs[id]
		sim.order_move(id, p + (r.pos - c), f if sel.size() > 1 or p.distance_to(r.pos) > 6.0 else r.face, run_mode)
	_ping(p, UI.BRASS)
	Sfx.play("order")

## a ring that spreads where an order was given
var pings: Array = []
func _ping(world: Vector2, col: Color) -> void:
	pings.append({"p": world, "t": 0.0, "col": col})

func _box_end() -> void:
	var r := Rect2(box_a, Vector2.ZERO).expand(box_b)
	var add := Input.is_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_CTRL)
	var picked: Array = []
	for id in tag_pos:
		var reg: Regiment = sim.regs[id]
		if reg.side == 0 and not reg.ally and not reg.captain and reg.is_active() and r.has_point((tag_pos[id] as Vector2) - Vector2(0, 14)):
			picked.append(id)
	if add:
		for id in picked:
			if not sel.has(id):
				sel.append(id)
	else:
		sel = picked
	box_on = false
	if not picked.is_empty():
		Sfx.play("click")

# ---------------------------------------------------------------- undo, swap, presets, camera
func _remember(ids: Array) -> void:
	var snap := {}
	for id in ids:
		var r: Regiment = sim.regs[id]
		snap[id] = {"order": r.order, "tpos": r.tpos, "tface": r.tface, "width": r.width, "run": r.run, "target": r.target,
			"loose": r.loose, "form": r.form, "fire": r.fire_at_will, "ai": r.ai_ctrl, "aim": r.aim.duplicate(),
			"pos": r.pos, "face": r.face, "guard_of": r.guard_of}
	undo_stack.append(snap)
	if undo_stack.size() > 20:
		undo_stack.pop_front()

func _undo() -> void:
	if undo_stack.is_empty():
		return
	var snap: Dictionary = undo_stack.pop_back()
	for id in snap:
		var r: Regiment = sim.regs[id]
		var d: Dictionary = snap[id]
		if sim.phase == "deploy":
			r.form = d["form"]
			r.loose = d["loose"]
			sim.deploy_move(id, d["pos"], d["face"], d["width"])
			continue
		r.order = d["order"]
		r.tpos = d["tpos"]
		r.tface = d["tface"]
		r.width = d["width"]
		r.run = d["run"]
		r.target = d["target"]
		r.loose = d["loose"]
		r.form = d["form"]
		r.fire_at_will = d["fire"]
		r.aim = d["aim"]
		r.guard_of = d["guard_of"]
		if r.ai_ctrl != d["ai"]:
			sim.delegate(id, d["ai"])
	Sfx.play("click")
	_toast(L.t("Ordine annullato"))

func _swap(a: int, b: int) -> void:
	_remember([a, b])
	var ra: Regiment = sim.regs[a]
	var rb: Regiment = sim.regs[b]
	var pa := ra.pos
	var fa := ra.face
	var pb := rb.pos
	var fb := rb.face
	sim.deploy_move(a, pb, fb)
	sim.deploy_move(b, pa, fa)
	Sfx.play("order")
	_toast(L.t("Reparti scambiati"))

func _apply_preset(name: String) -> void:
	var ids := _mine()
	if sim.captain_reg[0] >= 0:
		ids.append(sim.captain_reg[0])
	_remember(ids)
	sim.preset_deploy(0, name)
	sel.clear()
	Sfx.play("order")
	_toast(L.t(DeployPanel.NAMES.get(name, "Classico")))

func _fly_to(p: Vector3, d: float) -> void:
	goal_pivot = p
	goal_dist = clampf(d, DIST_MIN, DIST_MAX)
	flying = true

func _center_on_sel() -> void:
	if sel.is_empty():
		return
	var c := Vector2.ZERO
	for id in sel:
		c += view.centroid(sim.regs[id])
	c /= sel.size()
	ov_on = false
	_fly_to(Vector3(c.x, 0, c.y), dist)
	if sim.phase == "battle" and not Game.tool_mode and sel.size() == _mine().size():
		auto_eye = true

func _toggle_overview() -> void:
	if ov_on:
		ov_on = false
		_fly_to(ov_back.get("p", _home()), float(ov_back.get("d", _home_dist())))
	else:
		ov_back = {"p": pivot, "d": dist}
		ov_on = true
		_fly_to(Vector3(sim.W * 0.5, 0, sim.H * 0.79), DIST_MAX)     # the far edge under the top bar, ours over the cards

const HELP_PC := ["Clic sinistro: sceglie un reparto (Maiusc per aggiungere, due clic: tutti quelli dello stesso tipo)",
	"Trascina col sinistro sul vuoto: scelta ad area",
	"Clic destro: i reparti scelti marciano o attaccano il nemico indicato",
	"Trascina col destro: disegna la linea di battaglia",
	"Tasto centrale oppure WASD e frecce: sposta la visuale. Rotella: zoom. Q ed E: ruota",
	"Schieramento: trascina un reparto col sinistro per spostarlo, virgola e punto lo girano",
	"C carica, H tieni, V avanza, B arretra, R corsa, X ritirata, F formazioni, O tutti gli ordini",
	"Spazio: pausa tattica. + e -: velocità. Tab: vista d'insieme. Invio: alla battaglia",
	"Ctrl+1...9 salva un gruppo, 1...9 lo richiama. Ctrl+Z: annulla l'ultimo ordine. Ctrl+A: tutti",
	"T: ora del giorno (mezzogiorno, pomeriggio, ora d'oro, tramonto). P: finitura dipinta"]
const HELP_TOUCH := ["Tocca uno stendardo o una carta per scegliere un reparto; due tocchi: tutti quelli dello stesso tipo",
	"Schieramento: trascina un reparto, o la sua carta, dove lo vuoi. Il menu a sinistra lo gira e ne cambia la formazione",
	"Con un reparto scelto, trascina sul vuoto: disegni la linea di battaglia",
	"Tocca il terreno: i reparti scelti marciano. Tocca un nemico: lo attaccano",
	"Due dita spostano, avvicinano e ruotano la visuale; con nessun reparto scelto basta un dito",
	"Passa il dito lungo le carte: scegli tutti i reparti che tocchi. Tieni premuta una carta: la aggiungi agli altri",
	"Tieni premuto uno stendardo: scheda del reparto. La freccia in alto annulla l'ultimo ordine"]

func _toggle_help() -> void:
	if help_card != null:
		help_card.queue_free()
		help_card = null
		return
	help_card = Control.new()
	help_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.add_child(help_card)
	help_card.add_child(UI.dim())
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	help_card.add_child(holder)
	var card := UI.panel(Vector2(820, 0))
	holder.add_child(card)
	var v := UI.vbox(8)
	card.add_child(v)
	v.add_child(UI.label(L.t("Comandi di battaglia"), 28, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	for line in (HELP_PC if _pc() else HELP_TOUCH):
		var w := UI.wrap(L.t(line), 18, UI.PARCH)
		v.add_child(w)
	v.add_child(UI.button(L.t("Chiudi"), _toggle_help, 0, 52))

## where a stretch of wall shows on the screen (behind the camera = far off)
func _wall_screen(k: int, up := 0.5) -> Vector2:
	var sg: Dictionary = sim.segs[k]
	var w := view.world((float(sg["x0"]) + float(sg["x1"])) * 0.5, sim.wall_y) + Vector3(0, SiegeView.TALL * up, 0)
	return Vector2(-9999, -9999) if cam.is_position_behind(w) else PixelArt.to_screen(svc, cam.unproject_position(w))

## the stretch of wall under the finger, or -1
func _wall_at(screen: Vector2) -> int:
	var best := -1
	var bd := 52.0
	for k in sim.segs.size():
		var d := _wall_screen(k).distance_to(screen)
		if d < bd:
			bd = d
			best = k
	return best

## wounds of the walls and where our machines are aiming
func _draw_siege_marks() -> void:
	for k in sim.segs.size():
		var sg: Dictionary = sim.segs[k]
		if float(sg["hp"]) <= 0.0 or float(sg["hp"]) >= float(sg["max"]):
			continue
		var p := _wall_screen(k, 1.35)
		var part := float(sg["hp"]) / maxf(1.0, float(sg["max"]))
		tags.draw_rect(Rect2(p - Vector2(22, 3), Vector2(44, 6)), Color(0, 0, 0, 0.65))
		tags.draw_rect(Rect2(p - Vector2(21, 2), Vector2(42.0 * part, 4)), UI.BRASS if part > 0.4 else UI.RED)
	for r in sim.regs:
		if r.side == 0 and r.alive > 0 and r.aim.has("seg") and r.machine != "":
			var seg: int = r.aim["seg"]
			if float(sim.segs[seg]["hp"]) > 0.0:
				Glyph.paint(tags, "target", _wall_screen(seg, 0.7) - Vector2(13, 13), 26.0, UI.BRASS)

## Battle line: the drag from A to B is the front; platoons are spread along it, facing forward.
func _line_plan(screen: Vector2) -> Array:
	var a := drag_world
	var b := _field_point(screen)
	var out: Array = []
	if drag_mode in ["move", "carry"]:
		# they keep their places among themselves: held by the hand, or brought under the finger
		var by := b - a
		if drag_mode == "carry":
			var c := Vector2.ZERO
			for id in sel:
				c += view.centroid(sim.regs[id])
			by = b - c / sel.size()
		var placing := sim.phase == "deploy"
		if placing:
			# at the edge of the zone the whole group stops, nobody is squeezed on his neighbour
			var fix := Vector2.ZERO
			for id in sel:
				var r: Regiment = sim.regs[id]
				var q := sim.deploy_fit(r, r.pos + by, r.face) - (r.pos + by)
				if absf(q.x) > absf(fix.x):
					fix.x = q.x
				if absf(q.y) > absf(fix.y):
					fix.y = q.y
			by += fix
		for id in sel:
			var r: Regiment = sim.regs[id]
			out.append([id, r.pos + by, r.face if placing or by.length() < 6.0 else by.normalized(), -1])
		return out
	var dir := b - a
	var L0 := dir.length()
	if L0 < 3.0:
		return out
	dir /= L0
	var fwd := Vector2(-dir.y, dir.x)
	var camf := Vector2(-sin(yaw), -cos(yaw))
	if fwd.dot(camf) < 0.0:
		fwd = -fwd
	# order platoons along the line by where they stand now
	var ids := sel.duplicate()
	ids.sort_custom(func(x, y): return sim.regs[x].pos.dot(dir) < sim.regs[y].pos.dot(dir))
	var total := 0.0
	for id in ids:
		total += maxf(4.0, sim.regs[id].alive * sim.regs[id].spacing().x / 3.0)
	var gap := 3.0
	var usable := maxf(4.0, L0 - gap * (ids.size() - 1))
	var x := 0.0
	for id in ids:
		var r: Regiment = sim.regs[id]
		var share := maxf(4.0, r.alive * r.spacing().x / 3.0) / total * usable
		var files := clampi(int(share / r.spacing().x) + 1, 1, maxi(1, r.alive))
		var mid := a + dir * (x + share * 0.5)
		out.append([id, mid, fwd, files])
		x += share + gap
	return out

## a platoon (or a line) held at the edge of the screen pulls the view along: with the eye close to a small
## company, the whole field is still within reach of one finger
const EDGE := 76.0
var _finger := Vector2.ZERO

func _edge_pan(delta: float) -> void:
	if not (carrying or rc_drag or (dragging and drag_mode in ["move", "line"])):
		return
	var s := size
	var v := Vector2.ZERO
	if _finger.x < EDGE:
		v.x = -1.0 + _finger.x / EDGE
	elif _finger.x > s.x - EDGE:
		v.x = 1.0 - (s.x - _finger.x) / EDGE
	if _finger.y < EDGE:
		v.y = 1.0 - _finger.y / EDGE
	elif not carrying and _finger.y > tray.global_position.y - EDGE * 0.6:
		v.y = -clampf((_finger.y - tray.global_position.y + EDGE * 0.6) / EDGE, 0.0, 1.0)
	if v.length() < 0.08:
		return
	_by_hand()
	ov_on = false
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	pivot += (rt * v.x + fwd * v.y) * maxf(dist, 50.0) * 0.9 * minf(delta, 0.05)
	_preview(_finger)

func _preview(screen: Vector2) -> void:
	_finger = screen
	var plan := _line_plan(screen)
	var slots: Array = []
	var arr: Array = []
	for pl in plan:
		var r: Regiment = sim.regs[pl[0]]
		var w := r.width
		if pl[3] > 0:
			r.width = pl[3]
		var k := 0
		for i in r.members:
			if sim.sst[i] == 0:
				if k % 2 == 0 or r.alive < 40:
					slots.append(r.slot(k, pl[1], pl[2]))
				k += 1
		r.width = w
		arr.append([pl[1], pl[2]])
	view.draw_ghost(slots, arr)

func _drag_end(screen: Vector2) -> void:
	if drag_mode in ["move", "carry"] and sim.phase == "battle":
		var foe := _pick(screen)
		if foe >= 0 and sim.regs[foe].side == 1:
			_order_tap(screen, foe)          # dropped on an enemy: at them
			return
	var plan := _line_plan(screen)
	if not plan.is_empty():
		_remember(sel)
	for pl in plan:
		sim.order_move(pl[0], pl[1], pl[2], run_mode, pl[3])
	if not plan.is_empty():
		Sfx.play("order")

# ---------------------------------------------------------------- end
func _show_end() -> void:
	if end_panel:
		return
	var res := sim.results()
	end_panel = Control.new()
	end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(end_panel)
	end_panel.add_child(UI.dim())
	var p := UI.panel(Vector2(760, 0))
	var v := UI.vbox(10)
	p.add_child(v)
	var won: bool = res["winner"] == 0
	v.add_child(UI.label(L.t("Vittoria") if won else L.t("Sconfitta"), 44, UI.BRASS if won else UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
	var lost0 := 0
	for x in res["lost"][0].values():
		lost0 += x
	var lost1 := 0
	for x in res["lost"][1].values():
		lost1 += x
	var sh := UI.hbox(30)
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.add_child(UI.stat("sword", str(lost1), L.t("nemici caduti")))
	sh.add_child(UI.stat("people", str(lost0), L.t("nostre perdite")))
	sh.add_child(UI.stat("hourglass", "%d:%02d" % [int(res["ticks"]) / 600, (int(res["ticks"]) / 10) % 60], L.t("durata")))
	if sim.captain_reg[0] >= 0:
		sh.add_child(UI.stat("captain", str(int(res["cap_kills"])), L.t("colpi a segno del capitano")))
	v.add_child(sh)
	v.add_child(UI.section(L.t("I reparti")))
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 26)
	for hd in ["Reparto", "Schierati", "In piedi", "Nemici abbattuti"]:
		g.add_child(UI.label(L.t(hd), 15, UI.MUTED))
	for row in res["per_reg"]:
		g.add_child(UI.label(L.unit_name(row[0]) + ("  (" + L.t("alleati") + ")" if row[4] else ""), 17))
		g.add_child(UI.label(str(row[1]), 17))
		g.add_child(UI.label(str(row[2]), 17, UI.PARCH if int(row[2]) > int(row[1]) / 2 else UI.RED.lightened(0.3)))
		g.add_child(UI.label(str(row[3]), 17, UI.BRASS))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(720, mini(260, 30 + 26 * res["per_reg"].size()))
	sc.add_child(g)
	v.add_child(sc)
	if int(res.get("hill", -1)) >= 0:
		v.add_child(UI.label(L.t("Il colle è rimasto a noi") if int(res["hill"]) == 0 else L.t("Il colle è rimasto al nemico"), 18, UI.GREEN.lightened(0.2) if int(res["hill"]) == 0 else UI.RED.lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER))
	if res["captain_dead"][0]:
		v.add_child(UI.label(L.t("Il capitano è ferito gravemente"), 20, UI.RED, HORIZONTAL_ALIGNMENT_CENTER))
	if Game.battle_from == "campaign":
		v.add_child(UI.label(L.t("Bottino, prigionieri ed esperienza si contano sulla mappa."), 15, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var b := UI.primary(L.t("Continua"), func(): Game.battle_finished(res))
	v.add_child(b)
	end_panel.add_child(UI.center(p))
	Sfx.play("horn" if won else "drum", 1.0)

func _ask_quit() -> void:
	if sim.phase == "over":
		return
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel()
	var v := UI.vbox(12)
	p.add_child(v)
	v.add_child(UI.label(L.t("Ritirarsi dal campo?"), 28, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UI.label(L.t("Le truppe fuggono e la battaglia è persa."), 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
	var h := UI.hbox(12)
	h.add_child(UI.button(L.t("Resta"), func(): box.queue_free()))
	h.add_child(UI.button(L.t("Ritirata"), func():
		box.queue_free()
		for r in sim.regs:
			if r.side == 0 and r.alive > 0 and r.mstate < Regiment.M.ROUTING:
				r.mstate = Regiment.M.ROUTING
		if sim.phase == "deploy":
			sim.start()))
	v.add_child(h)
	box.add_child(UI.center(p))
