class_name Loading
extends Control
## The waiting page: the painted field of the two armies, the title of the game on the sky, and at the
## foot a brass bar that fills while the next screen is built, with a tip for the battle.
## The same drawing, standing still, is the picture shown while the game starts
## (assets/art/boot.png, rebuilt with tools/make_boot.gd).

const PHRASES := {"world": "Si spiegano le mappe…", "battle": "Si schierano le compagnie…",
	"duel": "Si affilano le lame…", "menu": "Si torna al crocevia…"}
## short advice, one at a time; every line is translated
const TIPS := [
	"Le picche schierate nelle prime file fermano le cariche di cavalleria e tengono la linea.",
	"Prendi il fianco e le spalle: un plotone attaccato di lato cede molto prima.",
	"Tieni una riserva: i plotoni freschi decidono lo scontro quando gli altri sono stanchi.",
	"Tieni le alture: chi sta in alto ha il vantaggio.",
	"Un plotone che perde troppi uomini fugge, e la paura si propaga ai vicini.",
	"Cerchio e quadrato non hanno fianchi scoperti: il quadrato ferma anche i cavalli.",
	"Trascina il dito con un plotone scelto per disegnare la linea di battaglia.",
	"Non stancare gli uomini prima dello scontro: la corsa costa fiato.",
	"Ogni giorno la compagnia paga gli uomini e consuma viveri: tieni d'occhio le scorte.",
	"Il libro del mercante mostra dove le merci rendono di più.",
]
const NIGHT := Color(0.11, 0.08, 0.06)
const BRASS := Color(0.85, 0.66, 0.29)
const BRASS_L := Color(0.96, 0.80, 0.42)
const PARCH := Color(0.93, 0.87, 0.72)
## where the title stands in the painting (pixels of the 1344 x 756 original)
const ART := Vector2(1344.0, 756.0)
const TITLE_AT := Rect2(262.0, 30.0, 820.0, 208.0)

var phrase := ""
var still := false           # the start picture: nothing moves
var opened := false          # the new screen has been built: leave as soon as it is ready
var t := 0.0
var _frames := 0
var _born := Time.get_ticks_msec()
var _fading := false
var _fill := 0.0
var _tip := 0
var _bg: Texture2D
var _title: Texture2D

## screenshot and test tools change screens in one step: no waiting page for them
static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().is_empty()

static func over(host: Node, kind: String) -> Loading:
	var layer := CanvasLayer.new()
	layer.layer = 90
	host.add_child(layer)
	var page := Loading.new()
	page.phrase = L.t(PHRASES[kind])
	layer.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return page

func _ready() -> void:
	UI.fonts()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = load("res://assets/art/brand/loading_bg.jpg")
	_title = load("res://assets/art/brand/loading_title.png")
	_tip = 0 if still else randi() % TIPS.size()
	if still:
		_fill = 0.3

func _process(delta: float) -> void:
	if still:
		return
	var d := minf(delta, 0.05)
	var before := int(t / 4.5)
	t += d
	_tip = (_tip + int(t / 4.5) - before) % TIPS.size()
	queue_redraw()
	if _fading:
		_fill = 1.0
		modulate.a -= d * 3.5
		if modulate.a <= 0.0:
			get_parent().queue_free()
		return
	# the bar creeps towards nine tenths, then runs to the end when the screen is in
	if opened:
		_fill = minf(1.0, _fill + d * 2.5)
	else:
		_fill += (0.88 - _fill) * d * 0.9
	if not opened:
		return
	_frames += 1
	# the map keeps building its land after the screen is in: wait for it, but never for ever
	var tiles: Variant = Game.screen.get("tiles") if is_instance_valid(Game.screen) else null
	var ready_now: bool = not (tiles is Object) or tiles.busy() == 0
	if (_frames > 4 and t > 0.5 and ready_now and _fill >= 0.99) or Time.get_ticks_msec() - _born > 8000:
		_fading = true

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	# the painting covers the screen; it is anchored at the top so that the title always stays in view
	var k := maxf(w / ART.x, h / ART.y) * (1.0 + (0.0 if still else minf(t, 12.0) * 0.0025))
	var origin := Vector2((w - ART.x * k) * 0.5, 0.0)
	if _bg:
		draw_texture_rect(_bg, Rect2(origin, ART * k), false)
	if _title:
		draw_texture_rect(_title, Rect2(origin + TITLE_AT.position * k, TITLE_AT.size * k), false)
	# the dark foot where the bar stands
	var top := h * 0.74
	var band := PackedVector2Array([Vector2(0, top), Vector2(w, top), Vector2(w, h), Vector2(0, h)])
	draw_polygon(band, PackedColorArray([Color(NIGHT, 0.0), Color(NIGHT, 0.0), Color(NIGHT, 0.96), Color(NIGHT, 0.96)]))
	_foot(w, h)

