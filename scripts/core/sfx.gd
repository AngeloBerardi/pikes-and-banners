extends Node
## Sounds and music made in code (no audio files): clash of steel, volleys, horns, drums, clicks,
## and two short looping tunes (camp and battle) built from a small modal melody.

const RATE := 22050
var cache := {}
var players: Array = []
var music_player: AudioStreamPlayer
var current := ""

func _ready() -> void:
	for k in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	# the tunes are not looped inside the stream: on some phones the app died exactly when the
	# battle tune wrapped around, so it is simply started again when it ends
	music_player.finished.connect(_music_again)

func _music_again() -> void:
	if current == "" or Settings.music_volume <= 0.01:
		return
	if Settings.battle_live:
		Settings.crumb("musica: ricomincia")
	music_player.play()

func play(name: String, vol := 1.0) -> void:
	if Settings.sfx_volume <= 0.01 or DisplayServer.get_name() == "headless":
		return
	if Settings.lean_battle and Settings.battle_live:
		return
	Settings.stage("suono " + name)
	if not cache.has(name):
		Settings.crumb("primo suono: " + name)
		cache[name] = _make(name)
	for p: AudioStreamPlayer in players:
		if not p.playing:
			p.stream = cache[name]
			p.volume_db = linear_to_db(clampf(vol * Settings.sfx_volume, 0.001, 1.0))
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return

func music(name: String) -> void:
	if name == current or DisplayServer.get_name() == "headless":
		return
	current = name
	if name == "" or Settings.music_volume <= 0.01:
		music_player.stop()
		return
	var key := "music_" + name
	if not cache.has(key):
		# written note by note by Score: in a worker thread, so the screen does not wait for it
		if not _making.has(name):
			var rate := RATE
			_making[name] = WorkerThreadPool.add_task(func(): _made[name] = Score.render(name, rate))
		music_player.stop()
		return
	_play_music(key)

var _making := {}                  # tune name -> worker task id
var _made := {}                    # tune name -> samples, handed over by the worker

func _play_music(key: String) -> void:
	music_player.stream = cache[key]
	music_player.volume_db = linear_to_db(Settings.music_volume * 0.5)
	music_player.play()

func _process(_d: float) -> void:
	for name in _making.keys():
		if WorkerThreadPool.is_task_completed(_making[name]) and _made.has(name):
			WorkerThreadPool.wait_for_task_completion(_making[name])
			cache["music_" + name] = _wav(_made[name])
			_making.erase(name)
			_made.erase(name)
			if current == name and Settings.music_volume > 0.01:
				_play_music("music_" + name)

func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w

