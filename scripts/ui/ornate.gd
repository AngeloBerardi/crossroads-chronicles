class_name Ornate
extends RefCounted
## The ornate look of the panels: dark tooled leather in a brass frame with scrolls of filigree at
## the corners, small brass brackets on the cards, parchment with rolled ends for the notices,
## rails with curled ends for the bars. Each frame is a small vector drawing (rendered once,
## with a grain added so leather and paper are not flat) used as a nine-slice box: the corners
## keep their ornaments at any size.

const INK := "#140c06"
static var _cache := {}

static func _grad(id: String, a: String, b: String, horiz := false) -> String:
	return '<linearGradient id="%s" x1="0" y1="0" x2="%s" y2="%s"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [id, "1" if horiz else "0", "0" if horiz else "1", a, b]

static func _brass_defs() -> String:
	return _grad("br", "#ffe39a", "#8a5a1a") + _grad("brd", "#c9953e", "#5e3c12") \
		+ '<radialGradient id="lt" cx="0.5" cy="0.35" r="0.75"><stop offset="0" stop-color="#3a2a1d"/><stop offset="1" stop-color="#140d08"/></radialGradient>'

## a curl of filigree for the top-left corner (the others are mirrored)
const CURL := '<path d="M5 44 C5 22 22 5 44 5" fill="none" stroke="' + INK + '" stroke-width="6"/><path d="M5 44 C5 22 22 5 44 5" fill="none" stroke="url(#br)" stroke-width="3.2"/>' \
	+ '<path d="M12 34 C8 24 14 14 24 14 C31 14 33 22 27 25 C23 27 20 23 23 21" fill="none" stroke="' + INK + '" stroke-width="5"/><path d="M12 34 C8 24 14 14 24 14 C31 14 33 22 27 25 C23 27 20 23 23 21" fill="none" stroke="url(#br)" stroke-width="2.6"/>' \
	+ '<path d="M34 12 C42 8 52 10 58 7" fill="none" stroke="' + INK + '" stroke-width="4.4"/><path d="M34 12 C42 8 52 10 58 7" fill="none" stroke="url(#br)" stroke-width="2.2"/>' \
	+ '<path d="M12 34 C8 42 10 52 7 58" fill="none" stroke="' + INK + '" stroke-width="4.4"/><path d="M12 34 C8 42 10 52 7 58" fill="none" stroke="url(#br)" stroke-width="2.2"/>' \
	+ '<path d="M40 20 C46 16 50 20 47 24 C44 27 40 24 42 22" fill="none" stroke="url(#br)" stroke-width="1.8"/>' \
	+ '<circle cx="9" cy="9" r="5" fill="url(#br)" stroke="' + INK + '" stroke-width="1.8"/><circle cx="8" cy="8" r="1.6" fill="#fff6d0" opacity=".8"/>'

## a small bracket for the cards
const BRACKET := '<path d="M4 22 V8 C4 6 6 4 8 4 H22" fill="none" stroke="' + INK + '" stroke-width="5"/><path d="M4 22 V8 C4 6 6 4 8 4 H22" fill="none" stroke="url(#br)" stroke-width="2.6"/><path d="M10 16 C10 12 12 10 16 10" fill="none" stroke="url(#br)" stroke-width="1.6"/><circle cx="7" cy="7" r="2.6" fill="url(#br)" stroke="' + INK + '" stroke-width="1.2"/>'

static func _corners(body: String, W: float, H: float) -> String:
	return "<g>" + body + "</g>" \
		+ '<g transform="translate(%f 0) scale(-1 1)">' % W + body + "</g>" \
		+ '<g transform="translate(0 %f) scale(1 -1)">' % H + body + "</g>" \
		+ '<g transform="translate(%f %f) scale(-1 -1)">' % [W, H] + body + "</g>"

