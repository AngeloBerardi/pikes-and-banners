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

## what he rides ("": he goes on foot)
static func rides(kind: String) -> String:
	if kind == "hero":
		return "horse"
	return str(spec(kind).get("mount", ""))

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
	Men.tuck(st)
	if o.get("mount", "") == "elephant":
		_cross_legs(st)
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
				st.lift = 54.0
			else:
				st.lift = 61.0 + 128.0
		"buffalo":
			TroopModels._buffalo(st)
			st.lift = 5.0
	st.limb = keep
	if o["mount"] != "elephant":
		room(st)

## on a back too broad to be straddled he sits with his legs crossed. The legs of a rider never move from
## the saddle, so it is enough to shape them otherwise at rest
static func _cross_legs(st: Sculpt) -> void:
	var was := Men.pose(st.set_id, Men.Slot.EASE, 0.0)
	var now := was.duplicate()
	var j := Men.joints()
	for s in 2:
		var x := -1.0 if s == 0 else 1.0
		var t := 14 + s * 4
		var hip: Vector3 = was[t] * j[t]
		var knee := hip + Vector3(x * 0.30, -0.015, -0.30)
		var foot := hip + Vector3(-x * 0.12, -0.055, -0.33 - 0.08 * s)
		foot = knee + (foot - knee).normalized() * j[t + 1].distance_to(j[t + 2])
		var hinge := (knee - hip).cross(foot - knee).normalized()
		var turn := _frame(knee - hip, hinge) * _frame(j[t + 1] - j[t], Vector3.LEFT).transposed()
		now[t] = Transform3D(turn, hip - turn * j[t])
		turn = _frame(foot - knee, hinge) * _frame(j[t + 2] - j[t + 1], Vector3.LEFT).transposed()
		now[t + 1] = Transform3D(turn, knee - turn * j[t + 1])
		var sole := Basis(Vector3.UP, -x * 1.25) * Basis(Vector3.BACK, x * 0.5)
		now[t + 2] = Transform3D(sole, foot - sole * j[t + 2])
		now[t + 3] = now[t + 2]
	for i in st.pos.size():
		if st.uvs[i].x < 1.5:
			continue
		var pair := int(st.rig[i].x + 0.1)
		var a := pair % 64
		var b := pair / 64
		if not ((a > 13 and a < 22) or (b > 13 and b < 22)):
			continue
		var w := clampf(st.rig[i].y - floorf(st.rig[i].y + 0.0005), 0.0, 1.0)
		var to: Vector3 = (now[a] * st.pos[i]).lerp(now[b] * st.pos[i], w)
		var n: Vector3 = (now[a].basis * st.nrm[i]).lerp(now[b].basis * st.nrm[i], w)
		var m := Transform3D(was[a].basis.x.lerp(was[b].basis.x, w), was[a].basis.y.lerp(was[b].basis.y, w), was[a].basis.z.lerp(was[b].basis.z, w), was[a].origin.lerp(was[b].origin, w)).affine_inverse()
		st.pos[i] = m * to
		st.nrm[i] = (m.basis * n).normalized()

static func _frame(along: Vector3, hinge: Vector3) -> Basis:
	var d := along.normalized()
	var h := (hinge - d * hinge.dot(d)).normalized()
	return Basis(d, h, d.cross(h))

