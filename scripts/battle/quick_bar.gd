class_name QuickBar
extends HBoxContainer
## The one bar of orders, over the platoon cards: when something is chosen, the four orders given most
## (charge, hold, formation, fall back) and "more" (the full panel), one tap each; then, in the same row,
## the arms of the chosen platoons and the siege orders (CommandBar, added as the last child).

var screen: Control
var forms: PanelContainer
var keys: Array = []

func setup(p_screen: Control) -> void:
	screen = p_screen
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pc: bool = screen._pc()
	var rows := [["charge", "Carica", screen._o_charge, "C"], ["hold", "Tieni", screen._o_hold, "H"],
		["square", "Formazione", toggle_forms, "F"], ["retreat", "Arretra", screen._o_step.bind(-18.0), "B"],
		["flag", "Altro", screen._toggle_fan, ""]]
	for row in rows:
		var k := TouchKey.make(row[0], L.t(row[1]), Vector2(116, 56))
		var cb: Callable = row[2]
		k.down.connect(func():
			screen.slow_orders_now()
			cb.call()
			if cb != toggle_forms and cb != screen._toggle_fan:
				Sfx.play("order")
				close_forms())
		if pc:
			k.keycap = row[3]
		add_child(k)
		keys.append(k)
	# the formations
	forms = UI.card(8, Color(0.06, 0.05, 0.045, 0.94))
	forms.visible = false
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	forms.add_child(g)
	for it in [["line", "Linea", "linea"], ["tight", "Serrata", "serrata"], ["loose", "Sparsa", "sparsa"], ["ring", "Cerchio", "cerchio"],
			["square", "Quadrato", "quadrato"], ["wedge", "Cuneo", "cuneo"], ["column", "Colonna", "colonna"]]:
		var f: String = it[2]
		g.add_child(UI.tile(it[0], L.t(it[1]), func():
			screen._form(f)
			Sfx.play("order")
			close_forms(), 96, 70))
	forms.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	forms.offset_left = 128; forms.offset_right = -128
	forms.offset_top = -318; forms.offset_bottom = -172
	forms.mouse_filter = Control.MOUSE_FILTER_STOP

func toggle_forms() -> void:
	forms.visible = not forms.visible
	screen.slow_orders_now()

func close_forms() -> void:
	forms.visible = false

func refresh() -> void:
	var live: bool = screen.sim.phase == "battle" and not screen.sim.direct and screen.sim.winner < 0
	var chosen: bool = live and not screen.sel.is_empty()
	for k in keys:
		k.visible = chosen
	var extra: bool = screen.cmd_bar != null and screen.cmd_bar.visible and screen.cmd_bar.get_child_count() > 0
	visible = chosen or (live and extra)
	if not chosen:
		forms.visible = false
