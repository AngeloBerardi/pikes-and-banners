extends Node
## Rapid playtest, with no graphics: a scripted player goes through the real screens at many times
## the normal speed and writes a report (how long, how many orders, which great moments, any trouble).
##   godot --headless --path . -- --playtest            battles + a short campaign  (about a minute)
##   godot --headless --path . -- --playtest=battle     only battles
##   godot --headless --path . -- --playtest=campaign   only the campaign
##   ... --playtest --runs=8 --seed=3                    more battles, another world
## SCRIPT ERROR lines in the output are real bugs met on the way: the run goes on and counts them at the end.

var what := "all"
var runs := 4
var world_seed := 1
var report: Array = []
var t0 := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--playtest="):
			what = a.substr(11)
		elif a.begins_with("--runs="):
			runs = maxi(1, int(a.substr(7)))
		elif a.begins_with("--seed="):
			world_seed = int(a.substr(7))
	Game.no_save = true
	Settings.drama = true
	Settings.crashed = false
	Settings.max_per_side = 300
	seed(world_seed)
	t0 = Time.get_ticks_msec()
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _army(regs: Array, fac: String, ai: int, doctrine := "martello") -> Dictionary:
	var a: Array = []
	for r in regs:
		a.append({"type": r[0], "men": r[1], "xp": 1})
	return {"regs": a, "captain": true, "faction": fac, "ai": ai, "doctrine": doctrine}