## the flanks and what covers them make room for the shins of who rides
static func room(st: Sculpt) -> void:
	var bones := Men.pose(st.set_id, Men.Slot.EASE, 0.0)
	var j := Men.joints()
	var knee: Vector3 = bones[19] * j[19]
	var ankle: Vector3 = bones[20] * j[20]
	var up := fmod(st.lift, 128.0) * 0.02
	knee.y += up
	ankle.y += up
	for i in st.pos.size():
		var p := st.pos[i]
		if absf(absf(p.x) - 0.325) < 0.0135 and absf(p.y - 0.956) < 0.053 and absf(p.z + 0.190) < 0.077 and up == 0.0 and st.col[i].a > 0.97:
			# the stirrup goes under the foot
			st.pos[i] = Vector3(signf(p.x) * (ankle.x + 0.012 + (p.z + 0.190) * 1.15), p.y - 0.024, ankle.z - 0.085 + absf(p.x) - 0.325)
			st.nrm[i] = Vector3(signf(p.x) * st.nrm[i].z, st.nrm[i].y, absf(st.nrm[i].x))
			continue
		if p.y < ankle.y - 0.06 or p.y > knee.y + 0.06 or absf(p.x) < 0.12:
			continue
		var t := clampf((p.y - ankle.y) / (knee.y - ankle.y), 0.0, 1.0)
		var r := lerpf(0.066, 0.100, smoothstep(0.0, 0.7, t))
		var dz := absf(p.z - lerpf(ankle.z, knee.z, t) - 0.012)
		if dz > r + 0.05:
			continue
		# a soft hollow, with the leg in it
		var inner := lerpf(ankle.x, knee.x, t) - sqrt(maxf(0.0, r * r - dz * dz)) - 0.012
		if absf(p.x) > inner:
			p.x = signf(p.x) * lerpf(inner, absf(p.x), smoothstep(r * 0.8, r + 0.05, dz))
			st.pos[i] = p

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
		Men.put(st, "hose_tight", Figures.HOSE.darkened(0.25), NONE, Sculpt.WOVEN)
	else:
		match legs:
			"bare":
				Men.put(st, "shins", skin, NONE, Sculpt.PLAIN)
				Men.put(st, "breeches", hose if o.has("hose") else (coat if coat.a > 0.0 else shirt).darkened(0.2), NONE, Sculpt.WOVEN)
			"breeches":
				Men.put(st, "breeches", hose, trim if trim.a > 0.0 else NONE, Sculpt.WOVEN)
				if o.get("feet", "boots") == "bare":
					Men.put(st, "shins", skin, NONE, Sculpt.PLAIN)
				else:
					Men.put(st, "hose", o.get("stockings", Color(0.76, 0.71, 0.60)), NONE, Sculpt.WOVEN)
			"trousers":
				# tucked in, or loose over the shoes
				Men.put(st, "trousers_in" if kit == "half" or o.get("feet", "boots") == "boots" else "trousers", hose, NONE, Sculpt.WOVEN)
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
			if lv < 2 or coat.a == 0.0:
				Men.put(st, "trunk" + fem, shirt, NONE, Sculpt.WOVEN)
			_sleeves(st, o, shirt, trim, fem)
			if coat.a > 0.0:
				Men.put(st, "tabard", coat, hem, Sculpt.WOVEN)
				belt = "belt_high"
			_hang(st, "skirt", coat if coat.a > 0.0 else shirt, hem if coat.a > 0.0 else (trim if trim.a > 0.0 else shirt.darkened(0.25)), Sculpt.WOVEN, rides)
		"padded":
			Men.put(st, "padded", coat if coat.a > 0.0 else shirt, NONE, Sculpt.WOVEN)
			_sleeves(st, o, shirt, trim, fem)
			_hang(st, "skirt", coat if coat.a > 0.0 else shirt, hem if coat.a > 0.0 else shirt.darkened(0.25), Sculpt.WOVEN, rides)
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
				_hang(st, "overskirt", coat, hem, Sculpt.WOVEN, rides)
				belt = "belt_high"
			_hang(st, "skirt_mail", mail, NONE, Sculpt.MAILED, rides)
		"scales":
			_sleeves(st, o, coat if coat.a > 0.0 else shirt, trim, fem)
			Men.put(st, "scales", metal, NONE, Sculpt.PLATE)
			_hang(st, "skirt_long", coat if coat.a > 0.0 else shirt, hem, Sculpt.WOVEN, rides)
			belt = "belt_high"
		"brigandine":
			_sleeves(st, o, mail, NONE, "", Sculpt.MAILED)
			Men.put(st, "scales", coat, NONE, Sculpt.WOVEN)
			_hang(st, "skirt_mail", mail, NONE, Sculpt.MAILED, rides)
			belt = "belt_high"
		"cuirass":
			_sleeves(st, o, shirt, trim, fem)
			if lv < 2:
				Men.put(st, "under", shirt, NONE, Sculpt.WOVEN)
			Men.put(st, "cuirass", metal, metal.darkened(0.18), Sculpt.PLATE)
			_hang(st, "kilt_under", shirt, trim, Sculpt.WOVEN, rides)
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
			_hang(st, "skirt", coat, hem, Sculpt.WOVEN, rides)
			belt = "belt_high"
		"plate":
			if lv < 2:
				Men.put(st, "sleeves_tight", mail, NONE, Sculpt.MAILED)
				Men.put(st, "under", mail, NONE, Sculpt.MAILED)
			Men.put(st, "cuirass", metal, metal.darkened(0.20), Sculpt.PLATE)
			Men.put(st, "pauldrons", metal, NONE, Sculpt.PLATE)
			Men.put(st, "armplate", metal, NONE, Sculpt.PLATE)
			if coat.a > 0.0:
				_hang(st, "kilt_under", coat, hem if hem.a > 0.0 else coat.darkened(0.25), Sculpt.WOVEN, rides)
				if lv < 2:
					# a scarf of his colours round the breastplate
					Men.put(st, "scarf", coat, NONE, Sculpt.WOVEN)
			Men.put(st, "faulds", metal, metal.darkened(0.20), Sculpt.PLATE)
			if lv == 0:
				Men.put(st, "tassets", metal, NONE, Sculpt.PLATE)
			belt = ""
		"robe":
			if lv < 2 or coat.a == 0.0 or coat == shirt:
				Men.put(st, "trunk" + fem, shirt, NONE, Sculpt.WOVEN)
			Men.put(st, "sleeves_wide", shirt, NONE, Sculpt.WOVEN)
			if coat.a > 0.0 and coat != shirt:
				Men.put(st, "tabard", coat, NONE, Sculpt.WOVEN)
				belt = "belt_high"
			_hang(st, "robe" if o.get("long", false) else "skirt_long", shirt if coat.a == 0.0 else coat, hem if coat.a > 0.0 else shirt.darkened(0.2), Sculpt.WOVEN, rides)
		"kilt":
			Men.put(st, "bare", skin, NONE, Sculpt.PLAIN)
			_hang(st, "kilt", coat if coat.a > 0.0 else shirt, hem if coat.a > 0.0 else shirt.darkened(0.3), Sculpt.WOVEN, rides)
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
		Men.put(st, "cape_tied" if "quiver" in o.get("extras", []) else "cape", o["cape"], (o["cape"] as Color).darkened(0.2), Sculpt.WOVEN)

