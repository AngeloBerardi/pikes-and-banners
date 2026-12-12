class_name Score
extends RefCounted
## The music, written as notes and played by a small synthesiser (no audio files, no autoloads:
## it can be rendered in a worker thread). Two pieces that loop: "camp" (menu, map: a lute, a
## flute and a slow pad over a dorian round) and "battle" (drums, low strings and brass in D minor).
## Chords and melodies are listed bar by bar; `render` mixes every voice into one buffer, adds a
## little room and returns mono samples at `rate`.

const BAR := 4.0                      # beats in a bar

# wavetables: the weights of the first harmonics of each timbre
const H_LUTE := [1.0, 0.62, 0.42, 0.26, 0.16, 0.1, 0.06]
const H_FLUTE := [1.0, 0.14, 0.06, 0.02]
const H_PAD := [1.0, 0.5, 0.34, 0.2, 0.14, 0.1, 0.07]
const H_BRASS := [1.0, 0.85, 0.62, 0.5, 0.38, 0.28, 0.2, 0.12]
const H_BASS := [1.0, 0.45, 0.18]
const H_BELL := [1.0, 0.0, 0.5, 0.0, 0.0, 0.3]

# ---- camp: D dorian, 72 beats a minute, sixteen bars (a theme, then its answer)
const CAMP_CHORDS := [
	[50, 53, 57], [48, 52, 55], [46, 50, 53], [48, 52, 55], [50, 53, 57], [43, 47, 50], [48, 52, 55], [50, 53, 57],
	[50, 53, 57], [46, 50, 53], [41, 45, 48], [48, 52, 55], [50, 53, 57], [46, 50, 53], [48, 52, 55], [45, 49, 52]]
## [beat in the bar, note, beats long]
const CAMP_MELODY := [
	[[0, 74, 1.5], [1.5, 72, 0.5], [2, 69, 2]],
	[[0, 67, 1], [1, 69, 1], [2, 72, 2]],
	[[0, 77, 1.5], [1.5, 74, 0.5], [2, 70, 2]],
	[[0, 72, 1], [1, 67, 1], [2, 64, 2]],
	[[0, 74, 1], [1, 76, 0.5], [1.5, 77, 0.5], [2, 81, 2]],
	[[0, 79, 1.5], [1.5, 77, 0.5], [2, 76, 1], [3, 74, 1]],
	[[0, 72, 1], [1, 74, 1], [2, 76, 1], [3, 72, 1]],
	[[0, 74, 3.5]],
	[[0, 81, 2], [2, 77, 1], [3, 74, 1]],
	[[0, 77, 1.5], [1.5, 79, 0.5], [2, 79, 2]],
	[[0, 77, 1], [1, 81, 1], [2, 84, 2]],
	[[0, 79, 1.5], [1.5, 76, 0.5], [2, 72, 2]],
	[[0, 74, 1], [1, 77, 1], [2, 76, 1], [3, 74, 1]],
	[[0, 70, 1], [1, 74, 1], [2, 77, 2]],
	[[0, 76, 1], [1, 72, 1], [2, 79, 1], [3, 76, 1]],
	[[0, 73, 2], [2, 69, 1], [3, 73, 1]]]

# ---- battle: D minor, 118 beats a minute, sixteen bars
const WAR_CHORDS := [
	[50, 53, 57], [50, 53, 57], [46, 50, 53], [48, 52, 55], [50, 53, 57], [50, 53, 57], [46, 50, 53], [45, 49, 52],
	[43, 46, 50], [41, 45, 48], [48, 52, 55], [45, 49, 52], [50, 53, 57], [46, 50, 53], [48, 52, 55], [45, 49, 52]]
