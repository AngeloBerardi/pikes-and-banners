extends Node
## The fighting as the player sees it, moment by moment: where the view opens for a small company and
## for a host, the shock of a charge a few tenths of a second apart, the rout, the last look at the field.
## xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 20 -- --action=/tmp/a [--only=open|charge|end|small|world]
## With --fixed-fps every frame is worth the same time, however long the drawing takes: dust and movements
## are seen as on a phone. `world`: arriving in a town, recruits, loot, a promotion, a level.

var out := "/tmp/action"

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	Settings.quality = 2
	Settings.shadows = true
	Settings.crashed = false
	Settings.controls = "touch"
	Game.tool_mode = false      # the camera work the player sees
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _army(list: Array, fac: String, ai: int) -> Dictionary:
	return {"regs": list.map(func(x): return {"type": x[0], "men": x[1], "xp": 2}), "captain": true, "faction": fac, "ai": ai, "doctrine": "martello"}

func _shot(name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
	print("azione ", name)

func _open(mine: Array, foe: Array, biome := "green") -> Control:
	Game.start_battle({"biome": biome, "seed": 5, "max_per_side": 220, "hour": 11.0,
		"armies": [_army(mine, "player", -1), _army(foe, "valdor", 1)]}, "quick")
	await _frames(12)
	var b: Control = Game.screen
	b.paused = true
	return b

func _step(b: Control, n: int) -> void:
	for k in n:
		if b.sim.phase != "battle":
			return
		b.view.snapshot()
		b.sim.step(1)

func _run() -> void:
	await _frames(5)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	if only in ["", "open", "small"]:
		var b := await _open([["recruit", 10], ["militia", 8], ["archers", 6]], [["bandits", 16], ["brigands", 6]])
		await _shot("1_pochi")
		b._start()
		await _frames(30)
		await _shot("1_pochi_via")
		# from here on the battle runs by itself, four times as fast, and the eye does what the player sees
		b.paused = false
		b._on_card(-1)
		b._o_charge()
		b.speed = 4.0
		for q in 9:
			await _frames(26)
			if b.sim.phase != "battle":
				break
			await _shot("1_pochi_segue_%d" % q)
	if only in ["", "open"]:
		var b := await _open([["swords", 60], ["spears", 60], ["archers", 60], ["knights", 40], ["stradiots", 40], ["pikes", 60]], [["pikes", 60], ["halberds", 60]])
		await _shot("2_molti")
	if only in ["", "charge", "end"]:
		var b := await _open([["knights", 40], ["swords", 50]], [["militia", 60], ["archers", 40]])
		b.sim.ai[1] = null
		b._start()
		var hit := [false]
		var at := [Vector2.ZERO]
		b.sim.event.connect(func(kind, d):
			if kind == "charge" and not hit[0] and b.sim.regs[d["reg"]].kind() == "cav":
				hit[0] = true
				at[0] = b.sim.regs[d["reg"]].pos.lerp(b.sim.regs[d["on"]].pos, 0.6))
		var foe := -1
		for r in b.sim.regs:
			if r.side == 1 and not r.captain and r.type == "militia":
				foe = r.id
		for id in b._mine():
			b.sim.order_attack(id, foe)
			b.sim.regs[id].run = true
		var guard := 0
		while not hit[0] and guard < 1200 and b.sim.phase == "battle":
			_step(b, 1)
			guard += 1
			if guard % 10 == 0:
				await _frames(1)
		print("carica al turno ", b.sim.tick, " ", hit[0])
		if only != "end":
			b.peek_t = 0.0
			b.flying = false
			b.pivot = Vector3(at[0].x, 0, at[0].y)
			b.dist = 30.0
			b.yaw = 0.7
			for q in 7:
				await _shot("3_carica_%d" % q)
				_step(b, 2)
		while b.sim.phase == "battle" and guard < 4000:
			_step(b, 1)
			guard += 1
			if guard % 10 == 0:
				await _frames(1)
		await _frames(8)
		await _shot("4_vittoria")
	if only == "film":
		await _film()
	if only in ["", "world"]:
		await _world()
	get_tree().quit()

## the shock of two lines on foot and of a wedge of knights, a picture for each frame, to be sewn into a film
## (`--fixed-fps 20 -- --action=DIR --only=film [--hour=18.6]`)
func _film() -> void:
	Settings.quality = 1
	var b := await _open([["swords", 36], ["knights", 12]], [["militia", 36], ["spears", 18]])
	b.sim.ai[1] = null
	b._start()
	var r: Array = b.sim.regs
	var foe := -1
	for g in r:
		if g.side == 1 and not g.captain and g.type == "militia":
			foe = g.id
	for g in r:
		if g.side == 0:
			b.sim.order_attack(g.id, foe)
			g.run = true
	var touch := func() -> bool:
		for i in b.sim.n:
			if b.sim.satk[i] > 0:
				return true
		return false
	var guard := 0
	while guard < 1500 and not touch.call():
		var near := 1e9
		for g in r:
			if g.side == 0 and not g.captain:
				near = minf(near, g.pos.distance_to(r[foe].pos))
		if near < 24.0:
			break
		_step(b, 1)
		guard += 1
		if guard % 10 == 0:
			await _frames(1)
	b.hud.visible = false if b.get("hud") != null else true
	b.paused = false
	b.speed = 1.0
	Settings.drama = false
	# --hour=18.6: at that hour, looking nearly into the sun
	var yaw := 0.75
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hour="):
			b.view.set_hour(a.trim_prefix("--hour=").to_float())
			yaw = atan2(-Look.sun_to.x, -Look.sun_to.z) + 0.35
	for q in 210:
		b.peek_t = 0.0
		b.flying = false
		var at: Vector2 = r[foe].pos
		b.pivot = b.pivot.lerp(Vector3(at.x, 0, at.y), 1.0 if q == 0 else 0.05)
		b.dist = lerpf(26.0, 15.0, smoothstep(0.0, 90.0, q))
		b.yaw = yaw + q * 0.0022
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(out + "/f_%04d.jpg" % q, 0.92)
	print("azione film")

func _world() -> void:
	Game.no_save = true
	Game.new_campaign({"name": "Lucrezia"})
	await _frames(6)
	var ws = Game.screen
	var c: Campaign = Game.campaign
	ws.paused = true
	c.story = {}
	c.gold = 900
	ws._open_town(0)
	for k in 5:
		await _frames([1, 8, 14, 16, 24][k])
		await _shot("5_arrivo_%d" % k)
	c.gold += 240
	ws._open_town(0, "notabili")
	ws.view.life.join(["recruit", "militia", "archer", "recruit", "recruit", "spear"])
	for k in 3:
		await _frames([10, 24, 36][k])
		await _shot("6_reclute_%d" % k)
	ws._close()
	c.last_loot = ["spada", "elmo"] if false else Armeria.ITEMS.keys().slice(3, 8)
	ws._loot_panel()
	await _frames(9)
	await _shot("7_bottino_0")
	await _frames(24)
	await _shot("7_bottino_1")
	ws._close()
	Honour.promoted(ws, "recruit", "militia", 6)
	for k in 4:
		await _frames([8, 8, 6, 14][k])
		await _shot("8_promossi_%d" % k)
	await _frames(40)
	Honour.level(ws, c)
	await _frames(24)
	await _shot("9_livello")
