class_name Aperture
extends RefCounted
## Doors that open as the captain grows: a campaign that begins with the tale shows a few places and
## two books, and the others arrive one at a time, when they become useful, with a word that says
## why. Once open a door stays open. Campaigns without a tale (old saves, tools) and players who
## asked for it in the settings have everything from the first day (`all`).

static var all := false

## id -> [name, what it is for (said when it opens), how to open it]
const DOORS := {
	"armaiolo": ["Armaiolo", "Armi, armature e cavalli per il capitano.", "vincete due battaglie"],
	"palazzo": ["Palazzo", "Qui si firmano le condotte con i regni.", "portate a termine il primo ingaggio"],
	"dominio": ["Dominio", "Il clan, le terre, i regni e le loro guerre.", "arrivate a 40 di fama"],
	"signori": ["Signori", "I nobili del posto vi ricevono: amicizie, favori, matrimoni.", "arrivate a 40 di fama"],
	"arena": ["Arena", "Duelli di prova e tornei, da combattere di persona.", "arrivate al livello 3"],
	"affari": ["Affari", "Le rotte migliori, i prezzi che conoscete, le commesse.", "vendete merci con guadagno"],
	"gilda": ["Gilda", "Commesse da portare di città in città.", "guadagnate 200 fiorini con le merci"],
	"botteghe": ["Botteghe", "Compratene una: rende ogni giorno.", "guadagnate 200 fiorini con le merci"],
	"porto": ["Porto", "Passaggi per mare e navi in vendita.", "guadagnate 200 fiorini con le merci"],
	"banco": ["Banco", "Depositi al sicuro e prestiti.", "mettete da parte 2000 fiorini"],
	"fondaco": ["Fondaco", "Un magazzino vostro in città.", "mettete da parte 2000 fiorini"],
}
const TOWN := ["armaiolo", "palazzo", "arena", "gilda", "banco"]     # the order they are promised in

static func _met(c: Campaign, id: String) -> bool:
	# the first steps are over: nobody is held by the hand any longer
	if Ambizioni.current(c, "passi").is_empty():
		return true
	var trade := int(c.deeds.get("trade", 0))
	match id:
		"armaiolo":
			return int(c.deeds.get("wins", 0)) >= 2
		"palazzo":
			return not Esordio.on(c) or str(c.story["at"]) == "citta"
		"dominio", "signori":
			return c.renown >= 40 or c.vassal_of != "" or Ambizioni.value(c, "holds") > 0
		"arena":
			return int(c.hero.get("lvl", 1)) >= 3
		"affari":
			return trade > 0
		"gilda", "botteghe", "porto":
			return trade >= 200
		"banco", "fondaco":
			return c.gold >= 2000
	return true

static func open(c: Campaign, id: String) -> bool:
	return all or c.story.is_empty() or not DOORS.has(id) or int(c.deeds.get("ap_" + id, 0)) > 0

## open what has been earned; each one is told once
static func check(c: Campaign) -> void:
	if c.story.is_empty():
		return
	for id in DOORS:
		if int(c.deeds.get("ap_" + id, 0)) == 0 and _met(c, id):
			c.deeds["ap_" + id] = 1
			c._note("Si apre: %s. %s", [DOORS[id][0], DOORS[id][1]])

## the next door of the towns, with the way to open it: "" when all are open
static func next(c: Campaign) -> Array:
	for id in TOWN:
		if not open(c, id):
			return [DOORS[id][0], DOORS[id][2]]
	return []
