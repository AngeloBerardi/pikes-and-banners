class_name Esordio
extends RefCounted
## The first hour, told: an ambush at dawn, a village that asks for swords, a bandit chief with a
## name, a letter that leads to the first contract. It hands the player one thing at a time, near
## at hand, and then lets go. `c.story` = {at, tell, town, site, boss, name, pay}:
##   at    where the tale stands: imboscata, villaggio, capo, citta, fine
##   tell  the scene waiting to be shown on the map ("" if none)
## A campaign without a story (the tools, the tests, the old saves) has an empty dictionary.

const BOSSES := ["Il Guercio", "Testa di Ferro", "Il Monco", "Spaccaossa", "Malaspina", "Il Lupo Grigio"]
const SERGEANT := "Sergente Nello"
const ELDER := "Monna Tessa"

## who speaks: [name, how the bust is dressed, woman]
const SPEAKERS := {
	"nello": [SERGEANT, "soldier", false],
	"tessa": [ELDER, "farmer", true],
	"podesta": ["Il podestà", "noble", false],
}

const SCENES := {
	"imboscata": {"title": "L'imboscata", "who": "nello",
		"text": "Tre giorni di marcia, ventiquattro uomini e una paga ancora da trovare. All'alba la strada si chiude: uomini armati davanti, bosco ai lati.",
		"say": "Briganti, capitano. Sono meno di noi e non se l'aspettano. Schieriamoci e finiamola in fretta."},
	"dopo": {"title": "La strada è libera", "who": "nello",
		"say": "Uno parlava ancora. Li manda %s, che taglieggia i villaggi qui intorno. A %s cercano qualcuno con una spada: ci serve pane, e a loro serviamo noi."},
	"dopo_persa": {"title": "Vivi per miracolo", "who": "nello",
		"say": "Ci hanno lasciati per morti, ma siamo ancora in piedi. Li manda %s. A %s lo odiano quanto noi: andiamo là a rimetterci in sesto."},
	"villaggio": {"title": "Il villaggio", "who": "tessa",
		"say": "%s è sceso due volte a prendersi il grano. La terza porterà via i figli. Abbiamo messo insieme %d fiorini, capitano. Liberateci di lui."},
	"capo_perso": {"title": "Non è finita", "who": "nello",
		"say": "%s tiene ancora il campo, ma gli abbiamo fatto male: è rimasto con pochi uomini. Da %s ne arrivano altri per noi. Torniamo sotto."},
	"lettera": {"title": "La lettera", "who": "nello",
		"say": "%s non darà più noie a nessuno, e il villaggio ha pagato. Aveva addosso una lettera col sigillo di %s: qualcuno in città cercava uomini d'arme. Tanto vale che siano i nostri."},
	"citta": {"title": "La prima condotta", "who": "podesta",
		"say": "Dunque siete voi che avete tolto di mezzo %s. A %s un braccio così lo si paga: venti giorni al nostro soldo, %d fiorini al giorno e %d per ogni nemico battuto."},
	"fine": {"title": "La compagnia è vostra", "who": "nello",
		"say": "Da qui in poi la strada la scegliete voi. In alto a sinistra trovate sempre la prossima cosa utile da fare; il resto del mondo può aspettare, o no."},
}

static func on(c: Campaign) -> bool:
	return not c.story.is_empty() and str(c.story.get("at", "fine")) != "fine"

static func _nearest(list: Array, at: Vector2, from := 0.0) -> Dictionary:
	var best := {}
	var bd := INF
	for s in list:
		var d := Vector2(s["x"], s["y"]).distance_to(at)
		if d >= from and d < bd:
			bd = d
			best = s
	return best

