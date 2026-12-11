class_name Icons
extends RefCounted
## The painted icon set: every icon is a small vector drawing written here (no image files, no
## emoji), rendered once per size and colour with the engine's SVG rasteriser and cached.
## Look: heraldic emblems, a soft light from above (gradients), a dark ink outline, a highlight.
## `m` is the main colour (the colour asked for, cream by default); the other materials are fixed:
## a brass, s steel, w wood, r red, g green, b blue, k iron, p parchment, o bread, t stone, n burlap.

const INK := "#170e07"
static var _cache := {}

## the gradients shared by every icon (top light, bottom shade)
static func _defs(col: Color) -> String:
	var hi := col.lightened(0.32).to_html(false)
	var lo := col.darkened(0.38).to_html(false)
	var g := func(id: String, a: String, b: String) -> String:
		return '<linearGradient id="%s" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [id, a, b]
	return "<defs>" + g.call("m", "#" + hi, "#" + lo) + g.call("a", "#ffe08a", "#a5701f") \
		+ g.call("s", "#f2f5f7", "#7d8a95") + g.call("w", "#a9733f", "#4f321d") \
		+ g.call("r", "#e0583f", "#7c1f16") + g.call("g", "#8fd06a", "#2f6a24") \
		+ g.call("b", "#7fb2ec", "#23497e") + g.call("k", "#6c6a68", "#25211e") \
		+ g.call("p", "#fbf0d2", "#c9b07c") + g.call("o", "#f1b86a", "#985321") \
		+ g.call("t", "#ddd5c4", "#857b6c") + g.call("n", "#d8b382", "#8a6038") \
		+ g.call("y", "#fff7c8", "#f0b43a") + g.call("v", "#b48ad8", "#4e2a78") \
		+ g.call("f", "#f6d2ac", "#c48a60") + g.call("h", "#7a5232", "#3a2414") + "</defs>"

const PAINTED := "res://assets/icons/%s.png"
static var _art := {}

## the painted picture of an icon (assets/icons), or null where there is only the drawing below
static func art(kind: String) -> Image:
	if not _art.has(kind):
		var path := PAINTED % kind
		_art[kind] = (load(path) as Texture2D).get_image() if ResourceLoader.exists(path) else null
	return _art[kind]

static func _painted(kind: String, px: float) -> Texture2D:
	var n := clampi(int(ceil(px * 2.0 / 16.0)) * 16, 32, 128)
	var key := "art|%s|%d" % [kind, n]
	if not _cache.has(key):
		var img: Image = art(kind).duplicate()
		if img.is_compressed():
			img.decompress()
		img.resize(n, n, Image.INTERPOLATE_LANCZOS)
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