## the big panel: leather, double brass frame, filigree corners
static func _panel_svg(fill_a: String, fill_b: String) -> String:
	var W := 200.0
	var s := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200"><defs>' + _brass_defs() + _grad("lea", fill_a, fill_b) + "</defs>"
	s += '<rect x="3" y="3" width="194" height="194" rx="16" fill="url(#lea)"/>'
	s += '<rect x="4.5" y="4.5" width="191" height="191" rx="15" fill="none" stroke="' + INK + '" stroke-width="5"/>'
	s += '<rect x="4.5" y="4.5" width="191" height="191" rx="15" fill="none" stroke="url(#br)" stroke-width="2.6"/>'
	s += '<rect x="11" y="11" width="178" height="178" rx="10" fill="none" stroke="#6b4b22" stroke-width="1.3" opacity=".9"/>'
	s += _corners(CURL, W, W)
	return s + "</svg>"

static func _card_svg(fill_a: String, fill_b: String, rim: String) -> String:
	var W := 96.0
	var s := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96"><defs>' + _brass_defs() + _grad("lea", fill_a, fill_b) + "</defs>"
	s += '<rect x="2" y="2" width="92" height="92" rx="9" fill="url(#lea)" stroke="' + INK + '" stroke-width="3"/>'
	s += '<rect x="3.5" y="3.5" width="89" height="89" rx="8" fill="none" stroke="' + rim + '" stroke-width="1.5"/>'
	s += '<path d="M10 4 H86" stroke="#fff" stroke-width="1" opacity=".12"/>'
	s += _corners(BRACKET, W, W)
	return s + "</svg>"

## parchment with rolled ends on the left and right
static func _scroll_svg() -> String:
	var s := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 64"><defs>' + _brass_defs() + _grad("pa", "#f1e2b8", "#cfb07a") \
		+ _grad("roll", "#e7d3a0", "#9c7a44", true) + _grad("roll2", "#9c7a44", "#e7d3a0", true) + "</defs>"
	s += '<rect x="12" y="5" width="136" height="54" fill="url(#pa)" stroke="' + INK + '" stroke-width="2"/>'
	s += '<rect x="12" y="5" width="136" height="54" fill="none" stroke="#8a6a3a" stroke-width="1" opacity=".5" transform="translate(0 0)"/>'
	s += '<path d="M14 9 H146" stroke="#fff8e0" stroke-width="1.4" opacity=".55"/>'
	s += '<rect x="3" y="2" width="14" height="60" rx="6" fill="url(#roll)" stroke="' + INK + '" stroke-width="2"/>'
	s += '<rect x="143" y="2" width="14" height="60" rx="6" fill="url(#roll2)" stroke="' + INK + '" stroke-width="2"/>'
	s += '<path d="M7 6 V58 M153 6 V58" stroke="#fff4d6" stroke-width="1.2" opacity=".6"/>'
	return s + "</svg>"

## a rail for the dock and the time bar: leather, brass edges, curled ends
static func _rail_svg() -> String:
	var s := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 96"><defs>' + _brass_defs() + _grad("lea", "#3b2618", "#150d08") + "</defs>"
	s += '<path d="M28 6 H172 C184 6 190 14 190 26 V70 C190 82 184 90 172 90 H28 C16 90 10 82 10 70 V26 C10 14 16 6 28 6 Z" fill="url(#lea)" stroke="' + INK + '" stroke-width="4"/>'
	s += '<path d="M28 6 H172 C184 6 190 14 190 26 V70 C190 82 184 90 172 90 H28 C16 90 10 82 10 70 V26 C10 14 16 6 28 6 Z" fill="none" stroke="url(#br)" stroke-width="2.4"/>'
	s += '<path d="M24 13 H176" stroke="url(#br)" stroke-width="1.4" opacity=".8"/><path d="M24 83 H176" stroke="url(#br)" stroke-width="1.4" opacity=".8"/>'
	for side in [0, 1]:
		var tf := "" if side == 0 else ' transform="translate(200 0) scale(-1 1)"'
		s += "<g" + tf + ">"
		s += '<path d="M12 30 C2 30 0 44 6 50 C12 56 22 52 20 44 C18 38 10 40 12 46" fill="none" stroke="' + INK + '" stroke-width="5.5"/>'
		s += '<path d="M12 30 C2 30 0 44 6 50 C12 56 22 52 20 44 C18 38 10 40 12 46" fill="none" stroke="url(#br)" stroke-width="3"/>'
		s += '<path d="M12 66 C2 66 0 54 6 50" fill="none" stroke="' + INK + '" stroke-width="5"/><path d="M12 66 C2 66 0 54 6 50" fill="none" stroke="url(#br)" stroke-width="2.6"/>'
		s += "</g>"
	return s + "</svg>"

