class_name PixelArt
extends RefCounted
## The finish of the 3D views. By default a soft grade (shaders/grade.gdshader). Settings.pixel_art
## brings back the optional pixel finish: big pixels, crisp edges (shaders/pixel_post.gdshader) and a
## camera that moves by whole pixels, with the leftover fraction slid on screen.

## ramps: [hue, saturation, darkest lightness, lightest lightness, shades]
const RAMPS := [
	[0.30, 0.55, 0.10, 0.62, 8],   # grass and leaves
	[0.21, 0.50, 0.12, 0.72, 8],   # olive, dry grass, autumn
	[0.22, 0.20, 0.14, 0.70, 6],   # moss, sage, dusty green
	[0.08, 0.45, 0.08, 0.62, 8],   # earth, wood, leather
	[0.11, 0.55, 0.20, 0.86, 7],   # ochre, straw, gold, brass
	[0.04, 0.42, 0.25, 0.86, 6],   # skin
	[0.10, 0.05, 0.06, 0.97, 12],  # warm greys: ink, stone, plaster, snow
	[0.60, 0.12, 0.10, 0.88, 8],   # cool greys: steel, slate, fog
	[0.58, 0.48, 0.30, 0.90, 6],   # sky, water
	[0.63, 0.60, 0.10, 0.68, 7],   # blue cloth (first army)
	[0.00, 0.62, 0.10, 0.64, 7],   # red cloth (second army)
	[0.82, 0.35, 0.10, 0.60, 4],   # purple, dusk
	[0.47, 0.40, 0.12, 0.58, 4],   # teal, deep water
]

static var _lut: ImageTexture
static var _palette: PackedColorArray

static func palette() -> PackedColorArray:
	if not _palette.is_empty():
		return _palette
	var out := PackedColorArray()
	for r in RAMPS:
		var n: int = r[4]
		for i in n:
			var t := float(i) / float(n - 1)
			# hue shift: dark shades lean to blue/purple, light shades to yellow
			var h: float = r[0] + lerpf(0.045, -0.03, t) * (1.0 if r[1] > 0.2 else 0.4)
			# shades of the middle are the most saturated
			var s: float = r[1] * (0.7 + 0.45 * sin(t * PI))
			var l: float = lerpf(r[2], r[3], t)
			out.append(_hsl(fposmod(h, 1.0), clampf(s, 0, 1), l))
	_palette = out
	return out

static func _hsl(h: float, s: float, l: float) -> Color:
	var q := l * (1.0 + s) if l < 0.5 else l + s - l * s
	var p := 2.0 * l - q
	return Color(_hue(p, q, h + 1.0 / 3.0), _hue(p, q, h), _hue(p, q, h - 1.0 / 3.0))

static func _hue(p: float, q: float, t: float) -> float:
	t = fposmod(t, 1.0)
	if t < 1.0 / 6.0: return p + (q - p) * 6.0 * t
	if t < 0.5: return q
	if t < 2.0 / 3.0: return p + (q - p) * (2.0 / 3.0 - t) * 6.0
	return p

## colour in a perceptual space (OKLab), so "nearest" looks nearest to the eye
static func _lab(c: Color) -> Vector3:
	var r := _lin(c.r); var g := _lin(c.g); var b := _lin(c.b)
	var l := pow(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b, 1.0 / 3.0)
	var m := pow(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b, 1.0 / 3.0)
	var s := pow(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
		1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
		0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)

static func _lin(x: float) -> float:
	return x / 12.92 if x <= 0.04045 else pow((x + 0.055) / 1.055, 2.4)

