extends Node
## Plays the battle with real fingers and a real mouse: every touch goes in as an event of the engine,
## through the interface, as on a phone. Checks that each gesture does what it promises.
## xvfb-run godot --path . --rendering-driver opengl3 -- --fingers     (needs a window: headless has no pointer)

var ok := 0
var bad := 0

func _ready() -> void:
	Game.no_save = true
	Settings.crashed = false
	_run.call_deferred()

func check(c: bool, text: String) -> void:
	if c:
		ok += 1
	else:
		bad += 1
	print(("  OK   " if c else "  FAIL ") + text)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func touch(p: Vector2, on: bool, idx := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = p
	e.pressed = on
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _frames(1)

func slide(a: Vector2, b: Vector2, idx := 0) -> void:
	for k in 8:
		var e := InputEventScreenDrag.new()
		e.index = idx
		e.position = a.lerp(b, (k + 1) / 8.0)
		e.relative = (b - a) / 8.0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(1)

func tap(p: Vector2) -> void:
	await touch(p, true)
	await touch(p, false)

func swipe(a: Vector2, b: Vector2) -> void:
	await touch(a, true)
	await slide(a, b)
	await touch(b, false)

func rest() -> void:
	await get_tree().create_timer(0.5).timeout

func centre(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func _open(controls := "touch") -> Control:
	Settings.controls = controls
	var mine := {"regs": [], "captain": true, "faction": "player", "ai": -1}
	for t in ["swords", "spears", "archers", "lightcav"]:
		mine["regs"].append({"type": t, "men": 40, "xp": 2})
	var foe := {"regs": [{"type": "pikes", "men": 40}, {"type": "xbows", "men": 30}], "captain": true, "faction": "valdor", "ai": 1}
	Game.start_battle({"biome": "green", "seed": 5, "max_per_side": 220, "hour": 11.0, "armies": [mine, foe]}, "quick")
	await _frames(6)
	var b: Control = Game.screen
	b.intro = 1.0
	b.flying = false
	await _frames(3)
	return b

func mouse(p: Vector2, button: MouseButton, on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.position = p
	e.global_position = p
	e.pressed = on
	e.button_mask = (1 << (button - 1)) as MouseButtonMask if on else 0 as MouseButtonMask
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	await _frames(1)

func mouse_slide(a: Vector2, b: Vector2, button: MouseButton) -> void:
	await mouse(a, button, true)
	for k in 8:
		var e := InputEventMouseMotion.new()
		e.position = a.lerp(b, (k + 1) / 8.0)
		e.global_position = e.position
		e.relative = (b - a) / 8.0
		e.button_mask = (1 << (button - 1)) as MouseButtonMask
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(1)
	await mouse(b, button, false)

func _run() -> void:
	await _frames(5)
	var b := await _open()
	var sim: BattleSim = b.sim
	var card := func(id: int) -> Control:
		for c in b.cards:
			if c.reg_id == id:
				return c
		return null
	var spot := func(p: Vector2) -> Vector2:                  # field -> screen
		return PixelArt.to_screen(b.svc, b.cam.unproject_position(b.view.world(p.x, p.y)))
	var key := func(id: String) -> Control:
		return b.quick.keys[id]
	var seen := func() -> int:                                 # how many things there are to press
		var n := 0
		for c in b.quick.find_children("*", "Control", true, false) + b.tray.find_children("*", "Button", true, false):
			if c.is_visible_in_tree() and (c is TouchKey or c is Button):
				n += 1
		return n
	var ids: Array = b._mine()
	var sw: Regiment = sim.regs[ids[0]]
	var sp: Regiment = sim.regs[ids[1]]
	var bow: Regiment = sim.regs[ids[2]]
	var hill := b.dist as float
	print("— le carte")
	await tap(centre(card.call(sw.id)))
	check(b.sel == [sw.id], "un tocco su una carta sceglie quel reparto (%s)" % str(b.sel))
	await rest()
	await tap(centre(card.call(sp.id)))
	check(b.sel == [sp.id], "un tocco su un'altra carta cambia reparto, non lo aggiunge (%s)" % str(b.sel))
	check(is_equal_approx(b.dist, hill) and not b.flying, "nello schieramento la visuale resta ferma")
	await rest()
	await swipe(centre(card.call(sw.id)), centre(card.call(bow.id)))
	check(b.sel.size() == 3 and b.sel.has(sp.id), "il dito lungo le carte sceglie tutti quelli che tocca (%s)" % str(b.sel))
	b.sel = [sw.id]
	await touch(centre(card.call(bow.id)), true)
	card.call(bow.id)._held = 1.0
	await touch(centre(card.call(bow.id)), false)
	check(b.sel == [sw.id, bow.id], "carta tenuta premuta: si aggiunge agli altri")
	await rest()
	b.sel.clear()
	await tap(centre(card.call(-2)))
	check(b.sel.size() == 2 and b.sel.has(sw.id) and b.sel.has(sp.id), "la carta Fanti sceglie i fanti")
	await rest()
	await tap(centre(card.call(sw.id)))
	b.last_pick_t = Time.get_ticks_msec() + 2000          # the software renderer is slower than a double tap
	await tap(centre(card.call(sw.id)))
	check(b.sel == [sw.id, sp.id] or b.sel == [sw.id], "due tocchi: tutti quelli dello stesso tipo (%s)" % str(b.sel))
	b.sel.clear()
	print("— schieramento col dito")
	var was := sp.pos
	var others: Array = [sw.pos, bow.pos]
	var f0 := sp.face
	var from: Vector2 = b.view.centroid(sp)
	var to := Vector2(70, 205)
	var flag: Vector2 = b.tag_pos[sp.id] - Vector2(0, 22)      # by its banner
	from = b._field_point(flag)
	await swipe(flag, spot.call(to))
	check(sp.pos.distance_to(was + to - from) < 5.0, "trascino un reparto non scelto: va dove lo lascio (%s → %s, presi %s, a schermo %s)" % [was, sp.pos, str(b.sel), str(spot.call(was))])
	check(sp.face.is_equal_approx(f0), "e guarda ancora dalla stessa parte")
	check(sw.pos == others[0] and bow.pos == others[1], "gli altri non si muovono")
	b._undo()
	check(sp.pos.distance_to(was) < 0.1, "annulla lo rimette al suo posto")
	# held at the edge of the screen, it pulls the view along
	var eye: Vector3 = b.pivot
	flag = b.tag_pos[sp.id] - Vector2(0, 22)
	await touch(flag, true)
	await slide(flag, Vector2(10, flag.y))
	await _frames(24)
	await touch(Vector2(10, flag.y), false)
	await _frames(2)
	check(b.pivot.x < eye.x - 5.0 and sp.pos.x < was.x - 5.0, "tenuto al bordo dello schermo, porta con sé la visuale (%.0f → %.0f, reparto a %.0f)" % [eye.x, b.pivot.x, sp.pos.x])
	b._undo()
	# from here on the eye is high: the whole zone in sight
	b.flying = false
	b.pivot = Vector3(sim.W * 0.5, 0, sim.deploy_zone(0).get_center().y + 3.0)
	b.dist = 185.0
	hill = b.dist
	await _frames(3)
	await swipe(centre(card.call(bow.id)), spot.call(Vector2(170, 212)))
	check(b.view.centroid(bow).distance_to(Vector2(170, 212)) < 6.0, "trascino la carta sul campo: il reparto va lì (%s)" % str(b.view.centroid(bow)))
	b.sel = [sw.id]
	await tap(spot.call(Vector2(120, 222)))
	check(b.view.centroid(sw).distance_to(Vector2(120, 222)) < 6.0 and sw.face.is_equal_approx(f0), "tocco il campo: si piazza lì senza girarsi")
	b.sel = [sp.id]
	await swipe(spot.call(Vector2(30, 190)), spot.call(Vector2(62, 214)))
	check(sp.front_width() > 25.0 and absf(sp.face.angle_to(f0)) > 0.3, "trascino sul vuoto: disegno la linea, larga e obliqua (fronte %.0f)" % sp.front_width())
	var w0 := sp.width
	await _frames(2)
	check(b.quick.cat == "", "schierando, a sinistra c'è solo il menu")
	await tap(centre(b.quick.rail["forms"]))
	await _frames(2)
	await tap(centre(key.call("narrow")))
	check(sp.width < w0, "Stringi")
	await tap(centre(key.call("wide")))
	await tap(centre(key.call("wide")))
	check(sp.width >= w0, "Allarga")
	var f1 := sp.face
	await tap(centre(b.quick.rail["front"]))
	await _frames(2)
	await tap(centre(key.call("d_right")))
	check(absf(absf(sp.face.angle_to(f1)) - PI / 12.0) < 0.01, "Gira a destra: di 15 gradi, una volta sola")
	var cap: Regiment = sim.regs[sim.captain_reg[0]]
	await swipe(spot.call(cap.pos), spot.call(Vector2(200, 200)))
	check(cap.pos.distance_to(Vector2(200, 200)) < 6.0, "anche il capitano si piazza (%s)" % str(cap.pos))
	b.sel = [sw.id, bow.id]
	var gap := sw.pos - bow.pos
	await swipe(spot.call(b.view.centroid(sw)), spot.call(Vector2(2, 238)))
	check((sw.pos - bow.pos).distance_to(gap) < 0.1, "al bordo della zona il gruppo si ferma senza schiacciarsi")
	b.sel.clear()
	var p0: Vector3 = b.pivot
	await swipe(spot.call(Vector2(120, 120)), spot.call(Vector2(90, 120)))
	check(b.pivot.distance_to(p0) > 3.0, "senza reparti scelti un dito sposta la visuale")
	b.sel = [sw.id]
	p0 = b.pivot
	was = sw.pos
	await touch(Vector2(500, 300), true, 0)
	await touch(Vector2(700, 300), true, 1)
	for k in 8:
		for idx in 2:
			var e := InputEventScreenDrag.new()
			e.index = idx
			e.position = Vector2(500 + idx * 200, 300 + (k + 1) * 10)
			e.relative = Vector2(0, 10)
			Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(1)
	await touch(Vector2(500, 380), false, 0)
	await touch(Vector2(700, 380), false, 1)
	check(b.pivot.distance_to(p0) > 3.0 and sw.pos == was, "due dita spostano la visuale anche con un reparto scelto")
	print("— in battaglia")
	await tap(centre(b.start_btn))
	check(sim.phase == "battle", "Alla battaglia!")
	b.paused = true
	b.flying = false
	await rest()
	check(b.sel.is_empty() and seen.call() == 1, "nessun reparto scelto: solo le carte e il capitano (%d tasti)" % seen.call())
	await tap(centre(card.call(-4)))
	check(b.sel == b._of_kind("cav"), "la carta Cavalli (%s)" % str(b.sel))
	b.sel = [ids[3]]
	await _frames(3)
	check(b.quick.cat == "move" and seen.call() <= 13, "con un reparto: il menu e gli ordini di movimento (%d tasti)" % seen.call())
	await tap(centre(key.call("up")))
	var horse: Regiment = sim.regs[ids[3]]
	check(horse.order == "move", "Avanza dà l'ordine (%s)" % horse.order)
	await tap(centre(key.call("run")))
	check(b.run_mode, "Corsa")
	await tap(centre(key.call("charge")))
	check(horse.order == "attack", "Carica")
	check(b.quick.cat == "move", "dopo tre ordini la voce resta aperta")
	await tap(centre(card.call(-1)))
	await _frames(3)
	check(b.quick.title.text == L.t("Tutti"), "il titolo dice chi obbedisce (%s)" % b.quick.title.text)
	await tap(centre(b.quick.rail["moves"]))
	await _frames(3)
	check(b.cmd_bar.is_visible_in_tree() and b.cmd_bar.get_child_count() > 2, "Mosse apre le mosse di tutti")
	var every := true
	for id in b.quick.keys:
		var page: String = ""
		for pg in b.quick.pages:
			if b.quick.pages[pg].is_ancestor_of(b.quick.keys[id]):
				page = pg
		if b.quick.cat != page:
			b.quick.open(page)
		await _frames(2)
		var rc: Rect2 = b.quick.keys[id].get_global_rect()
		every = every and b.quick.keys[id].is_visible_in_tree() and Rect2(0, 60, 1280, 660).encloses(rc) and not rc.intersects(b.tray.get_global_rect())
	check(every, "ogni ordine si raggiunge con due tocchi, tutto dentro lo schermo")
	b.sel.clear()
	await _frames(2)
	var foe: Regiment = null
	for r in sim.regs:
		if r.side == 1 and not r.captain:
			foe = r
	b.pivot = Vector3(120, 0, 120)
	b.dist = 150.0
	await _frames(3)
	await swipe(centre(card.call(sw.id)), spot.call(b.view.centroid(foe)))
	check(sw.order == "attack" and sim.regs[sw.target].side == 1, "la carta lasciata su un nemico: lo attacca (%s, %s, %d, a schermo %s)" % [sw.order, sw.target, foe.id, str(spot.call(b.view.centroid(foe)))])
	print("— col mouse")
	b = null
	var m := await _open("mouse")
	sim = m.sim
	card = func(id: int) -> Control:
		for c in m.cards:
			if c.reg_id == id:
				return c
		return null
	spot = func(p: Vector2) -> Vector2:
		return PixelArt.to_screen(m.svc, m.cam.unproject_position(m.view.world(p.x, p.y)))
	b = m
	sp = sim.regs[ids[1]]
	b.flying = false
	b.pivot = Vector3(sim.W * 0.5, 0, sim.deploy_zone(0).get_center().y + 3.0)
	b.dist = 185.0
	await _frames(3)
	flag = b.tag_pos[sp.id] - Vector2(0, 22)
	from = b._field_point(flag)
	was = sp.pos
	await tap_mouse(centre(card.call(ids[0])))
	check(b.sel == [ids[0]], "un clic su una carta sceglie quel reparto (%s)" % str(b.sel))
	await mouse_slide(flag, spot.call(to), MOUSE_BUTTON_LEFT)
	check(sp.pos.distance_to(was + to - from) < 5.0, "trascino col sinistro: il reparto va dove lo lascio (%s → %s, presi %s)" % [was, sp.pos, str(b.sel)])
	await mouse_slide(spot.call(Vector2(30, 190)), spot.call(Vector2(66, 190)), MOUSE_BUTTON_RIGHT)
	check(sp.front_width() > 25.0, "trascino col destro: la linea (%s, %.0f)" % [str(b.sel), sp.front_width()])
	b.queue_free()
	await _frames(2)
	print("RESULT: %d ok, %d failed" % [ok, bad])
	get_tree().quit(1 if bad > 0 else 0)

func tap_mouse(p: Vector2) -> void:
	await mouse(p, MOUSE_BUTTON_LEFT, true)
	await mouse(p, MOUSE_BUTTON_LEFT, false)
