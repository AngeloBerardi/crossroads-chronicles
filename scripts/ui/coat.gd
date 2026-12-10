class_name Coat
extends Control
## The company's arms drawn flat: a shield in its colour bearing the chosen charge.

var look := {}

static func of(p_look: Dictionary, size: float) -> Coat:
	var c := Coat.new()
	c.look = p_look
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _draw() -> void:
	var s := minf(size.x, size.y)
	var mid := size * 0.5
	var outline := PackedVector2Array([Vector2(-0.42, -0.46), Vector2(0.42, -0.46), Vector2(0.42, 0.04), Vector2(0.27, 0.32), Vector2(0.0, 0.48),
		Vector2(-0.27, 0.32), Vector2(-0.42, 0.04)])
	var pts := PackedVector2Array()
	for p in outline:
		pts.append(mid + p * s)
	draw_colored_polygon(pts, Aspetto.colour(look))
	# the charges are written with y up, inside a square a little smaller than the shield
	for poly: PackedVector2Array in Aspetto.emblem_shapes(int(look.get("emblem", 0))):
		var q := PackedVector2Array()
		for p in poly:
			q.append(mid + Vector2(p.x * 0.74, -p.y * 0.74 - 0.04) * s)
		draw_colored_polygon(q, Aspetto.accent(look))
	pts.append(pts[0])
	draw_polyline(pts, Color(0.78, 0.63, 0.36), maxf(1.5, s * 0.04), true)
