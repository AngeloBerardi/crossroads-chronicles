class_name Loading
extends Control
## The waiting page: a brass compass with a swinging needle over a road of five landmarks that light
## up one after another. The same drawing, standing still, is the picture shown while the game starts
## (assets/art/boot.png, rebuilt with tools/make_boot.gd).

const PHRASES := {"world": "Si spiegano le mappe…", "battle": "Si schierano le compagnie…",
	"duel": "Si affilano le lame…", "menu": "Si torna al crocevia…"}
const ROAD := ["tent", "horse", "banner", "ship", "castle"]
const NIGHT := Color(0.11, 0.08, 0.06)
const BRASS := Color(0.85, 0.66, 0.29)
const PARCH := Color(0.93, 0.87, 0.72)

var phrase := ""
var still := false           # the start picture: nothing moves, every landmark lit
var opened := false          # the new screen has been built: leave as soon as it is ready
var t := 0.0
var _frames := 0
var _born := Time.get_ticks_msec()
var _fading := false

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

func _process(delta: float) -> void:
	if still:
		return
	var d := minf(delta, 0.05)
	t += d
	queue_redraw()
	if _fading:
		modulate.a -= d * 3.5
		if modulate.a <= 0.0:
			get_parent().queue_free()
		return
	if not opened:
		return
	_frames += 1
	# the map keeps building its land after the screen is in: wait for it, but never for ever
	var tiles: Variant = Game.screen.get("tiles") if is_instance_valid(Game.screen) else null
	var ready_now: bool = not (tiles is Object) or tiles.busy() == 0
	if (_frames > 4 and t > 0.5 and ready_now) or Time.get_ticks_msec() - _born > 8000:
		_fading = true

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	var c := Vector2(w * 0.5, h * 0.36)
	var r := h * 0.19
	for k in 6:
		draw_circle(c, r * (2.1 - k * 0.18), Color(0.55, 0.36, 0.16, 0.022))
	_compass(c, r)
	var title := "Crossroads Chronicles"
	var fs := int(h * 0.072)
	var tw := UI.TITLE.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(UI.TITLE, Vector2((w - tw) * 0.5 + 2.0, h * 0.66 + 3.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6))
	draw_string(UI.TITLE, Vector2((w - tw) * 0.5, h * 0.66), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, PARCH)
	_road(Vector2(w * 0.5, h * 0.79), h)
	if phrase != "":
		var ps := int(h * 0.036)
		var pw := UI.BODY.get_string_size(phrase, HORIZONTAL_ALIGNMENT_LEFT, -1, ps).x
		draw_string(UI.BODY, Vector2((w - pw) * 0.5, h * 0.93), phrase, HORIZONTAL_ALIGNMENT_LEFT, -1, ps, Color(PARCH, 0.8))

func _compass(c: Vector2, r: float) -> void:
	draw_arc(c, r, 0.0, TAU, 96, BRASS.darkened(0.45), r * 0.14, true)
	draw_arc(c, r, 0.0, TAU, 96, BRASS, r * 0.07, true)
	draw_arc(c, r * 0.83, 0.0, TAU, 96, Color(BRASS, 0.5), r * 0.012, true)
	for k in 32:
		var v := Vector2.from_angle(k * TAU / 32.0)
		draw_line(c + v * r * (0.84 if k % 4 == 0 else 0.88), c + v * r * 0.92, Color(PARCH, 0.6), r * 0.014, true)
	var turn := 0.0 if still else t * 0.18
	for k in 8:
		var a := turn + k * PI / 4.0 + (PI / 4.0 if k < 4 else 0.0)
		_point(c, a, r * (0.5 if k < 4 else 0.74), r * 0.11, BRASS.darkened(0.25 if k < 4 else 0.0))
	var swing := -0.45 if still else sin(t * 2.3) * 0.55 + sin(t * 0.9) * 0.3
	_point(c, swing - PI * 0.5, r * 0.8, r * 0.1, Color(0.76, 0.22, 0.15))
	_point(c, swing + PI * 0.5, r * 0.8, r * 0.1, PARCH)
	draw_circle(c, r * 0.1, BRASS.darkened(0.4))
	draw_circle(c, r * 0.06, BRASS.lightened(0.2))

## one point of a star: two facets, one in light and one in shade
func _point(c: Vector2, a: float, length: float, half: float, col: Color) -> void:
	var v := Vector2.from_angle(a)
	var n := v.orthogonal() * half
	var tip := c + v * length
	draw_colored_polygon(PackedVector2Array([c, c + n, tip]), col)
	draw_colored_polygon(PackedVector2Array([c, tip, c - n]), col.darkened(0.32))

func _road(c: Vector2, h: float) -> void:
	var gap := h * 0.14
	var s := h * 0.072
	var step := t * 2.4
	for k in range(-24, 25):
		var x := c.x + k * gap / 12.0
		var done := still or fmod(float(k + 24) / 12.0, 5.0) < fmod(step, 5.0)
		draw_circle(Vector2(x, c.y + s * 0.72), h * 0.0035, Color(BRASS, 0.9 if done else 0.25))
	for i in ROAD.size():
		var lit := still or int(step) % ROAD.size() == i
		var hop := 0.0 if still or not lit else sin(fmod(step, 1.0) * PI) * s * 0.3
		var big := s * (1.18 if lit and not still else 1.0)
		var at := Vector2(c.x + (i - 2) * gap - big * 0.5, c.y - big * 0.5 - hop)
		Glyph.paint(self, ROAD[i], at, big, Color(1, 1, 1, 1.0 if lit else 0.32))
