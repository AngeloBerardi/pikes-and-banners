class_name QuickBar
extends HBoxContainer
## The one bar of orders, over the platoon cards, for the chosen platoons. Before the battle: turn,
## widen, narrow, formation. In battle: the orders given most, the full panel, then, in the same row,
## the arms of the chosen platoons and the siege orders (CommandBar, added as the last child).

const KEY := Vector2(80, 64)

var screen: Control
var forms: PanelContainer
var keys: Array = []             # battle
var line_keys: Array = []        # deployment
var run_key: TouchKey

func setup(p_screen: Control) -> void:
	screen = p_screen
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for row in [["turn_l", "Gira a sinistra", screen._d_turn.bind(-1), ","], ["turn_r", "Gira a destra", screen._d_turn.bind(1), "."],
			["wide", "Allarga", screen._o_width.bind(1), ""], ["narrow", "Stringi", screen._o_width.bind(-1), ""],
			["square", "Formazione", toggle_forms, "F"], ["x", "Nessuno", _none, ""]]:
		line_keys.append(_order(row))
	for row in [["charge", "Carica", screen._o_charge, "C"], ["hold", "Tieni", screen._o_hold, "H"],
			["up", "Avanza", screen._o_step.bind(22.0), "V"], ["retreat", "Arretra", screen._o_step.bind(-18.0), "B"],
			["run", "Corsa", screen._o_run, "R"], ["square", "Formazione", toggle_forms, "F"],
			["flag", "Ordini", screen._toggle_fan, "O"], ["x", "Nessuno", _none, ""]]:
		keys.append(_order(row))
	run_key = keys[4]
	_build_forms()

func _none() -> void:
	screen.sel.clear()

func _order(row: Array) -> TouchKey:
	var k := TouchKey.make(row[0], L.t(row[1]), KEY)
	k.stacked = true
	var cb: Callable = row[2]
	k.down.connect(func():
		screen.slow_orders_now()
		cb.call()
		if cb != toggle_forms and cb != screen._toggle_fan:
			close_forms())
	if screen._pc():
		k.keycap = row[3]
	add_child(k)
	return k

func _build_forms() -> void:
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
	forms.offset_top = -330; forms.offset_bottom = -184
	forms.mouse_filter = Control.MOUSE_FILTER_STOP

func toggle_forms() -> void:
	forms.visible = not forms.visible
	screen.slow_orders_now()

func close_forms() -> void:
	forms.visible = false

func refresh() -> void:
	var sim: BattleSim = screen.sim
	var live: bool = sim.phase == "battle" and not sim.direct and sim.winner < 0
	var placing: bool = sim.phase == "deploy" and not screen.deploy_panel.visible
	var some: bool = not screen.sel.is_empty()
	for k in keys:
		k.visible = live and some
	for k in line_keys:
		k.visible = placing and some
	run_key.lit = screen.run_mode
	# while you deploy, the right of the row belongs to "to battle!"
	offset_right = -480.0 if sim.phase == "deploy" else -10.0
	var extra: bool = screen.cmd_bar != null and screen.cmd_bar.visible and screen.cmd_bar.get_child_count() > 0
	visible = (some and (live or placing)) or (live and extra)
	if not some or not (live or placing):
		forms.visible = false
