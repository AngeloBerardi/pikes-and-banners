class_name Outfits
extends RefCounted
## Who wears what. One entry per kind of soldier for the base troops (BASE); the soldiers of the far
## cultures come from TroopSpecs. `soldier` dresses a body of Men, puts the arms in his hands and, for
## riders, sets him on his mount.
## Keys: arms (weapon), set (how he moves; told by the weapon if missing), helm, kit ("cloth", "padded",
## "mail", "brigandine", "half", "plate", "robe", "fur", "bare"), shirt (sleeves and what is under),
## coat (what is over; alpha 0 = none), trim, metal, legs ("hose", "breeches", "trousers", "bare"),
## hose (its colour), feet ("boots", "low", "shoes", "bare"), shield, extras, mount.

const TEAM := Figures.TEAM
const ACCENT := Figures.ACCENT
const NONE := Color(0, 0, 0, 0)
const LINEN := Color(0.78, 0.72, 0.60)
const WOOL := Color(0.46, 0.38, 0.28)
const GREY := Color(0.40, 0.38, 0.36)
const TAN := Color(0.58, 0.46, 0.32)

const BASE := {
	"recruit": {"arms": "spear_short", "helm": "none", "kit": "cloth", "shirt": Color(0.80, 0.74, 0.60), "coat": TEAM, "legs": "trousers", "feet": "shoes", "hose": WOOL},
	"militia": {"arms": "sickle", "helm": "straw", "kit": "cloth", "shirt": Color(0.56, 0.47, 0.35), "coat": TEAM, "legs": "trousers", "feet": "shoes", "hose": GREY, "scarf": ACCENT},
	"peasant": {"arms": "hoe", "set": "plain", "helm": "straw", "kit": "cloth", "shirt": Color(0.66, 0.59, 0.44), "legs": "trousers", "feet": "shoes", "hose": WOOL},
	"spear": {"arms": "spear", "helm": "kettle", "kit": "mail", "coat": TEAM, "coif": true, "shield": "heater"},
	"sword": {"arms": "sword", "helm": "sallet", "kit": "half", "coat": TEAM, "shield": "heater", "extras": ["scabbard"]},
	"rotella": {"arms": "sword_gold", "helm": "sallet", "kit": "half", "coat": TEAM, "shield": "round", "extras": ["scabbard", "plume"]},
	"pike": {"arms": "pike", "helm": "barbute", "kit": "brigandine", "coat": TEAM, "legs": "breeches", "hose": TEAM, "extras": ["spaulders"]},
	"halberd": {"arms": "halberd", "helm": "barbute", "kit": "half", "coat": TEAM},
	"mace": {"arms": "mace", "helm": "kettle", "kit": "mail", "coat": TEAM, "coif": true, "shield": "buckler", "extras": ["spaulders"]},
	"marine": {"arms": "sabre", "helm": "bandana", "kit": "cloth", "shirt": Color(0.86, 0.82, 0.72), "coat": TEAM, "legs": "breeches", "hose": Color(0.30, 0.32, 0.38), "shield": "buckler", "extras": ["bandolier"]},
	"zweihander": {"arms": "great", "helm": "plumedhat", "kit": "cuirass", "sleeves": "puff", "shirt": TEAM, "trim": ACCENT, "legs": "breeches", "hose": TEAM},
	"archer": {"arms": "bow", "helm": "hood", "kit": "padded", "shirt": Color(0.42, 0.44, 0.28), "coat": TEAM, "extras": ["quiver", "bracers"]},
	"longbow": {"arms": "bow_long", "helm": "sallet", "kit": "padded", "shirt": Color(0.62, 0.56, 0.44), "coat": TEAM, "coif": true, "extras": ["quiver", "bracers"]},
	"javelin": {"arms": "javelin", "helm": "cap", "kit": "cloth", "shirt": LINEN, "coat": TEAM, "legs": "trousers", "hose": WOOL, "shield": "buckler", "feet": "low"},
	"xbow": {"arms": "xbow", "helm": "kettle", "kit": "padded", "shirt": Color(0.50, 0.42, 0.32), "coat": TEAM, "coif": true, "extras": ["pavise"]},
	"pavise": {"arms": "xbow", "helm": "sallet", "kit": "half", "coat": TEAM, "extras": ["pavise"]},
	"handgun": {"arms": "gun", "helm": "kettle", "kit": "cuirass", "shirt": TEAM, "trim": ACCENT, "legs": "breeches", "hose": Color(0.42, 0.36, 0.30), "extras": ["bandolier"]},
	"cav": {"arms": "lance_light", "mount": "horse", "horse": {"coat": 0.0}, "helm": "sallet", "kit": "half", "coat": TEAM, "extras": ["pennon"]},
	"knight": {"arms": "lance", "mount": "horse", "horse": {"coat": 0.5, "barded": true}, "helm": "great", "kit": "plate", "coat": TEAM, "shield": "heater_small"},
	"gendarme": {"arms": "lance_gold", "mount": "horse", "horse": {"coat": 0.5, "barded": true, "plate": true}, "helm": "armet", "kit": "plate", "coat": TEAM, "shield": "heater_small", "extras": ["plume_white", "pennon"]},
	"captain": {"arms": "sword_gold", "set": "rider", "mount": "horse", "horse": {"solid": Color(0.88, 0.86, 0.82), "barded": true}, "helm": "gilded", "kit": "plate", "coat": Figures.GOLD, "cloak": Color(0.68, 0.10, 0.09), "extras": ["plume_red"]},
	"mxbow": {"arms": "xbow", "set": "horsegun", "mount": "horse", "horse": {"coat": 0.0}, "helm": "sallet", "kit": "half", "coat": TEAM, "extras": ["quiver_rider"]},
	"stradiot": {"arms": "lance_light", "mount": "horse", "horse": {"coat": 1.0}, "helm": "tallcap", "kit": "padded", "shirt": Color(0.78, 0.72, 0.60), "coat": NONE, "cloak": TEAM, "legs": "trousers", "shield": "buckler"},
	"silverguard": {"arms": "halberd", "helm": "great", "kit": "plate", "coat": TEAM, "metal": Color(0.72, 0.75, 0.82), "cloak": Color(0.90, 0.89, 0.85), "extras": ["plume_white"]},
	"brokenlance": {"arms": "poleaxe", "helm": "armet", "kit": "plate", "coat": TEAM, "extras": ["plume_red"]},
	"arsenal": {"arms": "xbow_heavy", "helm": "morion", "kit": "half", "coat": TEAM, "cape": Color(0.12, 0.36, 0.34)},
	"thorns": {"arms": "long_axe", "helm": "armet", "kit": "plate", "coat": TEAM, "metal": Color(0.34, 0.33, 0.40), "cloak": Color(0.20, 0.13, 0.24), "extras": ["spikes"]},
	"aurato": {"arms": "gun_gold", "helm": "gilded", "kit": "cuirass", "metal": Figures.GOLD, "sleeves": "puff", "shirt": TEAM, "trim": ACCENT, "legs": "breeches", "hose": TEAM, "extras": ["plume_white", "spaulders"]},
	"ironpike": {"arms": "pike", "helm": "armet", "kit": "plate", "coat": TEAM, "metal": Color(0.33, 0.35, 0.41), "extras": ["pennon"]},
	"brenta": {"arms": "xbow_heavy", "set": "horsegun", "mount": "horse", "horse": {"coat": 0.5, "barded": true, "cloth": Color(0.38, 0.44, 0.16), "hem": Figures.GOLD}, "helm": "plumedhat", "kit": "half", "coat": TEAM, "extras": ["quiver_rider"]},
	"forester": {"arms": "bow_long", "helm": "hood", "kit": "padded", "shirt": Color(0.26, 0.34, 0.20), "coat": TEAM, "cape": Color(0.17, 0.25, 0.15), "extras": ["quiver", "bracers"]},
	"reefman": {"arms": "trident", "helm": "sailor", "kit": "cloth", "shirt": Color(0.90, 0.88, 0.82), "coat": TEAM, "legs": "breeches", "hose": Color(0.55, 0.50, 0.42), "feet": "bare", "extras": ["net"]},
	"bandit": {"arms": "axe", "helm": "bandana", "kit": "cloth", "shirt": Color(0.40, 0.33, 0.24), "coat": Color(0.30, 0.22, 0.15), "legs": "trousers", "hose": GREY, "extras": ["bracers", "strap"]},
	"brigand": {"arms": "bow", "helm": "hood", "kit": "cloth", "shirt": Color(0.40, 0.34, 0.24), "legs": "trousers", "hose": WOOL, "cape": Color(0.30, 0.24, 0.17), "extras": ["quiver", "bracers"]},
}

