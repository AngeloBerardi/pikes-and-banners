class_name MomentBanner
extends Control
## The great moments of a battle (the clash, a flank turned, a rout, the hill taken, a captain down):
## a ribbon across the screen with a word in large letters and a line under it, that comes in, holds
## and fades. Draws itself; never takes a touch.

var title := ""
var line := ""
var tint := Color(0.82, 0.66, 0.36)
var glyph := ""
var t := 9.0                    # seconds since it appeared
const LIFE := 2.6

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func show_moment(p_title: String, p_line: String, p_tint: Color, p_glyph := "") -> void:
	title = p_title
	line = p_line
	tint = p_tint
	glyph = p_glyph
	t = 0.0
	queue_redraw()

func _process(delta: float) -> void:
	if t < LIFE:
		t += delta
		queue_redraw()

func _draw() -> void:
	if t >= LIFE or title == "":
		return
	var a := clampf(t / 0.18, 0.0, 1.0) * clampf((LIFE - t) / 0.6, 0.0, 1.0)
	var grow := 1.0 - pow(1.0 - clampf(t / 0.25, 0.0, 1.0), 3.0)
	var w := size.x * (0.55 + 0.45 * grow)
	var x0 := (size.x - w) * 0.5
	var h := size.y
	# the ribbon: dark cloth with brass edges and swallow-tailed ends
	var body := PackedVector2Array([Vector2(x0 + 26, 0), Vector2(x0 + w - 26, 0), Vector2(x0 + w, h * 0.5), Vector2(x0 + w - 26, h),
		Vector2(x0 + 26, h), Vector2(x0, h * 0.5)])
	draw_colored_polygon(body, Color(0.07, 0.055, 0.045, 0.82 * a))
	var edge := Color(tint, a)
	draw_polyline(body + PackedVector2Array([body[0]]), edge, 3.0, true)
	draw_line(Vector2(x0 + 40, 6), Vector2(x0 + w - 40, 6), Color(tint, 0.35 * a), 1.5)
	draw_line(Vector2(x0 + 40, h - 6), Vector2(x0 + w - 40, h - 6), Color(tint, 0.35 * a), 1.5)
	var f := get_theme_default_font()
	var big := 34
	var tx := title.to_upper()
	var tw := f.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	var gx := 0.0
	if glyph != "":
		gx = 44.0
	var left := (size.x - tw - gx) * 0.5
	if glyph != "":
		Glyph.paint(self, glyph, Vector2(left, h * 0.5 - 24 - (8 if line != "" else 0)), 34.0, Color(tint, a))
	var ty := h * 0.5 + 10 - (9 if line != "" else 0)
	draw_string_outline(f, Vector2(left + gx, ty), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, big, 6, Color(0, 0, 0, 0.8 * a))
	draw_string(f, Vector2(left + gx, ty), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(tint.lightened(0.25), a))
	if line != "":
		draw_string(f, Vector2(0, h - 13), line, HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(0.93, 0.88, 0.78, 0.92 * a))
