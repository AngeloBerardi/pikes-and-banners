class_name Beasts
extends RefCounted
## The four-legged beasts sculpted with Blender (tools/make_beasts.py -> assets/models/beasts.res):
## one welded skin each, painted point by point, bound to 31 bones (tools/beasts/). They live apart from Fauna
## (which needs the settings of the game) so that the models of the mounted troops can be built
## anywhere, tests included.

## the order of the cards in assets/models/beast_moves.res (tools/beasts/rig.py)
const SETS := ["horse", "deer", "elk", "reindeer", "gazelle", "goat", "sheep", "cow", "bison", "buffalo", "camel", "elephant",
	"wolf", "bear", "boar", "lion", "tiger"]
const SAME := {"panther": "tiger"}
## these are bigger than they were sculpted: their bones already know it (tools/beasts/rig.py, SIZE)
const SIZE := {"camel": 1.10, "buffalo": 1.13}

## the row of its movements in assets/models/beast_moves.res
static func set_of(kind: String) -> int:
	return SETS.find(SAME.get(kind, kind))

static var _pack: ModelPack

static func pack() -> ModelPack:
	if _pack == null:
		_pack = load("res://assets/models/beasts.res")
	return _pack

static func has(kind: String) -> bool:
	return pack().parts.has(kind + "/0")

## adds a beast to a model at the current level of detail
static func put(st: Sculpt, kind: String, size := 0.0, paint := Callable()) -> void:
	if size <= 0.0:
		size = SIZE.get(kind, 1.0)
	var p := pack().parts
	st.beast = set_of(kind)
	st.back = PackedVector2Array()
	for q: Vector2 in p[kind + "/pivots"]:
		st.back.append(q * size)
	st.add_beast(p["%s/%d" % [kind, Figures.lv()]], size, paint)