const WAR_MELODY := [
	[[0, 74, 0.5], [0.5, 74, 0.5], [1, 77, 1], [2, 76, 0.5], [2.5, 74, 0.5], [3, 72, 1]],
	[[0, 74, 0.5], [0.5, 74, 0.5], [1, 77, 1], [2, 81, 2]],
	[[0, 82, 0.5], [0.5, 82, 0.5], [1, 81, 1], [2, 79, 0.5], [2.5, 77, 0.5], [3, 74, 1]],
	[[0, 76, 1], [1, 79, 1], [2, 76, 0.5], [2.5, 74, 0.5], [3, 72, 1]],
	[[0, 74, 0.5], [0.5, 74, 0.5], [1, 77, 1], [2, 76, 0.5], [2.5, 74, 0.5], [3, 72, 1]],
	[[0, 74, 0.5], [0.5, 77, 0.5], [1, 81, 1], [2, 86, 2]],
	[[0, 82, 1], [1, 81, 1], [2, 77, 1], [3, 79, 1]],
	[[0, 81, 0.5], [0.5, 79, 0.5], [1, 77, 0.5], [1.5, 76, 0.5], [2, 73, 2]],
	[[0, 79, 1], [1, 82, 1], [2, 79, 0.5], [2.5, 77, 0.5], [3, 74, 1]],
	[[0, 77, 1], [1, 81, 1], [2, 84, 2]],
	[[0, 79, 0.5], [0.5, 79, 0.5], [1, 76, 1], [2, 72, 1], [3, 76, 1]],
	[[0, 81, 1], [1, 76, 1], [2, 73, 2]],
	[[0, 74, 1], [1, 77, 1], [2, 81, 1], [3, 86, 1]],
	[[0, 82, 1], [1, 77, 1], [2, 82, 2]],
	[[0, 84, 1], [1, 79, 1], [2, 76, 1], [3, 72, 1]],
	[[0, 73, 0.5], [0.5, 76, 0.5], [1, 81, 1], [2, 73, 2]]]

var rate := 22050
var buf := PackedFloat32Array()
var n := 0
var rng := RandomNumberGenerator.new()
var _tabs := {}

static func hz(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)

## the finished piece: mono samples in -1..1
static func render(name: String, p_rate := 22050) -> PackedFloat32Array:
	var s := Score.new()
	s.rate = p_rate
	s.rng.seed = 4242
	return s._piece(name == "battle")

func _table(weights: Array) -> PackedFloat32Array:
	var key := str(weights)
	if _tabs.has(key):
		return _tabs[key]
	var t := PackedFloat32Array()
	t.resize(1024)
	var peak := 0.0001
	for i in 1024:
		var v := 0.0
		for h in weights.size():
			v += float(weights[h]) * sin(TAU * float(i) / 1024.0 * float(h + 1))
		t[i] = v
		peak = maxf(peak, absf(v))
	for i in 1024:
		t[i] /= peak
	_tabs[key] = t
	return t

## one note of a timbre, written (and wrapped round the end, so the loop has no seam)
func _voice(weights: Array, at: float, dur: float, pitch: float, amp: float, atk: float, rel: float, dec: float, vib := 0.0) -> void:
	var tab := _table(weights)
	var i0 := int(at * rate)
	var cnt := int((dur + rel) * rate)
	var ph := 0.0
	var step := pitch / float(rate)
	var inv := 1.0 / float(rate)
	for k in cnt:
		var t := float(k) * inv
		var env := minf(1.0, t / atk) * exp(-t * dec)
		if t > dur:
			env *= maxf(0.0, 1.0 - (t - dur) / rel)
		if vib > 0.0:
			ph += step * (1.0 + vib * sin(t * 33.0))
		else:
			ph += step
		buf[(i0 + k) % n] += tab[int((ph - floorf(ph)) * 1024.0)] * env * amp

func _kick(at: float, amp: float) -> void:
	var i0 := int(at * rate)
	for k in int(0.28 * rate):
		var t := float(k) / rate
		buf[(i0 + k) % n] += sin(TAU * (48.0 * t + 70.0 * (1.0 - exp(-t * 30.0)) / 30.0)) * exp(-t * 13.0) * amp

func _tom(at: float, pitch: float, amp: float) -> void:
	var i0 := int(at * rate)
	for k in int(0.3 * rate):
		var t := float(k) / rate
		buf[(i0 + k) % n] += sin(TAU * (pitch * t + pitch * 0.5 * (1.0 - exp(-t * 22.0)) / 22.0)) * exp(-t * 11.0) * amp

func _snare(at: float, amp: float) -> void:
	var i0 := int(at * rate)
	var lp := 0.0
	for k in int(0.2 * rate):
		var t := float(k) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.55
		buf[(i0 + k) % n] += (lp * 0.9 + sin(TAU * 190.0 * t) * 0.3) * exp(-t * 20.0) * amp

func _hat(at: float, amp: float) -> void:
	var i0 := int(at * rate)
	var prev := 0.0
	for k in int(0.05 * rate):
		var t := float(k) / rate
		var x := rng.randf_range(-1.0, 1.0)
		buf[(i0 + k) % n] += (x - prev) * exp(-t * 90.0) * amp
		prev = x

