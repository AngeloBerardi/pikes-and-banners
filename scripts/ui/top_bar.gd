class_name TopBar
extends RefCounted
## The strip across the top of the town screen and of the captain's book: who you are (with your
## own face in 3D), the purse and the day, the chapters, the way out.

const H := 66.0

## the bar is built anew on every page: what the purse held the last time it was shown
static var _seen := {"who": 0, "gold": 0}

## money that comes or goes is counted before your eyes, with the sum beside it
static func _count(l: Label, c: Campaign) -> void:
	var was: int = _seen["gold"]
	var same: bool = _seen["who"] == c.get_instance_id()
	_seen = {"who": c.get_instance_id(), "gold": c.gold}
	var diff := c.gold - was
	if not same or diff == 0:
		return
	var go := func():
		var col := UI.GREEN.lightened(0.4) if diff > 0 else UI.RED.lightened(0.35)
		l.add_theme_color_override("font_color", col)
		var tw := l.create_tween()
		tw.tween_method(func(x: float): l.text = "%d" % int(round(x)), float(was), float(c.gold), clampf(absf(diff) / 80.0, 0.3, 0.8))
		tw.tween_callback(func(): l.add_theme_color_override("font_color", UI.BRASS))
		var note := UI.num(("+%d" if diff > 0 else "%d") % diff, 20, col)
		note.top_level = true
		note.z_index = 40
		l.add_child(note)
		note.global_position = l.global_position + Vector2(-4, 26)
		var up := note.create_tween().set_parallel(true)
		up.tween_property(note, "global_position:y", l.global_position.y + 58, 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		up.tween_property(note, "modulate:a", 0.0, 0.6).set_delay(0.7)
		up.chain().tween_callback(note.queue_free)
		if diff > 0:
			Sfx.play("coin", 0.7)
	l.draw.connect(go, CONNECT_ONE_SHOT)

static func captain(c: Campaign, w := 230.0) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ornate.card("normal", 5))
	p.custom_minimum_size = Vector2(w, 54)
	var row := UI.hbox(8)
	p.add_child(row)
	var face := Portraits.round_of(Portraits.captain(c.hero["look"], 96), 46)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	var v := UI.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(v)
	var nm := UI.title(str(c.hero.get("name", "")), 15, UI.PARCH)
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(nm)
	var sub := UI.hbox(4)
	sub.add_child(UI.engraved("coin", 15))
	var purse := UI.label("%d" % c.gold, 14, UI.BRASS)
	sub.add_child(purse)
	_count(purse, c)
	sub.add_child(UI.label("·  " + L.t("Giorno %d") % c.day(), 13, UI.MUTED))
	v.add_child(sub)
	return p

static func close_button(cb: Callable) -> Button:
	return UI.icon_button("x", cb, 52, L.t("Chiudi"))
