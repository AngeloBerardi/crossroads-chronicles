class_name Ornate
extends RefCounted
## The frames of the menus: charcoal fields inside thin brass rules, with notched corners; brass
## and rust plates for the buttons that matter, parchment for the notices. Every frame is a small
## vector drawing (rendered once, with a little grain) used as a nine-slice box, so the corner
## ornaments stay whole at any size.

const LINE := "#a8905e"     # brass rule
const LINE_D := "#5d5138"   # faint rule
const LINE_H := "#e6cb8d"   # lit rule

static var _cache := {}

static func _grad(id: String, a: String, b: String) -> String:
	return '<linearGradient id="%s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [id, a, b]

static func _svg(w: float, h: float, defs: String, body: String) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d"><defs>' % [int(w), int(h)] + defs + "</defs>" + body + "</svg>"

## a rectangle whose corners are cut by a quarter circle bitten inwards
static func _notched(x0: float, y0: float, x1: float, y1: float, r: float) -> String:
	return "M%f %f H%f A%f %f 0 0 0 %f %f V%f A%f %f 0 0 0 %f %f H%f A%f %f 0 0 0 %f %f V%f A%f %f 0 0 0 %f %f Z" % [
		x0 + r, y0, x1 - r, r, r, x1, y0 + r, y1 - r, r, r, x1 - r, y1, x0 + r, r, r, x0, y1 - r, y0 + r, r, r, x0 + r, y0]

static func _path(d: String, fill: String, stroke: String, w: float, extra := "") -> String:
	return '<path d="%s" fill="%s" stroke="%s" stroke-width="%f" %s/>' % [d, fill, stroke, w, extra]

## the little square that sits in each corner of the big frames
static func _studs(w: float, h: float, s: float, line: String) -> String:
	var out := ""
	for p in [Vector2(0.8, 0.8), Vector2(w - s - 0.8, 0.8), Vector2(0.8, h - s - 0.8), Vector2(w - s - 0.8, h - s - 0.8)]:
		out += '<rect x="%f" y="%f" width="%f" height="%f" fill="#1b1a15" stroke="%s" stroke-width="1.1"/>' % [p.x, p.y, s, s, line]
		out += '<rect x="%f" y="%f" width="%f" height="%f" fill="%s"/>' % [p.x + s * 0.38, p.y + s * 0.38, s * 0.24, s * 0.24, line]
	return out

## render a drawing, add grain, make a texture
static func _tex(key: String, svg: String, scale := 1.0, grain := 0.0, seed := 7) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var img := Image.new()
	if img.load_svg_from_string(svg, scale) != OK:
		return null
	img.convert(Image.FORMAT_RGBA8)
	if grain > 0.0:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var w := img.get_width()
		var h := img.get_height()
		for y in h:
			for x in w:
				var c := img.get_pixel(x, y)
				if c.a < 0.9:
					continue
				var n := rng.randf() - 0.5
				var k := 1.0 + n * grain
				img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k, c.a))
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

static func _box(tx: Texture2D, mx: float, my: float, pad: Vector4) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tx
	s.texture_margin_left = mx; s.texture_margin_right = mx
	s.texture_margin_top = my; s.texture_margin_bottom = my
	s.content_margin_left = pad.x; s.content_margin_top = pad.y
	s.content_margin_right = pad.z; s.content_margin_bottom = pad.w
	return s

# ---------------------------------------------------------------- panels
## the big panel (side menus, books, dialogs): double rule, studs in the corners
static func panel(pad := 22.0) -> StyleBoxTexture:
	var body := _path(_notched(3, 3, 93, 93, 11), "url(#f)", LINE, 1.6) \
		+ _path(_notched(7.5, 7.5, 88.5, 88.5, 9), "none", LINE_D, 1.0) + _studs(96, 96, 7.5, LINE)
	var tx := _tex("panel", _svg(96, 96, _grad("f", "#24231d", "#191813"), body), 1.0, 0.07)
	return _box(tx, 24.0, 24.0, Vector4(pad, pad, pad, pad))

## a quieter frame for the columns inside a page
static func inset(pad := 14.0) -> StyleBoxTexture:
	var body := _path(_notched(2, 2, 62, 62, 7), "url(#f)", LINE_D, 1.2) \
		+ _path(_notched(5, 5, 59, 59, 6), "none", "#3a3426", 0.8)
	var tx := _tex("inset", _svg(64, 64, _grad("f", "#201f19", "#1b1a15"), body), 1.0, 0.06, 3)
	return _box(tx, 16.0, 16.0, Vector4(pad, pad, pad, pad))