func _piece(war: bool) -> PackedFloat32Array:
	var bpm := 118.0 if war else 72.0
	var beat := 60.0 / bpm
	var chords: Array = WAR_CHORDS if war else CAMP_CHORDS
	var melody: Array = WAR_MELODY if war else CAMP_MELODY
	var bars := chords.size()
	n = int(rate * beat * BAR * bars)
	buf.resize(n)
	buf.fill(0.0)
	for b in bars:
		var t0 := float(b) * BAR * beat
		var ch: Array = chords[b]
		var root := float(ch[0])
		# the pad holds the chord a bar long
		for note in ch:
			_voice(H_PAD, t0, BAR * beat * 0.92, hz(float(note) + 12.0), 0.07 if war else 0.1, 0.5 if not war else 0.25, 0.7, 0.0)
		if war:
			# low strings drive the eighths; the drums keep the step
			for e in 8:
				var accent := 1.0 if e % 2 == 0 else 0.6
				_voice(H_BASS, t0 + float(e) * 0.5 * beat, 0.4 * beat, hz(root - 12.0 + (7.0 if e == 6 else 0.0)), 0.3 * accent, 0.01, 0.1, 2.0)
			for k in 2:
				_kick(t0 + float(k) * 2.0 * beat, 0.55)
			_kick(t0 + 2.5 * beat, 0.35)
			_snare(t0 + beat, 0.4)
			_snare(t0 + 3.0 * beat, 0.4)
			for e in 8:
				_hat(t0 + float(e) * 0.5 * beat, 0.07)
			if b % 4 == 3:
				for e in 4:
					_tom(t0 + (3.0 + float(e) * 0.25) * beat, 120.0 - float(e) * 14.0, 0.45)
			# a second line a fifth above the pad, short and bright, on the last half of a phrase
			if b % 2 == 1:
				_voice(H_BRASS, t0 + 2.0 * beat, 1.8 * beat, hz(root + 19.0), 0.05, 0.05, 0.3, 0.5)
		else:
			# bass: root and fifth, round and slow
			_voice(H_BASS, t0, 1.8 * beat, hz(root - 12.0), 0.34, 0.03, 0.4, 1.0)
			_voice(H_BASS, t0 + 2.0 * beat, 1.8 * beat, hz(root - 5.0), 0.26, 0.03, 0.4, 1.0)
			# the lute: a rolling arpeggio of eight plucks
			var order := [0, 1, 2, 1, 2, 1, 0, 1] if b % 2 == 0 else [0, 2, 1, 2, 0, 2, 1, 2]
			for e in 8:
				var note: float = float(ch[order[e]]) + 12.0 + (12.0 if e == 4 and b >= 8 else 0.0)
				_voice(H_LUTE, t0 + float(e) * 0.5 * beat + (0.012 if e % 2 else 0.0), 0.45 * beat, hz(note), 0.15 if e % 4 == 0 else 0.1, 0.004, 0.35, 5.5)
			# a soft hand drum on the first and third beats
			if b >= 4:
				_tom(t0, 90.0, 0.16)
				_tom(t0 + 2.0 * beat, 78.0, 0.12)
			# a bell on the first beat of every fourth bar
			if b % 4 == 0:
				_voice(H_BELL, t0, 1.0, hz(root + 36.0), 0.05, 0.003, 1.6, 1.2)
		# the tune
		for nt in melody[b]:
			var at: float = t0 + float(nt[0]) * beat
			var nl: float = float(nt[2]) * beat
			if war:
				_voice(H_BRASS, at, nl * 0.92, hz(float(nt[1]) - 12.0), 0.17, 0.04, 0.12, 0.35)
				_voice(H_BRASS, at, nl * 0.92, hz(float(nt[1]) - 24.0), 0.07, 0.05, 0.12, 0.35)
			else:
				_voice(H_FLUTE, at, nl * 0.96, hz(float(nt[1])), 0.26, 0.07, 0.25, 0.25, 0.0035)
				if b >= 8:
					_voice(H_LUTE, at, nl * 0.5, hz(float(nt[1]) + 12.0), 0.07, 0.004, 0.3, 4.0)
	_room()
	_finish()
	return buf

## a little room: three echoes that feed back on themselves
func _room() -> void:
	var delays := [int(0.071 * rate), int(0.113 * rate), int(0.167 * rate)]
	var gains := [0.26, 0.2, 0.14]
	var dry := buf.duplicate()
	for i in n:
		var v: float = dry[i]
		for k in 3:
			v += buf[posmod(i - int(delays[k]), n)] * float(gains[k]) * 0.8
		buf[i] = v

func _finish() -> void:
	var peak := 0.001
	for i in n:
		peak = maxf(peak, absf(buf[i]))
	var g := 0.82 / peak
	for i in n:
		var v := buf[i] * g
		buf[i] = v / (1.0 + 0.25 * absf(v))
