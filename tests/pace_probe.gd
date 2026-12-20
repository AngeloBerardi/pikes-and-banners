extends SceneTree
## Misura il ritmo delle battaglie senza grafica: secondi al primo contatto, durata, perdite.
## godot --headless --path . --script res://tests/pace_probe.gd

func army(regs: Array, cap := false, ai := 1, doc := "martello") -> Dictionary:
	var a: Array = []
	for r in regs:
		a.append({"type": r[0], "men": r[1], "xp": 0})
	return {"regs": a, "captain": cap, "ai": ai, "faction": "serrata", "doctrine": doc}

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var setups := {
		"piccola": [[["recruit", 20], ["militia", 15], ["archers", 10]], [["bandits", 40]]],
		"media": [[["swords", 40], ["spears", 40], ["archers", 30], ["lightcav", 20]], [["swords", 40], ["spears", 40], ["archers", 30], ["lightcav", 20]]],
		"grande": [[["swords", 80], ["spears", 80], ["archers", 60], ["knights", 30]], [["swords", 80], ["spears", 80], ["xbows", 50], ["lightcav", 40]]],
	}
	for name in setups:
		var tot := [0, 0, 0]
		for k in 4:
			var s := BattleSim.new()
			s.setup({"seed": 300 + k, "max_per_side": 300, "armies": [army(setups[name][0], true), army(setups[name][1], true)]})
			s.start()
			var first := -1
			while s.phase == "battle" and s.tick < BattleSim.TIME_LIMIT:
				s.step(10)
				if first < 0 and s.last_blood > 0:
					first = s.last_blood
			tot[0] += first; tot[1] += s.tick
			print("%s #%d  primo sangue %.0fs  fine %.0fs  vince %d" % [name, k, first * BattleSim.DT, s.tick * BattleSim.DT, s.winner])
	print("probe %d ms" % (Time.get_ticks_msec() - t0))
	quit()
