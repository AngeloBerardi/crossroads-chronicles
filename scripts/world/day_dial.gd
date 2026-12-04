class_name DayDial
extends Control
## The day at the top of the map: a half dial where the sun climbs and sets and the moon follows
## at night, the sky behind it changing colour with the hour; the day number engraved under it,
## the season and the weather as two small medallions on the sides.

var c: Campaign
var paused := false
var _t := 0.0

func _process(delta: float) -> void:
	_t += delta

func _draw() -> void:
	if c == null:
		return
	var w := size.x
	var hgt := size.y
	var cen := Vector2(w * 0.5, hgt - 6.0)
	var R := minf(w * 0.26, hgt - 24.0)
	var hour := fmod(c.hours, 24.0)
	var day_k := clampf((hour - 5.0) / 15.0, 0.0, 1.0)            # 5:00 .. 20:00
	var night := hour < 5.0 or hour > 20.0
	# the sky in the bowl
	var sky_day := Color(0.42, 0.62, 0.82)
	var sky_dusk := Color(0.86, 0.5, 0.3)
	var sky_night := Color(0.08, 0.1, 0.22)
	var dusk := 1.0 - minf(absf(hour - 6.0), absf(hour - 19.5)) / 2.0
	var sky := sky_night if night else sky_day.lerp(sky_dusk, clampf(dusk, 0.0, 1.0))
	# the clockwork behind: two small gears and a toothed brass ring, turning with the hours
	var rot := c.hours * 0.08
	_gear(cen + Vector2(-R - 30.0, -26.0), 13.0, 18.0, 10, -rot * 1.8)
	_gear(cen + Vector2(R + 30.0, -26.0), 13.0, 18.0, 10, rot * 1.8)
	_gear(cen, R + 8.0, R + 15.0, 36, rot, true)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.append(cen)
	cols.append(sky.darkened(0.25))
	for k in 33:
		var a := PI + PI * k / 32.0
		pts.append(cen + Vector2(cos(a), sin(a)) * R)
		cols.append(sky.lightened(0.12))
	draw_polygon(pts, cols)
	if night:
		for k in 9:
			var a := PI + PI * fmod(k * 0.377 + 0.1, 1.0)
			var rr := R * (0.35 + fmod(k * 0.53, 0.55))
			var tw := 0.5 + 0.5 * sin(_t * 2.0 + k)
			draw_circle(cen + Vector2(cos(a), sin(a)) * rr, 1.2 + tw * 0.6, Color(1, 1, 0.9, 0.5 + tw * 0.4))
	# hills on the horizon
	var hills := PackedVector2Array([cen + Vector2(-R, 0)])
	for k in 13:
		var x := -R + 2.0 * R * k / 12.0
		var y := -6.0 - 5.0 * absf(sin(k * 1.7)) - 4.0 * sin(k * 0.9 + 1.0)
		hills.append(cen + Vector2(x, y))
	hills.append(cen + Vector2(R, 0))
	draw_colored_polygon(hills, Color(0.2, 0.3, 0.16) if not night else Color(0.07, 0.1, 0.08))
	# rim
	draw_arc(cen, R, PI, TAU, 40, Color(0.05, 0.04, 0.03), 7.0, true)
	draw_arc(cen, R, PI, TAU, 40, UI.BRASS, 3.5, true)
	draw_arc(cen, R - 2.0, PI * 1.15, PI * 1.6, 20, UI.BRASS.lightened(0.5), 1.4, true)
	for k in 7:
		var a := PI + PI * k / 6.0
		draw_line(cen + Vector2(cos(a), sin(a)) * (R + 2.0), cen + Vector2(cos(a), sin(a)) * (R + 7.0), UI.BRASS, 2.0, true)
	draw_line(cen + Vector2(-R - 6, 0), cen + Vector2(R + 6, 0), UI.BRASS, 3.0, true)
	# the sun or the moon on its way
	var k2: float
	if night:
		var nh := hour - 20.0 if hour > 20.0 else hour + 4.0
		k2 = clampf(nh / 9.0, 0.0, 1.0)
	else:
		k2 = day_k
	var a2 := PI + PI * k2
	var body := cen + Vector2(cos(a2), sin(a2)) * (R - 13.0)
	var bs := 26.0
	if not night:
		draw_circle(body, 15.0 + sin(_t * 2.0) * 1.5, Color(1, 0.85, 0.4, 0.25))
	Glyph.paint(self, "moon" if night else "sun", body - Vector2(bs, bs) * 0.5, bs, UI.PARCH)
	# the day under the dial, season and weather at the sides
	var f := UI.TITLE if UI.TITLE else get_theme_default_font()
	var txt := L.t("Giorno %d") % c.day()
	var fs := 17
	var tw2 := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(cen.x - tw2 * 0.5, cen.y - 2.0)
	var plate := Rect2(at - Vector2(12, fs + 2), Vector2(tw2 + 24, fs + 10))
	draw_style_box(UI.round_box(Color(0.15, 0.11, 0.08, 0.95), Color(0.05, 0.04, 0.03, 0.95), UI.BRASS, 12, 1), plate)
	draw_string(f, at + Vector2(0, -3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.PARCH)
	var season := Cronache.season(c)
	var sz := 34.0
	_mini_medal(cen + Vector2(-R - 30.0, -sz * 0.75), sz, Hud.SEASON_ICON.get(season, "sun"))
	_mini_medal(cen + Vector2(R + 30.0, -sz * 0.75), sz, Hud.WEATHER_ICON.get(c.weather, "sun"))
	if paused:
		var pf := 0.6 + 0.4 * sin(_t * 4.0)
		draw_string(f, cen + Vector2(-R + 6, -R * 0.45), L.t("PAUSA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 0.95, 0.8, pf))

func _mini_medal(at: Vector2, s: float, glyph: String) -> void:
	draw_circle(at + Vector2(0, 2), s * 0.5, Color(0, 0, 0, 0.35))
	draw_circle(at, s * 0.5, UI.BRASS.darkened(0.4))
	draw_circle(at, s * 0.5 - 2.0, Color(0.13, 0.1, 0.08))
	var i := s * 0.72
	Glyph.paint(self, glyph, at - Vector2(i, i) * 0.5, i, UI.PARCH)

func _caption(at: Vector2, text: String, f: Font) -> void:
	var fs := 12
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(f, at - Vector2(tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
	draw_string(f, at - Vector2(tw * 0.5, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.MUTED)

## a brass gear (half of it when it sits behind the dial)
func _gear(at: Vector2, r_in: float, r_out: float, teeth: int, rot: float, half := false) -> void:
	var pts := PackedVector2Array()
	var n := teeth * 4
	var a0 := PI if half else 0.0
	var span := PI if half else TAU
	if half:
		pts.append(at)
	for k in n + (1 if half else 0):
		var t := float(k) / float(n)
		var a := a0 + span * t
		var tooth := (k % 4) < 2
		var rr := r_out if tooth else r_in
		pts.append(at + Vector2(cos(a + rot * (0.0 if half else 1.0)), sin(a + rot * (0.0 if half else 1.0))) * rr)
	draw_colored_polygon(pts, Color(0.12, 0.08, 0.04))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(at + (p - at) * 0.93)
	draw_colored_polygon(inner, UI.BRASS_D.lightened(0.1))
	if not half:
		draw_circle(at, r_in * 0.75, UI.BRASS_D.darkened(0.2))
		draw_circle(at, r_in * 0.3, Color(0.12, 0.08, 0.04))
		for k in 4:
			var a := rot + k * PI * 0.5
			draw_line(at + Vector2(cos(a), sin(a)) * r_in * 0.3, at + Vector2(cos(a), sin(a)) * r_in * 0.75, Color(0.12, 0.08, 0.04), 2.0, true)
	draw_arc(at, r_out - 1.0, PI * 1.15 if not half else PI * 1.1, PI * 1.6 if not half else PI * 1.9, 20, UI.BRASS.lightened(0.4), 1.4, true)