## render a drawing, add grain (leather or paper), make a texture
static func _tex(key: String, svg: String, scale: float, grain: float, seed := 7) -> Texture2D:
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
				# blotchy grain: two scales of noise, cheap and stable
				var n := rng.randf() * 0.5 + 0.5 * sin(x * 0.37 + sin(y * 0.21) * 2.0) * sin(y * 0.29 + x * 0.05)
				var k := 1.0 + (n - 0.25) * grain
				img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k, c.a))
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

static func _box(tx: Texture2D, margin: float, pad: Vector4) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tx
	s.texture_margin_left = margin; s.texture_margin_right = margin
	s.texture_margin_top = margin; s.texture_margin_bottom = margin
	s.content_margin_left = pad.x; s.content_margin_top = pad.y
	s.content_margin_right = pad.z; s.content_margin_bottom = pad.w
	return s

## the big panel (side menus, books, dialogs)
static func panel(pad := 22.0) -> StyleBoxTexture:
	var tx := _tex("panel", _panel_svg("#2c1e14", "#120b07"), 1.0, 0.16)
	return _box(tx, 62.0, Vector4(pad, pad, pad, pad))

## a lighter panel for content inside the big one
static func inset(pad := 14.0) -> StyleBoxTexture:
	var tx := _tex("inset", _panel_svg("#231811", "#100a06"), 1.0, 0.12, 3)
	return _box(tx, 62.0, Vector4(pad, pad, pad, pad))

## a card with brass brackets (menu entries, list rows)
static func card(state := "normal", pad := 10.0) -> StyleBoxTexture:
	var a := "#2d2017"
	var b := "#120c08"
	var rim := "#5e4322"
	match state:
		"hover":
			a = "#3b2a1c"; b = "#1a110b"; rim = "#c9953e"
		"pressed":
			a = "#6a4a1e"; b = "#2a1a0a"; rim = "#ffd27a"
		"disabled":
			a = "#1a140f"; b = "#0d0a07"; rim = "#2e2418"
		"active":
			a = "#5a3e1a"; b = "#24170a"; rim = "#ffd27a"
	var tx := _tex("card_" + state, _card_svg(a, b, rim), 1.0, 0.12, 5)
	return _box(tx, 30.0, Vector4(pad, pad, pad, pad))

## parchment with rolled ends (notices)
static func scroll(pad := 12.0) -> StyleBoxTexture:
	var tx := _tex("scroll", _scroll_svg(), 1.0, 0.1, 11)
	var s := StyleBoxTexture.new()
	s.texture = tx
	s.texture_margin_left = 22; s.texture_margin_right = 22
	s.texture_margin_top = 10; s.texture_margin_bottom = 10
	s.content_margin_left = 24; s.content_margin_right = 26
	s.content_margin_top = pad * 0.6; s.content_margin_bottom = pad * 0.6
	return s

## the rail with curled ends (dock, time controls)
static func rail(pad := 10.0) -> StyleBoxTexture:
	var tx := _tex("rail", _rail_svg(), 1.0, 0.14, 13)
	var s := StyleBoxTexture.new()
	s.texture = tx
	s.texture_margin_left = 34; s.texture_margin_right = 34
	s.texture_margin_top = 30; s.texture_margin_bottom = 30
	s.content_margin_left = 34; s.content_margin_right = 34
	s.content_margin_top = pad; s.content_margin_bottom = pad
	return s

## the same panel at half size, for small plates (the corner ornaments stay whole)
static func plate(pad := 12.0) -> StyleBoxTexture:
	var tx := _tex("plate", _panel_svg("#2e2016", "#120b07"), 0.55, 0.14, 17)
	return _box(tx, 35.0, Vector4(pad + 6.0, pad, pad + 6.0, pad))
