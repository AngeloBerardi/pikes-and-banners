class_name Meta
extends RefCounted
## The one thing to do next, and where: the tale of the first hour while it lasts, then the step of
## the ambition being followed. `place` is {"town"|"site"|"party": id} or {"page": book page}.

static func now(c: Campaign) -> Dictionary:
	var s: Dictionary = Esordio.goal(c)
	if not s.is_empty():
		return s
	if not Ambizioni.PATHS.has(c.follow):
		return {}
	s = Ambizioni.current(c, c.follow)
	if s.is_empty():
		return {}
	s["icon"] = Ambizioni.PATHS[c.follow]["icon"]
	s["path"] = c.follow
	s["place"] = where(c, str(s["stat"]))
	return s

static func _here(c: Campaign) -> Vector2:
	return Vector2(c.me()["x"], c.me()["y"])

static func _near(c: Campaign, list: Array) -> Dictionary:
	return Esordio._nearest(list, _here(c))

static func _towns(c: Campaign, open := true) -> Array:
	return c.towns.filter(func(t): return t.get("land", 0) == c.home_land() and t.get("kind", "town") == "town" and (not open or c.can_enter(t)))

static func _town(c: Campaign) -> Dictionary:
	var t := _near(c, _towns(c))
	return {"town": int(t["id"])} if not t.is_empty() else {}

## a foe worth looking for: near, and not too strong
static func _foe(c: Campaign, kinds: Array, most := 1.15) -> Dictionary:
	var mine := c.power(c.me())
	var list := c.parties.filter(func(p): return p["kind"] in kinds and not p.get("gone", false) and p.get("land", 0) == c.home_land() and c.at_war("player", p["f"]))
	var fair := list.filter(func(p): return c.power(p) < mine * most)
	var p := _near(c, fair)
	return {"party": int(p["id"])} if not p.is_empty() else {}

## where a step can be taken, as near as possible
static func where(c: Campaign, stat: String) -> Dictionary:
	match stat:
		"men":
			if Truppe.room(c) <= 0:
				return {"page": "personaggio"}
			var v := _near(c, c.sites.filter(func(s): return s["kind"] == "villaggio" and Mappa.land_at(c, Vector2(s["x"], s["y"])) == c.home_land() \
				and Borghi.village_recovery(c, s) == 0 and not c.hostile_to_player(Borghi.village_realm(c, s)) and Borghi.recruits_ready(c, "v%d" % int(s["id"])) > 0))
			var t := _near(c, _towns(c).filter(func(o): return Borghi.recruits_ready(c, "t%d" % int(o["id"])) > 0))
			if v.is_empty() and t.is_empty():
				return _town(c)
			if t.is_empty() or (not v.is_empty() and Vector2(v["x"], v["y"]).distance_to(_here(c)) < Vector2(t["x"], t["y"]).distance_to(_here(c))):
				return {"site": int(v["id"])}
			return {"town": int(t["id"])}
		"bandit_wins", "wins":
			return _foe(c, ["bandit"])
		"lords_beaten":
			return _foe(c, ["lord"], 1.3)
		"promoted":
			return {"page": "truppe"} if Truppe.waiting(c) > 0 else _foe(c, ["bandit"])
		"quests":
			for q in c.quests:
				if q.get("done", false):
					continue
				if q.has("target") and not c.party_by_id(int(q["target"])).is_empty():
					return {"party": int(q["target"])}
				if q.has("dest"):
					return {"town": int(q["dest"])}
			return _town(c)
		"tourneys":
			var t := _near(c, _towns(c).filter(func(o): return int(o.get("tourney", 0)) >= c.day()))
			return {"town": int(t["id"])} if not t.is_empty() else {}
		"holds", "capitals":
			# the weakest walls among those you are at war with
			var foes := c.towns.filter(func(t): return t.get("land", 0) == c.home_land() and t["f"] != "player" and c.hostile_to_player(t["f"]) and (stat == "holds" or t.has("capital")))
			foes.sort_custom(func(a, b): return int(a["garrison"]) < int(b["garrison"]))
			return {"town": int(foes[0]["id"])} if not foes.is_empty() else {}
		"contracts", "trade", "works", "caravan_gain", "wealth":
			return _town(c)
	return {}

## the point of the map a goal stands on, or Vector2.INF
static func point(c: Campaign, place: Dictionary) -> Vector2:
	if place.has("town"):
		var t: Dictionary = c.towns[int(place["town"])]
		return Vector2(t["x"], t["y"])
	if place.has("site"):
		var s: Dictionary = c.sites[int(place["site"])]
		return Vector2(s["x"], s["y"])
	if place.has("party"):
		var p := c.party_by_id(int(place["party"]))
		return Vector2(p["x"], p["y"]) if not p.is_empty() else Vector2.INF
	return Vector2.INF