const SET_OF := {"spear_short": "spear", "spear": "spear", "spear_long": "spear", "sickle": "pole", "hoe": "plain", "sword": "sword", "sword_gold": "sword", "sabre": "sword",
	"machete": "sword", "claws": "sword", "axe": "sword", "mace": "sword", "club_obsidian": "sword", "pike": "pike", "pike_short": "pike", "pike_long": "pike", "halberd": "pole",
	"poleaxe": "pole", "long_axe": "pole", "crook": "pole", "great": "great", "bow": "bow", "bow_long": "bow", "xbow": "gun", "xbow_heavy": "gun", "gun": "gun", "gun_gold": "gun",
	"javelin": "throw", "axe_throw": "throw", "sling": "throw", "firepot": "throw", "harpoon": "throw", "trident": "throw", "blowpipe": "pipe", "lance": "lancer", "lance_light": "lancer", "lance_gold": "lancer"}

static func has(kind: String) -> bool:
	return BASE.has(kind) or TroopSpecs.SPECS.has(kind)

static func spec(kind: String) -> Dictionary:
	return BASE[kind] if BASE.has(kind) else from_troop(TroopSpecs.SPECS[kind], kind)

## how men of this kind move (Men.SETS)
static func set_of(kind: String) -> int:
	if kind == "hero":
		return Men.SETS["rider"]
	if not has(kind):
		return Men.SETS["plain"]
	var o := spec(kind)
	return Men.SETS[o.get("set", SET_OF.get(o.get("arms", ""), "plain"))]

