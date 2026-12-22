class_name Honour
extends Control
## The moments a company remembers, given the whole screen for two breaths: men who rise in rank (the old
## figure turns and it is the new one), the captain who gains a level. A tap sends it away.

const HOLD := 2.6

var _t := 0.0
var _swap := 0.62               # when the figure turns
var _turned := false
var _pic: TextureRect
var _frame: Control
var _before: Texture2D
var _after: Texture2D
var _words: Control
var _going := false

## `n` men of one kind become another
static func promoted(root: Node, from: String, to: String, n: int) -> void:
	var h := Honour.new()
	h._before = Portraits.unit(from, 220, 260)
	h._after = Portraits.unit(to, 220, 260)
	h._build(L.t("Promossi!"), "%d  %s" % [n, L.unit_name(from)], L.unit_name(to), true)
	root.add_child(h)

## the captain has gained a level
static func level(root: Node, c: Campaign) -> void:
	var h := Honour.new()
	h._after = Portraits.captain(c.hero["look"], 256)
	h._before = h._after
	h._swap = 0.3
	h._build(L.t("Livello %d") % int(c.hero["lvl"]), str(c.hero.get("name", "")), L.t("Un talento da scegliere, più uomini da comandare"), false)
	root.add_child(h)

func _build(title: String, line1: String, line2: String, arrow: bool) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 60
	var mid := UI.vbox(8)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame = Control.new()
	_frame.custom_minimum_size = Vector2(240, 280)
	_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic = TextureRect.new()
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pic.texture = _before
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(_pic)
	mid.add_child(_frame)
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UI.label(title, 40, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	if arrow:
		var row := UI.hbox(12)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(UI.label(line1, 21, UI.MUTED))
		row.add_child(UI.engraved("up", 24))
		row.add_child(UI.label(line2, 23, UI.PARCH))
		v.add_child(row)
	else:
		v.add_child(UI.label(line1, 23, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UI.label(line2, 18, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_words = v
	v.modulate.a = 0.0
	mid.add_child(v)
	var box := UI.center(mid)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

func _ready() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	Sfx.play("whoosh", 0.5)

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed and _t > 0.3:
		_leave()

func _leave() -> void:
	if _going:
		return
	_going = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.22)
	tw.tween_callback(queue_free)

func _process(delta: float) -> void:
	_t += minf(delta, 0.1)
	_pic.pivot_offset = _frame.size * 0.5
	# he comes forward, turns on himself like a card, and stands there as what he has become
	var turn := clampf((_t - _swap) / 0.36, 0.0, 1.0)
	var wide := absf(cos(turn * PI)) if _before != _after else 1.0
	var grow := 0.8 + 0.2 * smoothstep(0.0, 0.25, _t) + 0.14 * sin(PI * clampf((_t - _swap - 0.18) / 0.5, 0.0, 1.0))
	_pic.scale = Vector2(maxf(0.03, wide) * grow, grow)
	if turn >= 0.5 and not _turned:
		_turned = true
		_pic.texture = _after
		Sfx.play("honour", 0.9)
		var tw := _words.create_tween()
		tw.tween_property(_words, "modulate:a", 1.0, 0.25)
	if _t > _swap + HOLD:
		_leave()
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.035, 0.03, 0.80))
	var at := _frame.global_position - global_position + _frame.size * 0.5
	var k := smoothstep(_swap, _swap + 0.5, _t)
	if k <= 0.03:
		return
	# rays of brass turning slowly behind him
	for q in 14:
		var a := q * TAU / 14.0 + _t * 0.22
		var far := (250.0 + 70.0 * (q % 2)) * k
		var w := 0.085
		var tip := Color(UI.BRASS, 0.0)
		var root := Color(UI.BRASS, 0.30)
		draw_polygon(PackedVector2Array([at, at + Vector2.from_angle(a - w) * far, at + Vector2.from_angle(a + w) * far]), PackedColorArray([root, tip, tip]))
	# the ring that opens when he turns, and sparks
	var open := clampf((_t - _swap - 0.18) / 0.7, 0.0, 1.0)
	if open > 0.0 and open < 1.0:
		draw_arc(at, 60.0 + 240.0 * open, 0, TAU, 72, Color(1.0, 0.9, 0.62, 0.7 * (1.0 - open)), 5.0 * (1.0 - open) + 1.0, true)
		for q in 22:
			var a := q * 2.39996
			var r := (90.0 + 150.0 * fmod(q * 0.618, 1.0)) * (1.0 - pow(1.0 - open, 2.0))
			var p := at + Vector2.from_angle(a) * r + Vector2(0, 90.0 * open * open)
			draw_circle(p, 3.6 * (1.0 - open) + 0.6, Color(1.0, 0.85, 0.5, 1.0 - open))
