class_name MiniMap
extends Control
## The round minimap in the corner: the shaded land and the realms around the company, north up,
## inside a brass compass ring. Towns as faction gems, armies as dots (red if hostile), the road
## you are following, the company as a pulsing arrow, and the wedge the camera is looking at.
## Tap it to open the atlas.

const SPAN := 300.0          # map units across the disc
var ws: Node
var c: Campaign
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED       # east meets west
	tooltip_text = L.t("Atlante")
	gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.play("click")
			ws.open_atlas())

func _process(delta: float) -> void:
	_t += delta

func _draw() -> void:
	if c == null:
		return
	var s := minf(size.x, size.y)
	var cen := size * 0.5
	var R := s * 0.5 - 10.0
	var m := c.me()
	var at := Vector2(m["x"], m["y"])
	var k := (2.0 * R) / SPAN                         # pixels per map unit
	var to_px := func(p: Vector2) -> Vector2: return cen + Vector2(Mappa.dx(at.x, p.x), p.y - at.y) * k
	# shadow and frame
	draw_circle(cen + Vector2(0, 4), R + 10.0, Color(0, 0, 0, 0.4))
	draw_circle(cen, R + 10.0, UI.BRASS.darkened(0.5))
	draw_circle(cen, R + 8.0, UI.BRASS.darkened(0.1))
	draw_circle(cen, R + 3.0, Color(0.08, 0.06, 0.05))
	# the land as a textured disc (UVs carry the map)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var land_uv := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var off := Vector2(cos(a), sin(a)) * R
		pts.append(cen + off)
		uvs.append((at + off / k) / Vector2(Mappa.W, Mappa.H))
		land_uv.append((at + off / k + Atlas.TEX_OFF) / Atlas.TEX_SIZE)
	if Atlas.land_ready(c):
		draw_colored_polygon(pts, Color.WHITE, land_uv, Atlas.land_texture(c))
		draw_colored_polygon(pts, Color(1, 1, 1, 0.9), uvs, Atlas.realm_texture(c))
		draw_colored_polygon(pts, Color.WHITE, uvs, Atlas.fog_texture(c))
	else:
		draw_colored_polygon(pts, Color(0.3, 0.42, 0.48))
	# roads close by
	var rr2 := (R / k) * (R / k)
	for rd in c.roads:
		var path: PackedVector2Array = rd["pts"]
		if path.is_empty() or absf(path[0].x - at.x) > SPAN * 3.0 or (path[0].distance_squared_to(at) > rr2 * 9.0 and path[path.size() - 1].distance_squared_to(at) > rr2 * 9.0):
			continue
		var prev := Vector2.INF
		for p in path:
			if prev != Vector2.INF and p.distance_squared_to(at) < rr2 and prev.distance_squared_to(at) < rr2:
				draw_line(to_px.call(prev), to_px.call(p), Color(0.55, 0.42, 0.26, 0.85), 1.4, true)
			prev = p
	# the route ahead
	var route := PackedVector2Array([cen])
	for wpt in m.get("way", []):
		var q := Vector2(float(wpt[0]), float(wpt[1]))
		route.append(_clamp_disc(to_px.call(q), cen, R))
	var tgt := Vector2(m["tx"], m["ty"])
	if not c.voyage.is_empty():
		var d := float(c.voyage["done"])
		var all := float(c.voyage["len"])
		var prev := at
		var px := cen
		while d < all and (px - cen).length() < R:
			d = minf(all, d + 16.0)
			var q: Vector2 = Mare.along(c.voyage, d)[0]
			px += Vector2(Mappa.dx(prev.x, q.x), q.y - prev.y) * k
			prev = q
			route.append(_clamp_disc(px, cen, R))
		if route.size() >= 2:
			draw_polyline(route, Color(0, 0, 0, 0.5), 4.0, true)
			draw_polyline(route, UI.BRASS.lightened(0.3), 2.0, true)
	elif at.distance_to(tgt) > 0.6:
		route.append(_clamp_disc(to_px.call(tgt), cen, R))
		if route.size() >= 2:
			draw_polyline(route, Color(0, 0, 0, 0.5), 4.0, true)
			draw_polyline(route, UI.BRASS.lightened(0.3), 2.0, true)
		var tp: Vector2 = route[route.size() - 1]
		draw_circle(tp, 4.0 + sin(_t * 5.0) * 1.2, UI.BRASS)
	# the camera's view
	var yaw: float = ws.yaw
	var fwd := -Vector2(sin(yaw), cos(yaw))
	var pv := Vector2(Mappa.wrap_x(ws.pivot.x), ws.pivot.z)
	var vp: Vector2 = to_px.call(pv)
	var reach := clampf(float(ws.dist) * 1.4 * k, 18.0, R * 0.9)
	var wedge := PackedVector2Array([vp, vp + fwd.rotated(-0.55) * reach, vp + fwd.rotated(0.55) * reach])
	if (vp - cen).length() < R:
		draw_colored_polygon(wedge, Color(1, 0.95, 0.8, 0.13))
	# towns
	for t in c.towns:
		var p: Vector2 = to_px.call(Vector2(t["x"], t["y"]))
		if (p - cen).length() > R - 4.0:
			continue
		var castle: bool = t.get("kind", "town") == "castle"
		var col := UI.BRASS if t["f"] == "player" else DB.faction_color(t["f"])
		var r := 3.5 if castle else 5.5
		var dia := PackedVector2Array([p + Vector2(0, -r - 1), p + Vector2(r + 1, 0), p + Vector2(0, r + 1), p + Vector2(-r - 1, 0)])
		draw_colored_polygon(dia, Color(0.05, 0.04, 0.03))
		var dia2 := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
		draw_colored_polygon(dia2, col.lightened(0.15))
	# armies
	for p in c.parties:
		if p["kind"] == "player":
			continue
		var q: Vector2 = to_px.call(Vector2(p["x"], p["y"]))
		if (q - cen).length() > R - 3.0:
			continue
		var hostile: bool = c.at_war("player", p["f"]) or p["f"] == "bandits"
		var col := UI.RED.lightened(0.2) if hostile else (Color(0.9, 0.85, 0.6) if p["kind"] == "caravan" else DB.faction_color(p["f"]).lightened(0.3))
		var rr := 3.0 if p["kind"] in ["caravan", "villager"] else 3.8
		if hostile:
			draw_circle(q, rr + 2.0 + sin(_t * 4.0) * 0.8, Color(UI.RED, 0.35))
		draw_circle(q, rr + 1.0, Color(0, 0, 0, 0.7))
		draw_circle(q, rr, col)
	# the company: a brass arrow with a pulse
	var dir := Vector2(m["tx"] - m["x"], m["ty"] - m["y"])
	var ang := dir.angle() + PI * 0.5 if dir.length() > 0.3 else 0.0
	var pr := 9.0 + fmod(_t, 1.6) / 1.6 * 10.0
	draw_arc(cen, pr, 0, TAU, 24, Color(UI.BRASS, 1.0 - fmod(_t, 1.6) / 1.6), 2.0, true)
	var arrow := PackedVector2Array([Vector2(0, -9), Vector2(7, 7), Vector2(0, 3), Vector2(-7, 7)])
	var ap := PackedVector2Array()
	for v in arrow:
		ap.append(cen + v.rotated(ang))
	var ap2 := PackedVector2Array()
	for v in arrow:
		ap2.append(cen + (v * 1.3).rotated(ang))
	draw_colored_polygon(ap2, Color(0.05, 0.04, 0.03))
	draw_colored_polygon(ap, UI.BRASS.lightened(0.25))
	# the compass ring
	draw_arc(cen, R + 1.0, 0, TAU, 64, Color(0.05, 0.04, 0.03), 3.0, true)
	draw_arc(cen, R + 6.0, PI * 1.1, PI * 1.6, 24, UI.BRASS.lightened(0.5), 1.5, true)
	for i in 16:
		var a := TAU * i / 16.0
		var l := 6.0 if i % 4 == 0 else 3.0
		draw_line(cen + Vector2(cos(a), sin(a)) * (R + 3.0), cen + Vector2(cos(a), sin(a)) * (R + 3.0 + l), Color(0.1, 0.07, 0.04), 1.6, true)
	var f := UI.TITLE if UI.TITLE else get_theme_default_font()
	var np := cen + Vector2(0, -R - 4.0)
	draw_circle(np, 11.0, Color(0.06, 0.05, 0.04))
	draw_arc(np, 11.0, 0, TAU, 20, UI.BRASS, 2.0, true)
	draw_string(f, np + Vector2(-5.5, 6.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UI.RED.lightened(0.35))

func _clamp_disc(p: Vector2, cen: Vector2, R: float) -> Vector2:
	var d := p - cen
	if d.length() > R - 2.0:
		return cen + d.normalized() * (R - 2.0)
	return p