func _make(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	var d := PackedFloat32Array()
	match name:
		"clash":
			d.resize(int(RATE * 0.35))
			for i in d.size():
				var t := float(i) / RATE
				var env := exp(-t * 14.0)
				d[i] = (rng.randf_range(-1, 1) * 0.5 + sin(t * TAU * 2350.0) * 0.3 + sin(t * TAU * 3170.0) * 0.25) * env * 0.7
		"volley":
			d.resize(int(RATE * 0.9))
			var lp := 0.0
			for i in d.size():
				var t := float(i) / RATE
				lp = lerpf(lp, rng.randf_range(-1, 1), 0.08 + 0.2 * t)
				d[i] = lp * sin(PI * t / 0.9) * 1.4
		"horn":
			d.resize(int(RATE * 1.1))
			for i in d.size():
				var t := float(i) / RATE
				var f := 196.0 + 98.0 * smoothstep(0.0, 0.25, t)
				var env := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.8, 1.1, t))
				var ph := t * TAU * f
				d[i] = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.25 + sin(ph * 3.0) * 0.12) * env * 0.6
		"drum":
			d.resize(int(RATE * 1.2))
			for i in d.size():
				var t := float(i) / RATE
				var tt := fmod(t, 0.4)
				d[i] = sin(tt * TAU * (90.0 - tt * 60.0)) * exp(-tt * 9.0) * 0.8
		"boom":
			# a stone against a wall: a low blow and the rubble after it
			d.resize(int(RATE * 0.9))
			var low := 0.0
			for i in d.size():
				var t := float(i) / RATE
				low = lerpf(low, rng.randf_range(-1, 1), 0.06)
				d[i] = sin(t * TAU * (62.0 - t * 30.0)) * exp(-t * 5.0) * 0.8 + low * exp(-t * 3.5) * 1.1
		"charge":
			# horses into men: the rumble that swells, the crash of wood and iron, the ground after it
			d.resize(int(RATE * 1.3))
			var lo := 0.0
			var hi := 0.0
			for i in d.size():
				var t := float(i) / RATE
				lo = lerpf(lo, rng.randf_range(-1, 1), 0.05)
				hi = lerpf(hi, rng.randf_range(-1, 1), 0.55)
				var gallop := absf(sin(t * TAU * 5.2)) * smoothstep(0.0, 0.25, t) * (1.0 - smoothstep(0.3, 0.42, t))
				var crash := 0.0 if t < 0.3 else exp(-(t - 0.3) * 5.0)
				d[i] = lo * (gallop * 2.2 + crash * 2.4) + hi * (0.0 if t < 0.3 else exp(-(t - 0.3) * 16.0)) * 0.7 + sin(t * TAU * 54.0) * crash * 0.6
		"cheer":
			# many throats: noise through three vowels, rising and falling
			d.resize(int(RATE * 2.2))
			var f1 := Vector2.ZERO
			var f2 := Vector2.ZERO
			for i in d.size():
				var t := float(i) / RATE
				var x := rng.randf_range(-1, 1)
				var w1 := TAU * (520.0 + 120.0 * sin(t * 2.1)) / RATE
				var w2 := TAU * (1050.0 + 160.0 * sin(t * 1.4 + 1.0)) / RATE
				f1.y += x * 0.10 - f1.x * w1 * w1 - f1.y * 0.05
				f1.x += f1.y
				f2.y += x * 0.12 - f2.x * w2 * w2 - f2.y * 0.08
				f2.x += f2.y
				d[i] = (f1.y * 1.0 + f2.y * 0.75) * smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(1.1, 2.2, t)) * (0.8 + 0.2 * sin(t * TAU * 3.3))
		"coin":
			d.resize(int(RATE * 0.4))
			for i in d.size():
				var t := float(i) / RATE
				var second := maxf(0.0, t - 0.07)
				d[i] = sin(t * TAU * 2093.0) * exp(-t * 22.0) * 0.22 + (0.0 if t < 0.07 else sin(second * TAU * 2794.0) * exp(-second * 14.0) * 0.26)
		"honour":
			# three notes of brass: a rise in rank
			d.resize(int(RATE * 1.3))
			for i in d.size():
				var t := float(i) / RATE
				var k := mini(2, int(t / 0.17))
				var f: float = [392.0, 523.3, 659.3][k]
				var at := t - k * 0.17
				var env := smoothstep(0.0, 0.02, at) * (exp(-at * 5.0) if k < 2 else exp(-at * 2.6))
				var ph := t * TAU * f
				d[i] = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.28 + sin(ph * 3.0) * 0.14) * env * 0.5
		"whoosh":
			d.resize(int(RATE * 0.22))
			var air := 0.0
			for i in d.size():
				var t := float(i) / RATE
				air = lerpf(air, rng.randf_range(-1, 1), 0.12 + 1.6 * t)
				d[i] = air * sin(PI * t / 0.22) * 0.9
		"clang":
			d.resize(int(RATE * 0.5))
			for i in d.size():
				var t := float(i) / RATE
				d[i] = (sin(t * TAU * 1480.0) * 0.4 + sin(t * TAU * 2230.0) * 0.3 + sin(t * TAU * 3550.0) * 0.2) * exp(-t * 9.0)
		"order":
			d.resize(int(RATE * 0.12))
			for i in d.size():
				var t := float(i) / RATE
				d[i] = sin(t * TAU * 660.0) * exp(-t * 30.0) * 0.4
		_:
			d.resize(int(RATE * 0.06))
			for i in d.size():
				var t := float(i) / RATE
				d[i] = sin(t * TAU * 900.0) * exp(-t * 60.0) * 0.35
	return _wav(d)
