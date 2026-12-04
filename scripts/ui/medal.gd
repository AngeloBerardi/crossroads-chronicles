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
var fill := Color(0.12, 0.1, 0.08):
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

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var r := s * 0.5
	draw_circle(c + Vector2(0, s * 0.05), r, Color(0, 0, 0, 0.4))
	draw_circle(c, r, Color(0.08, 0.05, 0.02))
	draw_circle(c, r - maxf(1.2, s * 0.025), ring.darkened(0.35))
	draw_circle(c - Vector2(0, s * 0.02), r - s * 0.05, ring)
	# the lit top edge and the shaded bottom of the brass rim
	draw_arc(c, r - s * 0.065, PI * 1.08, PI * 1.92, 24, ring.lightened(0.55), maxf(1.2, s * 0.035), true)
	draw_arc(c, r - s * 0.065, PI * 0.15, PI * 0.85, 24, ring.darkened(0.45), maxf(1.2, s * 0.03), true)
	draw_circle(c, r - s * 0.11, Color(0.06, 0.04, 0.02))
	draw_circle(c, r - s * 0.125, fill.darkened(0.25))
	draw_circle(c - Vector2(0, s * 0.03), r - s * 0.15, fill)
	draw_arc(c, r - s * 0.2, PI * 1.15, PI * 1.6, 16, Color(1, 1, 1, 0.08), maxf(1.0, s * 0.05), true)
	if progress >= 0.0:
		draw_arc(c, r - s * 0.04, -PI * 0.5, -PI * 0.5 + TAU, 40, Color(0, 0, 0, 0.55), maxf(2.0, s * 0.07), true)
		if progress > 0.0:
			draw_arc(c, r - s * 0.04, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 40, progress_col, maxf(2.0, s * 0.07), true)
	var isz := s * icon_scale
	Glyph.paint(self, kind, c - Vector2(isz, isz) * 0.5, isz, icon_col)
	if badge != "":
		var f := UI.BOLD if UI.BOLD else get_theme_default_font()
		var fs := int(maxf(12.0, s * 0.26))
		var tw := f.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var bw := maxf(tw + 10.0, fs + 6.0)
		var at := Vector2(size.x - bw * 0.8, size.y - fs - 4.0)
		draw_style_box(UI.round_box(Color(0.25, 0.2, 0.14), Color(0.1, 0.08, 0.06), UI.BRASS, int((fs + 6) * 0.5), 2), Rect2(at, Vector2(bw, fs + 6)))
		draw_string(f, at + Vector2((bw - tw) * 0.5, fs * 0.92 + 1), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.PARCH)