## what hangs from the belt is lined with the same cloth, in the shade; in the saddle it is one, and short
static func _hang(st: Sculpt, name: String, col: Color, trim: Color, mat: int, rides := false) -> void:
	if rides:
		if st.layers.any(func(l: Array) -> bool: return l[0] == "skirt_ride"):
			return
		name = "skirt_ride"
	Men.put(st, name, col, trim, mat, Color(col.r * 0.85, col.g * 0.85, col.b * 0.85))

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
				if o.has("cape"):
					# over the cape
					Gear.quiver(st, Figures.LEATHER, "spine_03", Vector3(0.075, 1.060, 0.312), Vector3(0.175, 1.480, 0.262))
				else:
					Gear.quiver(st)
			"quiver_rider":
				Gear.quiver(st, Figures.LEATHER, "pelvis", Vector3(0.392, 0.66, 0.22), Vector3(0.280, 1.05, 0.17))
			"pavise":
				Gear.pavise(st)
			"bandolier":
				Gear.bandolier(st)
			"strap":
				Gear.bandolier(st, Figures.LEATHER.darkened(0.2), false)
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
				Men.on(st, "sk_sl")
				Figures.ellipsoid(st, Vector3(-0.258, 0.955, 0.03), Vector3(0.05, 0.09, 0.08), Color(0.75, 0.68, 0.50), Vector2.ZERO, 9, 5)
				Men.off(st)
			"net":
				if lv < 2:
					_net(st)

## a net over the left shoulder, lying on what he wears
static func _net(st: Sculpt) -> void:
	var cord := Color(0.72, 0.66, 0.50)
	var lines: Array = []
	for k in 6:
		var line: Array = []
		for j in 5:
			line.append([Vector3(-0.10 - 0.055 * j / 4.0, 1.44 - 0.095 * j, lerpf(-0.13, 0.10, k / 5.0)), Vector3(-0.75, 0.75 - 0.18 * j, lerpf(-0.8, 0.8, k / 5.0)).normalized()])
		lines.append(line)
	for j in 5:
		var line: Array = []
		for k in 6:
			line.append(lines[k][j])
		lines.append(line)
	var hits := {}
	for line: Array in lines:
		var last: Array = []
		for q: Array in line:
			if not hits.has(q[0]):
				hits[q[0]] = Men.touch(st, q[0] + q[1] * 0.4, -q[1])
			var h: Array = hits[q[0]]
			if not h.is_empty() and not last.is_empty():
				Men.on(st, "spine_03")
				Figures.prism(st, last[0] + last[1] * 0.012, h[0] + h[1] * 0.012, Vector2(0.005, 0.005), Vector2(0.005, 0.005), 3, cord)
				Men.off(st)
			last = h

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
	Gear.stand = 0.034 if o.get("kit", "") == "plate" else (0.010 if o.get("kit", "") in ["half", "mail"] else 0.0)
	match o.get("shield", "none"):
		"heater": Gear.heater(st)
		"heater_small": Gear.heater(st, 0.54, 0.42)
		"round": Gear.round_shield(st, 0.33)
		"buckler": Gear.round_shield(st, 0.21, 0.045)
		"hide": Gear.hide_shield(st)
		"hide_tall": Gear.hide_shield(st, 1.24, 0.56, Color(0.56, 0.38, 0.24), Color(0.90, 0.86, 0.74))
	Gear.stand = 0.0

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