## who lets fly from afar: his strokes are "loose and load", his readiness is a drawn bow
static func shoots(kind: String) -> bool:
	return set_of(kind) in [5, 6, 7, 8, 12, 13]

# ---------------------------------------------------------------- the far cultures

## the complexion and the hair of the lands far south; elsewhere they change from man to man
const TONES := {"sav": Color(0.40, 0.265, 0.185), "for": Color(0.64, 0.44, 0.30), "des": Color(0.70, 0.50, 0.355),
	"livingtowers": Color(0.40, 0.265, 0.185), "hidewall": Color(0.40, 0.265, 0.185), "templeguard": Color(0.64, 0.44, 0.30), "poisonmasters": Color(0.64, 0.44, 0.30),
	"sapphirelances": Color(0.70, 0.50, 0.355), "sultanbows": Color(0.70, 0.50, 0.355)}

static func from_troop(s: Dictionary, kind := "") -> Dictionary:
	var armour: Color = s.get("armour", Figures.MAIL)
	var coat := TroopModels._col(s.get("coat"), TEAM)
	var steel := Figures._metal(armour)
	var heavy: bool = s.get("heavy", false)
	var tabard: bool = s.get("tabard", false)
	var extras: Array = (s.get("extras", []) as Array).duplicate()
	var helm: String = s.get("helm", "kettle")
	var w: String = s.get("weapon", "spear")
	var o := {"helm": helm, "metal": armour if steel or heavy else Figures.MAIL, "shirt": armour if not steel else WOOL, "coat": coat}
	var land: String = kind if TONES.has(kind) else kind.get_slice("_", 0)
	if TONES.has(land):
		o["tone"] = TONES[land]
		o["hair_col"] = Color(0.145, 0.110, 0.095)
		o["beard_col"] = Color(0.145, 0.110, 0.095)
		o["brows"] = Color(0.12, 0.09, 0.08)
		if land in ["sav", "for", "hidewall", "livingtowers", "templeguard", "poisonmasters"]:
			o["beard"] = ""
			o["hair"] = "curls" if land == "sav" else "hair"
	# a culture shows in the cut of the clothes
	var south := helm in ["headband", "feather", "mane", "leaf", "panther", "jade", "shell"]
	var dunes := helm in ["turban", "veil"]
	var sea := helm in ["sailor", "bandana", "tricorn"]
	if heavy:
		o["kit"] = "half" if tabard else "plate"
	elif steel:
		o["kit"] = "scales" if helm in ["conical", "crest", "turban"] else "mail"
	elif south:
		o["kit"] = "kilt"
	elif dunes:
		o["kit"] = "robe"
	elif "fur" in extras:
		o["kit"] = "padded"
	else:
		o["kit"] = "cloth" if tabard or sea else "padded"
	if south:
		o["legs"] = "bare"
		o["feet"] = "bare"
		o["skin"] = true
	elif sea:
		o["legs"] = "breeches"
		o["hose"] = Color(0.42, 0.38, 0.34)
	elif helm in ["conical", "turban", "veil", "crest", "fur", "coif"] and not heavy:
		o["legs"] = "trousers"
		o["hose"] = armour.darkened(0.25) if not steel else WOOL
	if helm in ["coif"] or (steel and helm in ["kettle", "conical", "sallet"]):
		o["coif"] = true
	var arms: String = {"axe_long": "long_axe", "scimitar": "sabre", "handgun": "gun", "xbow_heavy": "xbow_heavy", "spear_rider": "lance_light", "scimitar_rider": "sabre", "bow_rider": "bow_short"}.get(w, w)
	o["arms"] = arms
	if s.has("mount"):
		o["mount"] = s["mount"]
		o["horse"] = s.get("horse", {})
		o["barded"] = s.get("barded", false)
		o["tower"] = s.get("tower", false)
		o["source"] = s
		o["set"] = {"lance": "lancer", "lance_light": "lancer", "spear_long": "lancer", "sabre": "rider", "bow_short": "horsebow"}.get(arms, "rider")
		if arms == "spear_long":
			o["arms"] = "lance_light"
	var sh: String = s.get("shield", "none")
	o["shield"] = {"buckler": "buckler", "round_big": "round", "tall": "heater", "hide": "hide", "hide_tall": "hide_tall", "none": "none", "pavise_back": "none"}.get(sh, "none")
	if sh == "tall" and s.has("mount"):
		o["shield"] = "heater_small"
	if sh == "pavise_back":
		extras.append("pavise")
	if "cloak_dark" in extras:
		o["cloak"] = Color(0.22, 0.20, 0.26)
	if "cloak_light" in extras:
		o["cape"] = Color(0.88, 0.85, 0.76)
	if "plume_foot" in extras or "plume_rider" in extras:
		extras.append("plume")
	o["extras"] = extras
	return o