## a side column that runs the whole height of the screen (title, settlements)
static func side(pad := 24.0) -> StyleBoxTexture:
	var body := '<rect x="0" y="0" width="96" height="96" fill="url(#f)"/>' \
		+ _path(_notched(5, 5, 91, 91, 11), "none", LINE, 1.4) \
		+ _path(_notched(9.5, 9.5, 86.5, 86.5, 9), "none", LINE_D, 0.9) + _studs(96, 96, 7.5, LINE)
	var tx := _tex("side", _svg(96, 96, _grad("f", "#201f19", "#171611"), body), 1.0, 0.07, 19)
	return _box(tx, 26.0, 26.0, Vector4(pad, pad, pad, pad))

## a bar across the top of a screen
static func bar(pad := 8.0) -> StyleBoxTexture:
	var body := '<rect x="0" y="0" width="64" height="64" fill="url(#f)"/>' \
		+ '<path d="M0 59.5 H64" stroke="' + LINE + '" stroke-width="1.6"/><path d="M0 63 H64" stroke="' + LINE_D + '" stroke-width="1"/>'
	var tx := _tex("bar", _svg(64, 64, _grad("f", "#26241e", "#1a1914"), body), 1.0, 0.06, 23)
	return _box(tx, 10.0, 10.0, Vector4(pad + 4.0, pad, pad + 4.0, pad))

# ---------------------------------------------------------------- cards and buttons
const STATES := {
	"normal": ["#2a2821", "#201e19", LINE_D, 1.2],
	"hover": ["#353126", "#26231c", LINE, 1.4],
	"pressed": ["#5a4624", "#2f2615", LINE_H, 1.6],
	"disabled": ["#1f1e19", "#1a1915", "#3b362a", 1.0],
	"active": ["#4a3b20", "#272014", LINE_H, 1.8],
}

static func _plate_svg(state: String, ticks: bool) -> String:
	var st: Array = STATES.get(state, STATES["normal"])
	var body := ""
	if state == "active":
		for k in [[3.0, 0.5], [5.0, 0.22]]:
			body += _path(_notched(3.5, 3.5, 60.5, 60.5, 6), "none", "#ffd98a", k[0] + 1.0, 'opacity="%f"' % k[1])
	body += _path(_notched(3.5, 3.5, 60.5, 60.5, 6), "url(#f)", st[2], st[3])
	body += '<path d="M10 5 H54" stroke="#fff4d8" stroke-width="1" opacity=".07"/>'
	if ticks:
		var c: String = st[2]
		body += '<path d="M7 15 V11 C9.5 11 11 9.5 11 7 H15 M57 15 V11 C54.5 11 53 9.5 53 7 H49 M7 49 V53 C9.5 53 11 54.5 11 57 H15 M57 49 V53 C54.5 53 53 54.5 53 57 H49" fill="none" stroke="%s" stroke-width="1"/>' % c
	return _svg(64, 64, _grad("f", st[0], st[1]), body)

## a card with brass ticks in the corners (list rows, unit cards, menu entries)
static func card(state := "normal", pad := 10.0) -> StyleBoxTexture:
	var tx := _tex("card_" + state, _plate_svg(state, true), 1.0, 0.05, 5)
	return _box(tx, 18.0, 18.0, Vector4(pad, pad, pad, pad))

## the everyday button: flat, a thin rule
static func button(state := "normal", pad := 14.0) -> StyleBoxTexture:
	var tx := _tex("btn_" + state, _plate_svg(state, false), 1.0, 0.05, 9)
	return _box(tx, 12.0, 12.0, Vector4(pad, pad * 0.5, pad, pad * 0.5))

static func _metal_svg(a: String, b: String, line: String, inner: String) -> String:
	var body := _path(_notched(2.5, 2.5, 93.5, 61.5, 7), "url(#f)", line, 1.8) \
		+ _path(_notched(7, 7, 89, 57, 5), "none", inner, 1.0) \
		+ _studs(96, 64, 6.5, line) \
		+ '<path d="M12 8.5 H84" stroke="#fff" stroke-width="1" opacity=".16"/>'
	return _svg(96, 64, _grad("f", a, b), body)

