class_name LookEditor
extends Control
## Making the captain: on the left the man or woman alive on a little stage (CaptainStage), to turn
## with a finger and to look at from nearer; on the right the choices, in tabs. `extra` adds tabs in front (name and story for a new campaign).

signal changed

const VIEWS := [["volto", "Volto"], ["figura", "Figura"], ["cavallo", "A cavallo"]]
const TABS := [["viso", "Viso"], ["capelli", "Capelli"], ["abiti", "Abiti"], ["stemma", "Stemma"], ["destriero", "Destriero"]]
const PREVIEW := Vector2(440, 500)

var look := {}
var extra: Array = []          # [[key, label, Callable(VBoxContainer)]]
var tab := ""
var view := "volto"
var yaw := 0.35
var stage: CaptainStage
var _right: VBoxContainer
var _views: HBoxContainer
var _dice := 0

func setup(p_look: Dictionary, p_extra: Array = []) -> void:
	look = Aspetto.fix(p_look)
	extra = p_extra
	tab = extra[0][0] if not extra.is_empty() else "viso"

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(1220, 570)
	var h := UI.hbox(14)
	add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.add_child(_preview())
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Ornate.inset(14))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# wide enough for the widest page: the stage must not change size from one tab to the next
	card.size_flags_stretch_ratio = 1.65
	h.add_child(card)
	_right = UI.vbox(10)
	card.add_child(_right)
	_rebuild()

# ---------------------------------------------------------------- the figure
func _preview() -> Control:
	var col := UI.vbox(8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UI.grad_box(Color(0.20, 0.25, 0.34), Color(0.07, 0.065, 0.06), UI.BRASS, 10, 2, 3))
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(frame)
	stage = CaptainStage.new()
	stage.setup(look, view, yaw)
	stage.custom_minimum_size = PREVIEW
	stage.turned.connect(func(y: float): yaw = y)
	frame.add_child(stage)
	_views = UI.hbox(6)
	col.add_child(_views)
	_view_row()
	return col

