class_name Gait
extends RefCounted
## How a figure goes for the ground it really covers: which gait (INSTANCE_CUSTOM.g of the soldiers' shader) and
## how long a stride, so that the foot on the ground stays where it is put. Lengths in metres of the model.

## a man: walk, run, headlong flight
const MAN := [1.43, 2.15, 3.01]

static var _strides := {}

## the strides of who goes on foot (mount "") or on that beast: [walk, run or trot, flight or gallop, mounted]
static func of(mount: String) -> PackedFloat32Array:
	if not _strides.has(mount):
		var out := PackedFloat32Array(MAN + [0.0])
		var row := Beasts.set_of(mount) if mount != "" else -1
		if row >= 0:
			var c := _cards().get_pixel(43, row)
			out = PackedFloat32Array([c.r, c.g, c.b, 1.0])
		_strides[mount] = out
	return _strides[mount]

const FILE := "res://assets/models/beast_moves.res"
static var _img: Image
static func _cards() -> Image:
	if _img == null:
		# from the file: a phone cannot read a texture back (MovesData)
		_img = MovesData.read(FILE)
		if _img == null:
			_img = (load(FILE) as Texture2D).get_image()
	return _img

## the pace wanted at `v` metres of the model a second; `now` is the one he has: he does not change his mind at
## every step
static func pace(v: float, s: PackedFloat32Array, now: float) -> float:
	if s[3] > 0.0:
		var slack := s[0] * 0.09
		if v < s[0] * 0.16:
			return 0.0
		if v > s[1] * 1.68 + (slack if now < 1.3 else -slack * 2.0):
			return 1.6
		if v > s[0] * 1.42 + (slack if now < 0.7 else -slack * 2.0):
			return 1.0
		return 0.36
	if v < 0.32:
		return 0.38 * v / 0.32 if v > 0.06 else 0.0
	# a man walks or he runs: between the two there is no gait, only feet that slide. He breaks into a run at two
	# metres a second, and falls back to a walk a little slower than that
	if v < (1.72 if now > 1.25 else 2.02):
		return lerpf(0.38, 1.0, clampf((v - 0.32) / 1.28, 0.0, 1.0))
	return 1.45

## how far along his stride a stretch of ground takes him (0..1 = a whole stride), at speed `v`
static func stride(ground: float, v: float, mv: float, s: PackedFloat32Array, flight := 0.0) -> float:
	var long := s[0]
	var least := 0.0      # strides a second: slower than this a run looks like a dream
	var most := 1.9
	if s[3] > 0.0:
		var trot := smoothstep(0.42, 0.88, mv)
		var gallop := smoothstep(1.05, 1.45, mv)
		long = lerpf(lerpf(s[0], s[1], trot), s[2], gallop)
		least = 1.3 * trot
		most = 2.2
	else:
		var run := clampf((mv - 1.05) / 0.4, 0.0, 1.0)
		long = lerpf(lerpf(s[0], s[1], run), s[2], run * flight)
		least = 1.15 * run + 0.25 * flight * run
		most = 2.1
	if v > 0.05:
		long = clampf(long, v / most, v / least if least > 0.01 else 99.0)
	return ground / long
