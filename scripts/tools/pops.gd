extends Node
## Does anything leap? Plays real battles at 30 pictures a second and works out, as the shader does, where the
## head, the hands and the feet of a part of the men are in every picture: more than 35 cm (of the model) from one
## picture to the next beside the way he has gone is a leap, and a foot on the ground that travels is a slip.
##   godot --headless --path . --fixed-fps 30 -- --pops [--secs=70] [--runs=2] [--seed=1]

const BONES := [5, 9, 13, 17, 21]      # the ball of the foot, not the ankle: the ankle goes over it while it stands
const NAMES := ["testa", "mano s", "mano d", "piede s", "piede d"]
const EVERY := 3
const LEAP := 0.35

var secs := 70.0
var runs := 2
var seed_ := 1
var img: Image
var t := 0.0
var last := {}
var leaps := {}
var count := 0
var seen := 0
var slips := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--runs="):
			runs = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			seed_ = int(a.get_slice("=", 1))
	img = (load("res://assets/models/moves.res") as Texture2D).get_image()
	Game.no_save = true
	Game.tool_mode = true
	_run()

func _run() -> void:
	var player: Node = load("res://scripts/tools/playtest.gd").new()
	var foes := [[["swords", 60], ["spears", 60], ["archers", 40], ["lightcav", 30]], [["pikes", 70], ["halberds", 40], ["longbow", 40], ["knights", 30]]]
	for k in runs:
		var mine: Dictionary = player._army([["swords", 50], ["spears", 60], ["archers", 40], ["knights", 25], ["lightcav", 25]], "player", -1)
		var foe: Dictionary = player._army(foes[k % 2], ["valdor", "serrata"][k % 2], 2)
		Game.start_battle({"biome": "green", "seed": seed_ * 100 + k, "max_per_side": 300, "hour": 11.0, "armies": [mine, foe]}, "quick")
		for q in 4:
			await get_tree().process_frame
		var b: Control = Game.screen
		b.sim.preset_deploy(0, "classico")
		b._start()
		last.clear()
		var till := t + secs
		var thought := -1
		while t < till:
			await get_tree().process_frame
			t += 1.0 / 30.0
			if b.sim.phase == "battle" and b.sim.tick / 30 != thought:
				thought = b.sim.tick / 30
				player._think(b, b.sim)
			_look(b.view, b.sim)
			if b.end_panel != null:
				break
		if b.end_panel == null:
			b._show_end()
		Game.battle_finished(b.sim.results())
		await get_tree().process_frame
	var minutes := seen / 1800.0
	print("salti: %d in %.0f minuti-uomo guardati = %.1f al minuto per 100 uomini" % [count, minutes, count / maxf(minutes, 0.01) * 100.0])
	for pace in slips:
		var sl: Array = slips[pace]
		print("piede a terra, %s: scivola di %.0f cm al secondo (va a %.1f m/s, %d misure)" % [pace, sl[0] / sl[1] * 100.0, sl[2] / sl[1], sl[1]])
	var keys := leaps.keys()
	keys.sort_custom(func(a, c): return leaps[a] > leaps[c])
	for key in keys.slice(0, 16):
		print("  %5d  %s" % [leaps[key], key])
	get_tree().quit()

func _look(view: BattleView, sim: BattleSim) -> void:
	for i in range(0, sim.n, EVERY):
		if sim.sst[i] == 2 or view.lying[i] == 1:
			last.erase(i)
			continue
		var g: int = view.group_of[i]
		var b: PackedFloat32Array = view.gbuf[g]
		var o: int = view.slot_of[i] * 20
		var kind: String = view.groups[g]["kind"]
		var st := Outfits.set_of(kind)
		var c := Color(b[o + 16], b[o + 17], b[o + 18], b[o + 19])
		var bs := Basis(Vector3(b[o], b[o + 4], b[o + 8]), Vector3(b[o + 1], b[o + 5], b[o + 9]), Vector3(b[o + 2], b[o + 6], b[o + 10]))
		var at := Vector3(b[o + 3], b[o + 7], b[o + 11])
		var id := fmod(view.slot_of[i] * 0.6180340, 1.0) if view.get("foot") != null else c.r
		var p := _pose(st, c, id, c.r if view.get("foot") != null else -1.0)
		var now := []
		for q in BONES.size():
			now.append(bs * p[q])
		var root := Vector2(sim.sx[i], sim.sy[i])
		if last.has(i):
			seen += 1
			var was: Array = last[i]
			var far := 0.0
			var which := 0
			for q in BONES.size():
				var d: float = (now[q] - was[0][q]).length() / BattleView.S
				if d > far:
					far = d
					which = q
			var hop: float = (at - was[1]).length()
			if far > LEAP or hop > 0.75:
				count += 1
				var key := "%s -> %s  (%s)%s" % [_say(was[2]), _say(c), NAMES[which] if far > LEAP else "tutto", " a cavallo" if st >= 10 else ""]
				if OS.has_environment("POPS"):
					key += " set %d du %.2f" % [st, c.b - (was[2] as Color).b]
				leaps[key] = int(leaps.get(key, 0)) + 1
			# of his two feet the one that carries him is the one that moves less over the ground
			if st < 10 and c.g > 0.3 and c.b < 0.01:
				var least := 9.0
				for low: int in [3, 4]:
					if now[low].y > 0.06 * BattleView.S:
						continue        # in the air (who runs flies between one foot and the other)
					least = minf(least, Vector2(now[low].x + at.x - was[0][low].x - was[1].x, now[low].z + at.z - was[0][low].z - was[1].z).length() * 30.0)
				if least > 8.9:
					last[i] = [now, at, c]
					continue
				var pace := "passo" if c.g < 1.05 else ("corsa" if c.a < 12.0 else "fuga")
				var sl: Array = slips.get(pace, [0.0, 0, 0.0])
				slips[pace] = [sl[0] + least, sl[1] + 1, sl[2] + Vector2(at.x - was[1].x, at.z - was[1].z).length() * 30.0]
		last[i] = [now, at, c]