# ---------------------------------------------------------------- dressing

static func soldier(st: Sculpt, kind: String) -> void:
	var o := spec(kind)
	st.set_id = set_of(kind)
	st.lift = 0.0
	if o.has("mount"):
		_mount(st, o)
	dress(st, o)
	arm(st, o)
	_extras(st, o)
	st.set_id = 0
	st.lift = 0.0

static func _mount(st: Sculpt, o: Dictionary) -> void:
	var keep := st.limb
	st.limb = 7
	var h: Dictionary = o.get("horse", {})
	match o["mount"]:
		"horse":
			var tack := {}
			if h.get("plate", false):
				tack["plate"] = true
			if h.has("cloth"):
				tack["cloth_col"] = h["cloth"]
			if h.has("hem"):
				tack["hem_col"] = h["hem"]
			Figures.horse(st, h.get("solid", Figures.herd(float(h.get("coat", 0.0)))), bool(h.get("barded", false)), tack)
		"camel":
			TroopModels._camel(st, bool(o.get("barded", false)), o.get("coat", TEAM))
			st.lift = 20.0
		"elephant":
			TroopModels._elephant(st, o["source"])
			if o.get("tower", false):
				st.shift = Vector3(0, 1.22, 0)
				TroopModels._howdah(st)
				st.shift = Vector3.ZERO
				st.lift = 61.0
			else:
				st.lift = 50.0 + 128.0 * 7.0
		"buffalo":
			TroopModels._buffalo(st)
			st.lift = 5.0
	st.limb = keep

