extends Node
## The long run, with no graphics: a captain of ordinary skill plays a campaign for months, day after day,
## through the rules alone (marches, fights, recruits, promotions, sales, contracts, captivity), and every
## ten days the campaign goes to disk and back. It shows how hard the game is and whether it holds.
##   godot --headless --path . -- --soak=90 [--diff=0..2] [--seed=1] [--runs=1] [--skill=1]

var days := 90
var diff := 1
var first := 1
var runs := 1
var skill := 1                 # how well he fights: the grade of the AI that plays his side
var out: Array = []
var _prey := -1                # the band he is after: followed hour by hour, as the map does

func _arg(n: String, d: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + n + "="):
			return int(a.get_slice("=", 1))
	return d

func _ready() -> void:
	days = _arg("soak", 90)
	diff = _arg("diff", 1)
	first = _arg("seed", 1)
	runs = _arg("runs", 1)
	skill = _arg("skill", 1)
	Game.no_save = true
	_run.call_deferred()

func _run() -> void:
	await get_tree().process_frame
	for k in runs:
		await _campaign(first + k)
	print("")
	for l in out:
		print(l)
	print("soak: done")
	get_tree().quit()

func _regs(c: Campaign) -> String:
	var a: Array = (c.me()["regs"] as Array).map(func(r): return "%d %s" % [int(r["men"]), r["type"]])
	return ", ".join(a)

func _campaign(s: int) -> void:
	seed(s)
	var c := Campaign.new()
	c.new_game(s * 7919, {"story": true, "name": "Lapo", "diff": diff})
	Esordio.begin(c)
	var st := {"won": 0, "lost": 0, "fled": 0, "taken": 0, "broke": 0, "low": 999, "story": 0, "hungry": 0}
	var marks := {}
	var seen_town := {}
	var t0 := Time.get_ticks_msec()
	var steps := 0
	var last := c.day()
	while c.day() <= days and steps < days * 400:
		steps += 1
		# the tale of the first days
		var tell := str(c.story.get("tell", ""))
		if tell != "":
			c.story["tell"] = ""
		if c.day() != last:
			last = c.day()
			st["low"] = mini(st["low"], c.men(c.me()))
			if c.gold < 0:
				st["broke"] += 1
			if c.food <= 0:
				st["hungry"] += 1
			if last % 10 == 0:
				marks[last] = "g%d: %d uomini, %d fiorini, lvl %d, fama %d, forza %d" % [last, c.men(c.me()), c.gold, int(c.hero["lvl"]), c.renown, int(c.power(c.me()))]
				# to disk and back
				var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
				var c2 := Campaign.new()
				c2.from_dict(d)
				if not c2.whole or c2.men(c2.me()) != c.men(c.me()) or c2.gold != c.gold:
					out.append("  SALVATAGGIO DIVERSO al giorno %d" % last)
				c = c2
			await get_tree().process_frame
		if not c.captive.is_empty():
			if st.get("in", false) == false:
				st["in"] = true
				st["taken"] += 1
			if c.gold >= int(c.captive.get("ransom", 99999)):
				Sorte.pay(c)
			else:
				Sorte.escape(c)
				if not c.captive.is_empty() and int(c.captive.get("tries", 0)) >= 2:
					Sorte.wait_out(c)
			continue
		st["in"] = false
		if c.follow == "scelta":
			c.follow = "corona"
		if c.event >= 0:
			var ev: int = c.event
			c.event = -1
			var ch: Array = Cronache.EVENTS[ev]["c"]
			Cronache.choose(c, ev, c.rng.randi_range(0, ch.size() - 1))
			continue
		if c.pending >= 0:
			var e := c.party_by_id(c.pending)
			if e.is_empty():
				c.pending = -1
				continue
			var tale: bool = e.get("story", false)
			if tale or c.power(e) < c.power(c.me()) * 1.15:
				var before := c.men(c.me())
				var what := "%s %s forza %d contro %d" % [e["kind"], e["name"], int(c.power(e)), int(c.power(c.me()))]
				var res := _fight(c, c.pending)
				var won: bool = int(res["winner"]) == 0
				st["won" if won else "lost"] += 1
				var pid := c.pending
				c.pending = -1
				c.apply_battle(pid, res)
				c.last_loot = []
				_log(c, "BATTAGLIA %s: %s, uomini %d -> %d" % ["vinta" if won else "PERSA", what, before, c.men(c.me())])
			else:
				st["fled"] += 1
				_log(c, "FUGA da %s %s forza %d, uomini %d" % [e["kind"], e["name"], int(c.power(e)), c.men(c.me())])
				c.flee(c.pending)
			continue
		# what every captain does when he has a moment
		_promote(c)
		_talents(c)
		var m := c.me()
		var tid := c.town_near(6.0)
		if tid >= 0 and c.can_enter(c.towns[tid]) and int(seen_town.get(tid, -9)) != c.day():
			seen_town[tid] = c.day()
			_town(c, tid)
		var sid := Cronache.site_near(c, 6.0)
		if sid >= 0 and c.sites[sid]["kind"] == "villaggio" and int(seen_town.get("v%d" % sid, -9)) != c.day():
			seen_town["v%d" % sid] = c.day()
			_recruit(c, "v%d" % sid)
			_eat(c, 1.0)
		# where to
		if Vector2(m["x"], m["y"]).distance_to(Vector2(m["tx"], m["ty"])) < 1.0 or steps % 24 == 0:
			_choose(c, seen_town)
		var quarry := c.party_by_id(_prey) if _prey >= 0 else {}
		if not quarry.is_empty() and not quarry.get("gone", false):
			c.move_to(quarry["x"], quarry["y"])
		c.advance(0.5)
	out.append("== seme %d, difficoltà %d: %d giorni in %.0f s  ·  vinte %d, perse %d, fughe %d, catture %d, giorni senza soldi %d, senza viveri %d, minimo %d uomini" % [s, diff, c.day(), (Time.get_ticks_msec() - t0) / 1000.0,
		st["won"], st["lost"], st["fled"], st["taken"], st["broke"], st["hungry"], st["low"]])
	for k in marks:
		out.append("   " + str(marks[k]))
	out.append("   " + _regs(c))