func _run() -> void:
	await _frames(3)
	if what in ["all", "battle"]:
		await _battles()
	if what in ["all", "campaign"]:
		await _campaign()
	print("")
	print("==== PLAYTEST (%.1f s reali) ====" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for line in report:
		print(line)
	print("playtest: done")
	get_tree().quit()

# ---------------------------------------------------------------- battles
func _battles() -> void:
	var foes := [
		[["swords", 60], ["spears", 60], ["archers", 40], ["lightcav", 30]],
		[["pikes", 70], ["halberds", 40], ["longbow", 40], ["lightcav", 30]],
		[["bandits", 90], ["javelin", 30]],
		[["swords", 80], ["xbows", 50], ["knights", 30]],
	]
	var docs := AiGeneral.DOCTRINES.keys()
	for k in runs:
		var mine := _army([["swords", 50], ["spears", 60], ["archers", 40], ["knights", 25], ["lightcav", 25]], "player", -1)
		var foe := _army(foes[k % foes.size()], ["valdor", "bandits", "serrata"][k % 3], 1 + k % 3, docs[(k * 3) % docs.size()])
		var cfg := {"biome": ["green", "dry", "snow", "green"][k % 4], "seed": world_seed * 100 + k, "max_per_side": 300, "hour": 11.0, "armies": [mine, foe]}
		var r := await _battle(cfg, ["classico", "tenaglia", "profondita", "destra"][k % 4])
		report.append(r)

## one battle through the real battle screen, with a player who gives orders like a person would
func _battle(cfg: Dictionary, preset: String) -> String:
	var real0 := Time.get_ticks_msec()
	Game.start_battle(cfg, "quick")
	await _frames(4)
	var b: Control = Game.screen
	var sim: BattleSim = b.sim
	var moments := {}
	sim.event.connect(func(kind: String, d: Dictionary):
		if kind in ["flank", "rout", "objective", "charge", "captain_down"]:
			var key := kind + ("_noi" if int(d.get("side", 0)) == 0 else "_loro") if d.has("side") else kind
			moments[key] = int(moments.get(key, 0)) + 1)
	var orders := 0
	# deployment: a ready line, the cards and the deploy panel touched once
	sim.preset_deploy(0, preset)
	b._on_card(-1)
	b._on_card(-1)
	b._start()
	var shown := 0
	while sim.phase == "battle" and sim.tick < BattleSim.TIME_LIMIT:
		# the player thinks every three seconds of battle
		if sim.tick % 30 == 0:
			orders += _think(b, sim)
		b.view.snapshot()
		sim.step(5)
		b._hud_update(0.05)
		b.moment._process(0.05)
		if b.moment.t < 0.1:
			shown += 1
		if sim.tick % 50 == 0:
			b.view.update(1.0)
			b.tags.queue_redraw()
			await _frames(1)
	await _frames(2)
	var res := sim.results()
	var lost := [0, 0]
	for side in 2:
		for v in res["lost"][side].values():
			lost[side] += int(v)
	var hill := "-"
	if sim.obj.x >= 0.0:
		hill = "conteso" if sim.obj_hold < 0 else ["nostro", "loro"][sim.obj_hold]
	var line := "battaglia %-10s vs %-9s  %s  %3d s di gioco  %4d ms reali  ordini %2d  perdite %d/%d  colle %s  momenti %s" % [
		preset, str(cfg["armies"][1]["doctrine"]), "VINTA " if res["winner"] == 0 else ("PERSA " if res["winner"] == 1 else "PATTA "),
		int(res["ticks"]) / 10, Time.get_ticks_msec() - real0, orders, lost[0], lost[1], hill, str(moments)]
	print(line)
	if b.end_panel == null:
		b._show_end()
	Game.battle_finished(res)
	await _frames(3)
	return line

## a plain but sensible player: shooters shoot, one block goes for the hill, the horse hunts shooters
## and flanks, the foot closes; abilities when ready; now and then the captain rides in person
func _think(b: Control, sim: BattleSim) -> int:
	var n := 0
	var mine: Array = b._mine()
	var foes: Array = sim.regs.filter(func(r): return r.side == 1 and r.is_active() and not r.captain)
	if foes.is_empty():
		return 0
	var hill_taken := false
	for id in mine:
		var r: Regiment = sim.regs[id]
		var near: Regiment = foes[0]
		for f in foes:
			if f.pos.distance_to(r.pos) < near.pos.distance_to(r.pos):
				near = f
		b.sel = [id]
		if r.can_use() and r.pos.distance_to(near.pos) < 40.0:
			b.cmd_bar.refresh()
			sim.use_ability(id)
			n += 1
		if r.is_ranged() and r.ammo > 0:
			if r.order != "hold":
				b._o_hold()
				n += 1
			continue
		if sim.obj.x >= 0.0 and not hill_taken and sim.obj_hold != 0 and r.kind() == "foot":
			hill_taken = true
			if r.pos.distance_to(sim.obj) > 6.0 and r.order != "move":
				sim.order_move(id, sim.obj, (near.pos - sim.obj).normalized(), true)
				n += 1
			continue
		if r.kind() == "cav":
			var prey: Regiment = null
			for f in foes:
				if f.kind() == "archer" and (prey == null or f.pos.distance_to(r.pos) < prey.pos.distance_to(r.pos)):
					prey = f
			var t: Regiment = prey if prey != null else near
			if r.order != "attack" or r.target != t.id:
				sim.order_attack(id, t.id, true)
				n += 1
			continue
		if r.order != "attack" or r.target != near.id:
			b._o_charge()
			n += 1
	# formations and the quick bar, once in a while
	if sim.tick % 300 == 0 and not mine.is_empty():
		b.sel = [mine[0]]
		b._form("serrata")
		b.quick.refresh()
		n += 1
	if sim.tick == 600 and sim.captain_reg[0] >= 0 and not sim.captain_dead[0]:
		b._set_direct(true)
	if sim.tick == 900 and sim.direct:
		b._set_direct(false)
	b.sel = []
	return n

# ---------------------------------------------------------------- campaign
func _campaign() -> void:
	var real0 := Time.get_ticks_msec()
	Game.new_campaign({})
	await _frames(6)
	var ws: Control = Game.screen
	var c: Campaign = Game.campaign
	var opened := 0
	var fights := 0
	# every kind of place, every book
	for tid in mini(4, c.towns.size()):
		ws._open_town(tid)
		opened += 1
		for tab in ["reclute", "taverna", "rocca", "mercato", "bottega", "incarichi"]:
			ws._open_town(tid, tab)
			opened += 1
		ws._close()
	var kinds := {}
	for st in c.sites:
		if kinds.has(st["kind"]) and int(kinds[st["kind"]]) >= 2:
			continue
		kinds[st["kind"]] = int(kinds.get(st["kind"], 0)) + 1
		ws._open_site(int(st["id"]))
		opened += 1
		ws._close()
	for tab in ["personaggio", "inventario", "truppe", "clan", "missioni"]:
		ws.open_book(tab)
		opened += 1
		ws._close()
	await _frames(2)
	# days on the road, with a fight against a band now and then
	var days := 0
	for d in 6:
		for h in 24:
			c.advance(1.0)
		days += 1
		if d % 2 == 1:
			var band := c._spawn_band("predoni")
			band["x"] = c.me()["x"] + 2.0
			band["y"] = c.me()["y"] + 1.0
			ws._on_encounter(int(band["id"]))
			opened += 1
			var cfg := c.battle_cfg(int(band["id"]), 300)
			ws._close()
			Game.start_battle(cfg, "campaign")
			await _frames(4)
			var b: Control = Game.screen
			var sim: BattleSim = b.sim
			sim.preset_deploy(0, "classico")
			b._start()
			while sim.phase == "battle":
				if sim.tick % 30 == 0:
					_think(b, sim)
				sim.step(10)
				b._hud_update(0.1)
			b._show_end()
			Game.battle_finished(sim.results())
			await _frames(6)
			fights += 1
			ws = Game.screen
	report.append("campagna: %d giorni, %d menu aperti, %d battaglie, %d ms reali, oro %d, uomini %d" % [days, opened, fights,
		Time.get_ticks_msec() - real0, c.gold, Truppe.men(c)])