## head, clothes and armour
static func dress(st: Sculpt, o: Dictionary) -> void:
	var lv := Figures.lv()
	var kit: String = o.get("kit", "cloth")
	var shirt: Color = o.get("shirt", WOOL)
	var coat: Color = o.get("coat", NONE)
	var trim: Color = o.get("trim", NONE)
	var metal: Color = o.get("metal", Figures.STEEL)
	var mail: Color = Figures.MAIL
	var hose: Color = o.get("hose", Figures.HOSE)
	var skin: Color = o.get("tone", Figures.SKIN)
	var helm: String = o.get("helm", "none")
	var fem: String = "_f" if o.get("female", false) else ""
	var hem := trim if trim.a > 0.0 else (ACCENT if coat == TEAM else NONE)
	var gloves := kit in ["mail", "half", "scales", "brigandine", "cuirass"]
	var rides: bool = o.has("mount")
	# the head
	if helm not in Figures.CLOSED:
		Men.put(st, "head" + fem, skin, NONE, Sculpt.PLAIN, skin, o.get("eyes", Color(0.16, 0.10, 0.06)), o.get("brows", Figures.HAIR))
		var hooded: bool = helm in ["hood", "coif", "veil", "turban"] or o.get("coif", false)
		var hair: String = o.get("hair", "hair")
		if hair != "" and not hooded and (lv < 2 or helm in ["none", ""]):
			if hair == "curls" and helm not in ["none", "", "headband", "feather"]:
				hair = "hair"
			Men.put(st, hair + (fem if Men.parts().has("%s%s/0" % [hair, fem]) else ""), o.get("hair_col", Figures.HAIR), NONE, Sculpt.HAIRY)
		if o.get("beard", "beard") != "" and fem == "" and lv < 2:
			Men.put(st, o.get("beard", "beard"), o.get("beard_col", Figures.BEARD), NONE, Sculpt.HAIRY)
	if o.get("coif", false):
		Men.put(st, "coif", mail, NONE, Sculpt.MAILED)
	if helm == "hood":
		Men.put(st, "hood", o.get("hood", Color(0.46, 0.55, 0.27) if shirt.g > shirt.r else shirt.darkened(0.12)), NONE, Sculpt.WOVEN)
	elif helm == "coif":
		Men.put(st, "coif", mail, NONE, Sculpt.MAILED)
	elif helm not in ["none", ""]:
		_headgear(st, o, helm, metal if metal != Figures.MAIL else Figures.STEEL)
	# the hands
	if kit == "plate":
		Men.put(st, "gauntlets" if lv < 2 else "hands", metal, NONE, Sculpt.PLATE)
	else:
		Men.put(st, "hands" + fem, Figures.LEATHER.lightened(0.06) if gloves else skin, NONE, Sculpt.HIDE if gloves else Sculpt.PLAIN, skin)
	# legs and feet
	var legs: String = o.get("legs", "hose")
	if kit == "plate":
		Men.put(st, "legplate", metal, NONE, Sculpt.PLATE)
		if lv < 2:
			Men.put(st, "hose_tight", Figures.HOSE.darkened(0.25), NONE, Sculpt.WOVEN)
	else:
		match legs:
			"bare":
				Men.put(st, "shins", skin, NONE, Sculpt.PLAIN)
				Men.put(st, "breeches" if lv < 2 else "hose", hose if o.has("hose") else (coat if coat.a > 0.0 else shirt).darkened(0.2), NONE, Sculpt.WOVEN)
			"breeches":
				Men.put(st, "breeches", hose, trim if trim.a > 0.0 else NONE, Sculpt.WOVEN)
				if o.get("feet", "boots") == "bare":
					Men.put(st, "shins", skin, NONE, Sculpt.PLAIN)
				elif lv < 2:
					Men.put(st, "hose", o.get("stockings", Color(0.76, 0.71, 0.60)), NONE, Sculpt.WOVEN)
			_:
				Men.put(st, legs, hose, NONE, Sculpt.WOVEN)
		match o.get("feet", "low" if kit == "half" else "boots"):
			"boots":
				Men.put(st, "boots", o.get("boot", Figures.BOOT), (o.get("boot", Figures.BOOT) as Color).darkened(0.25), Sculpt.HIDE)
			"low":
				Men.put(st, "boots_low", o.get("boot", Figures.BOOT), NONE, Sculpt.HIDE)
			"shoes":
				Men.put(st, "shoes", o.get("boot", Figures.BOOT.darkened(0.1)), NONE, Sculpt.HIDE)
		if kit == "half":
			Men.put(st, "greaves", metal, NONE, Sculpt.PLATE)
	# the trunk
	var belt := "belt"
	match kit:
		"cloth":
			Men.put(st, "trunk" + fem, shirt, NONE, Sculpt.WOVEN)
			_sleeves(st, o, shirt, trim, fem)
			if coat.a > 0.0:
				Men.put(st, "tabard", coat, hem, Sculpt.WOVEN)
				belt = "belt_high"
			Men.put(st, "skirt", coat if coat.a > 0.0 else shirt, hem if coat.a > 0.0 else (trim if trim.a > 0.0 else shirt.darkened(0.25)), Sculpt.WOVEN)
		"padded":
			Men.put(st, "padded", coat if coat.a > 0.0 else shirt, NONE, Sculpt.WOVEN)
			_sleeves(st, o, shirt, trim, fem)
			Men.put(st, "skirt", coat if coat.a > 0.0 else shirt, hem if coat.a > 0.0 else shirt.darkened(0.25), Sculpt.WOVEN)
			belt = "belt_high"
		"mail":
			_sleeves(st, o, shirt, trim, fem)
			Men.put(st, "sleeves_half", mail, NONE, Sculpt.MAILED)
			if coat.a == 0.0:
				Men.put(st, "trunk", mail, NONE, Sculpt.MAILED)
			elif lv < 2:
				Men.put(st, "yoke", mail, NONE, Sculpt.MAILED)
			if coat.a > 0.0:
				Men.put(st, "tabard", coat, NONE, Sculpt.WOVEN)
				Men.put(st, "overskirt", coat, hem, Sculpt.WOVEN)
				belt = "belt_high"
			Men.put(st, "skirt_mail", mail, NONE, Sculpt.MAILED)
		"scales":
			_sleeves(st, o, coat if coat.a > 0.0 else shirt, trim, fem)
			Men.put(st, "scales", metal, NONE, Sculpt.PLATE)
			Men.put(st, "skirt_long" if not rides else "skirt", coat if coat.a > 0.0 else shirt, hem, Sculpt.WOVEN)
			belt = "belt_high"
		"brigandine":
			_sleeves(st, o, mail, NONE, "", Sculpt.MAILED)
			Men.put(st, "scales", coat, NONE, Sculpt.WOVEN)
			Men.put(st, "skirt_mail", mail, NONE, Sculpt.MAILED)
			belt = "belt_high"
		"cuirass":
			_sleeves(st, o, shirt, trim, fem)
			if lv < 2:
				Men.put(st, "under", shirt, NONE, Sculpt.WOVEN)
			Men.put(st, "cuirass", metal, metal.darkened(0.18), Sculpt.PLATE)
			Men.put(st, "kilt_under", shirt, trim, Sculpt.WOVEN)
			Men.put(st, "faulds", metal, metal.darkened(0.18), Sculpt.PLATE)
			belt = ""
		"half":
			# mail, plate at the shoulders and on the limbs, the colours over all
			_sleeves(st, o, mail, NONE, "", Sculpt.MAILED)
			Men.put(st, "vambraces", metal, NONE, Sculpt.PLATE)
			Men.put(st, "spaulders", metal, NONE, Sculpt.PLATE)
			if lv < 2:
				Men.put(st, "yoke", mail, NONE, Sculpt.MAILED)
			Men.put(st, "tabard", coat, NONE, Sculpt.WOVEN)
			Men.put(st, "skirt", coat, hem, Sculpt.WOVEN)
			belt = "belt_high"
		"plate":
			if lv < 2:
				Men.put(st, "sleeves_tight", mail, NONE, Sculpt.MAILED)
				Men.put(st, "under", mail, NONE, Sculpt.MAILED)
			Men.put(st, "cuirass", metal, metal.darkened(0.20), Sculpt.PLATE)
			Men.put(st, "pauldrons", metal, NONE, Sculpt.PLATE)
			Men.put(st, "armplate", metal, NONE, Sculpt.PLATE)
			if coat.a > 0.0:
				Men.put(st, "kilt_under", coat, hem if hem.a > 0.0 else coat.darkened(0.25), Sculpt.WOVEN)
				if lv < 2:
					# a scarf of his colours round the breastplate
					Men.put(st, "scarf", coat, NONE, Sculpt.WOVEN)
			Men.put(st, "faulds", metal, metal.darkened(0.20), Sculpt.PLATE)
			if lv == 0:
				Men.put(st, "tassets", metal, NONE, Sculpt.PLATE)
			belt = ""
		"robe":
			Men.put(st, "trunk" + fem, shirt, NONE, Sculpt.WOVEN)
			Men.put(st, "sleeves_wide", shirt, NONE, Sculpt.WOVEN)
			if coat.a > 0.0 and coat != shirt:
				Men.put(st, "tabard", coat, NONE, Sculpt.WOVEN)
				belt = "belt_high"
			Men.put(st, "robe" if o.get("long", false) else "skirt_long", shirt if coat.a == 0.0 else coat, hem if coat.a > 0.0 else shirt.darkened(0.2), Sculpt.WOVEN)
		"kilt":
			Men.put(st, "chest", skin, NONE, Sculpt.PLAIN)
			Men.put(st, "arms", skin, NONE, Sculpt.PLAIN)
			Men.put(st, "kilt", coat if coat.a > 0.0 else shirt, hem if coat.a > 0.0 else shirt.darkened(0.3), Sculpt.WOVEN)
			if lv < 2:
				Men.put(st, "bracers" if Men.parts().has("bracers/0") else "vambraces", shirt, NONE, Sculpt.HIDE)
	if belt != "":
		Men.put(st, belt, o.get("sash", Figures.LEATHER.darkened(0.15)), Figures.GOLD if not o.has("sash") else NONE)
	if o.has("sash") and lv < 2:
		Men.put(st, "scarf", o["sash"], NONE, Sculpt.WOVEN)
	if o.has("scarf") and lv < 2:
		Men.put(st, "scarf", o["scarf"], NONE, Sculpt.WOVEN)
	if o.has("cloak"):
		Men.put(st, "cloak" if not rides else "cape", o["cloak"], (o["cloak"] as Color).darkened(0.25), Sculpt.WOVEN)
	if o.has("cape"):
		Men.put(st, "cape", o["cape"], (o["cape"] as Color).darkened(0.2), Sculpt.WOVEN)

