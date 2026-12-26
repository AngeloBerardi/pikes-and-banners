extends Control
## Title screen: the column of the menu on the left, and behind it a town on its hill in true 3D.

const SIDE := 440.0

func _ready() -> void:
	theme = UI.theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop()
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", Ornate.side(24))
	side.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	side.offset_right = SIDE
	add_child(side)
	var col := UI.vbox(8)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_child(col)
	var tight := get_viewport_rect().size.y < 760.0
	var can_quit := not OS.has_feature("mobile") and not OS.has_feature("web")
	col.add_child(Brand.pic(Brand.title_tex(), 142.0 if tight else 170.0))
	var st := UI.title(Brand.subtitle(), 11, UI.BRASS)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(st)
	col.add_child(Brand.pic(Brand.emblem_tex(), (118.0 if can_quit else 158.0) if tight else 150.0))
	col.add_child(UI.label(Brand.tagline(), 14, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	col.add_child(gap)
	var save := Game.save_summary()
	if save.is_empty() and not Game.save_summary(true).is_empty():
		Salvataggio.swap()       # a new campaign was never written: the one on the shelf comes back
		save = Game.save_summary()
	var go := func():
		if Game.load_campaign():
			Game.goto("world")
	if not save.is_empty():
		col.add_child(_big(UI.primary(L.t("Continua"), go, 0, 58), "play"))
		col.add_child(_big(UI.button(L.t("Nuova campagna"), func(): Game.goto("newgame"), 0, 52), "banner"))
	else:
		col.add_child(_big(UI.primary(L.t("Nuova campagna"), func(): Game.goto("newgame"), 0, 58), "banner"))
	col.add_child(_big(UI.button(L.t("Battaglia rapida"), func(): Game.goto("quick"), 0, 52), "swords"))
	col.add_child(_big(UI.button(L.t("Addestramento"), _lessons, 0, 52), "book"))
	col.add_child(_big(UI.button(L.t("Impostazioni"), func(): Game.goto("settings"), 0, 52), "gear"))
	if can_quit:
		col.add_child(_big(UI.button(L.t("Esci"), func(): get_tree().quit(), 0, 52), "door"))
	if save.get("old", false):
		col.add_child(UI.wrap(L.t("Il mondo è stato ridisegnato: il capitano riparte in terre nuove con i suoi uomini, la borsa e le armi."), 13, UI.BRASS))
	col.add_child(UI.label(Brand.version_line(), 12, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	# --- the small things, top right
	var top := UI.hbox(8)
	add_child(top)
	top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_left = -14; top.offset_right = -14; top.offset_top = 12; top.offset_bottom = 12
	top.add_child(UI.tab_button(L.t("Come si gioca"), _help, false, "", 0, 46, 13))
	top.add_child(UI.tab_button(L.t("Lingua: %s") % Settings.lang.to_upper(), _languages, false, "", 0, 46, 13))
	top.add_child(UI.tab_button(L.t("Crediti"), _credits, false, "", 0, 46, 13))
	if not save.is_empty():
		_save_card(save)
	if Settings.crashed:
		_crash_note()
	Sfx.music("camp")
	if Game.lesson_done:
		Game.lesson_done = false
		_lessons()
	get_tree().create_timer(4.0).timeout.connect(Settings.renderer_ok)

func _lessons() -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel(Vector2(620, 0))
	var v := UI.vbox(12)
	p.add_child(v)
	v.add_child(UI.title(L.t("Addestramento"), 28, UI.BRASS))
	v.add_child(UI.wrap(L.t("Si impara facendo: ogni passo aspetta che tu l'abbia provato."), 17, UI.PARCH))
	v.add_child(UI.entry("flag", L.t("La battaglia"), L.t("Visuale, ordini, cariche, il capitano in sella  ·  5 minuti"), func(): Lessons.start("battle"), true, 70))
	v.add_child(UI.entry("swords", L.t("Il duello"), L.t("Guardia, parata, finta, calcio, schivata  ·  2 minuti"), func(): Lessons.start("duel"), true, 70))
	v.add_child(UI.wrap(L.t("I primi passi sulla mappa si imparano con la prima campagna, o dal menu della mappa (Giro guidato)."), 15, UI.MUTED))
	v.add_child(UI.button(L.t("Chiudi"), func(): box.queue_free()))
	box.add_child(UI.center(p))

func _languages() -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel(Vector2(520, 0))
	var v := UI.vbox(12)
	p.add_child(v)
	v.add_child(UI.title(L.t("Lingua"), 28, UI.BRASS))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for code in L.NAMES:
		var c: String = code
		var b := UI.pill(L.NAMES[c], func():
			Settings.lang = c
			Settings.save_cfg()
			Game.goto("menu"), Settings.lang == c, 250, 56)
		g.add_child(b)
	v.add_child(g)
	v.add_child(UI.button(L.t("Chiudi"), func(): box.queue_free()))
	box.add_child(UI.center(p))

func _big(b: Button, glyph: String) -> Button:
	UI.fonts()
	if UI.TITLE:
		b.add_theme_font_override("font", UI.TITLE)
	b.add_theme_font_size_override("font_size", 19)
	return UI.with_icon(b, glyph, 28)

## the realm behind the menu: a walled town in the evening light, your company camped before it
func _backdrop() -> void:
	var v := Vista.new()
	var last := Game.save_summary()
	v.setup({"kind": "town", "seed": 20 + randi() % 5, "capital": true, "banner": Color(0.62, 0.13, 0.1), "camp": true, "look": last.get("look", Aspetto.standard()),
		"hour": [16.6, 17.2, 17.8][randi() % 3], "weather": "Sereno", "panel": SIDE / maxf(1.0, get_viewport_rect().size.x)})
	add_child(v)

## what "Continue" will bring back
func _save_card(save: Dictionary) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.card("normal", 10))
	var row := UI.hbox(10)
	p.add_child(row)
	var face := TextureRect.new()
	face.texture = Portraits.captain(save["look"], 96)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.custom_minimum_size = Vector2(52, 52)
	row.add_child(face)
	var v := UI.vbox(1)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(v)
	v.add_child(UI.title(L.t("Ultimo salvataggio"), 12, UI.BRASS))
	v.add_child(UI.label(L.t("%s  ·  livello %d  ·  %d uomini  ·  %d fiorini  ·  giorno %d") % [save["name"], save["lvl"], save["men"], save["gold"], save["day"]], 15, UI.PARCH))
	# the campaign that this one has replaced is not lost: the two change places
	var shelf := Game.save_summary(true)
	if not shelf.is_empty():
		var sw := UI.button(L.t("Riprendi %s, giorno %d") % [shelf["name"], shelf["day"]], func():
			Salvataggio.swap()
			Game.goto("menu"), 0, 46)
		sw.add_theme_font_size_override("font_size", 14)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(sw)
	add_child(p)
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var half := SIDE * 0.5
	p.offset_left = half; p.offset_right = half; p.offset_top = -14; p.offset_bottom = -14

## a battle ended with the app closed: a quiet word on what has been done about it, that goes by itself
## (what happened is written in the register, in the settings)
func _crash_note() -> void:
	Settings.crashed = false
	var note := PanelContainer.new()
	note.add_theme_stylebox_override("panel", Ornate.card("normal", 12))
	note.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	note.offset_left = -440; note.offset_top = 66; note.offset_right = -16
	note.add_child(UI.wrap(L.t("L'ultima battaglia si è interrotta: la campagna riparte da prima dello scontro. La grafica ora è «%s».") % L.t(Settings.QUALITY[Settings.quality]["name"]), 15, UI.PARCH))
	add_child(note)
	UI.slide_in(note, Vector2(60, 0), 0.4)
	var tw := note.create_tween()
	tw.tween_interval(9.0)
	tw.tween_property(note, "modulate:a", 0.0, 0.6)
	tw.tween_callback(note.queue_free)

func _credits() -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel(Vector2(640, 0))
	var v := UI.vbox(12)
	p.add_child(v)
	v.add_child(Brand.pic(Brand.wide_tex(), 150.0))
	v.add_child(UI.title(L.t("Crediti"), 28, UI.BRASS))
	for line in ["Motore di gioco: Godot Engine (licenza MIT).", "Caratteri: Cinzel e Alegreya Sans (licenza OFL).", "Paesaggi, animali, vestiti, armi, icone, suoni e musica sono generati dal codice del gioco.", "I corpi delle figure vengono da MakeHuman, i movimenti da Mesh2Motion (pubblico dominio, CC0).", "Camminate, corse e cadute sono registrate da persone vere: mocap.cs.cmu.edu (creato con fondi NSF EIA-0196217)."]:
		v.add_child(UI.wrap(L.t(line), 18, UI.PARCH))
	v.add_child(UI.primary(L.t("Chiudi"), func(): box.queue_free()))
	box.add_child(UI.center(p))

const HELP := [
	["La battaglia", "Tocca un plotone (o il suo stendardo) per sceglierlo. Tocca il campo per farlo marciare. Trascina il dito con un plotone scelto per disegnare la linea: la lunghezza è il fronte, il verso è avanti. Tocca un nemico per attaccarlo. Due dita: sposta, avvicina e ruota la visuale."],
	["Ordini e capitano", "In basso scegli a chi ordinare: Tutti, un'arma intera o un reparto; il dito lungo le carte ne sceglie più d'uno. A sinistra scegli che cosa: Muovi, Formazione, Fronte e Mosse, le azioni speciali di ogni arma. Il ritratto in fondo alla fila ti mette in sella al capitano: leva, fendente, parata, schivata e grido. La mappa in alto a destra mostra tutto il campo: toccala per spostare la vista."],
	["Le formazioni", "Serrata: più difesa, più lenta, soffre i tiri. Sparsa: i tiri fanno poco. Cerchio e quadrato: niente fianchi scoperti, il quadrato ferma i cavalli. Cuneo: urto più forte, ma poche lance davanti. Colonna: marcia svelta, poca difesa."],
	["Come si vince", "Prendi il fianco e le spalle, tieni le alture, non stancare gli uomini prima dello scontro, usa i cavalli contro tiratori e reparti già impegnati. Le picche fermano le cariche. Un plotone che perde troppi uomini fugge, e la paura si propaga."],
	["Il duello", "Nei tornei, negli allenamenti in arena e quando un cavaliere ti sbarra la strada combatti di persona. Il pollice sinistro tiene la guardia sul lato da cui arriva il colpo (alzata all'ultimo istante è una parata e l'altro resta scoperto), il destro colpisce: un tocco è un fendente, tenendo è un colpo pesante, scivolando su un altro lato è una finta. Il calcio apre chi si copre, la schivata salva dai colpi pesanti, tutto costa fiato. Ogni campione ha il suo stile; contano la tua arma, lo scudo, l'armatura e l'abilità."],
	["La campagna", "Tocca la mappa per marciare: il tempo scorre mentre la compagnia si muove. Ogni giorno paghi gli uomini e consumi viveri. Firma condotte con i regni, entra nelle città per arruolare, commerciare e armarti, visita villaggi, monasteri, locande e rovine."],
	["Il libro del capitano", "Quattro libri in basso sulla mappa. Capitano: talenti, equipaggiamento, obiettivi, diario ed enciclopedia. Compagnia: uomini, promozioni e prigionieri. Affari: rotte, prezzi, commesse e banco. Dominio: clan, feudi, regni, leggi ed eserciti. Gli ultimi due si aprono quando servono."],
	["Città e assedi", "In città trovi reclute, mercato, incarichi e taverna; gli altri luoghi si aprono man mano che cresci, e il menu dice come. Davanti a mura nemiche si pianta il campo: gli ingegneri costruiscono scale, ariete, torri e macchine da lancio con legname e ferro; in città finiscono le scorte, la guarnigione tenta sortite e può arrivare un esercito di soccorso. Puoi offrire la resa o dare l'assalto, e le tue città assediate si difendono dalle mura."],
]

func _help() -> void:
	var box := Control.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.add_child(UI.dim())
	var p := UI.panel(Vector2(760, 0))
	var sc := Pager.new()
	sc.custom_minimum_size = Vector2(730, minf(560.0, get_viewport_rect().size.y - 100))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var v := UI.vbox(10)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	v.add_child(UI.label(L.t("Come si gioca"), 32, UI.BRASS, HORIZONTAL_ALIGNMENT_CENTER))
	for h in HELP:
		v.add_child(UI.label(L.t(h[0]), 24, UI.BRASS))
		var l := UI.label(L.t(h[1]), 19)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(l)
	v.add_child(UI.primary(L.t("Chiudi"), func(): box.queue_free()))
	box.add_child(UI.center(p))
