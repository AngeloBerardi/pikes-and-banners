extends Node
## Plays the beginning of a campaign like somebody who has never seen it: he only presses the bright
## key of each page and «Portami lì». If he gets stuck, so would a new player.
## godot --headless --path . -- --firsthour [--seed=N] [--days=N]   (seconds)
## xvfb-run godot --path . --rendering-driver opengl3 -- --firsthour=DIR   the same, with pictures

var out := ""
var taps := 0
var log_lines: Array = []
var stuck := ""

func _ready() -> void:
	Game.no_save = true
	Settings.crashed = false
	Settings.toured = false
	_run.call_deferred()

func _arg(key: String, other: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return int(a.get_slice("=", 1))
	return other

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(n: String) -> void:
	if out == "":
		return
	DirAccess.make_dir_recursive_absolute(out)
	await get_tree().create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + n + ".png")
	print("firsthour shot ", n)

func say(t: String) -> void:
	log_lines.append(t)
	print(t)

func _buttons(n: Node) -> Array:
	return n.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)

## presses the first key whose words are among these
func press(n: Node, words: Array) -> bool:
	for w in words:
		for b in _buttons(n):
			if str(b.text).begins_with(L.t(w)):
				taps += 1
				b.pressed.emit()
				return true
	return false

func _battle(name: String) -> void:
	await _frames(3)
	var b: Control = Game.screen
	var sim: BattleSim = b.sim
	await _shot(name + "_schieramento")
	b._start()
	taps += 1
	await _frames(2)
	b._on_card(-1)
	b._o_charge()
	taps += 2
	var shot := false
	while sim.phase == "battle" and sim.tick < BattleSim.TIME_LIMIT:
		if sim.tick % 60 == 0:
			if sim.ai[1] == null:
				sim.ai[1] = AiGeneral.new(sim, 1, 0)
			b._on_card(-1)
			if b.sel.is_empty():
				b._on_card(-1)
			b._o_charge()
		sim.step(5)
		if out != "" and not shot and sim.regs.any(func(r): return r.side == 0 and r.engaged):
			shot = true
			b.sel.clear()
			await _shot(name + "_mischia")
		if sim.tick % 100 == 0:
			await _frames(1)
	var res := sim.results()
	say("  %s: %s in %d s (%d tick), caduti %s contro %s" % [name, "vinta" if res["winner"] == 0 else "persa", int(sim.tick / 10.0), sim.tick, str(res["lost"][0].values().reduce(func(a, x): return a + int(x), 0)), str(res["lost"][1].values().reduce(func(a, x): return a + int(x), 0))])
	Game.battle_finished(res)
	await _frames(6)

func _run() -> void:
	await _frames(4)
	if out != "":
		await get_tree().create_timer(1.0).timeout
	var opts := {"story": true, "name": "Lapo", "diff": _arg("diff", 1)}
	seed(_arg("seed", 1))
	Game.new_campaign(opts)
	await _frames(6)
	var c: Campaign = Game.campaign
	var ws: Control = Game.screen
	var fights := 0
	var scenes := {}
	var last := ""
	var idle := 0
	var loops := 0
	while loops < 6000 and c.day() < _arg("days", 25):
		loops += 1
		ws = Game.screen
		if ws == null or not ("hud_ui" in ws):
			break
		# the guide on the map is read and closed
		for ch in ws.get_children():
			if ch is Guide:
				ch.queue_free()
				Settings.toured = true
		if ws.modal != null:
			var tell := str(c.story.get("tell", ""))
			var at := str(c.story.get("at", ""))
			var key := tell if tell != "" else at
			if not scenes.has(key) and Esordio.on(c):
				scenes[key] = c.hours
				say("g%d h%02d  scena %s  (%d uomini, %d fiorini)" % [c.day(), int(c.hours) % 24, key, c.men(c.me()), c.gold])
				await _shot("scena_" + key)
			if press(ws.modal, ["Alle armi!", "Schierati e combatti"]):
				fights += 1
				await _battle("battaglia_%d" % fights)
				continue
			if press(ws.modal, ["Accettiamo", "Firmiamo", "Andiamo", "Avanti", "Pagate"]):
				await _frames(3)
				continue
			if c.follow == "scelta":
				await _shot("bivio")
				say("g%d  bivio: che capitano sarete?" % c.day())
				break
			await _work(ws, c)
			ws._close()
			await _frames(2)
			continue
		var goal := Meta.now(c)
		var title := str(goal.get("title", ""))
		if title != last:
			last = title
			idle = 0
			say("g%d h%02d  meta: %s  %s  (%d uomini, %d fiorini, lvl %d)" % [c.day(), int(c.hours) % 24, title, str(goal.get("place", {})), c.men(c.me()), c.gold, int(c.hero["lvl"])])
			await _shot("meta_" + title.to_lower().replace(" ", "_").replace("'", ""))
		if goal.get("place", {}).is_empty():
			# nothing to reach: a day of rest and look again
			for h in 24:
				c.advance(1.0)
				if c.pending >= 0:
					break
			idle += 1
			if idle > 6:
				stuck = title
				break
			continue
		if ws.hud_ui.goal_go.is_visible_in_tree():
			taps += 1
		ws.go_to_goal()
		await _frames(1)
		if goal["place"].has("page"):
			idle += 1
			if idle > 6:
				stuck = title
				break
			await _work(ws, c)
			ws._close()
			continue
		# the march, without waiting for the screen
		var steps := 0
		while ws.modal == null and steps < 900:
			steps += 1
			c.advance(0.25)
			if goal["place"].has("party"):
				var p := c.party_by_id(int(goal["place"]["party"]))
				if p.is_empty():
					break
				c.move_to(p["x"], p["y"])
				if c.pending >= 0:
					break
			var m := c.me()
			if Vector2(m["x"], m["y"]).distance_to(Vector2(m["tx"], m["ty"])) <= 0.6:
				break
		await _frames(3)
		idle += 1
		if idle > 40:
			stuck = title
			break
	say("==== PRIMA ORA: %d tocchi, %d battaglie, giorno %d, %d uomini, %d fiorini, fama %d, livello %d ====" % [taps, fights, c.day(), c.men(c.me()), c.gold, c.renown, int(c.hero["lvl"])])
	if stuck != "":
		say("BLOCCATO su: " + stuck)
	print("firsthour: done")
	get_tree().quit(1 if stuck != "" else 0)

## what the goal asks, once there
func _work(ws: Control, c: Campaign) -> void:
	var goal := Meta.now(c)
	if goal.is_empty():
		return
	match str(goal.get("stat", "")):
		"men":
			var home := ""
			if goal["place"].has("site"):
				home = "v%d" % int(goal["place"]["site"])
			elif goal["place"].has("town"):
				home = "t%d" % int(goal["place"]["town"])
			for n in Borghi.notables_at(c, home):
				for k in n["slots"].size():
					if not (n["slots"][k] as Dictionary).is_empty():
						Borghi.recruit(c, int(n["id"]), k)
						taps += 1
		"promoted":
			for r in c.me()["regs"].duplicate():
				for to in Truppe.TREE.get(r["type"], []):
					var before := int(c.deeds.get("promoted", 0))
					var why := Truppe.promote(c, r["type"], to, 99)
					taps += 1
					if why == "":
						say("  promossi %d: %s -> %s" % [int(c.deeds["promoted"]) - before, r["type"], to])
		"contracts":
			c.sign_contract(int(goal["place"].get("town", 0)))
		"trade":
			c.deeds["trade"] = 200
		"quests":
			c.deeds["quests"] = 1
	Ambizioni.check(c)
	await _frames(1)