static func _sleeves(st: Sculpt, o: Dictionary, col: Color, trim: Color, fem := "", mat := Sculpt.WOVEN) -> void:
	var name := "sleeves" + fem
	if o.get("sleeves", "") == "puff":
		name = "sleeves_puff"
	elif o.get("sleeves", "") == "wide":
		name = "sleeves_wide"
	Men.put(st, name, col, trim, mat)

static func _headgear(st: Sculpt, o: Dictionary, helm: String, metal: Color) -> void:
	if Men.parts().has("helm_%s/0" % helm):
		Men.put(st, "helm_" + helm, metal, metal.darkened(0.22) if helm != "conical" else TroopModels.FUR, Sculpt.PLATE)
	elif helm == "gilded":
		Men.put(st, "helm_sallet", Figures.GOLD, Figures.GOLD.darkened(0.25), Sculpt.PLATE)
	else:
		Figures.dyed = o.get("cloth", NONE)
		Men.helmet(st, helm)
		Figures.dyed = NONE

static func _extras(st: Sculpt, o: Dictionary) -> void:
	var ex: Array = o.get("extras", [])
	var metal: Color = o.get("metal", Figures.STEEL)
	var lv := Figures.lv()
	for e: String in ex:
		match e:
			"scabbard":
				Gear.hip(st)
			"spaulders":
				Men.put(st, "spaulders", metal, NONE, Sculpt.PLATE)
			"bracers":
				if lv < 2:
					Men.put(st, "vambraces", Figures.LEATHER, NONE, Sculpt.HIDE)
			"fur":
				Men.put(st, "fur", TroopModels.FUR, NONE, Sculpt.HAIRY)
			"quiver":
				Gear.quiver(st)
			"quiver_rider":
				Gear.quiver(st, Figures.LEATHER, "pelvis", Vector3(0.235, 0.62, 0.10), Vector3(0.265, 1.06, 0.16))
			"pavise":
				Gear.pavise(st)
			"bandolier":
				Gear.bandolier(st)
			"strap":
				Gear.bandolier(st, Figures.LEATHER.darkened(0.2))
			"plume", "plume_white", "plume_red":
				Men.on(st, "head", Transform3D(Basis.from_scale(Men.CROWN * Vector3(1.05, 1.1, 0.95)), Men.BROW))
				Figures.plume(st, Vector3(0, 0.155, 0.0), {"plume": o.get("trim", ACCENT) if o.get("final", false) else ACCENT, "plume_white": Color(0.93, 0.92, 0.88), "plume_red": Color(0.80, 0.14, 0.10)}[e])
				Men.off(st)
			"pennon":
				Gear.pennon(st, {"pike": 3.0, "lance": 2.45, "lance_light": 1.75, "lance_gold": 2.45}.get(o.get("arms", ""), 1.0))
			"spikes":
				if lv < 2:
					for s: float in [-1.0, 1.0]:
						Men.on(st, "clavicle_l" if s < 0.0 else "clavicle_r")
						for k in 3:
							Figures.prism(st, Vector3(s * 0.20, 1.475, (k - 1) * 0.05 - 0.02), Vector3(s * 0.27, 1.60, (k - 1) * 0.09 - 0.02), Vector2(0.015, 0.015), Vector2(0.001, 0.001), 5, metal)
					Men.off(st)
			"paint":
				_paint(st)
			"skis":
				for s in ["l", "r"]:
					Men.on(st, "foot_" + s)
					var x := -0.197 if s == "l" else 0.197
					Figures.prism(st, Vector3(x, 0.012, 0.85), Vector3(x, 0.012, -1.10), Vector2(0.048, 0.008), Vector2(0.042, 0.008), 5, Figures.WOOD.lightened(0.15))
					Figures.prism(st, Vector3(x, 0.012, -1.10), Vector3(x, 0.14, -1.34), Vector2(0.042, 0.008), Vector2(0.022, 0.006), 5, Figures.WOOD.lightened(0.15))
				Men.off(st)
			"rope":
				Men.on(st, "pelvis")
				Figures.ellipsoid(st, Vector3(-0.20, 0.98, 0.06), Vector3(0.05, 0.09, 0.08), Color(0.75, 0.68, 0.50), Vector2.ZERO, 9, 5)
				Men.off(st)
			"net":
				if lv < 2:
					Men.on(st, "spine_03")
					var cord := Color(0.72, 0.66, 0.50)
					for k in 6:
						var z := -0.12 + k * 0.045
						Figures.prism(st, Vector3(-0.115 - 0.01 * k, 1.462 - 0.012 * absf(k - 2.5), z), Vector3(-0.215, 1.02 + 0.02 * (k % 2), z * 1.3), Vector2(0.005, 0.005), Vector2(0.005, 0.005), 3, cord)
					for k in 5:
						Figures.prism(st, Vector3(-0.155 - k * 0.013, 1.37 - k * 0.075, -0.15 - k * 0.003), Vector3(-0.155 - k * 0.013, 1.37 - k * 0.075, 0.13), Vector2(0.005, 0.005), Vector2(0.005, 0.005), 3, cord)
					Men.off(st)