## the one bright button of a screen
static func brass(state := "normal", pad := 18.0) -> StyleBoxTexture:
	var c: Array = {"normal": ["#d5b573", "#8d6c37", "#f6e2ac", "#6d5128"], "hover": ["#e4c684", "#9e7b42", "#fff0c4", "#775a2e"],
		"pressed": ["#8d6c37", "#72552a", "#e6cb8d", "#4f3a1c"], "disabled": ["#4a4333", "#37322a", "#6b6048", "#2c281f"]}[state]
	var tx := _tex("brass_" + state, _metal_svg(c[0], c[1], c[2], c[3]), 1.0, 0.07, 31)
	return _box(tx, 18.0, 18.0, Vector4(pad, 6, pad, 6))

## the way out of a place: dark red leather
static func rust(state := "normal", pad := 18.0) -> StyleBoxTexture:
	var c: Array = {"normal": ["#6b3d28", "#44241a", "#b58f60", "#7a5238"], "hover": ["#7c4930", "#532c1f", "#e0bb84", "#8d6042"],
		"pressed": ["#3f2218", "#331a12", "#e6cb8d", "#654130"], "disabled": ["#2e2420", "#241d1a", "#5d5138", "#3a2e28"]}[state]
	var tx := _tex("rust_" + state, _metal_svg(c[0], c[1], c[2], c[3]), 1.0, 0.09, 37)
	return _box(tx, 18.0, 18.0, Vector4(pad, 6, pad, 6))

## a tab: framed when it rests, warm and underlined when it is the page you are on
static func tab(active := false, hover := false, pad := 10.0) -> StyleBoxTexture:
	var key := "tab_%s%s" % [active, hover]
	var body := ""
	if active:
		body = '<rect x="1" y="1" width="62" height="46" fill="url(#f)" stroke="' + LINE + '" stroke-width="1.2"/>' \
			+ '<path d="M1 46 H63" stroke="' + LINE_H + '" stroke-width="3"/>' \
			+ '<path d="M5 12 V5 H12 M52 5 H59 V12" fill="none" stroke="' + LINE_H + '" stroke-width="1"/>'
	else:
		body = '<rect x="1" y="1" width="62" height="46" fill="url(#f)" stroke="%s" stroke-width="1"/>' % (LINE if hover else "#453d2b") \
			+ '<path d="M4 10 V4 H10 M54 4 H60 V10 M4 38 V44 H10 M54 44 H60 V38" fill="none" stroke="%s" stroke-width="0.9"/>' % LINE_D
	var defs := _grad("f", "#3a3120" if active else ("#2c2920" if hover else "#22201a"), "#5a4623" if active else "#1b1a15")
	var tx := _tex(key, _svg(64, 48, defs, body), 1.0, 0.05, 41)
	return _box(tx, 14.0, 14.0, Vector4(pad, 4, pad, 4))

## the header plate with pointed ends (columns of the troop tree, titled boxes)
static func plaque(pad := 18.0) -> StyleBoxTexture:
	var body := _path("M13 3 H147 L157 16 L147 29 H13 L3 16 Z", "url(#f)", LINE, 1.4) \
		+ _path("M16 6.5 H144 L151.5 16 L144 25.5 H16 L8.5 16 Z", "none", LINE_D, 0.8) \
		+ '<path d="M3 12.5 L6.5 16 L3 19.5 L0.5 16 Z M157 12.5 L159.5 16 L157 19.5 L153.5 16 Z" fill="' + LINE + '"/>'
	var tx := _tex("plaque", _svg(160, 32, _grad("f", "#3d3525", "#262115"), body), 1.0, 0.07, 43)
	return _box(tx, 18.0, 15.0, Vector4(pad, 5, pad, 5))

## a small tag around a number or a word
static func chip(border := Color(0.66, 0.56, 0.37, 0.6), pad := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.09, 0.085, 0.07, 0.82)
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = 3
	s.content_margin_bottom = 3
	return s

