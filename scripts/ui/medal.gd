class_name Medal
extends Control
## A painted icon set in a round medallion: dark enamel disc, brass rim with a lit top edge,
## the icon on top. Optional ring of progress (xp, morale...) and a small number badge.

var kind := "star":
	set(v):
		kind = v
		queue_redraw()
var ring := UI.BRASS:
	set(v):
		ring = v
		queue_redraw()
var fill := Color(0.12, 0.112, 0.092):
	set(v):
		fill = v
		queue_redraw()
var progress := -1.0:            # 0..1 draws an arc around the rim, < 0 none
	set(v):
		progress = v
		queue_redraw()
var progress_col := Color(0.55, 0.85, 0.45)
var badge := "":
	set(v):
		badge = v
		queue_redraw()
var icon_col := UI.PARCH
var icon_scale := 0.62

var mono := true
var tex: Texture2D:               # a portrait in place of the icon
	set(v):
		tex = v
		queue_redraw()

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	draw_circle(c + Vector2(0, s * 0.04), r, Color(0, 0, 0, 0.35))
	draw_circle(c, r, Color(0.07, 0.06, 0.04))
	draw_circle(c, r - maxf(1.0, s * 0.02), ring.darkened(0.12))
	draw_circle(c, r - maxf(2.4, s * 0.07), Color(0.08, 0.075, 0.06))
	draw_circle(c, r - maxf(3.2, s * 0.095), fill)
	draw_arc(c, r - s * 0.15, 0.0, TAU, 40, Color(ring, 0.3), 1.0, true)
	draw_arc(c, r - s * 0.045, PI * 1.12, PI * 1.88, 24, ring.lightened(0.45), maxf(1.0, s * 0.025), true)
	if progress >= 0.0:
		draw_arc(c, r - s * 0.045, -PI * 0.5, -PI * 0.5 + TAU, 40, Color(0, 0, 0, 0.55), maxf(2.0, s * 0.07), true)
		if progress > 0.0:
			draw_arc(c, r - s * 0.045, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 40, progress_col, maxf(2.0, s * 0.07), true)
	if tex:
		var inner := r - maxf(3.2, s * 0.095)
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for k in 48:
			var d := Vector2(cos(TAU * k / 48.0), sin(TAU * k / 48.0))
			pts.append(c + d * inner)
			uvs.append(Vector2(0.5, 0.5) + d * 0.5)
		draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, tex)
		draw_arc(c, inner, 0.0, TAU, 48, Color(0, 0, 0, 0.5), 1.5, true)
		# the picture fills in a frame or two after it is asked for
		if not tex.changed.is_connected(queue_redraw):
			tex.changed.connect(queue_redraw)
	else:
		var isz := (s * icon_scale) * (1.22 if Icons.art(kind) else 1.0)
		Glyph.paint(self, kind, c - Vector2(isz, isz) * 0.5, isz, UI.BRASS if mono else icon_col, mono)
	if badge != "":
		var f := UI.BOLD if UI.BOLD else get_theme_default_font()
		var fs := int(maxf(12.0, s * 0.26))
		var tw := f.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bw := maxf(tw + 10.0, fs + 6.0)
		var at := Vector2(size.x - bw * 0.8, size.y - fs - 4.0)
		draw_style_box(Ornate.chip(UI.BRASS, 4), Rect2(at, Vector2(bw, fs + 6)))
		draw_string(f, at + Vector2((bw - tw) * 0.5, fs * 0.92 + 1), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.PARCH)