static func _paint(st: Sculpt) -> void:
	if Figures.lv() > 1:
		return
	var white := Color(0.92, 0.92, 0.86)
	Men.on(st, "head")
	for s: float in [-1.0, 1.0]:
		for k in 2:
			Figures.cloth(st, [[Vector3(s * 0.030, 1.612 - k * 0.013, -0.1500), Vector3(s * 0.030, 1.606 - k * 0.013, -0.1505)], [Vector3(s * 0.062, 1.617 - k * 0.013, -0.1215), Vector3(s * 0.062, 1.611 - k * 0.013, -0.1215)]], white, Vector2.ZERO, Vector3.FORWARD)
	Men.off(st)

## what he holds
static func arm(st: Sculpt, o: Dictionary) -> void:
	match o.get("arms", ""):
		"sword": Gear.sword(st)
		"sword_gold": Gear.sword(st, 0.84, 0.024, Figures.GOLD)
		"sabre": Gear.sabre(st)
		"machete": Gear.machete(st)
		"claws": Gear.claws(st)
		"axe": Gear.axe(st, 1.15, 0.56)
		"axe_throw": Gear.axe(st, 0.9, 0.40)
		"long_axe": Gear.long_axe(st)
		"mace": Gear.mace(st)
		"club_obsidian": Gear.obsidian_club(st)
		"great": Gear.great_sword(st)
		"spear_short": Gear.spear(st, -0.96, 0.92, 0.20, 0.028)
		"spear": Gear.spear(st)
		"spear_long": Gear.spear(st, -0.98, 1.75, 0.30, 0.036, 0.0165)
		"pike", "pike_long": Gear.spear(st, -1.16, 3.55, 0.24, 0.024, 0.0165)
		"pike_short": Gear.spear(st, -1.16, 2.75, 0.24, 0.024, 0.0165)
		"halberd": Gear.halberd(st)
		"poleaxe": Gear.poleaxe(st)
		"sickle": Gear.sickle_pole(st)
		"hoe": _hoe(st)
		"crook": Gear.crook(st)
		"bow": Gear.bow(st, 0.72)
		"bow_long": Gear.bow(st, 0.92, Figures.WOOD.lightened(0.16))
		"bow_short": Gear.bow(st, 0.50, Figures.WOOD.darkened(0.25), 1.0)
		"xbow": Gear.crossbow(st)
		"xbow_heavy": Gear.crossbow(st, true)
		"gun": Gear.handgun(st)
		"gun_gold": Gear.handgun(st, 0.74, Figures.GOLD)
		"blowpipe": Gear.blowpipe(st)
		"javelin": Gear.javelin(st, o.get("shield", "none") == "none")
		"harpoon": Gear.harpoon(st)
		"trident": Gear.harpoon(st, true)
		"sling": Gear.sling(st)
		"firepot": Gear.firepot(st)
		"lance": _lance(st, Figures.WOOD.lightened(0.1), Figures.STEEL)
		"lance_gold": _lance(st, Figures.GOLD, Figures.GOLD)
		"lance_light": Gear.spear(st, -0.95, 1.95, 0.24, 0.030, 0.0170)
	match o.get("shield", "none"):
		"heater": Gear.heater(st)
		"heater_small": Gear.heater(st, 0.54, 0.42)
		"round": Gear.round_shield(st, 0.33)
		"buckler": Gear.round_shield(st, 0.21, 0.045)
		"hide": Gear.hide_shield(st)
		"hide_tall": Gear.hide_shield(st, 1.24, 0.56, Color(0.56, 0.38, 0.24), Color(0.90, 0.86, 0.74))