## the lookup table: 16 steps of red across, 16 of green down, blue in 16 blocks across
static func lut() -> ImageTexture:
	if _lut:
		return _lut
	# built once (a fraction of a second on a phone), then kept on disk; the name changes with the palette
	var pal := palette()
	var cache := "user://pixel_lut_%d.png" % hash(pal)
	if FileAccess.file_exists(cache):
		var saved := Image.load_from_file(cache)
		if saved and saved.get_width() == 256 and saved.get_height() == 16:
			_lut = ImageTexture.create_from_image(saved)
			return _lut
	var labs: Array[Vector3] = []
	for c in pal:
		labs.append(_lab(c))
	var img := Image.create(256, 16, false, Image.FORMAT_RGB8)
	for b in 16:
		for g in 16:
			for r in 16:
				var q := _lab(Color(r / 15.0, g / 15.0, b / 15.0))
				var best := 0
				var bd := 1e9
				for i in labs.size():
					var d := q.distance_squared_to(labs[i])
					if d < bd:
						bd = d
						best = i
				img.set_pixel(r + b * 16, g, pal[best])
	img.save_png(cache)
	_lut = ImageTexture.create_from_image(img)
	return _lut

## put the finish on a SubViewportContainer (call once, after it is added and its shrink is set):
## normally the soft grade of the open-air look; with Settings.pixel_art the optional pixel finish
static func apply(svc: SubViewportContainer) -> void:
	RenderingServer.global_shader_parameter_set("focus", Vector4.ZERO)   # the map sets it again
	RenderingServer.global_shader_parameter_set("presence_rect", Vector4.ZERO)   # the battle sets it again
	RenderingServer.global_shader_parameter_set("sight", Vector4.ZERO)
	var m := ShaderMaterial.new()
	if not Settings.pixel_art:
		if Settings.quality == 0:
			svc.material = null
			return
		m.shader = preload("res://shaders/grade.gdshader")
		svc.material = m
		svc.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		return
	m.shader = preload("res://shaders/pixel_post.gdshader")
	# flat painted colour: no weave and no fixed palette (both still available: `strength`, `dither`)
	m.set_shader_parameter("strength", 0.0)
	m.set_shader_parameter("dither", 0.0)
	var sharp := svc.stretch_shrink <= 1
	m.set_shader_parameter("edge", 0.14 if sharp else 0.26)
	m.set_shader_parameter("shine", 0.1 if sharp else 0.2)
	svc.material = m
	svc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# one big pixel of margin on every side, so the sub-pixel slide never shows an empty edge
	var mg := float(svc.stretch_shrink)
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.offset_left = -mg; svc.offset_top = -mg
	svc.offset_right = mg; svc.offset_bottom = mg
	svc.set_meta("px_base", Vector2(-mg, -mg))

## the size of the 3D picture: full resolution, or big pixels with the optional pixel finish
static func shrink(extra := 0) -> int:
	return clampi(Settings.pixel_scale + extra, 1, 6) if Settings.pixel_art else 1

## after the camera has been placed (look_at done): move it by whole pixels of the small image and
## slide the picture by the leftover, so still things stay on the same pixels while the view pans.
## `focus` = distance from the camera to what it looks at.
static func snap(cam: Camera3D, svc: SubViewportContainer, focus: float) -> void:
	if not svc.has_meta("px_base"):
		return
	var base: Vector2 = svc.get_meta("px_base")
	var k := float(svc.stretch_shrink)
	var vh := svc.size.y / k
	if k < 2.0 or vh < 2.0:
		svc.position = base
		return
	var px := 2.0 * focus * tan(deg_to_rad(cam.fov) * 0.5) / vh
	var b := cam.transform.basis
	var x := b.x.dot(cam.position) / px
	var y := b.y.dot(cam.position) / px
	var fx := x - roundf(x)
	var fy := y - roundf(y)
	cam.position -= (b.x * fx + b.y * fy) * px
	svc.position = base + Vector2(-fx, fy) * k

## screen point -> point in the small image, and back (they account for the margin and the slide)
static func to_view(svc: SubViewportContainer, screen: Vector2) -> Vector2:
	return (screen - svc.position) / float(svc.stretch_shrink)

static func to_screen(svc: SubViewportContainer, view: Vector2) -> Vector2:
	return view * float(svc.stretch_shrink) + svc.position
