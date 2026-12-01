class_name Glyph
extends Control
## Small drawn icons (no emoji, no image files). kind: sword spear pike bow horse knight crown flag
## pause play fast charge hold retreat loose fire cry captain gear map x coin men check back people tent

var kind := "sword":
	set(v):
		kind = v
		queue_redraw()
var col := UI.PARCH:
	set(v):
		col = v
		queue_redraw()

func _draw() -> void:
	var s := minf(size.x, size.y)
	paint(self, kind, (size - Vector2(s, s)) * 0.5, s, col)

static func paint(ci: CanvasItem, kind: String, o: Vector2, s: float, col: Color) -> void:
	var w := maxf(2.0, s * 0.09)
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"sword":
			ci.draw_line(P.call(0.2, 0.8), P.call(0.78, 0.22), col, w * 1.2)
			ci.draw_line(P.call(0.3, 0.55), P.call(0.45, 0.7), col, w)
			ci.draw_line(P.call(0.12, 0.88), P.call(0.24, 0.76), UI.BRASS, w * 1.4)
		"spear":
			ci.draw_line(P.call(0.15, 0.85), P.call(0.8, 0.2), col, w)
			_poly(ci, PackedVector2Array([P.call(0.88, 0.12), P.call(0.72, 0.2), P.call(0.8, 0.28)]), col)
			ci.draw_rect(Rect2(P.call(0.08, 0.5), Vector2(s * 0.3, s * 0.36)), UI.BRASS)
		"pike":
			ci.draw_line(P.call(0.1, 0.9), P.call(0.9, 0.1), col, w * 0.8)
			ci.draw_line(P.call(0.25, 0.9), P.call(0.95, 0.2), col, w * 0.8)
			ci.draw_line(P.call(0.05, 0.75), P.call(0.75, 0.05), col, w * 0.8)
		"bow":
			ci.draw_arc(P.call(0.35, 0.5), s * 0.4, -PI * 0.42, PI * 0.42, 12, col, w)
			ci.draw_line(P.call(0.47, 0.13), P.call(0.47, 0.87), col, maxf(1.0, w * 0.4))
			ci.draw_line(P.call(0.3, 0.5), P.call(0.95, 0.5), UI.BRASS, w * 0.7)
		"horse", "knight":
			var pts := PackedVector2Array([P.call(0.2, 0.9), P.call(0.25, 0.55), P.call(0.42, 0.3), P.call(0.55, 0.12), P.call(0.62, 0.25), P.call(0.85, 0.42), P.call(0.8, 0.52), P.call(0.6, 0.46), P.call(0.62, 0.9)])
			_poly(ci, pts, col)
			if kind == "knight":
				ci.draw_line(P.call(0.05, 0.6), P.call(0.95, 0.05), UI.BRASS, w)
		"crown", "captain":
			_poly(ci, PackedVector2Array([P.call(0.12, 0.75), P.call(0.12, 0.3), P.call(0.32, 0.5), P.call(0.5, 0.2), P.call(0.68, 0.5), P.call(0.88, 0.3), P.call(0.88, 0.75)]), UI.BRASS if kind == "crown" else col)
			ci.draw_rect(Rect2(P.call(0.12, 0.78), Vector2(s * 0.76, s * 0.1)), UI.BRASS)
		"flag":
			ci.draw_line(P.call(0.22, 0.1), P.call(0.22, 0.92), col, w)
			_poly(ci, PackedVector2Array([P.call(0.25, 0.12), P.call(0.85, 0.25), P.call(0.25, 0.48)]), UI.BRASS)
		"pause":
			ci.draw_rect(Rect2(P.call(0.22, 0.18), Vector2(s * 0.18, s * 0.64)), col)
			ci.draw_rect(Rect2(P.call(0.6, 0.18), Vector2(s * 0.18, s * 0.64)), col)
		"play":
			_poly(ci, PackedVector2Array([P.call(0.25, 0.15), P.call(0.85, 0.5), P.call(0.25, 0.85)]), col)
		"fast":
			_poly(ci, PackedVector2Array([P.call(0.1, 0.2), P.call(0.5, 0.5), P.call(0.1, 0.8)]), col)
			_poly(ci, PackedVector2Array([P.call(0.5, 0.2), P.call(0.9, 0.5), P.call(0.5, 0.8)]), col)
		"charge":
			_poly(ci, PackedVector2Array([P.call(0.1, 0.35), P.call(0.55, 0.35), P.call(0.55, 0.15), P.call(0.92, 0.5), P.call(0.55, 0.85), P.call(0.55, 0.65), P.call(0.1, 0.65)]), col)
		"hold":
			_poly(ci, PackedVector2Array([P.call(0.5, 0.08), P.call(0.88, 0.22), P.call(0.82, 0.62), P.call(0.5, 0.92), P.call(0.18, 0.62), P.call(0.12, 0.22)]), col)
			ci.draw_line(P.call(0.5, 0.2), P.call(0.5, 0.8), UI.WOOD, w)
		"retreat":
			_poly(ci, PackedVector2Array([P.call(0.9, 0.35), P.call(0.45, 0.35), P.call(0.45, 0.15), P.call(0.08, 0.5), P.call(0.45, 0.85), P.call(0.45, 0.65), P.call(0.9, 0.65)]), col)
		"loose":
			for yy in [0.25, 0.75]:
				for xx in [0.2, 0.5, 0.8]:
					ci.draw_circle(P.call(xx, yy), s * 0.08, col)
		"tight":
			for yy in [0.35, 0.65]:
				for xx in [0.3, 0.5, 0.7]:
					ci.draw_circle(P.call(xx, yy), s * 0.08, col)
		"fire":
			for k in 3:
				var y := 0.25 + k * 0.25
				ci.draw_line(P.call(0.12, y + 0.1), P.call(0.85, y - 0.1), col, w * 0.7)
				_poly(ci, PackedVector2Array([P.call(0.9, y - 0.12), P.call(0.76, y - 0.12), P.call(0.84, y - 0.02)]), col)
		"run":
			_poly(ci, PackedVector2Array([P.call(0.15, 0.2), P.call(0.5, 0.5), P.call(0.15, 0.8)]), col)
			_poly(ci, PackedVector2Array([P.call(0.45, 0.2), P.call(0.8, 0.5), P.call(0.45, 0.8)]), col)
			ci.draw_rect(Rect2(P.call(0.82, 0.2), Vector2(s * 0.08, s * 0.6)), col)
		"cry":
			_poly(ci, PackedVector2Array([P.call(0.1, 0.4), P.call(0.35, 0.4), P.call(0.7, 0.15), P.call(0.7, 0.85), P.call(0.35, 0.6), P.call(0.1, 0.6)]), col)
			ci.draw_arc(P.call(0.7, 0.5), s * 0.2, -0.8, 0.8, 8, UI.BRASS, w * 0.6)
		"gear":
			ci.draw_circle(P.call(0.5, 0.5), s * 0.3, col)
			for k in 8:
				var a := k * TAU / 8.0
				ci.draw_line(P.call(0.5, 0.5), P.call(0.5, 0.5) + Vector2(cos(a), sin(a)) * s * 0.44, col, w * 1.5)
			ci.draw_circle(P.call(0.5, 0.5), s * 0.12, UI.WOOD)
		"map":
			_poly(ci, PackedVector2Array([P.call(0.1, 0.2), P.call(0.38, 0.1), P.call(0.62, 0.2), P.call(0.9, 0.1), P.call(0.9, 0.8), P.call(0.62, 0.9), P.call(0.38, 0.8), P.call(0.1, 0.9)]), col)
			ci.draw_line(P.call(0.38, 0.1), P.call(0.38, 0.8), UI.WOOD, w * 0.5)
			ci.draw_line(P.call(0.62, 0.2), P.call(0.62, 0.9), UI.WOOD, w * 0.5)
		"x", "back":
			ci.draw_line(P.call(0.2, 0.2), P.call(0.8, 0.8), col, w * 1.3)
			ci.draw_line(P.call(0.8, 0.2), P.call(0.2, 0.8), col, w * 1.3)
		"coin":
			ci.draw_circle(P.call(0.5, 0.5), s * 0.4, UI.BRASS)
			ci.draw_circle(P.call(0.5, 0.5), s * 0.28, UI.BRASS_D)
		"men", "people":
			for xx in [0.28, 0.72]:
				ci.draw_circle(P.call(xx, 0.3), s * 0.12, col)
				ci.draw_rect(Rect2(P.call(xx - 0.14, 0.45), Vector2(s * 0.28, s * 0.42)), col)
		"check":
			ci.draw_polyline(PackedVector2Array([P.call(0.15, 0.55), P.call(0.4, 0.8), P.call(0.88, 0.22)]), col, w * 1.4)
		"tent":
			_poly(ci, PackedVector2Array([P.call(0.5, 0.12), P.call(0.92, 0.85), P.call(0.08, 0.85)]), col)
			_poly(ci, PackedVector2Array([P.call(0.5, 0.45), P.call(0.62, 0.85), P.call(0.38, 0.85)]), UI.WOOD)
		"food":
			_poly(ci, PackedVector2Array([P.call(0.1, 0.7), P.call(0.15, 0.45), P.call(0.35, 0.3), P.call(0.65, 0.3), P.call(0.85, 0.45), P.call(0.9, 0.7)]), UI.BRASS)
			for xx in [0.35, 0.5, 0.65]:
				ci.draw_line(P.call(xx - 0.05, 0.38), P.call(xx + 0.05, 0.55), UI.BRASS_D, w * 0.6)
		"save":
			ci.draw_rect(Rect2(P.call(0.15, 0.15), Vector2(s * 0.7, s * 0.7)), col)
			ci.draw_rect(Rect2(P.call(0.3, 0.15), Vector2(s * 0.4, s * 0.25)), UI.WOOD)
		_:
			ci.draw_circle(P.call(0.5, 0.5), s * 0.3, col)

static func _poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if Geometry2D.triangulate_polygon(pts).size() >= 3:
		ci.draw_colored_polygon(pts, col)
	else:
		ci.draw_polyline(pts, col, 2.0)

static func for_unit(t: String) -> String:
	match t:
		"swords", "bandits": return "sword"
		"spears", "militia": return "spear"
		"pikes", "halberds": return "pike"
		"archers", "xbows", "brigands": return "bow"
		"lightcav": return "horse"
		"knights", "guard": return "knight"
		"captain": return "captain"
	return "sword"
