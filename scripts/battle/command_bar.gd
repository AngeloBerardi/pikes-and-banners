class_name CommandBar
extends GridContainer
## The entry "moves" of the orders on the left: the abilities of the chosen platoons, and in a siege the orders only a
## siege has (oil and sortie for who holds the walls, aim for who batters them).

var screen: Control
var sim: BattleSim
var _key := ""

func setup(p_screen: Control) -> void:
	screen = p_screen
	sim = p_screen.sim
	columns = 2
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## ability -> [reg ids] among the chosen ones (or all of yours when nothing is chosen)
func _abilities() -> Dictionary:
	var out := {}
	for id in screen.sel:
		var r: Regiment = sim.regs[id]
		if r.is_active() and r.machine == "" and r.power != "" and not r.ai_ctrl:
			if not out.has(r.power):
				out[r.power] = []
			out[r.power].append(id)
	return out

func _throwers() -> Array:
	return screen.sel.filter(func(id): return sim.regs[id].machine in ["catapult", "trebuchet", "ballista"] and sim.regs[id].mhp > 0.0)

func refresh() -> void:
	visible = sim.phase == "battle" and not sim.direct and sim.winner < 0
	if not visible:
		return
	var abs := _abilities()
	var defending := sim.siege and sim.def_side == 0
	var aim := sim.siege and not defending and not _throwers().is_empty()
	var key := str(abs) + str(defending) + str(aim) + str(sim.gate_hp > 0.0 if defending else false)
	if key == _key:
		_live(abs)
		return
	_key = key
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()
	for ab in abs:
		var data: Dictionary = DB.ABILITIES[ab]
		var ids: Array = abs[ab]
		var b := TouchKey.make(data["icon"], L.t(data["name"]), QuickBar.KEY)
		b.stacked = true
		b.tooltip_text = L.t(data["name"])
		b.name = "ab_" + ab
		if ids.size() > 1:
			b.badge = str(ids.size())
		b.wait = func() -> float:
			var least := 1.0
			for id in ids:
				least = minf(least, float(sim.regs[id].cd) / maxf(1.0, float(data["cd"])))
			return least
		b.enabled = func() -> bool:
			return ids.any(func(id): return sim.regs[id].can_use())
		b.down.connect(func():
			var used := 0
			for id in ids:
				if sim.use_ability(id):
					used += 1
			if used > 0:
				Sfx.play("order")
				screen._toast(L.t(data["name"]) + ": " + L.t(data["desc"])))
		add_child(b)
	if defending:
		var oil := TouchKey.make("cauldron", L.t("Olio bollente"), QuickBar.KEY)
		oil.stacked = true
		oil.tooltip_text = L.t("Olio bollente")
		oil.name = "oil"
		oil.wait = func() -> float: return float(sim.oil_cd) / 220.0
		oil.enabled = func() -> bool: return sim.oil > 0 and sim.oil_cd <= 0 and sim.gate_hp > 0.0
		oil.down.connect(func():
			if not sim.pour_oil():
				screen._toast(L.t("L'olio non è pronto") if sim.oil > 0 else L.t("L'olio è finito")))
		add_child(oil)
		if sim.gate_hp > 0.0:
			var gate := TouchKey.make("door", L.t("Sortita"), QuickBar.KEY)
			gate.stacked = true
			gate.tooltip_text = L.t("Sortita")
			gate.name = "gate"
			gate.down.connect(func(): sim.open_gate(not sim.gate_open))
			add_child(gate)
	if aim:
		var free := TouchKey.make("target", L.t("Mira libera"), QuickBar.KEY)
		free.stacked = true
		free.tooltip_text = L.t("Mira libera")
		free.down.connect(func():
			for id in _throwers():
				sim.regs[id].aim = {}
			screen._toast(L.t("Le macchine scelgono da sole il bersaglio")))
		add_child(free)
	_live(abs)

func _live(abs: Dictionary) -> void:
	var oil := get_node_or_null("oil") as TouchKey
	if oil:
		oil.badge = str(sim.oil)
	var gate := get_node_or_null("gate") as TouchKey
	if gate:
		gate.lit = sim.gate_open
		gate.caption = L.t("Chiudi la porta") if sim.gate_open else L.t("Sortita")
	var sk := get_node_or_null("ab_skirmish") as TouchKey
	if sk and abs.has("skirmish"):
		sk.lit = abs["skirmish"].all(func(id): return sim.regs[id].skirm)
