class_name DeployPanel
extends PanelContainer
## While you deploy: the ready-made lines of battle, each with a small plan of where the platoons
## would stand, and a button to swap the places of two platoons.

var screen: Control
var sim: BattleSim
var swap_btn: Button

const NAMES := {"classico": "Classico", "tenaglia": "Tenaglia", "destra": "Ala destra forte", "sinistra": "Ala sinistra forte", "profondita": "In profondità"}

func setup(p_screen: Control) -> void:
	screen = p_screen
	sim = p_screen.sim
	add_theme_stylebox_override("panel", UI.sb(Color(0.06, 0.05, 0.045, 0.94), UI.BRASS_D, 2, 4, 8))
	var v := UI.vbox(6)
	add_child(v)
	var row := UI.hbox(8)
	v.add_child(row)
	for name in BattleSim.PRESETS:
		row.add_child(_preset(name))
	var foot := UI.hbox(8)
	v.add_child(foot)
	swap_btn = UI.pill(L.t("Scambia due reparti"), func():
		screen.swap_mode = not screen.swap_mode
		screen.sel.clear()
		_sync(), false, 0, 46)
	foot.add_child(swap_btn)
	var note := UI.label(L.t("Scegli uno schieramento o sposta i reparti a mano. Pallini verdi: boschi. Triangoli dorati: alture."), 15, UI.MUTED)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(note)
	visible = false

func _sync() -> void:
	swap_btn.text = L.t("Tocca i due reparti da scambiare") if screen.swap_mode else L.t("Scambia due reparti")
	swap_btn.modulate = UI.BRASS if screen.swap_mode else Color.WHITE

func _preset(name: String) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 108)
	var st := UI.sb(UI.WOOD_L, UI.BRASS_D, 2, 4, 0)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", UI.sb(UI.WOOD_L.lightened(0.1), UI.BRASS, 2, 4, 0))
	b.add_theme_stylebox_override("pressed", UI.sb(UI.BRASS_D, UI.BRASS, 2, 4, 0))
	b.pressed.connect(func():
		screen._apply_preset(name))
	var plan := sim.preset_plan(0, name)
	var z := sim.deploy_zone(0)
	var d := Control.new()
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.set_anchors_preset(Control.PRESET_TOP_WIDE)
	d.offset_left = 8; d.offset_right = -8; d.offset_top = 8; d.offset_bottom = 74
	d.draw.connect(func():
		d.draw_rect(Rect2(Vector2.ZERO, d.size), Color(0.12, 0.16, 0.08, 0.9))
		var k := Vector2(d.size.x / z.size.x, d.size.y / z.size.y)
		for id in plan:
			var r: Regiment = sim.regs[id]
			var p: Vector2 = plan[id][0]
			var w := maxf(5.0, (r.front_width() + 3.0) * k.x)
			var col := UI.BRASS if r.kind() == "foot" else (UI.GREEN if r.kind() == "archer" else UI.RED)
			d.draw_rect(Rect2(Vector2((p.x - z.position.x) * k.x - w * 0.5, (p.y - z.position.y) * k.y - 2.0), Vector2(w, 5.0)), col))
	b.add_child(d)
	var l := UI.label(L.t(NAMES[name]), 15, UI.PARCH, HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -30; l.offset_bottom = -6
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	return b