## a new campaign that starts with the tale
static func begin(c: Campaign) -> void:
	var m := c.me()
	var at := Vector2(m["x"], m["y"])
	var li := c.home_land()
	var villages := c.sites.filter(func(s): return s["kind"] == "villaggio" and Mappa.land_at(c, Vector2(s["x"], s["y"])) == li)
	var v := _nearest(villages, at, 12.0)
	if v.is_empty():
		return
	var name: String = BOSSES[absi(c.seed) % BOSSES.size()]
	var t := _town(c, at)
	c.story = {"at": "imboscata", "tell": "imboscata", "site": int(v["id"]), "town": int(t.get("id", 0)), "name": name, "pay": 180, "boss": -1}
	var foes := c._party("bandit", "bandits", "Briganti", at.x, at.y - 2.0, [{"type": "bandits", "men": 11, "xp": 0}, {"type": "recruit", "men": 7, "xp": 0}], false, 0)
	foes["story"] = true
	c.pending = int(foes["id"])
	_people_the_roads(c, 3)

## the town of the first contract: the nearest whose gates are open
static func _town(c: Campaign, at: Vector2) -> Dictionary:
	return _nearest(c.towns.filter(func(t): return t.get("kind", "town") == "town" and t.get("land", 0) == c.home_land() and c.can_enter(t)), at)

## small bands within a day's march: a new captain must not walk for days to find a fight
static func _people_the_roads(c: Campaign, want: int) -> void:
	var m := c.me()
	var at := Vector2(m["x"], m["y"])
	var near := c.parties.filter(func(p): return p["kind"] == "bandit" and not p.get("story", false) and Vector2(p["x"], p["y"]).distance_to(at) < 110.0).size()
	for k in want - near:
		var p := Vector2.INF
		for tries in 24:
			var a := c.rng.randf() * TAU
			var q := at + Vector2(cos(a), sin(a)) * c.rng.randf_range(38.0, 85.0)
			if Mappa.reachable(c, q.x, q.y, c.home_land()) and c.towns.all(func(t): return Vector2(t["x"], t["y"]).distance_to(q) > 18.0):
				p = q
				break
		if p == Vector2.INF:
			return
		var few := c.day() < 6
		var g := 1.0 if few else c.band_size()
		var b := c._party("bandit", "bandits", "Briganti", p.x, p.y, [{"type": "bandits", "men": c.rng.randi_range(6, 9) if few else int(c.rng.randi_range(9, 15) * g), "xp": 1 if g > 1.8 else 0},
			{"type": "brigands", "men": c.rng.randi_range(3, 5) if few else int(c.rng.randi_range(4, 8) * g), "xp": 0}], false, 1 if c.diff == 2 and not few else 0)
		b["goal"] = "roam"

static func new_day(c: Campaign) -> void:
	# there is always somebody to look for within a day's march: the roads are never empty
	if not c.story.is_empty() and c.voyage.is_empty():
		_people_the_roads(c, 2 if c.day() <= 30 else 1)

## the words of a scene, with the names of this campaign: {title, who, text, say, args}
static func scene(c: Campaign, id: String) -> Dictionary:
	if not SCENES.has(id):
		return {}
	var s: Dictionary = (SCENES[id] as Dictionary).duplicate()
	var name: String = c.story.get("name", BOSSES[0])
	var village: String = c.sites[int(c.story["site"])]["name"]
	var town: String = c.towns[int(c.story["town"])]["name"]
	match id:
		"dopo", "dopo_persa", "capo_perso":
			s["args"] = [name, village]
		"villaggio":
			s["title"] = village
			s["args"] = [name, int(c.story["pay"])]
		"lettera":
			s["args"] = [name, town]
		"citta":
			var o := c.contract_offer(int(c.story["town"]))
			s["args"] = [name, town, int(o["pay"]), int(o["bounty"])]
		_:
			s["args"] = []
	return s

