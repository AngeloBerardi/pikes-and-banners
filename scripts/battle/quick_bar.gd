class_name QuickBar
extends PanelContainer
## The orders, all of them, on the left under the thumb. The cards at the bottom say WHO; here one says
## WHAT: a fixed menu (move, formation, front, moves; ready-made lines before the battle) and, beside
## it, the keys of the chosen entry, which stay open while you give orders. The title says who will obey.

const KEY := Vector2(90, 60)
const MENU := {"plans": ["map", "Schieramenti"], "move": ["charge", "Muovi"], "forms": ["square", "Formazione"], "front": ["face", "Fronte"], "moves": ["star", "Mosse"]}
const SIGNS := {"d_left": "turn_l", "d_right": "turn_r", "d_back": "face", "block": "square", "wait": "bow"}

var screen: Control
var cat := "move"                # the entry open now ("" = only the menu)
var pages := {}                  # entry -> its keys
var rail := {}                   # entry -> its key in the menu
var keys := {}                   # every order by name
var title: Label
var moves_box: GridContainer

func setup(p_screen: Control) -> void:
	screen = p_screen
	add_theme_stylebox_override("panel", UI.sb(Color(0.06, 0.05, 0.045, 0.88), UI.BRASS_D, 2, 6, 8))
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var v := UI.vbox(6)
	add_child(v)
	title = UI.label("", 17, UI.BRASS)
	title.clip_text = true
	v.add_child(title)
	var h := UI.hbox(8)
	v.add_child(h)
	var menu := UI.vbox(6)
	h.add_child(menu)
	for id in MENU:
		var k := TouchKey.make(MENU[id][0], L.t(MENU[id][1]), KEY)
		k.stacked = true
		k.down.connect(open.bind(id))
		menu.add_child(k)
		rail[id] = k
	if screen._pc():
		rail["forms"].keycap = "F"
		rail["move"].keycap = "O"
	_page(h, "move", [["charge", "Carica", screen._o_charge, "C"], ["hold", "Tieni", screen._o_hold, "H"],
		["up", "Avanza", screen._o_step.bind(22.0), "V"], ["back", "Arretra", screen._o_step.bind(-18.0), "B"],
		["run", "Corsa", screen._o_run, "R"], ["captain", "Seguimi", screen._o_follow],
		["retreat", "Ritirata", screen._o_retreat, "X"], ["ai", "Affida al campo", _trust]])
	_page(h, "forms", [["line", "Linea", _form.bind("linea")], ["tight", "Serrata", _form.bind("serrata")],
		["loose", "Sparsa", _form.bind("sparsa")], ["column", "Colonna", _form.bind("colonna")],
		["wedge", "Cuneo", _form.bind("cuneo")], ["ring", "Cerchio", _form.bind("cerchio")],
		["block", "Quadrato", _form.bind("quadrato")], ["wide", "Allarga", screen._o_width.bind(1)], ["narrow", "Stringi", screen._o_width.bind(-1)]])
	_page(h, "front", [["d_left", "Gira a sinistra", _turn.bind(-1), ","], ["d_right", "Gira a destra", _turn.bind(1), "."],
		["target", "Verso il nemico", screen._o_face_enemy], ["d_back", "Dietro front", screen._o_turn.bind(PI)]])
	moves_box = _page(h, "moves", [["wait", "Tiro a comando", _fire]])
	refresh()

func _page(where: Control, id: String, rows: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for row in rows:
		g.add_child(_order(row))
	where.add_child(g)
	pages[id] = g
	return g

func _order(row: Array) -> TouchKey:
	var k := TouchKey.make(SIGNS.get(row[0], row[0]), L.t(row[1]), KEY)
	k.stacked = true
	var cb: Callable = row[2]
	k.down.connect(func():
		screen.slow_orders_now()
		cb.call()
		Sfx.play("order"))
	if screen._pc() and row.size() > 3:
		k.keycap = row[3]
	keys[row[0]] = k
	return k

func _form(f: String) -> void:
	screen._form(f)

func _turn(d: int) -> void:
	if screen.sim.phase == "deploy":
		screen._d_turn(d)
	else:
		screen._o_turn(d * PI / 4.0)

## the shooters wait for the word, or shoot as they please
func _fire() -> void:
	screen._o_fire_mode(_all(func(r): return not r.fire_at_will))

## the chosen platoons fight on their own, or come back under your orders
func _trust() -> void:
	screen._o_ai(not _all(func(r): return r.ai_ctrl))

func _all(what: Callable) -> bool:
	return not screen.sel.is_empty() and screen.sel.all(func(id): return what.call(screen.sim.regs[id]))

## a second tap on the open entry closes it: the field is free, the menu stays
func open(id: String) -> void:
	cat = "" if cat == id else id
	screen.slow_orders_now()
	refresh()

## who will obey, in words: the platoon, the arm, or how many
func _who() -> String:
	var ids: Array = screen.sel
	if ids.is_empty():
		return ""
	if ids.size() == 1:
		var r: Regiment = screen.sim.regs[ids[0]]
		return L.t("Capitano") if r.captain else L.unit_name(r.type)
	if screen._same(ids, screen._mine()):
		return L.t("Tutti")
	for g in RegCard.KINDS:
		if screen._same(ids, screen._of_kind(RegCard.KINDS[g])):
			return L.t({-2: "Fanti", -3: "Tiratori", -4: "Cavalli"}[g])
	return L.t("%d reparti") % ids.size()

func refresh() -> void:
	var sim: BattleSim = screen.sim
	var live: bool = sim.phase == "battle" and not sim.direct and sim.winner < 0
	var placing: bool = sim.phase == "deploy"
	var some: bool = not screen.sel.is_empty()
	var bar: CommandBar = screen.cmd_bar
	var arms: int = bar.get_child_count() if bar != null and live else 0
	var can := {"plans": placing, "move": live and some, "forms": some, "front": some, "moves": live and (some or arms > 0)}
	visible = live and (some or arms > 0) or placing
	if not visible:
		return
	# an entry that has no sense now gives way to one that has
	if cat != "" and not can.get(cat, false):
		cat = "" if placing and not some else ("move" if can["move"] else ("forms" if can["forms"] else "moves"))
	elif placing and some and cat == "plans" and not screen.swap_mode:
		cat = ""                                    # while you place them the field stays free
	for id in rail:
		rail[id].visible = can[id]
		rail[id].lit = cat == id
	for id in pages:
		pages[id].visible = cat == id
	keys["target"].visible = live
	keys["wait"].visible = some and screen.sel.any(func(id): return sim.regs[id].kind() == "archer")
	keys["run"].lit = screen.run_mode
	keys["wait"].lit = _all(func(r): return not r.fire_at_will)
	keys["ai"].lit = _all(func(r): return r.ai_ctrl)
	# how many arms are ready, on the entry itself: no need to open it to know
	var ready := 0
	for k in (bar.get_children() if arms > 0 else []):
		ready += 1 if not k.enabled.is_valid() or k.enabled.call() else 0
	rail["moves"].badge = str(ready) if ready > 0 else ""
	# a finger drawing on the field sees through the panel
	var busy: bool = screen.dragging or screen.carrying or screen.rc_drag
	modulate.a = move_toward(modulate.a, 0.25 if busy else 1.0, 0.15)
	title.text = _who()
	title.visible = some
	var m := get_combined_minimum_size()
	var foot: float = -8.0 - screen.tray.size.y - 4.0
	offset_left = 8.0; offset_right = 8.0 + m.x
	offset_bottom = foot; offset_top = foot - m.y
