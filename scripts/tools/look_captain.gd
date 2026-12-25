extends Node
## The making of the captain, frame by frame, with real clicks on the real screen: does he ever leave
## the stage, does anything jump?
## xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 12 -- --captain=DIR [--only=volto-cavallo,...] [--every=N] [--quality=0..2] [--slow=S]
## --slow: every figure takes at least S seconds to be made, as on a slow phone
## Every sequence gives its frames (NAME_000.jpg ...) and one sheet of them (NAME.png).

const SEQ := {
	# name: [view and tab to start from, what is pressed (see _press), frames after]
	"volto-cavallo": [["view:Volto", "tab:Viso"], ["view:A cavallo"], 28],
	"figura-cavallo": [["view:Figura", "tab:Abiti"], ["view:A cavallo"], 28],
	"cavallo-volto": [["view:A cavallo", "tab:Viso"], ["view:Volto"], 28],
	"manto": [["view:Figura", "tab:Destriero"], ["set:horse:3"], 28],
	"bardatura": [["view:Volto", "tab:Destriero"], ["set:bard:2"], 28],
	"dado": [["view:A cavallo", "tab:Abiti"], ["dice"], 20],
	"tocchi": [["view:Figura", "tab:Abiti"], ["set:armour:0", "set:armour:1", "set:cloak:4", "set:hat:6"], 24],
	# the whole screen, a little of everything: only when asked for
	"film": [["view:Volto", "tab:Viso"], ["wait:20", "set:beard:4", "wait:26", "view:Figura", "tab:Abiti", "wait:20", "set:armour:1", "wait:34", "tab:Stemma", "set:color:1", "wait:18",
		"set:emblem:7", "wait:22", "view:A cavallo", "tab:Destriero", "wait:58", "set:horse:1", "wait:24", "view:Volto", "wait:24"], 2],
	# the choices that only the face shows
	"occhi": [["view:Volto", "tab:Viso"], ["set:eyes:2", "set:mark:1"], 8],
	"trascina": [["view:Figura", "tab:Abiti"], ["drag"], 20],
}

var out := "/tmp/captain"
var only: Array = []
var every := 1
var ed: Control
var thumbs: Array = []
var count := 0
var tag := ""
var empty := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		if a.begins_with("--every="):
			every = maxi(1, int(a.substr(8)))
		if a.begins_with("--quality="):
			# as `Settings.apply_quality`, without writing it down
			Settings.quality = int(a.substr(10))
			Settings.shadows = bool(Settings.QUALITY[Settings.quality]["shadows"])
			Arch.spare = Settings.quality == 0
	run()

func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		get_viewport().push_input(e, true)

func _button(text: String) -> void:
	for b: Button in ed.find_children("*", "Button", true, false):
		if b.text == L.t(text) and b.is_visible_in_tree():
			_click(b.get_global_rect().get_center())
			return
	print("captain: FAIL no button ", text)

func _stage() -> Control:
	return ed.stage

func _press(what: String) -> void:
	var p := what.split(":")
	match p[0]:
		"view", "tab":
			_button(p[1])
		"set":
			ed._set_part(p[1], int(p[2]))
		"wait":
			for k in int(p[1]):
				await _frame()
		"dice":
			seed(5)
			ed._random()
		"drag":
			var c := _stage().get_global_rect().get_center()
			for k in 9:
				var at := c + Vector2(22 * k, 0)
				if k == 0 or k == 8:
					var e := InputEventScreenTouch.new()
					e.pressed = k == 0
					e.position = at
					get_viewport().push_input(e, true)
				else:
					var e := InputEventScreenDrag.new()
					e.relative = Vector2(22, 0)
					e.velocity = Vector2(260, 0)
					e.position = at
					get_viewport().push_input(e, true)
				await _frame()

## whoever plays him now has a body, and his head is inside the picture
func _on_stage() -> bool:
	var st: CaptainStage = ed.stage
	for f: CaptainStage.Figure in [st.man, st.rider]:
		if f.visible and f.now.mesh != null and f.now.mesh.get_surface_count() > 0:
			var head := f.global_transform * Vector3(0, 2.32 if f == st.rider else 1.6, -0.06)
			if not st.cam.is_position_behind(head) and Rect2(Vector2.ZERO, st.vp.size).has_point(st.cam.unproject_position(head)):
				return true
	return false

func _frame() -> void:
	await RenderingServer.frame_post_draw
	count += 1
	if not _on_stage():
		empty += 1
		print("captain: FAIL %s, frame %d: he is not on the stage" % [tag, count])
	if count % every != 0:
		return
	var img := get_viewport().get_texture().get_image()
	if tag != "film":
		img = img.get_region(Rect2i(_stage().get_global_rect()))
	img.save_jpg("%s/%s_%03d.jpg" % [out, tag, count], 0.9)
	img.resize(int(img.get_width() * 0.42), int(img.get_height() * 0.42), Image.INTERPOLATE_BILINEAR)
	thumbs.append(img)

func _sheet() -> void:
	if thumbs.is_empty():
		return
	var w: int = thumbs[0].get_width() + 4
	var h: int = thumbs[0].get_height() + 4
	var cols := 9
	var sheet := Image.create(w * cols, h * ceili(thumbs.size() / float(cols)), false, thumbs[0].get_format())
	for k in thumbs.size():
		sheet.blit_rect(thumbs[k], Rect2i(Vector2i.ZERO, thumbs[k].get_size()), Vector2i((k % cols) * w, (k / cols) * h))
	sheet.save_png("%s/%s.png" % [out, tag])
	thumbs.clear()

func run() -> void:
	var tree := get_tree()
	Game.goto("newgame")
	while Game.screen == null or Game.where != "newgame":
		await tree.process_frame
	ed = Game.screen.editor
	# until the waiting page has gone, no click gets through
	for k in 25:
		await tree.process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slow="):
			ed.stage.slow = float(a.substr(7))
	for n: String in SEQ:
		if n == "film" and not n in only or not only.is_empty() and not n in only:
			continue
		var s: Array = SEQ[n]
		tag = n
		count = 0
		for p in s[0]:
			_press(p)
			await tree.process_frame
		for k in 30:
			await tree.process_frame
		await _frame()
		for p in s[1]:
			var t0 := Time.get_ticks_usec()
			await _press(p)
			print("captain: %s, %s took %.0f ms" % [n, p, (Time.get_ticks_usec() - t0) / 1000.0])
			await _frame()
		for k in int(s[2]):
			await _frame()
		_sheet()
		var vp: SubViewport = ed.stage.vp
		print("captain: %s done, %d triangles, %d calls" % [n, vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
			+ vp.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
	print("captain: %d frames without him" % empty)
	tree.quit()