static func _hoe(st: Sculpt) -> void:
	Men.on(st, "weapon")
	Gear.shaft(st, -0.75, 0.62, 0.0155)
	Gear.fin(st, [[Gear._g(0.60, -0.010), Gear._g(0.64, -0.010), 0.030], [Gear._g(0.56, -0.13), Gear._g(0.58, -0.13), 0.062], [Gear._g(0.50, -0.19), Gear._g(0.505, -0.19), 0.066]], Figures.STEEL.darkened(0.2))
	Men.off(st)

static func _lance(st: Sculpt, wood: Color, iron: Color) -> void:
	Men.on(st, "weapon")
	Figures.loft(st, [[Gear._g(-0.72), 0.020, 0.020], [Gear._g(-0.10), 0.026, 0.026], [Gear._g(0.08), 0.022, 0.022], [Gear._g(0.30), 0.032, 0.032], [Gear._g(2.70), 0.015, 0.015]], Figures.sides(9), wood)
	if Figures.lv() < 2:
		Figures.lathe(st, Gear._g(0.11), [Vector2(0.020, 0.10), Vector2(0.055, 0.045), Vector2(0.105, 0.0), Vector2(0.100, -0.008), Vector2(0.020, 0.02)], 12, iron)
	Gear.spearhead(st, 2.70, 0.20, 0.022)
	Men.off(st)
