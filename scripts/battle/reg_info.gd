class_name RegInfo
extends Control
## The platoon's card: what it is, how many men, morale, tiredness, shots, the order it follows,
## its ability and what it is good or bad against. Held on a banner (touch) or hovered (mouse).

var sim: BattleSim
var reg_id := -1
var _acc := 0.0

func _init() -> void:
	custom_minimum_size = Vector2(312, 236)
	size = Vector2(312, 236)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func show_for(id: int) -> void:
	reg_id = id
	visible = id >= 0
	queue_redraw()

func _process(d: float) -> void:
	if visible:
		_acc += d
		if _acc > 0.15:
			_acc = 0.0
			queue_redraw()

## strong and weak sides, in a few words
static func traits(r: Regiment) -> Array:
	if r.machine != "":
		return ["Macchina d'assedio", ""]
	match r.kind():
		"cav":
			return ["Carica devastante sui tiratori", "Debole contro le picche"]
		"archer":
			return ["Colpisce da lontano", "Debole in mischia: teme la cavalleria"]
	if float(r.u.get("anti_cav", 0.0)) >= 0.25:
		return ["Ferma la cavalleria", "Lento a girarsi: teme i tiratori"]
	if float(r.u.get("armor", 0)) >= 3.0:
		return ["Tiene la linea in mischia", "Teme i tiratori e l'accerchiamento"]
	return ["Soldati leggeri", "Temono la cavalleria"]

func _order_text(r: Regiment) -> String:
	if r.ai_ctrl:
		return L.t("Combatte da solo")
	match r.order:
		"move": return L.t("In marcia")
		"attack":
			if r.target >= 0 and r.target < sim.regs.size():
				return L.t("All'attacco di %s") % L.unit_name(sim.regs[r.target].type)
			return L.t("All'attacco")
		"retreat": return L.t("In ritirata")
	return L.t("Tiene la posizione")

func _draw() -> void:
	if reg_id < 0 or reg_id >= sim.regs.size():
		return
	var r: Regiment = sim.regs[reg_id]
	draw_style_box(UI.sb(Color(0.06, 0.05, 0.045, 0.94), UI.BRASS_D, 2, 4, 0), Rect2(Vector2.ZERO, size))
	var f := get_theme_default_font()
	var team := DB.faction_color(sim.factions[r.side])
	draw_rect(Rect2(6, 6, size.x - 12, 5), team)
	Glyph.paint(self, "captain" if r.captain else Glyph.for_unit(r.type), Vector2(12, 18), 40.0, UI.PARCH)
	draw_string(f, Vector2(60, 36), L.unit_name(r.type) if not r.captain else L.t("Capitano"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 70, 22, UI.BRASS)
	var men := int(round(r.alive * r.ratio))
	var all := int(round(r.n0 * r.ratio))
	var side_txt := L.t("Il tuo reparto") if r.side == 0 else L.t("Reparto nemico")
	draw_string(f, Vector2(60, 56), "%s  ·  %d / %d" % [side_txt, men, all], HORIZONTAL_ALIGNMENT_LEFT, size.x - 70, 15, UI.MUTED)
	var y := 82.0
	var m := clampf(r.morale / maxf(1.0, float(r.u["morale"]) + r.xp * 4), 0.0, 1.0)
	y = _bar(f, y, L.t("Morale"), m, UI.GREEN if r.mstate == Regiment.M.OK else (UI.BRASS if r.mstate == Regiment.M.SHAKEN else UI.RED))
	y = _bar(f, y, L.t("Stanchezza"), clampf(r.fatigue / 100.0, 0.0, 1.0), UI.BRASS)
	if r.kind() == "archer" and r.machine == "":
		y = _bar(f, y, L.t("Munizioni"), clampf(float(r.ammo) / maxf(1.0, float(r.u["ammo"])), 0.0, 1.0), UI.PARCH)
	draw_string(f, Vector2(12, y + 12), _order_text(r), HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 16, UI.PARCH)
	y += 22.0
	if r.power != "" and DB.ABILITIES.has(r.power):
		var ab: Dictionary = DB.ABILITIES[r.power]
		var wait := "" if r.cd <= 0 else "  (%d s)" % int(ceil(float(r.cd) / 10.0))
		Glyph.paint(self, ab["icon"], Vector2(12, y - 2), 18.0, UI.BRASS)
		draw_string(f, Vector2(36, y + 12), L.t(ab["name"]) + wait, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48, 16, UI.PARCH)
		y += 22.0
	var t := traits(r)
	draw_string(f, Vector2(12, y + 12), "+ " + L.t(t[0]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 15, UI.GREEN)
	if t[1] != "":
		draw_string(f, Vector2(12, y + 32), "- " + L.t(t[1]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 15, UI.RED)

func _bar(f: Font, y: float, label: String, v: float, col: Color) -> float:
	draw_string(f, Vector2(12, y + 11), label, HORIZONTAL_ALIGNMENT_LEFT, 96, 14, UI.MUTED)
	draw_rect(Rect2(110, y + 2, size.x - 124, 9), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(110, y + 2, (size.x - 124) * v, 9), col)
	return y + 20.0