## the elder's offer is taken: `more` asks for a better purse and gets fewer hands
static func accept(c: Campaign, more: bool) -> void:
	if str(c.story.get("at", "")) != "villaggio":
		return
	c.story["at"] = "capo"
	c.story["tell"] = ""
	if more:
		c.story["pay"] = int(c.story["pay"]) + 80
	Truppe.add(c, "militia", 4 if more else 7, 1)
	c.food += 25
	var v: Dictionary = c.sites[int(c.story["site"])]
	var at := Vector2(v["x"], v["y"])
	var p := Vector2.INF
	for tries in 60:
		var a := c.rng.randf() * TAU
		var q := at + Vector2(cos(a), sin(a)) * c.rng.randf_range(22.0, 34.0)
		if Mappa.reachable(c, q.x, q.y, c.home_land()) and c.towns.all(func(t): return Vector2(t["x"], t["y"]).distance_to(q) > 16.0):
			p = q
			break
	if p == Vector2.INF:
		p = c._land_near(at.x, at.y, 26.0)
	var b := c._party("bandit", "bandits", str(c.story["name"]), p.x, p.y, [{"type": "bandits", "men": [10, 13, 16][c.diff], "xp": 0}, {"type": "brigands", "men": [5, 7, 8][c.diff], "xp": 0}], true, 0)
	b["story"] = true
	c.story["boss"] = int(b["id"])
	c._note("Dal villaggio si uniscono a voi %d uomini.", [4 if more else 7])

## a battle of the tale is over. Losing costs men and pride, never the campaign: nobody is taken
## prisoner in his first hour
static func after_battle(c: Campaign, foe: Dictionary, won: bool) -> void:
	match str(c.story.get("at", "")):
		"imboscata":
			c.story["at"] = "villaggio"
			c.story["tell"] = "dopo" if won else "dopo_persa"
			c.gain_xp(20)
			if not won:
				foe["gone"] = true
				_patch_up(c, 18)
		"capo":
			if won:
				c.story["at"] = "citta"
				c.story["tell"] = "lettera"
				c.gold += int(c.story["pay"])
				c.renown += 5
				c.gain_xp(60)
				Truppe.add(c, "militia", 5, 1)          # lads of the village who want to see the world
				c._note("Il villaggio paga quanto promesso: %d fiorini.", [int(c.story["pay"])])
			else:
				c.story["tell"] = "capo_perso"
				_patch_up(c, 24)

static func _patch_up(c: Campaign, men: int) -> void:
	var short := men - c.men(c.me())
	if short > 0:
		Truppe.add(c, "militia", short, 0)
	c.morale = maxf(c.morale, 50.0)

## the podestà's answer
static func contract(c: Campaign, yes: bool) -> void:
	if str(c.story.get("at", "")) != "citta":
		return
	if yes:
		c.sign_contract(int(c.story["town"]))
	c.story["at"] = "fine"
	c.story["tell"] = "fine"
	_people_the_roads(c, 3)
	Ambizioni.check(c)

## what to do now, for the goal card: {title, text, icon, place}; {} once the tale is over
static func goal(c: Campaign) -> Dictionary:
	if not on(c):
		return {}
	match str(c.story["at"]):
		"imboscata", "villaggio":
			return {"title": "Cercano una spada", "text": "Raggiungete il villaggio: vi aspettano.", "icon": "village", "place": {"site": int(c.story["site"])}}
		"capo":
			return {"title": str(c.story["name"]), "text": "Scovate il capobrigante e battetelo.", "icon": "skull", "place": {"party": int(c.story["boss"])}}
		"citta":
			# a war may have closed the gates in the meantime: another town will do
			if not c.can_enter(c.towns[int(c.story["town"])]):
				var t := _town(c, Vector2(c.me()["x"], c.me()["y"]))
				if not t.is_empty():
					c.story["town"] = int(t["id"])
			return {"title": "La lettera", "text": "Portate la lettera in città: c'è lavoro per voi.", "icon": "castle", "place": {"town": int(c.story["town"])}}
	return {}

static func load_from(d: Dictionary) -> Dictionary:
	for k in ["site", "town", "boss", "pay"]:
		if d.has(k):
			d[k] = int(d[k])
	return d