## a texture of the icon, about `px` pixels wide (rendered at twice the size for sharp edges)
static func tex(kind: String, px: float, col: Color) -> Texture2D:
	if art(kind):
		return _painted(kind, px)
	if not ICONS.has(kind) and not DOTS.has(kind):
		return null
	var n := clampi(int(ceil(px * 2.0 / 16.0)) * 16, 32, 256)
	var key := "%s|%d|%s" % [kind, n, col.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.new()
	if img.load_svg_from_string(svg(kind, col), n / 64.0) != OK:
		_cache[key] = null
		return null
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## the same drawing engraved in one metal: every colour becomes a shade of `col`, the ink stays dark
static func mono(kind: String, px: float, col: Color) -> Texture2D:
	# painted pictures keep their colours; only a white emblem is still cut from the drawing
	if art(kind) and col != Color(1, 1, 1):
		return _painted(kind, px)
	if not ICONS.has(kind) and not DOTS.has(kind):
		return null
	var n := clampi(int(ceil(px * 2.0 / 16.0)) * 16, 32, 192)
	var key := "mono|%s|%d|%s" % [kind, n, col.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var img := Image.new()
	if img.load_svg_from_string(svg(kind, Color(0.93, 0.87, 0.72)), n / 64.0) != OK:
		_cache[key] = null
		return null
	img.convert(Image.FORMAT_RGBA8)
	var lo := col.darkened(0.34)
	var hi := col.lightened(0.28)
	var ink := Color(0.09, 0.07, 0.04)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var lum := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			var out := lo.lerp(hi, clampf((lum - 0.2) / 0.7, 0.0, 1.0))
			out = ink.lerp(out, smoothstep(0.08, 0.2, lum))
			out.a = c.a
			img.set_pixel(x, y, out)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

static func has(kind: String) -> bool:
	return ICONS.has(kind) or DOTS.has(kind)

static func svg(kind: String, col := Color(0.93, 0.87, 0.72)) -> String:
	var body: String = ICONS[kind] if ICONS.has(kind) else _dots(DOTS[kind])
	return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">' + _defs(col) \
		+ '<g stroke="' + INK + '" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round">' + body + "</g></svg>"

## formation icons: men as dots (x, y in 0..1)
static func _dots(pts: Array) -> String:
	var s := ""
	for p in pts:
		s += '<circle cx="%.1f" cy="%.1f" r="5.2" fill="url(#m)"/>' % [p[0] * 64.0, p[1] * 64.0]
	return s

static func _ring() -> Array:
	var out: Array = []
	for k in 10:
		var a := k * TAU / 10.0
		out.append([0.5 + cos(a) * 0.36, 0.5 + sin(a) * 0.36])
	return out

static func _square() -> Array:
	var out: Array = []
	for i in 4:
		for j in 4:
			if i == 0 or j == 0 or i == 3 or j == 3:
				out.append([0.17 + i * 0.22, 0.17 + j * 0.22])
	return out

static func _wedge() -> Array:
	var out: Array = []
	for rk in 4:
		for f in 2 * rk + 1:
			if f % 2 == 0 or rk < 2:
				out.append([0.5 + (f - rk) * 0.11, 0.16 + rk * 0.22])
	return out

static var DOTS := {
	"loose": [[0.18, 0.28], [0.5, 0.28], [0.82, 0.28], [0.18, 0.72], [0.5, 0.72], [0.82, 0.72]],
	"tight": [[0.3, 0.38], [0.5, 0.38], [0.7, 0.38], [0.3, 0.62], [0.5, 0.62], [0.7, 0.62]],
	"ring": _ring(),
	"square": _square(),
	"wedge": _wedge(),
	"column": [[0.4, 0.12], [0.6, 0.12], [0.4, 0.31], [0.6, 0.31], [0.4, 0.5], [0.6, 0.5], [0.4, 0.69], [0.6, 0.69], [0.4, 0.88], [0.6, 0.88]],
	"line": [[0.1, 0.5], [0.26, 0.5], [0.42, 0.5], [0.58, 0.5], [0.74, 0.5], [0.9, 0.5]],
}

# ---------------------------------------------------------------- the drawings (64 x 64)
const SWORD := '<g transform="rotate(45 32 32)"><path d="M28.5 8 L32 2 L35.5 8 L35.5 41 L28.5 41 Z" fill="url(#s)"/><path d="M32 7 V38" stroke="#6d7983" stroke-width="1.4"/><path d="M30 9 V37" stroke="#fff" stroke-width="1" opacity=".6"/><rect x="19" y="40" width="26" height="6" rx="3" fill="url(#a)"/><rect x="29.2" y="46" width="5.6" height="11" rx="1.5" fill="url(#w)"/><circle cx="32" cy="59.5" r="3.8" fill="url(#a)"/></g>'
const HORSE_HEAD := '<path d="M17 60 L19 46 C12 42 7 35 9 29 L19 18 L20 7 L28 13 C40 11 51 19 53 32 C55 43 51 52 49 60 Z" fill="url(#m)"/><path d="M27 12 C39 8 54 18 56 34 L51 37 C49 25 41 18 31 18 Z" fill="url(#w)"/><circle cx="23" cy="25" r="2.6" fill="' + INK + '" stroke="none"/><circle cx="12.5" cy="33" r="1.5" fill="' + INK + '" stroke="none"/><path d="M11 31 L24 27 L30 40" fill="none" stroke="#e7b84f" stroke-width="2.4"/><path d="M14 26 C18 22 22 20 26 21" fill="none" stroke="#fff" stroke-width="1.6" opacity=".5"/>'

static var ICONS := {
	"sword": SWORD,
	"door": '<path d="M10 6 H40 V58 H10 Z" fill="url(#w)"/><path d="M16 12 H34 V30 H16 Z M16 36 H34 V52 H16 Z" fill="url(#h)"/><path d="M34 26 H48 V17 L62 32 L48 47 V38 H34 Z" fill="url(#m)"/>',
	"swords": '<g transform="rotate(45 32 32)"><path d="M29 6 L32 1 L35 6 L35 42 L29 42 Z" fill="url(#s)"/><rect x="20" y="42" width="24" height="5" rx="2" fill="url(#a)"/><rect x="29.5" y="47" width="5" height="13" rx="2" fill="url(#h)"/></g><g transform="rotate(-45 32 32)"><path d="M29 6 L32 1 L35 6 L35 42 L29 42 Z" fill="url(#s)"/><rect x="20" y="42" width="24" height="5" rx="2" fill="url(#a)"/><rect x="29.5" y="47" width="5" height="13" rx="2" fill="url(#h)"/></g>',
	"mask": '<path d="M8 10 C20 6 44 6 56 10 C57 34 48 56 32 60 C16 56 7 34 8 10 Z" fill="url(#m)"/><path d="M15 23 C19 19 25 20 27 25 C22 28 18 27 15 23 Z M49 23 C45 19 39 20 37 25 C42 28 46 27 49 23 Z" fill="url(#k)"/><path d="M21 41 C27 47 37 47 43 41" fill="none" stroke="' + INK + '" stroke-width="3"/>',
	"growth": '<path d="M8 56 V40 H18 V56 Z M25 56 V30 H35 V56 Z M42 56 V22 H52 V56 Z" fill="url(#m)"/><path d="M8 28 L24 16 L33 22 L52 6" fill="none" stroke="#e7b84f" stroke-width="4"/><path d="M40 5 H54 V19" fill="none" stroke="#e7b84f" stroke-width="4"/>',
	"stall": '<path d="M6 22 L12 8 H52 L58 22 Z" fill="url(#r)"/><path d="M6 22 C6 30 19 30 19 22 C19 30 32 30 32 22 C32 30 45 30 45 22 C45 30 58 30 58 22" fill="url(#p)"/><path d="M11 28 V56 M53 28 V56" stroke="' + INK + '" stroke-width="6"/><path d="M8 42 H56 V56 H8 Z" fill="url(#w)"/>',
	"tools": '<g transform="rotate(-45 32 32)"><rect x="29" y="18" width="6" height="44" rx="2" fill="url(#w)"/><path d="M18 6 H46 V20 H18 Z" fill="url(#s)"/></g><g transform="rotate(45 32 32)"><rect x="29" y="18" width="6" height="44" rx="2" fill="url(#w)"/><path d="M26 4 C14 8 14 22 26 24 L28 17 C24 16 23 13 28 11 Z M38 4 C50 8 50 22 38 24 L36 17 C40 16 41 13 36 11 Z" fill="url(#s)"/></g>',
	"spear": '<g transform="rotate(45 32 32)"><rect x="29.5" y="17" width="5" height="45" rx="2.5" fill="url(#w)"/><path d="M32 1 L39 13 L32 21 L25 13 Z" fill="url(#s)"/><path d="M32 4 V18" stroke="#fff" stroke-width="1.2" opacity=".6"/><rect x="28" y="20" width="8" height="5" rx="1.5" fill="url(#a)"/><path d="M29 52 h6 M29 56 h6" stroke="#e7b84f" stroke-width="1.8"/></g>',
	"pike": '<g transform="rotate(35 32 32)"><rect x="29.5" y="9" width="5" height="55" rx="2.5" fill="url(#w)"/><path d="M32 -1 L35.5 11 L28.5 11 Z" fill="url(#s)"/><path d="M34 13 C47 12 52 21 50 33 C45 28 40 26 34 26 Z" fill="url(#s)"/><path d="M30 15 L20 19 L30 23 Z" fill="url(#s)"/><rect x="28" y="26" width="8" height="4" rx="1.5" fill="url(#a)"/></g>',
	"bow": '<path d="M20 5 C48 18 48 46 20 59" fill="none" stroke="' + INK + '" stroke-width="9"/><path d="M20 5 C48 18 48 46 20 59" fill="none" stroke="#9b6537" stroke-width="5"/><path d="M21 7 L21 57" stroke="#f3e6c4" stroke-width="1.6"/><path d="M8 32 H50" stroke="' + INK + '" stroke-width="5"/><path d="M8 32 H50" stroke="#c59258" stroke-width="2.4"/><path d="M60 32 L49 26 L49 38 Z" fill="url(#s)"/><path d="M12 32 L5 26 L9 32 L5 38 Z" fill="url(#r)"/>',
	"horse": HORSE_HEAD,
	"knight": '<path d="M5 61 L58 6" stroke="' + INK + '" stroke-width="7"/><path d="M5 61 L58 6" stroke="#c59258" stroke-width="3.5"/>' + HORSE_HEAD + '<path d="M17 60 L18 49 C28 53 40 53 49 49 L49 60 Z" fill="url(#r)"/><path d="M22 55 h22" stroke="#e7b84f" stroke-width="2"/><path d="M60 4 L52 8 L56 12 Z" fill="url(#s)"/>',
	"crown": '<path d="M10 46 L7 18 L21 31 L32 11 L43 31 L57 18 L54 46 Z" fill="url(#a)"/><path d="M14 40 L13 26 L21 34 L32 18" fill="none" stroke="#fff6cf" stroke-width="1.6" opacity=".7"/><rect x="9" y="44" width="46" height="11" rx="2.5" fill="url(#a)"/><circle cx="32" cy="49.5" r="3.6" fill="url(#r)"/><circle cx="19" cy="49.5" r="2.6" fill="url(#b)"/><circle cx="45" cy="49.5" r="2.6" fill="url(#g)"/><circle cx="7" cy="17" r="3.4" fill="url(#a)"/><circle cx="32" cy="10" r="3.4" fill="url(#a)"/><circle cx="57" cy="17" r="3.4" fill="url(#a)"/>',
	"captain": '<path d="M33 11 C35 2 48 -1 56 6 C47 6 40 9 38 14 Z" fill="url(#r)"/><path d="M13 55 L13 30 C13 17 21 9 32 9 C43 9 51 17 51 30 L51 55 Z" fill="url(#s)"/><path d="M19 22 C21 16 26 13 31 13" fill="none" stroke="#fff" stroke-width="2" opacity=".55"/><rect x="17" y="29" width="30" height="5" rx="1.5" fill="' + INK + '" stroke="none"/><path d="M32 35 V51" stroke="' + INK + '" stroke-width="2.2"/><circle cx="24" cy="42" r="1.4" fill="' + INK + '" stroke="none"/><circle cx="24" cy="47" r="1.4" fill="' + INK + '" stroke="none"/><circle cx="40" cy="42" r="1.4" fill="' + INK + '" stroke="none"/><circle cx="40" cy="47" r="1.4" fill="' + INK + '" stroke="none"/><rect x="11" y="52" width="42" height="7" rx="2" fill="url(#a)"/>',
	"helm": '<path d="M15 57 L15 28 C15 15 23 7 32 7 C41 7 49 15 49 28 L49 57 L39 57 L39 36 L25 36 L25 57 Z" fill="url(#s)"/><path d="M27 36 L27 57 L37 57 L37 36 Z" fill="' + INK + '" stroke="none" opacity=".85"/><path d="M20 22 C22 15 26 12 31 11" fill="none" stroke="#fff" stroke-width="2" opacity=".6"/><path d="M32 7 V30" stroke="#6d7983" stroke-width="1.6"/>',
	"flag": '<path d="M16 6 V61" stroke="' + INK + '" stroke-width="7"/><path d="M16 6 V61" stroke="#9b6537" stroke-width="3.4"/><path d="M18 10 C30 5 41 16 56 9 L56 35 C41 42 30 31 18 36 Z" fill="url(#r)"/><path d="M21 14 C30 11 38 17 50 14" fill="none" stroke="#fff" stroke-width="1.6" opacity=".45"/><path d="M37 16 L39.5 21.5 L45 22 L41 26 L42 31.5 L37 28.5 L32 31.5 L33 26 L29 22 L34.5 21.5 Z" fill="url(#a)" stroke-width="1.4"/><circle cx="16" cy="5" r="3.6" fill="url(#a)"/>',
	"banner": '<path d="M10 8 H54" stroke="' + INK + '" stroke-width="6"/><path d="M10 8 H54" stroke="#9b6537" stroke-width="3"/><path d="M15 9 H49 V54 L32 44 L15 54 Z" fill="url(#m)"/><path d="M32 17 L35 25 L43 25 L37 30 L39 38 L32 33 L25 38 L27 30 L21 25 L29 25 Z" fill="url(#a)" stroke-width="1.6"/>',
	"pause": '<rect x="14" y="11" width="13" height="42" rx="4" fill="url(#m)"/><rect x="37" y="11" width="13" height="42" rx="4" fill="url(#m)"/><path d="M17 15 V30 M40 15 V30" stroke="#fff" stroke-width="2" opacity=".5"/>',
	"play": '<path d="M17 9 C17 7 19 6 21 7 L54 29.5 C56 31 56 33 54 34.5 L21 57 C19 58 17 57 17 55 Z" fill="url(#m)"/><path d="M21 14 L44 29" stroke="#fff" stroke-width="2" opacity=".5"/>',
	"fast": '<path d="M5 12 C5 10 7 9 9 10 L33 30 C34.5 31 34.5 33 33 34 L9 54 C7 55 5 54 5 52 Z" fill="url(#m)"/><path d="M29 12 C29 10 31 9 33 10 L57 30 C58.5 31 58.5 33 57 34 L33 54 C31 55 29 54 29 52 Z" fill="url(#m)"/>',
	"charge": '<path d="M5 25 H33 V11 L60 32 L33 53 V39 H5 Z" fill="url(#r)"/><path d="M8 28 H36 V17" fill="none" stroke="#fff" stroke-width="2" opacity=".45"/>',
	"retreat": '<path d="M59 25 H31 V11 L4 32 L31 53 V39 H59 Z" fill="url(#m)"/><path d="M56 28 H28 V17" fill="none" stroke="#fff" stroke-width="2" opacity=".45"/>',
	"hold": '<path d="M32 4 L56 12 C56 34 48 50 32 60 C16 50 8 34 8 12 Z" fill="url(#b)"/><path d="M32 4 L32 60 C48 50 56 34 56 12 Z" fill="url(#m)" opacity=".55"/><path d="M32 10 V54 M14 24 H50" stroke="#e7b84f" stroke-width="3.4"/><circle cx="32" cy="24" r="5" fill="url(#a)"/>',
	"shield": '<path d="M10 8 H54 C54 34 47 50 32 60 C17 50 10 34 10 8 Z" fill="url(#r)"/><path d="M32 8 H54 C54 34 47 50 32 60 Z" fill="url(#m)"/><path d="M10 8 H54 C54 34 47 50 32 60 C17 50 10 34 10 8 Z" fill="none" stroke="#e7b84f" stroke-width="2"/><path d="M15 12 C15 28 19 40 27 49" fill="none" stroke="#fff" stroke-width="1.8" opacity=".4"/>',
	"fire": '<g><path d="M6 46 L46 20" stroke="' + INK + '" stroke-width="5"/><path d="M6 46 L46 20" stroke="#c59258" stroke-width="2.4"/><path d="M52 16 L40 18 L46 26 Z" fill="url(#s)"/></g><g transform="translate(6 12)"><path d="M6 46 L46 20" stroke="' + INK + '" stroke-width="5"/><path d="M6 46 L46 20" stroke="#c59258" stroke-width="2.4"/><path d="M52 16 L40 18 L46 26 Z" fill="url(#s)"/></g><g transform="translate(-4 -12)"><path d="M10 46 L46 20" stroke="' + INK + '" stroke-width="5"/><path d="M10 46 L46 20" stroke="#c59258" stroke-width="2.4"/><path d="M52 16 L40 18 L46 26 Z" fill="url(#s)"/></g>',
	"run": '<path d="M6 12 L30 32 L6 52 Z" fill="url(#m)"/><path d="M28 12 L52 32 L28 52 Z" fill="url(#m)"/><rect x="52" y="12" width="7" height="40" rx="2" fill="url(#m)"/>',
	"cry": '<path d="M7 41 C8 25 24 16 43 14 L55 7 L58 36 L49 31 C38 30 28 36 23 47 Z" fill="url(#a)"/><path d="M12 36 C14 27 24 21 38 19" fill="none" stroke="#fff6cf" stroke-width="2" opacity=".7"/><path d="M4 39 C4 47 10 52 17 50 L23 47 C18 44 14 42 7 41 Z" fill="url(#w)"/><path d="M55 7 L58 36" stroke="#7c5216" stroke-width="3"/>',
	"gear": '<path d="M28 4 H36 L37 11 L42 13 L48 8 L54 14 L49 20 L51 25 L58 26 V34 L51 35 L49 40 L54 46 L48 52 L42 47 L37 49 L36 56 H28 L27 49 L22 47 L16 52 L10 46 L15 40 L13 35 L6 34 V26 L13 25 L15 20 L10 14 L16 8 L22 13 L27 11 Z" fill="url(#s)" transform="translate(0 2)"/><circle cx="32" cy="32" r="9" fill="url(#k)"/><circle cx="32" cy="32" r="4" fill="url(#a)" stroke-width="1.5"/>',
	"map": '<path d="M5 13 L22 7 L42 13 L59 7 V51 L42 57 L22 51 L5 57 Z" fill="url(#p)"/><path d="M22 7 V51 M42 13 V57" stroke="#a88e5e" stroke-width="2"/><path d="M5 13 L22 7 V51 L5 57 Z" fill="#000" stroke="none" opacity=".08"/><path d="M42 13 L59 7 V51 L42 57 Z" fill="#000" stroke="none" opacity=".08"/><path d="M12 44 C20 40 18 30 28 30 C36 30 36 22 46 20" fill="none" stroke="#b73a26" stroke-width="2.4" stroke-dasharray="4 3.5"/><path d="M44 16 L51 23 M51 16 L44 23" stroke="#b73a26" stroke-width="3"/><circle cx="12" cy="44" r="3" fill="url(#a)" stroke-width="1.6"/>',
	"x": '<path d="M15 15 L49 49 M49 15 L15 49" stroke="' + INK + '" stroke-width="12"/><path d="M15 15 L49 49 M49 15 L15 49" stroke="url(#m)" stroke-width="7"/>',
	"back": '<path d="M38 10 L16 32 L38 54" fill="none" stroke="' + INK + '" stroke-width="13"/><path d="M38 10 L16 32 L38 54" fill="none" stroke="#efe3c2" stroke-width="7.5"/>',
	"coin": '<ellipse cx="38" cy="40" rx="20" ry="19" fill="url(#a)"/><circle cx="27" cy="28" r="21" fill="url(#a)"/><circle cx="27" cy="28" r="15.5" fill="none" stroke="#8a5d17" stroke-width="2"/><path d="M27 18 L30 25 L37 25 L31.5 29.5 L33.5 37 L27 32.5 L20.5 37 L22.5 29.5 L17 25 L24 25 Z" fill="#c48a2b" stroke="#7a5214" stroke-width="1.4"/><path d="M12 22 C14 15 19 11 25 10" fill="none" stroke="#fff6cf" stroke-width="2.4" opacity=".85"/>',
	"men": '<circle cx="42" cy="19" r="8.5" fill="url(#m)" opacity=".85"/><path d="M28 53 C28 38 33 31 42 31 C51 31 57 38 57 53 Z" fill="url(#m)" opacity=".85"/><circle cx="23" cy="23" r="9.5" fill="url(#m)"/><path d="M7 58 C7 42 13 35 23 35 C33 35 39 42 39 58 Z" fill="url(#m)"/><path d="M17 18 C18 15 21 14 23 14" fill="none" stroke="#fff" stroke-width="1.8" opacity=".5"/>',
	"person": '<circle cx="32" cy="20" r="12" fill="url(#m)"/><path d="M10 60 C10 42 19 34 32 34 C45 34 54 42 54 60 Z" fill="url(#m)"/><path d="M25 14 C27 11 30 10 33 10" fill="none" stroke="#fff" stroke-width="2" opacity=".55"/><path d="M26 38 L32 48 L38 38" fill="none" stroke="#e7b84f" stroke-width="2.4"/>',
	"check": '<path d="M12 33 L26 47 L53 17" fill="none" stroke="' + INK + '" stroke-width="13"/><path d="M12 33 L26 47 L53 17" fill="none" stroke="#8fd06a" stroke-width="7.5"/>',
	"tent": '<path d="M32 4 V12" stroke="' + INK + '" stroke-width="4"/><path d="M33 4 L44 7 L33 10 Z" fill="url(#r)" stroke-width="1.6"/><path d="M6 56 L32 12 L58 56 Z" fill="url(#p)"/><path d="M32 12 L20 56 H26 Z M32 12 L44 56 H38 Z" fill="url(#r)" stroke-width="1.6"/><path d="M32 30 L25 56 H39 Z" fill="' + INK + '" stroke="none" opacity=".8"/><path d="M4 56 H60" stroke="' + INK + '" stroke-width="3"/>',
	"food": '<path d="M44 8 C46 22 42 34 34 42" fill="none" stroke="#c99a3f" stroke-width="3"/><path d="M44 12 l6 -3 M43 18 l7 -2 M42 24 l7 0 M44 12 l-6 -2 M43 18 l-6 0 M42 24 l-6 1" stroke="#e7b84f" stroke-width="3"/><path d="M6 46 C6 32 18 26 32 26 C46 26 58 32 58 46 C58 52 52 55 32 55 C12 55 6 52 6 46 Z" fill="url(#o)"/><path d="M18 34 L22 42 M30 31 L33 40 M42 33 L44 41" stroke="#7a3f14" stroke-width="2.4"/><path d="M12 40 C14 34 20 31 26 30" fill="none" stroke="#fff3d6" stroke-width="2" opacity=".6"/>',
	"save": '<path d="M12 10 H46 L54 18 V54 H12 Z" fill="url(#p)"/><path d="M18 22 H44 M18 29 H44 M18 36 H34" stroke="#8b7347" stroke-width="2.4"/><circle cx="42" cy="46" r="9" fill="url(#r)"/><path d="M38 52 L36 61 L42 57 L46 61 L45 52" fill="url(#r)" stroke-width="2"/><circle cx="42" cy="46" r="4" fill="none" stroke="#f0a090" stroke-width="1.6"/>',
	"bag": '<path d="M23 15 L41 15 L37 23 C50 29 55 41 53 51 C51 58 13 58 11 51 C9 41 14 29 27 23 Z" fill="url(#n)"/><path d="M24 23 C30 25 34 25 40 23" fill="none" stroke="#e7b84f" stroke-width="3.2"/><path d="M23 15 C26 11 38 11 41 15" fill="url(#n)"/><path d="M17 36 C19 31 23 28 27 27" fill="none" stroke="#fff3d6" stroke-width="2" opacity=".5"/><circle cx="32" cy="42" r="7" fill="url(#a)" stroke-width="1.8"/>',
	"scroll": '<rect x="15" y="12" width="34" height="40" fill="url(#p)"/><path d="M21 22 H43 M21 29 H43 M21 36 H43 M21 43 H35" stroke="#8b7347" stroke-width="2.2"/><rect x="9" y="6" width="46" height="9" rx="4.5" fill="url(#p)"/><rect x="9" y="49" width="46" height="9" rx="4.5" fill="url(#p)"/><rect x="5" y="8" width="6" height="5" rx="1.5" fill="url(#a)" stroke-width="1.6"/><rect x="53" y="8" width="6" height="5" rx="1.5" fill="url(#a)" stroke-width="1.6"/><rect x="5" y="51" width="6" height="5" rx="1.5" fill="url(#a)" stroke-width="1.6"/><rect x="53" y="51" width="6" height="5" rx="1.5" fill="url(#a)" stroke-width="1.6"/>',
	"book": '<path d="M4 16 L30 20 L30 58 L4 53 Z" fill="url(#r)"/><path d="M60 16 L34 20 L34 58 L60 53 Z" fill="url(#r)"/><path d="M8 13 C16 12 24 13 31 18 L31 54 C24 50 16 49 8 50 Z" fill="url(#p)"/><path d="M56 13 C48 12 40 13 33 18 L33 54 C40 50 48 49 56 50 Z" fill="url(#p)"/><path d="M13 22 C19 22 23 23 27 25 M13 29 C19 29 23 30 27 32 M13 36 C19 36 23 37 27 39 M37 25 C41 23 45 22 51 22 M37 32 C41 30 45 29 51 29" stroke="#a88e5e" stroke-width="1.8"/><path d="M32 18 V56" stroke="#e7b84f" stroke-width="2.6"/>',
	"castle": '<path d="M6 58 V22 H14 V16 H19 V22 H24 V58 Z M40 58 V22 H45 V16 H50 V22 H58 V58 Z" fill="url(#t)"/><path d="M22 58 V30 H25 V25 H30 V30 H34 V25 H39 V30 H42 V58 Z" fill="url(#t)"/><path d="M27 58 V47 C27 43 37 43 37 47 V58 Z" fill="url(#w)"/><path d="M11 30 V36 M53 30 V36" stroke="' + INK + '" stroke-width="2.6"/><path d="M32 25 V6" stroke="' + INK + '" stroke-width="2.6"/><path d="M33 6 L44 9 L33 13 Z" fill="url(#r)" stroke-width="1.6"/><path d="M8 25 V40" stroke="#fff" stroke-width="1.6" opacity=".45"/>',
	"star": '<path d="M32 4 L39.5 22.5 L59 23.5 L44 36 L49 55.5 L32 44.5 L15 55.5 L20 36 L5 23.5 L24.5 22.5 Z" fill="url(#a)"/><path d="M32 12 L36.5 24 M14 26 L26 26" stroke="#fff6cf" stroke-width="2" opacity=".75"/>',
	"hourglass": '<rect x="12" y="5" width="40" height="7" rx="2" fill="url(#w)"/><rect x="12" y="52" width="40" height="7" rx="2" fill="url(#w)"/><path d="M17 12 H47 C47 24 37 28 34 32 C37 36 47 40 47 52 H17 C17 40 27 36 30 32 C27 28 17 24 17 12 Z" fill="#cfe4f0" opacity=".9"/><path d="M22 18 H42 C40 24 35 27 32 30 C29 27 24 24 22 18 Z M32 34 L33 44 C38 45 42 48 43 51 H21 C22 48 26 45 31 44 Z" fill="url(#o)" stroke-width="1.6"/><path d="M15 12 V52 M49 12 V52" stroke="#c59258" stroke-width="3"/>',
	"anvil": '<path d="M5 22 H52 C56 22 59 25 60 28 C52 29 47 31 44 35 L42 41 L50 51 V57 H14 V51 L22 41 L20 35 C14 33 8 29 5 22 Z" fill="url(#k)"/><path d="M9 25 H50" stroke="#a8a6a2" stroke-width="2" opacity=".8"/><g transform="rotate(-35 40 14)"><rect x="25" y="8" width="20" height="10" rx="2" fill="url(#s)"/><rect x="33" y="17" width="4.5" height="19" rx="1.5" fill="url(#w)"/></g>',
	"up": '<path d="M32 5 L56 31 H42 V58 H22 V31 H8 Z" fill="url(#g)"/><path d="M32 12 L48 29" stroke="#fff" stroke-width="2" opacity=".45"/>',
	"down": '<path d="M32 59 L56 33 H42 V6 H22 V33 H8 Z" fill="url(#r)"/>',
	"plus": '<path d="M32 12 V52 M12 32 H52" stroke="' + INK + '" stroke-width="13"/><path d="M32 12 V52 M12 32 H52" stroke="url(#m)" stroke-width="7.5"/>',
	"minus": '<path d="M12 32 H52" stroke="' + INK + '" stroke-width="13"/><path d="M12 32 H52" stroke="#efe3c2" stroke-width="7.5"/>',
	"face": '<path d="M32 6 L50 28 H38 V56 H26 V28 H14 Z" fill="url(#m)"/><path d="M8 58 H56" stroke="#e7b84f" stroke-width="4"/>',
	"robot": '<g transform="rotate(-45 32 32)"><rect x="28" y="6" width="8" height="52" rx="3" fill="url(#r)"/><rect x="27" y="4" width="10" height="7" rx="2" fill="url(#a)"/><rect x="27" y="53" width="10" height="7" rx="2" fill="url(#a)"/><path d="M28 20 H36 M28 30 H36 M28 40 H36" stroke="#e7b84f" stroke-width="2"/></g><circle cx="32" cy="32" r="7" fill="url(#a)"/>',
	"ai": '<path d="M22 58 H42 L40 50 H24 Z" fill="url(#t)"/><path d="M25 50 C25 42 22 40 22 34 C22 28 26 26 26 22 H38 C38 26 42 28 42 34 C42 40 39 42 39 50 Z" fill="url(#t)"/><path d="M24 22 V12 H29 V16 H35 V12 H40 V22 Z" fill="url(#t)"/><circle cx="32" cy="36" r="5" fill="url(#a)" stroke-width="1.6"/>',
	"eye": '<path d="M4 32 C14 16 50 16 60 32 C50 48 14 48 4 32 Z" fill="url(#p)"/><circle cx="32" cy="32" r="11" fill="url(#b)"/><circle cx="32" cy="32" r="5" fill="' + INK + '" stroke="none"/><circle cx="35" cy="28" r="2.4" fill="#fff" stroke="none"/>',
	"target": '<circle cx="32" cy="32" r="26" fill="url(#p)"/><circle cx="32" cy="32" r="18" fill="url(#r)"/><circle cx="32" cy="32" r="10" fill="url(#p)"/><circle cx="32" cy="32" r="4" fill="url(#r)"/><path d="M32 2 V12 M32 52 V62 M2 32 H12 M52 32 H62" stroke="' + INK + '" stroke-width="3"/>',
	"chain": '<rect x="4" y="22" width="24" height="20" rx="10" fill="none" stroke="' + INK + '" stroke-width="8"/><rect x="4" y="22" width="24" height="20" rx="10" fill="none" stroke="#9a9895" stroke-width="4"/><rect x="20" y="24" width="24" height="16" rx="8" fill="none" stroke="' + INK + '" stroke-width="8"/><rect x="20" y="24" width="24" height="16" rx="8" fill="none" stroke="#c6c4c0" stroke-width="4"/><rect x="36" y="22" width="24" height="20" rx="10" fill="none" stroke="' + INK + '" stroke-width="8"/><rect x="36" y="22" width="24" height="20" rx="10" fill="none" stroke="#9a9895" stroke-width="4"/>',
	"people": '<circle cx="15" cy="22" r="7" fill="url(#m)" opacity=".8"/><path d="M3 50 C3 37 8 31 15 31 C22 31 27 37 27 50 Z" fill="url(#m)" opacity=".8"/><circle cx="49" cy="22" r="7" fill="url(#m)" opacity=".8"/><path d="M37 50 C37 37 42 31 49 31 C56 31 61 37 61 50 Z" fill="url(#m)" opacity=".8"/><circle cx="32" cy="20" r="9.5" fill="url(#m)"/><path d="M15 58 C15 40 22 32 32 32 C42 32 49 40 49 58 Z" fill="url(#m)"/><path d="M26 15 C28 12 30 11 33 11" fill="none" stroke="#fff" stroke-width="1.8" opacity=".55"/>',
	# weather, seasons, time of day
	"sun": '<g stroke-width="2"><path d="M32 2 L36 12 L28 12 Z M32 62 L28 52 L36 52 Z M2 32 L12 28 L12 36 Z M62 32 L52 36 L52 28 Z M11 11 L20 15 L15 20 Z M53 53 L44 49 L49 44 Z M53 11 L49 20 L44 15 Z M11 53 L15 44 L20 49 Z" fill="url(#a)"/></g><circle cx="32" cy="32" r="15" fill="url(#y)"/><path d="M24 27 C25 23 28 21 32 20" fill="none" stroke="#fff" stroke-width="2.4" opacity=".7"/>',
	"moon": '<path d="M40 6 C24 8 12 20 12 34 C12 49 24 59 39 59 C47 59 54 55 58 49 C44 51 30 42 30 27 C30 18 34 11 40 6 Z" fill="url(#p)"/><circle cx="24" cy="38" r="3.4" fill="#c9b07c" stroke="none"/><circle cx="33" cy="49" r="2.4" fill="#c9b07c" stroke="none"/><path d="M48 14 l2 5 l5 2 l-5 2 l-2 5 l-2 -5 l-5 -2 l5 -2 Z" fill="url(#y)" stroke-width="1.4"/>',
	"cloud": '<path d="M14 48 C6 48 4 38 11 35 C9 26 19 21 25 26 C28 16 44 15 47 26 C55 24 60 31 57 38 C62 41 60 48 53 48 Z" fill="url(#p)"/><path d="M14 36 C14 30 20 27 25 30" fill="none" stroke="#fff" stroke-width="2" opacity=".7"/>',
	"rain": '<path d="M14 38 C6 38 4 28 11 25 C9 16 19 11 25 16 C28 6 44 5 47 16 C55 14 60 21 57 28 C62 31 60 38 53 38 Z" fill="url(#t)"/><path d="M18 44 L14 54 M30 44 L26 56 M42 44 L38 54 M52 44 L49 51" stroke="#3a76c4" stroke-width="3.4"/>',
	"snow": '<path d="M14 36 C6 36 4 26 11 23 C9 14 19 9 25 14 C28 4 44 3 47 14 C55 12 60 19 57 26 C62 29 60 36 53 36 Z" fill="url(#p)"/><g stroke="#9cc6ee" stroke-width="2.6"><path d="M20 42 V56 M14 45 L26 53 M26 45 L14 53"/><path d="M44 42 V56 M38 45 L50 53 M50 45 L38 53"/></g>',
	"storm": '<path d="M14 36 C6 36 4 26 11 23 C9 14 19 9 25 14 C28 4 44 3 47 14 C55 12 60 19 57 26 C62 29 60 36 53 36 Z" fill="url(#k)"/><path d="M34 32 L24 48 H32 L27 62 L44 42 H35 L40 32 Z" fill="url(#y)"/>',
	"fog": '<path d="M8 22 H44 M18 32 H58 M6 42 H40 M22 52 H54" stroke="' + INK + '" stroke-width="8"/><path d="M8 22 H44 M18 32 H58 M6 42 H40 M22 52 H54" stroke="#d6d2c8" stroke-width="4.5"/>',
	"spring": '<path d="M32 40 C30 50 26 56 20 60" fill="none" stroke="#3f8a2c" stroke-width="3"/><path d="M28 52 C20 50 16 46 16 40 C24 41 28 46 28 52 Z" fill="url(#g)" stroke-width="2"/><g fill="#f6a7c1" stroke-width="2"><circle cx="32" cy="14" r="9"/><circle cx="45" cy="23" r="9"/><circle cx="40" cy="38" r="9"/><circle cx="24" cy="38" r="9"/><circle cx="19" cy="23" r="9"/></g><circle cx="32" cy="28" r="7" fill="url(#y)"/>',
	"summer": '<g stroke-width="2"><path d="M32 2 L36 12 L28 12 Z M32 62 L28 52 L36 52 Z M2 32 L12 28 L12 36 Z M62 32 L52 36 L52 28 Z M11 11 L20 15 L15 20 Z M53 53 L44 49 L49 44 Z M53 11 L49 20 L44 15 Z M11 53 L15 44 L20 49 Z" fill="url(#a)"/></g><circle cx="32" cy="32" r="15" fill="url(#y)"/>',
	"autumn": '<path d="M32 4 C36 12 44 10 48 8 C46 16 52 18 58 20 C52 26 54 30 56 36 C48 34 44 38 42 44 C38 40 34 42 32 48 C30 42 26 40 22 44 C20 38 16 34 8 36 C10 30 12 26 6 20 C12 18 18 16 16 8 C20 10 28 12 32 4 Z" fill="url(#o)"/><path d="M32 12 V60 M32 24 L42 18 M32 32 L22 24 M32 38 L44 30" fill="none" stroke="#7a3f14" stroke-width="2.4"/>',
	"winter": '<g stroke="' + INK + '" stroke-width="8"><path d="M32 4 V60 M8 18 L56 46 M56 18 L8 46"/></g><g stroke="#cfe6fb" stroke-width="4"><path d="M32 4 V60 M8 18 L56 46 M56 18 L8 46"/><path d="M26 8 L32 14 L38 8 M26 56 L32 50 L38 56 M9 26 L17 24 L15 16 M55 38 L47 40 L49 48 M55 26 L47 24 L49 16 M9 38 L17 40 L15 48" fill="none" stroke-width="3"/></g>',
	# trade, places, the world
	"ship": '<path d="M32 4 V44" stroke="' + INK + '" stroke-width="4"/><path d="M34 8 C46 12 50 24 50 36 H34 Z" fill="url(#p)"/><path d="M30 12 C22 16 18 26 18 36 H30 Z" fill="url(#p)"/><path d="M34 20 H49 M30 24 H19" stroke="#b73a26" stroke-width="3"/><path d="M33 3 L42 6 L33 9 Z" fill="url(#r)" stroke-width="1.6"/><path d="M5 40 H59 L52 54 C40 57 24 57 12 54 Z" fill="url(#w)"/><path d="M10 45 H54" stroke="#e7b84f" stroke-width="2"/><path d="M2 60 C8 57 12 57 18 60 C24 63 28 63 34 60 C40 57 44 57 50 60 C54 62 58 62 62 60" fill="none" stroke="#3a76c4" stroke-width="2.6"/>',
	"anchor": '<circle cx="32" cy="10" r="6" fill="none" stroke="' + INK + '" stroke-width="7"/><circle cx="32" cy="10" r="6" fill="none" stroke="#b9c3cb" stroke-width="3.4"/><path d="M32 16 V56 M20 24 H44 M8 36 C10 50 20 56 32 56 C44 56 54 50 56 36" fill="none" stroke="' + INK + '" stroke-width="8"/><path d="M32 16 V56 M20 24 H44 M8 36 C10 50 20 56 32 56 C44 56 54 50 56 36" fill="none" stroke="#b9c3cb" stroke-width="4"/><path d="M8 36 L3 42 L12 42 Z M56 36 L61 42 L52 42 Z" fill="url(#s)" stroke-width="1.8"/>',
	"pick": '<path d="M10 56 L42 24" stroke="' + INK + '" stroke-width="8"/><path d="M10 56 L42 24" stroke="#9b6537" stroke-width="4.4"/><path d="M14 18 C26 8 46 6 58 12 C50 14 44 18 40 22 L36 18 C30 16 22 16 14 18 Z" fill="url(#s)"/><path d="M40 22 C46 26 50 34 52 46 C56 34 56 22 50 14" fill="url(#s)"/>',
	"scales": '<path d="M32 6 V54" stroke="' + INK + '" stroke-width="6"/><path d="M32 6 V54" stroke="#e7b84f" stroke-width="3"/><path d="M10 16 H54" stroke="' + INK + '" stroke-width="6"/><path d="M10 16 H54" stroke="#e7b84f" stroke-width="3"/><path d="M10 16 L3 36 M10 16 L17 36 M54 16 L47 32 M54 16 L61 32" stroke="#7a5214" stroke-width="1.6"/><path d="M2 36 H18 C18 42 14 45 10 45 C6 45 2 42 2 36 Z" fill="url(#a)"/><path d="M46 32 H62 C62 38 58 41 54 41 C50 41 46 38 46 32 Z" fill="url(#a)"/><path d="M20 58 H44 L40 52 H24 Z" fill="url(#a)"/><circle cx="32" cy="6" r="3.4" fill="url(#a)"/>',
	"bank": '<path d="M4 22 L32 6 L60 22 Z" fill="url(#t)"/><rect x="6" y="22" width="52" height="5" fill="url(#t)"/><path d="M11 27 V50 M22 27 V50 M42 27 V50 M53 27 V50" stroke="' + INK + '" stroke-width="7"/><path d="M11 27 V50 M22 27 V50 M42 27 V50 M53 27 V50" stroke="#ddd5c4" stroke-width="4"/><rect x="4" y="50" width="56" height="8" fill="url(#t)"/><circle cx="32" cy="38" r="8" fill="url(#a)"/><path d="M32 33 V43 M29 35 H34 C36 35 36 38 34 38 H30 C28 38 28 41 30 41 H35" fill="none" stroke="#7a5214" stroke-width="1.6"/>',
	"cup": '<path d="M12 10 H44 V48 C44 54 40 56 34 56 H22 C16 56 12 54 12 48 Z" fill="url(#w)"/><path d="M44 18 C56 18 58 24 58 30 C58 38 52 42 44 42" fill="none" stroke="' + INK + '" stroke-width="8"/><path d="M44 18 C56 18 58 24 58 30 C58 38 52 42 44 42" fill="none" stroke="#9b6537" stroke-width="4"/><path d="M12 20 H44 M12 44 H44" stroke="#e7b84f" stroke-width="3"/><path d="M10 12 C10 4 20 4 22 8 C26 2 36 4 36 8 C42 6 48 8 46 14 Z" fill="url(#p)"/><path d="M18 24 V42" stroke="#fff" stroke-width="2" opacity=".35"/>',
	"dice": '<rect x="6" y="18" width="30" height="30" rx="5" fill="url(#p)" transform="rotate(-12 21 33)"/><rect x="28" y="16" width="30" height="30" rx="5" fill="url(#p)" transform="rotate(14 43 31)"/><g fill="' + INK + '" stroke="none"><circle cx="15" cy="28" r="2.6"/><circle cx="21" cy="33" r="2.6"/><circle cx="27" cy="38" r="2.6"/><circle cx="37" cy="23" r="2.6"/><circle cx="49" cy="25" r="2.6"/><circle cx="35" cy="35" r="2.6"/><circle cx="47" cy="37" r="2.6"/></g>',
	"skull": '<path d="M32 6 C46 6 54 16 54 28 C54 36 50 40 46 42 V50 H18 V42 C14 40 10 36 10 28 C10 16 18 6 32 6 Z" fill="url(#p)"/><path d="M18 26 C18 22 22 20 26 21 C29 22 29 30 26 33 C22 34 18 31 18 26 Z M46 26 C46 22 42 20 38 21 C35 22 35 30 38 33 C42 34 46 31 46 26 Z" fill="' + INK + '" stroke="none"/><path d="M32 33 L29 40 H35 Z" fill="' + INK + '" stroke="none"/><path d="M24 50 V56 M32 50 V57 M40 50 V56" stroke="' + INK + '" stroke-width="2.6"/><path d="M16 20 C18 14 23 10 29 9" fill="none" stroke="#fff" stroke-width="2" opacity=".6"/>',
	"heart": '<path d="M32 56 C14 44 5 34 5 22 C5 13 12 7 20 7 C26 7 30 11 32 15 C34 11 38 7 44 7 C52 7 59 13 59 22 C59 34 50 44 32 56 Z" fill="url(#r)"/><path d="M13 20 C13 15 17 12 21 12" fill="none" stroke="#fff" stroke-width="2.6" opacity=".55"/>',
	"bolt": '<path d="M36 3 L12 36 H28 L22 61 L52 26 H35 L44 3 Z" fill="url(#y)"/>',
	"key": '<circle cx="18" cy="22" r="12" fill="url(#a)"/><circle cx="18" cy="22" r="5" fill="' + INK + '" stroke="none"/><path d="M26 30 L56 60" stroke="' + INK + '" stroke-width="9"/><path d="M26 30 L56 60" stroke="#e7b84f" stroke-width="5"/><path d="M44 48 L50 42 M50 54 L56 48" stroke="' + INK + '" stroke-width="7"/><path d="M44 48 L50 42 M50 54 L56 48" stroke="#e7b84f" stroke-width="3.4"/>',
	"quill": '<path d="M56 4 C34 8 18 24 12 46 L18 44 C22 34 30 26 40 20 C30 28 24 38 20 46 C36 42 50 28 56 4 Z" fill="url(#p)"/><path d="M12 46 L6 60" stroke="' + INK + '" stroke-width="4"/><path d="M40 20 C32 26 24 36 18 48" fill="none" stroke="#a88e5e" stroke-width="2"/>',
	"seal": '<circle cx="32" cy="30" r="20" fill="url(#r)"/><path d="M20 46 L14 61 L24 56 L30 62 L32 50 M44 46 L50 61 L40 56 L34 62 L32 50" fill="url(#r)" stroke-width="2"/><circle cx="32" cy="30" r="12" fill="none" stroke="#f0a090" stroke-width="2"/><path d="M32 21 L35 28 L42 29 L37 33 L38 40 L32 36 L26 40 L27 33 L22 29 L29 28 Z" fill="#f4b3a2" stroke="none"/>',
	"home": '<path d="M6 30 L32 8 L58 30" fill="none" stroke="' + INK + '" stroke-width="7"/><path d="M12 28 L32 12 L52 28 V58 H12 Z" fill="url(#t)"/><path d="M4 31 L32 7 L60 31" fill="none" stroke="#b73a26" stroke-width="4.5"/><rect x="26" y="40" width="12" height="18" rx="2" fill="url(#w)"/><rect x="16" y="34" width="7" height="7" fill="url(#b)" stroke-width="1.8"/><rect x="41" y="34" width="7" height="7" fill="url(#b)" stroke-width="1.8"/>',
	"compass": '<circle cx="32" cy="32" r="27" fill="url(#p)"/><circle cx="32" cy="32" r="22" fill="none" stroke="#a88e5e" stroke-width="1.8"/><path d="M32 8 L38 32 L32 56 L26 32 Z" fill="url(#s)" stroke-width="2"/><path d="M32 8 L38 32 L26 32 Z" fill="url(#r)" stroke-width="2"/><path d="M8 32 L32 27 L56 32 L32 37 Z" fill="url(#p)" stroke-width="1.6" opacity=".9"/><circle cx="32" cy="32" r="3.4" fill="url(#a)" stroke-width="1.6"/>',
	"cart": '<path d="M6 22 H52 L48 42 H10 Z" fill="url(#w)"/><path d="M8 18 C14 8 40 8 50 18 Z" fill="url(#p)"/><path d="M52 30 H62" stroke="' + INK + '" stroke-width="4"/><circle cx="18" cy="48" r="9" fill="url(#w)"/><circle cx="18" cy="48" r="3" fill="url(#a)" stroke-width="1.4"/><circle cx="42" cy="48" r="9" fill="url(#w)"/><circle cx="42" cy="48" r="3" fill="url(#a)" stroke-width="1.4"/><path d="M12 28 H46" stroke="#e7b84f" stroke-width="2"/>',
	"wheat": '<path d="M32 60 V20" stroke="' + INK + '" stroke-width="5"/><path d="M32 60 V20" stroke="#c99a3f" stroke-width="2.6"/><g fill="url(#a)" stroke-width="2"><ellipse cx="32" cy="10" rx="4" ry="7"/><ellipse cx="25" cy="20" rx="4" ry="7" transform="rotate(-30 25 20)"/><ellipse cx="39" cy="20" rx="4" ry="7" transform="rotate(30 39 20)"/><ellipse cx="25" cy="32" rx="4" ry="7" transform="rotate(-30 25 32)"/><ellipse cx="39" cy="32" rx="4" ry="7" transform="rotate(30 39 32)"/><ellipse cx="25" cy="44" rx="4" ry="7" transform="rotate(-30 25 44)"/><ellipse cx="39" cy="44" rx="4" ry="7" transform="rotate(30 39 44)"/></g>',
	"grapes": '<path d="M32 14 C32 8 36 4 42 4" fill="none" stroke="' + INK + '" stroke-width="4"/><path d="M34 12 C42 6 52 8 56 14 C48 16 40 16 34 12 Z" fill="url(#g)" stroke-width="2"/><g fill="url(#v)" stroke-width="2"><circle cx="24" cy="20" r="7"/><circle cx="38" cy="20" r="7"/><circle cx="31" cy="31" r="7"/><circle cx="17" cy="31" r="7"/><circle cx="45" cy="31" r="7"/><circle cx="24" cy="42" r="7"/><circle cx="38" cy="42" r="7"/><circle cx="31" cy="53" r="7"/></g>',
	"hammer": '<g transform="rotate(-40 32 32)"><rect x="29" y="22" width="6" height="40" rx="2" fill="url(#w)"/><rect x="14" y="8" width="36" height="16" rx="3" fill="url(#k)"/><path d="M17 12 H46" stroke="#a8a6a2" stroke-width="2"/></g>',
	"axe": '<g transform="rotate(-30 32 32)"><rect x="29" y="6" width="6" height="56" rx="2.5" fill="url(#w)"/><path d="M34 10 C48 6 56 16 54 30 C48 26 42 26 34 28 Z" fill="url(#s)"/></g>',
	"tower": '<path d="M18 58 L20 20 H44 L46 58 Z" fill="url(#t)"/><path d="M16 20 V10 H22 V15 H29 V10 H35 V15 H42 V10 H48 V20 Z" fill="url(#t)"/><path d="M27 58 V46 C27 42 37 42 37 46 V58 Z" fill="url(#w)"/><rect x="29" y="26" width="6" height="9" rx="3" fill="' + INK + '" stroke="none"/>',
	"church": '<path d="M24 26 L32 14 L40 26 V58 H24 Z" fill="url(#t)"/><path d="M8 58 V36 L24 26 V58 Z M56 58 V36 L40 26 V58 Z" fill="url(#t)" opacity=".9"/><path d="M32 2 V14 M27 7 H37" stroke="' + INK + '" stroke-width="5"/><path d="M32 2 V14 M27 7 H37" stroke="#e7b84f" stroke-width="2.6"/><circle cx="32" cy="34" r="5" fill="url(#b)" stroke-width="1.8"/><path d="M28 58 V48 C28 44 36 44 36 48 V58 Z" fill="url(#w)"/>',
	"ruin": '<path d="M6 58 V30 L12 26 L14 34 V58 Z M22 58 V18 H30 V24 L34 20 V58 Z M42 58 V36 L48 32 L52 38 L56 34 V58 Z" fill="url(#t)"/><path d="M2 58 H62" stroke="' + INK + '" stroke-width="4"/><path d="M36 54 L46 50 L50 56 Z" fill="url(#t)" stroke-width="2"/><path d="M8 40 C12 36 12 48 8 52 M24 30 C30 34 28 44 24 48" fill="none" stroke="#5a9a3a" stroke-width="2.4"/>',
	"village": '<path d="M4 34 L18 22 L32 34 V56 H4 Z" fill="url(#t)"/><path d="M2 35 L18 20 L34 35" fill="none" stroke="#b7842a" stroke-width="5"/><path d="M30 30 L46 14 L62 30 V56 H30 Z" fill="url(#t)"/><path d="M28 31 L46 12 L64 31" fill="none" stroke="#b73a26" stroke-width="5"/><rect x="13" y="44" width="9" height="12" fill="url(#w)" stroke-width="2"/><rect x="42" y="40" width="9" height="16" fill="url(#w)" stroke-width="2"/><rect x="36" y="32" width="5" height="5" fill="url(#y)" stroke-width="1.6"/>',
	"mill": '<path d="M20 60 L24 26 H40 L44 60 Z" fill="url(#t)"/><g transform="rotate(20 32 26)" stroke-width="2"><path d="M32 26 L30 2 H36 Z M32 26 L56 24 V30 Z M32 26 L34 50 H28 Z M32 26 L8 28 V22 Z" fill="url(#p)"/></g><circle cx="32" cy="26" r="4" fill="url(#w)"/><rect x="28" y="48" width="8" height="12" fill="url(#w)" stroke-width="2"/>',
	"sheep": '<path d="M14 40 C6 40 6 28 14 28 C14 18 28 16 32 22 C38 14 52 18 50 28 C58 30 56 42 48 42 C46 50 20 50 14 40 Z" fill="url(#p)"/><ellipse cx="54" cy="30" rx="7" ry="8" fill="url(#k)"/><path d="M20 46 V58 M28 48 V58 M40 48 V58 M46 46 V58" stroke="' + INK + '" stroke-width="4"/>',
	"bell": '<path d="M32 4 V10" stroke="' + INK + '" stroke-width="4"/><path d="M14 48 C16 44 18 40 18 30 C18 18 24 10 32 10 C40 10 46 18 46 30 C46 40 48 44 50 48 Z" fill="url(#a)"/><rect x="10" y="46" width="44" height="6" rx="3" fill="url(#a)"/><circle cx="32" cy="56" r="5" fill="url(#a)"/><path d="M24 22 C24 18 27 15 30 14" fill="none" stroke="#fff6cf" stroke-width="2.4" opacity=".75"/>',
	"chest": '<path d="M6 30 H58 V56 H6 Z" fill="url(#w)"/><path d="M6 30 C6 14 58 14 58 30 Z" fill="url(#w)"/><path d="M6 30 H58 M18 18 V56 M46 18 V56" stroke="#e7b84f" stroke-width="3"/><rect x="27" y="27" width="10" height="12" rx="2" fill="url(#a)" stroke-width="2"/><circle cx="32" cy="33" r="1.6" fill="' + INK + '" stroke="none"/>',
	"torch": '<path d="M28 30 H36 L34 60 H30 Z" fill="url(#w)"/><rect x="26" y="28" width="12" height="5" rx="1.5" fill="url(#k)"/><path d="M32 2 C40 10 44 16 42 22 C40 28 24 28 22 22 C20 16 26 12 28 6 C30 12 32 12 32 2 Z" fill="url(#o)"/><path d="M32 12 C36 16 37 20 35 24 C33 26 30 26 29 24 C28 20 31 18 32 12 Z" fill="url(#y)" stroke="none"/>',
	"ram": '<path d="M6 25 L32 7 L58 25 Z" fill="url(#w)"/><path d="M12 25 V50 M52 25 V50" stroke="' + INK + '" stroke-width="6"/><rect x="6" y="31" width="45" height="10" rx="4" fill="url(#h)"/><path d="M48 27 L63 36 L48 45 Z" fill="url(#k)"/><circle cx="15" cy="52" r="8" fill="url(#w)"/><circle cx="15" cy="52" r="2.2" fill="url(#k)" stroke="none"/><circle cx="45" cy="52" r="8" fill="url(#w)"/><circle cx="45" cy="52" r="2.2" fill="url(#k)" stroke="none"/>',
	"catapult": '<path d="M30 44 L40 18 L50 44" fill="none" stroke="' + INK + '" stroke-width="7.0"/><path d="M30 44 L40 18 L50 44" fill="none" stroke="#9b6537" stroke-width="3.6"/><rect x="6" y="40" width="52" height="9" rx="3" fill="url(#w)"/><path d="M36 42 L14 16" fill="none" stroke="' + INK + '" stroke-width="7.800000000000001"/><path d="M36 42 L14 16" fill="none" stroke="#c59258" stroke-width="4.4"/><circle cx="13" cy="15" r="8" fill="url(#t)"/><circle cx="16" cy="52" r="7" fill="url(#w)"/><circle cx="16" cy="52" r="2.2" fill="url(#k)" stroke="none"/><circle cx="48" cy="52" r="7" fill="url(#w)"/><circle cx="48" cy="52" r="2.2" fill="url(#k)" stroke="none"/>',
	"ballista": '<path d="M7 27 C18 8 46 8 57 27" fill="none" stroke="' + INK + '" stroke-width="8.0"/><path d="M7 27 C18 8 46 8 57 27" fill="none" stroke="#9b6537" stroke-width="4.6"/><path d="M7 27 L32 40 L57 27" fill="none" stroke="#f3e6c4" stroke-width="1.8"/><path d="M32 12 V48" fill="none" stroke="' + INK + '" stroke-width="7.800000000000001"/><path d="M32 12 V48" fill="none" stroke="#c59258" stroke-width="4.4"/><path d="M32 1 L26 13 H38 Z" fill="url(#s)"/><path d="M32 46 L18 61 M32 46 L46 61" fill="none" stroke="' + INK + '" stroke-width="7.0"/><path d="M32 46 L18 61 M32 46 L46 61" fill="none" stroke="#9b6537" stroke-width="3.6"/>',
	"cauldron": '<path d="M12 24 H52 C52 47 44 56 32 56 C20 56 12 47 12 24 Z" fill="url(#k)"/><rect x="8" y="19" width="48" height="8" rx="4" fill="url(#k)"/><path d="M17 19 C20 10 28 16 32 10 C36 16 45 11 47 19 Z" fill="url(#a)"/><path d="M52 30 C60 38 62 44 57 47 C52 44 52 38 52 30 Z" fill="url(#a)"/><path d="M18 56 L15 62 M46 56 L49 62" stroke="' + INK + '" stroke-width="5"/>',
	"dodge": '<path d="M12 50 C6 26 30 9 49 21" fill="none" stroke="' + INK + '" stroke-width="10.4"/><path d="M12 50 C6 26 30 9 49 21" fill="none" stroke="url(#m)" stroke-width="7.0"/><path d="M58 28 L38 28 L52 8 Z" fill="url(#m)"/><circle cx="34" cy="46" r="6" fill="url(#m)"/>',
	"siege": '<path d="M6 54 H58" stroke="' + INK + '" stroke-width="5"/><path d="M14 54 L26 22 L38 54 M20 40 H32" fill="none" stroke="' + INK + '" stroke-width="7"/><path d="M14 54 L26 22 L38 54 M20 40 H32" fill="none" stroke="#9b6537" stroke-width="3.6"/><path d="M26 30 L54 8" stroke="' + INK + '" stroke-width="7"/><path d="M26 30 L54 8" stroke="#c59258" stroke-width="3.6"/><circle cx="55" cy="10" r="6" fill="url(#k)"/><circle cx="14" cy="54" r="6" fill="url(#w)"/><circle cx="38" cy="54" r="6" fill="url(#w)"/>',
	"boot": '<path d="M18 6 H38 L36 30 C44 36 56 38 58 48 C59 53 55 54 50 54 H16 C12 54 11 50 12 46 Z" fill="url(#m)"/><path d="M12 54 H58 V59 H12 Z" fill="url(#k)"/><path d="M19 13 H36 M18 21 H35" stroke="' + INK + '" stroke-width="2.4" opacity=".55"/>',
	"spark": '<path d="M32 2 L37 27 L62 32 L37 37 L32 62 L27 37 L2 32 L27 27 Z" fill="url(#y)"/>',
	"lock": '<path d="M20 28 V20 C20 12 26 8 32 8 C38 8 44 12 44 20 V28" fill="none" stroke="' + INK + '" stroke-width="9"/><path d="M20 28 V20 C20 12 26 8 32 8 C38 8 44 12 44 20 V28" fill="none" stroke="#b9c3cb" stroke-width="4.6"/><rect x="12" y="28" width="40" height="30" rx="4" fill="url(#a)"/><circle cx="32" cy="40" r="4" fill="' + INK + '" stroke="none"/><path d="M32 42 V50" stroke="' + INK + '" stroke-width="3"/>',
	"info": '<circle cx="32" cy="32" r="27" fill="url(#b)"/><circle cx="32" cy="18" r="4" fill="#fff" stroke="none"/><path d="M32 28 V48" stroke="#fff" stroke-width="7" stroke-linecap="round"/>',
	"alert": '<path d="M32 4 L61 56 H3 Z" fill="url(#a)"/><path d="M32 20 V38" stroke="' + INK + '" stroke-width="6"/><circle cx="32" cy="47" r="3.6" fill="' + INK + '" stroke="none"/>',
	"wave": '<path d="M2 24 C8 18 14 18 20 24 C26 30 32 30 38 24 C44 18 50 18 56 24 C58 26 60 26 62 24 M2 40 C8 34 14 34 20 40 C26 46 32 46 38 40 C44 34 50 34 56 40 C58 42 60 42 62 40" fill="none" stroke="' + INK + '" stroke-width="8"/><path d="M2 24 C8 18 14 18 20 24 C26 30 32 30 38 24 C44 18 50 18 56 24 C58 26 60 26 62 24 M2 40 C8 34 14 34 20 40 C26 46 32 46 38 40 C44 34 50 34 56 40 C58 42 60 42 62 40" fill="none" stroke="#5a98d8" stroke-width="4"/>',
	"plague": '<path d="M32 6 C46 6 54 16 54 28 C54 36 50 40 46 42 V50 H18 V42 C14 40 10 36 10 28 C10 16 18 6 32 6 Z" fill="#b8c98a"/><path d="M18 26 C18 22 22 20 26 21 C29 22 29 30 26 33 C22 34 18 31 18 26 Z M46 26 C46 22 42 20 38 21 C35 22 35 30 38 33 C42 34 46 31 46 26 Z" fill="' + INK + '" stroke="none"/><path d="M24 50 V56 M32 50 V57 M40 50 V56" stroke="' + INK + '" stroke-width="2.6"/>',
	"fair": '<path d="M4 26 L32 6 L60 26 Z" fill="url(#r)"/><path d="M4 26 L18 16 L18 26 Z M32 6 L46 16 L46 26 L32 26 Z" fill="url(#p)" stroke-width="2"/><path d="M8 26 V56 M56 26 V56" stroke="' + INK + '" stroke-width="5"/><path d="M8 26 V56 M56 26 V56" stroke="#9b6537" stroke-width="2.6"/><path d="M4 26 C10 32 14 32 18 26 C22 32 28 32 32 26 C36 32 42 32 46 26 C50 32 56 32 60 26" fill="url(#p)"/><rect x="14" y="42" width="36" height="14" rx="2" fill="url(#w)"/><circle cx="24" cy="40" r="4" fill="url(#o)" stroke-width="1.6"/><circle cx="34" cy="40" r="4" fill="url(#g)" stroke-width="1.6"/><circle cx="44" cy="40" r="4" fill="url(#v)" stroke-width="1.6"/>',
	"road": '<path d="M24 4 C20 20 8 34 4 60 H30 C32 40 36 22 40 4 Z" fill="url(#n)"/><path d="M32 6 C30 18 24 34 20 58" fill="none" stroke="#fff3d6" stroke-width="2.6" stroke-dasharray="5 5"/><path d="M44 12 L58 8 L60 22" fill="none" stroke="#5a9a3a" stroke-width="3"/>',
	"portrait": '<path d="M6 64 C8 50 18 45 32 45 C46 45 56 50 58 64 Z" fill="url(#r)"/><path d="M20 47 C26 52 38 52 44 47 L46 52 C38 57 26 57 18 52 Z" fill="url(#a)" stroke-width="1.8"/><path d="M27 40 H37 V48 H27 Z" fill="#d9a77c"/><ellipse cx="20.5" cy="30" rx="3" ry="4.5" fill="#d9a77c"/><ellipse cx="43.5" cy="30" rx="3" ry="4.5" fill="#d9a77c"/><ellipse cx="32" cy="29" rx="11.5" ry="13.5" fill="url(#f)"/><path d="M20.5 30 C20.5 45 27 51 32 51 C37 51 43.5 45 43.5 30 C41 38 37 41 32 41 C27 41 23 38 20.5 30 Z" fill="url(#h)"/><path d="M25.5 36.5 C29 34 31 35 32 36.5 C33 35 35 34 38.5 36.5 C35 39 29 39 25.5 36.5 Z" fill="#3c2414" stroke-width="1.2"/><g stroke="none" fill="' + INK + '"><ellipse cx="27.5" cy="28.5" rx="1.6" ry="1.4"/><ellipse cx="36.5" cy="28.5" rx="1.6" ry="1.4"/></g><path d="M24.5 25 L30 24.4 M34 24.4 L39.5 25" stroke="#3c2414" stroke-width="2"/><path d="M32 29 L31 33.5 L33 33.5" fill="none" stroke="#9a6a48" stroke-width="1.4"/><path d="M18 22 C17 11 26 6 34 6 C45 6 50 13 48 21 C41 17 29 16 18 22 Z" fill="url(#r)"/><path d="M17.5 22.5 C28 16.5 41 16.5 48.5 20.5 L48 24 C40 20.5 28 20.5 18 26 Z" fill="#6a1a12" stroke-width="1.8"/><path d="M44 9 C50 4 56 6 58 10 C53 9 49 11 46 13 Z" fill="url(#p)" stroke-width="1.6"/><path d="M24 12 C28 9 32 8 36 8" fill="none" stroke="#fff" stroke-width="1.6" opacity=".45"/>',
	"troops": '<path d="M14 6 V40 M50 6 V40 M32 2 V30" stroke="' + INK + '" stroke-width="4"/><path d="M14 6 V40 M50 6 V40 M32 2 V30" stroke="#a37346" stroke-width="2"/><path d="M14 2 L16.5 9 H11.5 Z M50 2 L52.5 9 H47.5 Z M32 -2 L34.5 5 H29.5 Z" fill="url(#s)" stroke-width="1.4"/><g><path d="M3 64 C3 50 8 44 16 44 C24 44 29 50 29 64 Z" fill="url(#b)"/><ellipse cx="16" cy="36" rx="7" ry="8" fill="url(#f)"/><path d="M7 35 C7 26 11 22 16 22 C21 22 25 26 25 35 L28 35 C28 37 4 37 4 35 Z" fill="url(#s)"/></g><g><path d="M35 64 C35 50 40 44 48 44 C56 44 61 50 61 64 Z" fill="url(#g)"/><ellipse cx="48" cy="36" rx="7" ry="8" fill="url(#f)"/><path d="M39 35 C39 26 43 22 48 22 C53 22 57 26 57 35 L60 35 C60 37 36 37 36 35 Z" fill="url(#s)"/></g><g><path d="M16 64 C16 46 22 40 32 40 C42 40 48 46 48 64 Z" fill="url(#r)"/><path d="M26 44 L32 54 L38 44" fill="none" stroke="#e7b84f" stroke-width="2.4"/><ellipse cx="32" cy="30" rx="8.5" ry="9.5" fill="url(#f)"/><path d="M22 29 C22 18 26 13 32 13 C38 13 42 18 42 29 L46 29 C46 32 18 32 18 29 Z" fill="url(#s)"/><path d="M32 13 V29" stroke="#6d7983" stroke-width="1.4"/><g fill="' + INK + '" stroke="none"><circle cx="29" cy="32" r="1.2"/><circle cx="35" cy="32" r="1.2"/></g></g>',
	"tome": '<path d="M12 8 H50 C53 8 55 10 55 13 V56 C55 59 53 61 50 61 H12 Z" fill="url(#w)"/><path d="M12 8 V61 C9 61 7 59 7 56 V13 C7 10 9 8 12 8 Z" fill="#3a2414"/><path d="M50 12 H52 V57 H50 Z" fill="url(#p)" stroke-width="1.2"/><rect x="20" y="18" width="26" height="30" rx="3" fill="none" stroke="#e7b84f" stroke-width="2"/><path d="M33 22 L36 30 L44 30 L38 35 L40 43 L33 38 L26 43 L28 35 L22 30 L30 30 Z" fill="url(#a)" stroke-width="1.4"/><path d="M41 8 L47 8 L47 20 L44 17 L41 20 Z" fill="url(#r)" stroke-width="1.4"/><path d="M48 8 H55 V15 Z M48 61 H55 V54 Z" fill="url(#a)" stroke-width="1.4"/>',
	"clan": '<path d="M12 4 H52" stroke="' + INK + '" stroke-width="6"/><path d="M12 4 H52" stroke="#9b6537" stroke-width="3"/><path d="M15 5 H49 V58 L32 48 L15 58 Z" fill="url(#r)"/><path d="M19 9 H45 V52 L32 44 L19 52 Z" fill="none" stroke="#e7b84f" stroke-width="2"/><path d="M26 40 C24 34 26 30 29 28 C26 26 25 22 27 19 L30 22 C31 18 35 17 37 19 C39 17 42 19 41 22 C43 24 42 28 39 28 C41 31 41 35 38 38 L40 42 L36 40 L33 42 L31 39 Z" fill="url(#a)" stroke-width="1.4"/><circle cx="35" cy="22.5" r="1" fill="' + INK + '" stroke="none"/><circle cx="12" cy="4" r="3.4" fill="url(#a)"/><circle cx="52" cy="4" r="3.4" fill="url(#a)"/>',
	"camp": '<path d="M4 56 L22 22 L40 56 Z" fill="url(#p)"/><path d="M22 22 L16 56 H28 Z" fill="' + INK + '" stroke="none" opacity=".75"/><path d="M36 56 C36 48 40 46 44 40 C46 46 52 48 50 56 Z" fill="url(#o)"/><path d="M42 56 C42 52 44 50 45 48 C46 50 48 52 47 56 Z" fill="url(#y)" stroke="none"/><path d="M34 58 L56 54 M36 54 L58 58" stroke="#7a4a24" stroke-width="3"/>',
}
