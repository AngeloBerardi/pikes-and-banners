class_name RegCard
extends Control
## Platoon card in the battle bar: icon, men, morale and (for shooters) arrows. Tap = select.

signal tapped(id: int)
signal carried(id: int, at: Vector2, phase: int)     # pulled out of the strip: 0 begins, 1 moves, 2 dropped
signal scrolled(dx: float)

const KINDS := {-2: "foot", -3: "archer", -4: "cav"}
const MORE := -5             # not a platoon: "choose more than one"

var sim: BattleSim
var reg_id := -1     # -1 = "all"
var selected := false
var last_alive := -1
var hit_t := -9999
var _from := Vector2.ZERO
var _mode := ""              # press | carry | scroll

func _init() -> void:
	custom_minimum_size = Vector2(80, 92)
	mouse_filter = Control.MOUSE_FILTER_STOP

## the mouse reaches here as a finger too (emulate_touch_from_mouse): listening to both would count
## every tap twice, and a double tap means "all of its kind"
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.index == 0:
		var at: Vector2 = get_global_transform() * e.position
		if e.pressed:
			_from = at
			_mode = "press"
		else:
			if _mode == "press":
				tapped.emit(reg_id)
			elif _mode == "carry":
				carried.emit(reg_id, at, 2)
			_mode = ""
		accept_event()
	elif e is InputEventScreenDrag and e.index == 0 and _mode != "":
		var at: Vector2 = get_global_transform() * e.position
		if _mode == "press" and at.distance_to(_from) > 16.0:
			_mode = "carry" if _from.y - at.y > absf(at.x - _from.x) * 0.6 and reg_id != MORE else "scroll"
			if _mode == "carry":
				carried.emit(reg_id, at, 0)
		elif _mode == "carry":
			carried.emit(reg_id, at, 1)
		if _mode == "scroll":
			scrolled.emit(e.relative.x)
		accept_event()

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var r: Regiment = sim.regs[reg_id] if reg_id >= 0 else null
	var bg := UI.WOOD_L
	var border := UI.BRASS if selected else UI.BRASS_D
	if r != null:
		if r.mstate == Regiment.M.ROUTING:
			border = UI.RED if (Time.get_ticks_msec() / 300) % 2 == 0 else UI.BRASS_D
		elif r.alive <= 0 or r.mstate == Regiment.M.GONE:
			bg = UI.WOOD.darkened(0.3)
	draw_style_box(UI.sb(bg, border, 3 if selected else 2, 4, 0), Rect2(Vector2.ZERO, size))
	var f := get_theme_default_font()
	if r == null:
		var g: String = {-1: "flag", -2: "spear", -3: "bow", -4: "horse", MORE: "plus"}.get(reg_id, "flag")
		var tx: String = {-1: "Tutti", -2: "Fanti", -3: "Tiratori", -4: "Cavalli", MORE: "Più reparti"}.get(reg_id, "")
		_glyph(g, Rect2((size.x - 40) * 0.5, 12, 40, 40))
		TouchKey.fit_text(self, L.t(tx), Vector2(3, 76), size.x - 6, 16, UI.PARCH)
		return
	var team := DB.faction_color(sim.factions[r.side])
	draw_rect(Rect2(6, 6, size.x - 12, 6), team)
	_glyph(Glyph.for_unit(r.type), Rect2(18, 14, 44, 44))
	# machines are counted by how much of them is still standing, men by heads
	var men := "%d%%" % int(round(100.0 * clampf(r.mhp / maxf(1.0, r.mmax), 0.0, 1.0))) if r.machine != "" else str(int(round(r.alive * r.ratio)))
	draw_string(f, Vector2(0, 74), men, HORIZONTAL_ALIGNMENT_CENTER, size.x, 19, UI.PARCH)
	# losses just now: the card flashes red
	if r.alive < last_alive and sim.phase == "battle":
		hit_t = Time.get_ticks_msec()
	last_alive = r.alive
	var since := Time.get_ticks_msec() - hit_t
	if since < 500:
		draw_style_box(UI.sb(Color(0, 0, 0, 0), UI.RED, 3, 4, 0), Rect2(Vector2.ZERO, size))
	# morale
	var m := clampf(r.morale / maxf(1.0, float(r.u["morale"]) + r.xp * 4), 0.0, 1.0)
	var mc := UI.GREEN if r.mstate == Regiment.M.OK else (UI.BRASS if r.mstate == Regiment.M.SHAKEN else UI.RED)
	draw_rect(Rect2(8, size.y - 16, size.x - 16, 6), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(8, size.y - 16, (size.x - 16) * m, 6), mc)
	if r.kind() == "archer":
		var a := float(r.ammo) / maxf(1.0, float(r.u["ammo"]))
		draw_rect(Rect2(8, size.y - 8, (size.x - 16) * a, 3), UI.PARCH)
	if r.power != "" and r.can_use() and sim.phase == "battle" and DB.ABILITIES.has(r.power):
		Glyph.paint(self, DB.ABILITIES[r.power]["icon"], Vector2(6, 15), 17.0, UI.BRASS)
	if r.order == "attack":
		_glyph("charge", Rect2(size.x - 26, 14, 18, 18))
	elif r.order == "hold" and r.mstate != Regiment.M.ROUTING:
		pass

func _glyph(kind: String, rect: Rect2) -> void:
	Glyph.paint(self, kind, rect.position, minf(rect.size.x, rect.size.y), UI.PARCH)