# ---------------------------------------------------------------- notices and the map
## parchment with rolled ends (notices)
static func _scroll_svg() -> String:
	var s := _grad("pa", "#f1e2b8", "#cfb07a")
	var roll := '<linearGradient id="roll" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#e7d3a0"/><stop offset="1" stop-color="#9c7a44"/></linearGradient>' \
		+ '<linearGradient id="roll2" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#9c7a44"/><stop offset="1" stop-color="#e7d3a0"/></linearGradient>'
	var b := '<rect x="12" y="5" width="136" height="54" fill="url(#pa)" stroke="#140c06" stroke-width="2"/>'
	b += '<path d="M14 9 H146" stroke="#fff8e0" stroke-width="1.4" opacity=".55"/>'
	b += '<rect x="3" y="2" width="14" height="60" rx="6" fill="url(#roll)" stroke="#140c06" stroke-width="2"/>'
	b += '<rect x="143" y="2" width="14" height="60" rx="6" fill="url(#roll2)" stroke="#140c06" stroke-width="2"/>'
	b += '<path d="M7 6 V58 M153 6 V58" stroke="#fff4d6" stroke-width="1.2" opacity=".6"/>'
	return _svg(160, 64, s + roll, b)

static func scroll(pad := 12.0) -> StyleBoxTexture:
	var tx := _tex("scroll", _scroll_svg(), 1.0, 0.1, 11)
	var s := _box(tx, 22.0, 10.0, Vector4(24, pad * 0.6, 26, pad * 0.6))
	return s

## the dock and the time bar over the map
static func rail(pad := 10.0) -> StyleBoxTexture:
	var body := _path(_notched(3, 3, 93, 93, 12), "url(#f)", LINE, 1.6) \
		+ '<path d="M16 8 H80 M16 88 H80" stroke="' + LINE_D + '" stroke-width="1"/>' + _studs(96, 96, 7.5, LINE)
	var tx := _tex("rail", _svg(96, 96, _grad("f", "#26241e", "#171611"), body), 1.0, 0.08, 13)
	return _box(tx, 26.0, 26.0, Vector4(18, pad, 18, pad))

## the same panel small, for plates and pop-ups
static func plate(pad := 12.0) -> StyleBoxTexture:
	var body := _path(_notched(2.5, 2.5, 61.5, 61.5, 8), "url(#f)", LINE, 1.4) + _studs(64, 64, 6.0, LINE)
	var tx := _tex("plate", _svg(64, 64, _grad("f", "#26241e", "#191813"), body), 1.0, 0.06, 17)
	return _box(tx, 18.0, 18.0, Vector4(pad + 4.0, pad, pad + 4.0, pad))

## a hanging war banner with the company's arms: a crossroads under three chevrons
static func banner_tex(h := 150.0, field := "#8e2b22", dark := "#5c1812") -> Texture2D:
	var body := '<path d="M6 10 H114" stroke="#1a120a" stroke-width="6"/><path d="M6 10 H114" stroke="#b08a4c" stroke-width="3.4"/>'
	body += '<path d="M2 10 L9 5 V15 Z M118 10 L111 5 V15 Z" fill="#d9b66a" stroke="#1a120a" stroke-width="1"/>'
	body += '<path d="M18 12 H102 V122 L81 108 L60 128 L39 108 L18 122 Z" fill="url(#f)" stroke="#1a120a" stroke-width="2"/>'
	body += '<path d="M23 15 H97 V114 L81 103 L60 122 L39 103 L23 114 Z" fill="none" stroke="#d9b66a" stroke-width="1.6"/>'
	for x in [28, 44, 60, 76, 92]:
		body += '<rect x="%d" y="7" width="6" height="10" rx="1.5" fill="%s" stroke="#1a120a" stroke-width="1"/>' % [x - 3, field]
	# the arms: a four-pointed star of roads inside a ring
	body += '<circle cx="60" cy="52" r="23" fill="none" stroke="#e8c676" stroke-width="2.4"/>'
	body += '<path d="M60 20 L66 46 L92 52 L66 58 L60 84 L54 58 L28 52 L54 46 Z" fill="url(#g)" stroke="#2a1606" stroke-width="1.4"/>'
	body += '<path d="M60 20 L60 52 L54 46 Z M92 52 L60 52 L66 46 Z M60 84 L60 52 L66 58 Z M28 52 L60 52 L54 58 Z" fill="#8a5f1e" opacity=".75"/>'
	body += '<circle cx="60" cy="52" r="4" fill="#fff0bd"/>'
	body += '<path d="M38 82 L60 96 L82 82 M42 93 L60 105 L78 93" fill="none" stroke="#e8c676" stroke-width="4" stroke-linecap="round"/>'
	var defs := _grad("f", field, dark) + _grad("g", "#fde7a6", "#b98a34")
	return _tex("banner_%d_%s" % [int(h), field], _svg(120, 132, defs, body), h / 132.0 * 2.0, 0.06, 47)
