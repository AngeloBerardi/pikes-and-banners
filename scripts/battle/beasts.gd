class_name Beasts
extends RefCounted
## The four-legged beasts sculpted with Blender (tools/make_beasts.py -> assets/models/beasts.res):
## one welded skin each, painted point by point, with a rig for the walk. They live apart from Fauna
## (which needs the settings of the game) so that the models of the mounted troops can be built
## anywhere, tests included.

const LEG := Vector2(0, 1)
const HEAD := Vector2(0.5, 0)

static var _pack: ModelPack

static func pack() -> ModelPack:
	if _pack == null:
		_pack = load("res://assets/models/beasts.res")
	return _pack

static func has(kind: String) -> bool:
	return pack().parts.has(kind + "/0")

## adds a beast to a model at the current level of detail
static func put(st: Sculpt, kind: String, size := 1.0, paint := Callable()) -> void:
	var p := pack().parts
	st.add_beast(p["%s/%d" % [kind, Figures.lv()]], p[kind + "/pivots"], size, paint)