func _view_row() -> void:
	for ch in _views.get_children():
		ch.queue_free()
	for v in VIEWS:
		var k: String = v[0]
		var b := UI.pill(L.t(v[1]), func():
			view = k
			yaw = _facing(k)
			_view_row()
			_model(), view == k, 0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_views.add_child(b)
	_views.add_child(UI.icon_button("dice", _random, 52.0, L.t("A caso")))

## the stage follows the view, the way he faces and the look; `choice` is what was just chosen
func _model(choice := "") -> void:
	stage.see(view, yaw)
	stage.put_on(look, choice)

func _random() -> void:
	_dice += 1
	look = Aspetto.random(int(Time.get_ticks_usec() % 100000) + _dice * 977, int(look["f"]))
	_touch("dice")

func _touch(choice := "") -> void:
	look = Aspetto.fix(look)
	_rebuild()
	_model(choice)
	changed.emit()

func _set_part(key: String, v: int) -> void:
	look[key] = v
	# a new choice is looked at from where it can be seen
	if key in ["horse", "bard"] and view != "cavallo":
		view = "cavallo"
		yaw = _facing(view)
		_view_row()
	elif key in ["skin", "eyes", "mark", "hair", "tint", "beard", "hat"] and view != "volto":
		view = "volto"
		yaw = _facing(view)
		_view_row()
	elif key in ["armour", "cloak", "color", "accent", "emblem"] and view == "volto":
		view = "figura"
		yaw = _facing(view)
		_view_row()
	_touch(key)

## how each view first turns him: the shield and its arms toward the eye
static func _facing(v: String) -> float:
	return {"volto": 0.35, "figura": -0.5, "cavallo": -0.85}[v]

# ---------------------------------------------------------------- the choices
func _rebuild() -> void:
	for ch in _right.get_children():
		_right.remove_child(ch)
		ch.queue_free()
	var top := UI.hbox(5)
	_right.add_child(top)
	var all: Array = []
	for e in extra:
		all.append([e[0], e[1]])
	all.append_array(TABS)
	for t in all:
		var k: String = t[0]
		var b := UI.pill(L.t(t[1]), func():
			tab = k
			_rebuild(), tab == k, 0, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(b)
	var body := UI.vbox(10)
	_right.add_child(body)
	for e in extra:
		if e[0] == tab:
			e[2].call(body)
			return
	match tab:
		"viso":
			_pick(body, "Sesso", "f", ["Uomo", "Donna"])
			_swatches(body, "Carnagione", "skin", Aspetto.SKINS)
			_swatches(body, "Occhi", "eyes", Aspetto.EYES)
			_arrows(body, "Segni particolari", "mark", Aspetto.MARKS)
		"capelli":
			_arrows(body, "Taglio", "hair", Aspetto.HAIRS)
			_swatches(body, "Colore", "tint", Aspetto.TINTS)
			if int(look["f"]) == 0:
				_arrows(body, "Barba", "beard", Aspetto.BEARDS)
		"abiti":
			_arrows(body, "Copricapo", "hat", Aspetto.HATS)
			_arrows(body, "Armatura", "armour", Aspetto.ARMOURS)
			var cloaks: Array = [Color(0, 0, 0, 0)]
			cloaks.append_array(Aspetto.COLOURS)
			_swatches(body, "Mantello", "cloak", cloaks)
		"stemma":
			_swatches(body, "Colore della compagnia", "color", Aspetto.COLOURS)
			_swatches(body, "Secondo colore", "accent", Aspetto.ACCENTS)
			_emblems(body)
			body.add_child(UI.wrap(L.t("Colori e stemma sono quelli di tutta la compagnia: bandiere, scudi e giubbe."), 16, UI.MUTED))
		"destriero":
			_swatches(body, "Manto", "horse", Aspetto.COATS, Aspetto.HORSES)
			_arrows(body, "Bardatura", "bard", Aspetto.BARDS)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(gap)
	_right.add_child(UI.wrap(L.t("Trascina il capitano per girarlo; con due dita o con la rotella ti avvicini."), 16, UI.MUTED))

func _line(body: VBoxContainer, title: String) -> HBoxContainer:
	body.add_child(UI.label(L.t(title), 18, UI.BRASS))
	var h := UI.hbox(8)
	body.add_child(h)
	return h

func _pick(body: VBoxContainer, title: String, key: String, names: Array) -> void:
	var h := _line(body, title)
	for i in names.size():
		var v := i
		h.add_child(UI.pill(L.t(names[i]), func(): _set_part(key, v), int(look[key]) == i, 150, 48))

func _arrows(body: VBoxContainer, title: String, key: String, names: Array) -> void:
	var h := _line(body, title)
	var n := names.size()
	h.add_child(UI.button("<", func(): _set_part(key, posmod(int(look[key]) - 1, n)), 64, 48))
	var l := UI.label("%s   %d/%d" % [L.t(names[int(look[key])]), int(look[key]) + 1, n], 20, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size = Vector2(300, 48)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	h.add_child(UI.button(">", func(): _set_part(key, posmod(int(look[key]) + 1, n)), 64, 48))

func _swatches(body: VBoxContainer, title: String, key: String, colours: Array, names: Array = []) -> void:
	var named: String = "" if names.is_empty() else ":  " + L.t(names[int(look[key])])
	body.add_child(UI.label(L.t(title) + named, 18, UI.BRASS))
	var g := GridContainer.new()
	g.columns = 11
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	body.add_child(g)
	for i in colours.size():
		var v := i
		var col: Color = colours[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(54, 48)
		b.focus_mode = Control.FOCUS_NONE
		var box := StyleBoxFlat.new()
		box.bg_color = col if col.a > 0.0 else Color(0.1, 0.09, 0.08)
		box.set_corner_radius_all(8)
		box.set_border_width_all(4 if int(look[key]) == i else 1)
		box.border_color = Color(1.0, 0.9, 0.55) if int(look[key]) == i else Color(0, 0, 0, 0.55)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, box)
		if col.a == 0.0:
			b.text = L.t("No")
		b.pressed.connect(func():
			Sfx.play("click")
			_set_part(key, v))
		g.add_child(b)

func _emblems(body: VBoxContainer) -> void:
	body.add_child(UI.label(L.t("Insegna") + ":  " + L.t(Aspetto.EMBLEMS[int(look["emblem"])]), 18, UI.BRASS))
	var g := GridContainer.new()
	g.columns = 10
	g.add_theme_constant_override("h_separation", 6)
	body.add_child(g)
	for i in Aspetto.EMBLEMS.size():
		var v := i
		var shown := look.duplicate()
		shown["emblem"] = i
		var b := UI.pill("", func(): _set_part("emblem", v), int(look["emblem"]) == i, 66, 70)
		var c := Coat.of(shown, 52)
		c.position = Vector2(7, 9)
		c.size = Vector2(52, 52)
		b.add_child(c)
		g.add_child(b)