func _say(c: Color) -> String:
	if c.g < 0.0:
		return "cade"
	var s := ["", "saldo ", "esulta ", "fugge ", "seduto "][clampi(int(c.a / 4.0), 0, 4)] as String
	if c.b - floorf(c.b) > 0.001:
		return s + ["colpo A", "colpo B", "colpo C", "colpito", "a terra"][clampi(int(c.b), 0, 4)]
	return s + ("fermo" if c.g < 0.05 else ("passo" if c.g < 1.2 else "corsa"))

# ---------------------------------------------------------------- the shader, on paper (men.gdshaderinc)

func _bone(slot: int, st: int, u: float, b: int) -> Vector3:
	var card := img.get_pixel(slot, st)
	var loops := card.a > 0.0
	var f := fposmod(u, 1.0) * card.b if loops else clampf(u, 0.0, 1.0) * (card.b - 1.0)
	var f0 := floorf(f)
	var f1 := f0 + 1.0
	if f1 >= card.b:
		f1 = 0.0 if loops else f0
	var a := img.get_pixel(int(card.r) + b * 2 + 1, int(card.g) + int(f0))
	var c := img.get_pixel(int(card.r) + b * 2 + 1, int(card.g) + int(f1))
	return Vector3(a.r, a.g, a.b).lerp(Vector3(c.r, c.g, c.b), f - f0)

func _pose(st: int, c: Color, id: float, foot: float) -> Array:
	var act := floorf(c.b + 0.001)
	var p := c.b - act
	var dead := clampf(-c.g, 0.0, 1.0)
	var mv := (p * 1.7 if act < 2.5 else 0.0) if c.g < 0.0 else c.g
	var code := floorf(c.a + 0.001)
	var ready := clampf((c.a - code) * 1.06, 0.0, 1.0)
	var state := floorf(code / 4.0 + 0.001)
	var loco := clampf(mv / 0.38, 0.0, 1.0)
	var run := clampf((mv - 1.05) / 0.4, 0.0, 1.0)
	var slots := [1, 0, 2, 3]
	var ws := [(1.0 - loco) * (1.0 - ready), (1.0 - loco) * ready, loco * (1.0 - run), loco * run]
	match int(state):
		1: slots = [0, 9, 2, 3]
		2: slots = [1, 10, 2, 3]
		4: slots = [1, 15, 2, 3]
		3:
			slots = [0, 2, 3, 11]
			ws = [1.0 - loco, loco * (1.0 - run), loco * run * (1.0 - ready), loco * run * ready]
	var own := 0.92 + 0.16 * fposmod(sin((id + 5.0) * 127.1 + 9.7) * 43758.5453, 1.0)
	var us := []
	var hip := 2
	for k in 4:
		var u := t * own / absf(img.get_pixel(slots[k], st).a) + id * 7.0
		if foot >= 0.0 and slots[k] in [2, 3, 11]:
			u = foot
		us.append(u)
		if slots[k] in [2, 3, 11] and ws[k] > 0.5 * loco:
			hip = k
	var slot := -1
	var ou := p
	var ow := 0.0
	var shoots := (st >= 5 and st <= 8) or st >= 12
	if dead > 0.0:
		slot = 8 if act > 2.5 else 12 + int(act)
		ou = p if act > 2.5 else dead
		ow = 1.0 if act > 2.5 else smoothstep(0.0, 0.16, dead)
	elif p > 0.0001:
		slot = 4 + int(act)
		ow = (1.0 if shoots and slot == 4 else smoothstep(0.0, 0.14 if shoots and slot == 6 else 0.07, p)) * (1.0 if shoots and slot == 6 else 1.0 - smoothstep(0.9, 1.0, p))
	var out := []
	var legs := dead <= 0.0 and act < 3.5
	for b: int in BONES:
		var v := Vector3.ZERO
		for k in 4:
			if ws[k] > 0.002:
				v += _bone(slots[k], st, us[k], b) * ws[k]
		if slot >= 0:
			var low := b > 13 and b < 22
			var w := ow * (1.0 - loco if low and legs else 1.0)
			var v1 := _bone(slot, st, ou, b)
			if not low and loco > 0.01 and legs:
				v1 += (_bone(slots[hip], st, us[hip], 0) - _bone(slot, st, ou, 0)) * loco
			v = v.lerp(v1, w)
		out.append(v)
	return out