## heading, bar and tip
func _foot(w: float, h: float) -> void:
	var cx := w * 0.5
	var head := (L.t("Caricamento") + "…").to_upper()
	if phrase != "":
		head += "  " + phrase.trim_suffix("…").to_upper()
	var hs := int(clampf(h * 0.034, 15.0, 30.0))
	var hw := UI.TITLE.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	var hy := h * 0.835
	draw_string(UI.TITLE, Vector2(cx - hw * 0.5 + 1.5, hy + 2.0), head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, Color(0, 0, 0, 0.7))
	draw_string(UI.TITLE, Vector2(cx - hw * 0.5, hy), head, HORIZONTAL_ALIGNMENT_LEFT, -1, hs, PARCH)
	var ly := hy - hs * 0.32
	var gap := hs * 0.7
	for side in [-1.0, 1.0]:
		var x0: float = cx + side * (hw * 0.5 + gap)
		var x1: float = cx + side * (hw * 0.5 + gap + w * 0.12)
		draw_line(Vector2(x0, ly), Vector2(x1, ly), Color(BRASS, 0.7), 1.2, true)
		_diamond(Vector2(x1 - side * 4.0, ly), 3.0, BRASS)
	# the bar
	var bw := minf(w * 0.56, 720.0)
	var bh := clampf(h * 0.034, 18.0, 30.0)
	var by := h * 0.875
	var r := Rect2(cx - bw * 0.5, by, bw, bh)
	draw_rect(r.grow(5.0), BRASS.darkened(0.55))
	draw_rect(r.grow(3.5), BRASS)
	draw_rect(r.grow(2.0), Color(0.07, 0.05, 0.04))
	draw_rect(r, Color(0.14, 0.11, 0.08))
	var fw := r.size.x * clampf(_fill, 0.0, 1.0)
	if fw > 1.0:
		var f := Rect2(r.position, Vector2(fw, r.size.y))
		draw_polygon(PackedVector2Array([f.position, f.position + Vector2(f.size.x, 0), f.end, f.position + Vector2(0, f.size.y)]),
			PackedColorArray([BRASS_L, BRASS_L, BRASS.darkened(0.35), BRASS.darkened(0.35)]))
		draw_rect(Rect2(f.position + Vector2(0, 2), Vector2(f.size.x, f.size.y * 0.22)), Color(1, 1, 0.85, 0.28))
	# the brass ends of the frame
	for side in [-1.0, 1.0]:
		var ex: float = (r.position.x - 6.0) if side < 0.0 else (r.end.x + 6.0)
		var c := Vector2(ex, by + bh * 0.5)
		_diamond(c, bh * 0.72, BRASS.darkened(0.2))
		_diamond(c, bh * 0.5, Color(0.07, 0.05, 0.04))
		_diamond(c, bh * 0.28, BRASS_L)
		draw_arc(c + Vector2(side * bh * 0.55, 0), bh * 0.42, PI * (0.5 if side < 0.0 else -0.5), PI * (1.5 if side < 0.0 else 0.5), 14, Color(BRASS, 0.9), 1.6, true)
	# the tip
	var ts := int(clampf(h * 0.028, 13.0, 24.0))
	var tip := L.t("Consiglio") + ": " + L.t(TIPS[_tip])
	var tw := minf(w * 0.82, 1000.0)
	var ty := by + bh + ts * 1.7
	var font := UI.BODY
	draw_multiline_string(font, Vector2(cx - tw * 0.5 + 1.0, ty + 1.5), tip, HORIZONTAL_ALIGNMENT_CENTER, tw, ts, 2, Color(0, 0, 0, 0.7))
	draw_multiline_string(font, Vector2(cx - tw * 0.5, ty), tip, HORIZONTAL_ALIGNMENT_CENTER, tw, ts, 2, Color(PARCH, 0.92))

func _diamond(c: Vector2, s: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)]), col)