func _fight(c: Campaign, pid: int) -> Dictionary:
	var cfg := c.battle_cfg(pid, 110)
	cfg["armies"][0]["ai"] = skill
	var sim := BattleSim.new()
	sim.setup(cfg)
	sim.run_to_end()
	return sim.results()

func _log(c: Campaign, t: String) -> void:
	if OS.get_cmdline_user_args().has("--verbose"):
		print("g%d h%02d forza %d  %s" % [c.day(), int(c.hours) % 24, int(c.power(c.me())), t])

func _wages(c: Campaign) -> int:
	var w := 0
	for r in c.me()["regs"]:
		w += int(r["men"]) * int(DB.unit(r["type"])["upkeep"])
	return w

func _promote(c: Campaign) -> void:
	for r in (c.me()["regs"] as Array).duplicate():
		var n := Truppe.ready(c, r)
		if n <= 0:
			continue
		for to in Truppe.TREE.get(r["type"], []):
			if Truppe.unlocked(c, to):
				var each := Truppe.cost_each(c, r["type"], to)
				var purse := c.gold - _wages(c) * 4
				n = mini(n, purse / maxi(1, each))
				if n > 0:
					Truppe.promote(c, r["type"], to, n)
				break

func _talents(c: Campaign) -> void:
	if Capitano.points(c) <= 0:
		return
	for id in Capitano.TAL:
		if Capitano.can_take(c, id):
			Capitano.take(c, id)
			return

func _recruit(c: Campaign, home: String) -> void:
	if c.gold > _wages(c) * 5 + 60:
		Borghi.recruit_all(c, home, true)

func _eat(c: Campaign, each: float) -> void:
	var want := Cronache.food_per_day(c) * 14 - c.food
	if want > 0:
		Cronache.buy_food(c, mini(want, int(maxf(0.0, c.gold) / maxf(0.1, each))), each)

func _town(c: Campaign, tid: int) -> void:
	var t: Dictionary = c.towns[tid]
	# better gear is worn, the rest is sold
	for id in c.inv.keys():
		var slot := Armeria.slot_for(id)
		var now := str(c.gear.get(slot, ""))
		if slot != "" and int(Armeria.item(id).get("t", 0)) > int(Armeria.item(now).get("t", 0)):
			Armeria.equip(c, id)
	for id in c.inv.keys():
		while int(c.inv.get(id, 0)) > 0:
			if Armeria.sell(c, tid, id) != "" and int(c.inv.get(id, 0)) > 0:
				break
	Mondo.sell_prisoners(c)
	_eat(c, Cronache.food_price(c, t))
	_recruit(c, "t%d" % tid)
	if c.contract.is_empty() and c.vassal_of == "" and t["f"] != "player" and not Esordio.on(c):
		c.sign_contract(tid)
	var q := Mondo.town_quest(c, tid)
	if not q.is_empty() and str(q["kind"]) == "briganti" and c.quests.size() < 3:
		Mondo.accept(c, q)
	Mondo.progress(c, "town", tid)
	Ambizioni.check(c)

func _choose(c: Campaign, seen: Dictionary) -> void:
	_prey = -1
	var m := c.me()
	var here := Vector2(m["x"], m["y"])
	var goal := Meta.now(c) if Esordio.on(c) else {}
	if not goal.is_empty() and not (goal.get("place", {}) as Dictionary).is_empty():
		var p := Meta.point(c, goal["place"])
		if goal["place"].has("party") and p.distance_to(here) < 6.0:
			c.pending = int(goal["place"]["party"])      # the brigand chief waits for you: he does not come
			return
		if p.distance_to(here) < 7.0:
			match str(c.story["at"]):
				"villaggio": Esordio.accept(c, false)
				"citta": Esordio.contract(c, true)
			return
		if p.x > 0.0 and p.x < INF:
			c.move_to(p.x, p.y)
			return
	var hungry := c.food < Cronache.food_per_day(c) * 4
	var short := Truppe.room(c) > 6 and c.gold > _wages(c) * 6 + 100
	if not hungry and not short:
		var best := {}
		var bd := 160.0
		for p in c.parties:
			if int(p["id"]) == 0 or p.get("gone", false) or not c.at_war("player", p["f"]):
				continue
			var d := here.distance_to(Vector2(p["x"], p["y"]))
			if d < bd and c.power(p) < c.power(m) * 0.95 and int(p.get("land", 0)) == c.home_land():
				bd = d
				best = p
		if not best.is_empty():
			_log(c, "a caccia di %s a %d (forza %d)" % [best["name"], int(bd), int(c.power(best))])
			c.move_to(best["x"], best["y"])
			_prey = int(best["id"])
			return
	var town := {}
	var td := INF
	for t in c.towns:
		if int(t.get("land", 0)) != c.home_land() or not c.can_enter(t) or c.day() - int(seen.get(int(t["id"]), -9)) < 4:
			continue
		var d := here.distance_to(Vector2(t["x"], t["y"]))
		if d < td:
			td = d
			town = t
	if not town.is_empty():
		_log(c, "verso %s a %d%s%s" % [town["name"], int(td), " (viveri)" if hungry else "", " (reclute)" if short else ""])
		c.move_to(town["x"], town["y"])
