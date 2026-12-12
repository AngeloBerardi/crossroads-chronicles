extends Node
## Player settings, saved in user://settings.cfg

signal changed

const PATH := "user://settings.cfg"
const L_CODES := ["it", "en", "es", "fr", "de", "pt"]  # come L.NAMES, che si carica dopo
var max_per_side := 400      # figures per side on the field (each figure may stand for more men)
var pixel_scale := 2         # size of the pixels of the optional pixel finish (1 = fine, 4 = chunky)
var outline := false
var pixel_art := false      # optional pixel finish over the open-air look (PixelArt)
var shadows := true
var lang := "it"
var toured := false          # the guided first steps on the map have been seen (or refused)
var sfx_volume := 0.8
var music_volume := 0.6
var battle_speed := 1.0
var camera_invert := false
var quality := 1             # 0 light, 1 medium, 2 high
var fps_cap := 0             # frames per second at most (0 = as many as the screen takes)
var show_fps := false
var render_scale := 1.0      # resolution of the 3D scenes (the menus stay sharp)
const FPS_CAPS := [30, 60, 0]
var _meter: Label
var lean_battle := false     # battle without sounds, banners over the platoons and minimap (crash hunt)
var in_battle := false       # written while a battle runs: if it is still set at launch, the app died in battle
var crashed := false
const QUALITY := [
	{"name": "Leggera", "figs": 180, "shadows": false, "trees": 0.45, "dust": false},
	{"name": "Media", "figs": 300, "shadows": true, "trees": 0.8, "dust": true},
	{"name": "Alta", "figs": 450, "shadows": true, "trees": 1.0, "dust": true}]

func _ready() -> void:
	renderer_boot_check()
	load_cfg()
	if OS.has_feature("headless"):
		return
	if not FileAccess.file_exists(PATH) and OS.has_feature("mobile"):
		fps_cap = 60   # a phone has no use for more, and runs much cooler
	if not FileAccess.file_exists(PATH):
		# first launch: phones start light or medium, computers high; a browser, in between
		if OS.has_feature("web"):
			fps_cap = 60
			apply_quality(1)
		elif OS.has_feature("mobile"):
			apply_quality(0 if OS.get_processor_count() <= 4 else 1)
		else:
			apply_quality(2)
	elif in_battle:
		# the app closed in the middle of a battle: step the graphics down and say so
		crashed = true
		apply_quality(quality - 1)
		mark_battle(false)
	apply_frame()

## the frame rate ceiling and the little counter in the corner
func apply_frame() -> void:
	if OS.has_feature("headless"):
		return
	Engine.max_fps = fps_cap
	if show_fps and _meter == null:
		var layer := CanvasLayer.new()
		layer.layer = 100
		add_child(layer)
		_meter = Label.new()
		_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_meter.add_theme_font_size_override("font_size", 15)
		_meter.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		_meter.add_theme_constant_override("outline_size", 5)
		_meter.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_meter.position = Vector2(-24, -20)
		layer.add_child(_meter)
		var tick := Timer.new()
		tick.wait_time = 0.5
		tick.autostart = true
		tick.timeout.connect(func():
			_meter.text = "%d fps" % int(Engine.get_frames_per_second())
			_meter.position = Vector2(_meter.get_viewport_rect().size.x * 0.5 - 24.0, _meter.get_viewport_rect().size.y - 20.0))
		layer.add_child(tick)
	elif not show_fps and _meter != null:
		_meter.get_parent().queue_free()
		_meter = null

## leaving the app on purpose in the middle of a battle is not a crash
var battle_live := false

func _notification(what: int) -> void:
	if not battle_live:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if in_battle:
			in_battle = false
			save_cfg()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if not in_battle:
			in_battle = true
			save_cfg()

## renderer choice: OpenGL (compatibility, default) or Vulkan (mobile). Godot reads user://renderer.cfg
## at start (project_settings_override), so a change needs the app to be reopened.
const RENDERER_CFG := "user://renderer.cfg"
const RENDERER_TRIAL := "user://renderer_trial.txt"

static func renderer_now() -> String:
	return "vulkan" if RenderingServer.get_current_rendering_method() != "gl_compatibility" else "opengl"

static func renderer_wanted() -> String:
	return "vulkan" if FileAccess.file_exists(RENDERER_CFG) else "opengl"

static func set_renderer(r: String) -> void:
	if r == "vulkan":
		var f := FileAccess.open(RENDERER_CFG, FileAccess.WRITE)
		f.store_string("[rendering]\n\nrenderer/rendering_method=\"mobile\"\nrenderer/rendering_method.mobile=\"mobile\"\n")
		f.close()
		var t := FileAccess.open(RENDERER_TRIAL, FileAccess.WRITE)
		t.store_string("0")
		t.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RENDERER_CFG))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RENDERER_TRIAL))

## if Vulkan never reaches the menu twice in a row, go back to OpenGL on its own
static func renderer_boot_check() -> void:
	if OS.has_feature("web") or not FileAccess.file_exists(RENDERER_TRIAL):
		return
	var n := int(FileAccess.get_file_as_string(RENDERER_TRIAL)) + 1
	if n >= 3:
		set_renderer("opengl")
		return
	var t := FileAccess.open(RENDERER_TRIAL, FileAccess.WRITE)
	t.store_string(str(n))
	t.close()

static func renderer_ok() -> void:
	if FileAccess.file_exists(RENDERER_TRIAL):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RENDERER_TRIAL))

func apply_quality(q: int) -> void:
	quality = clampi(q, 0, 2)
	var p: Dictionary = QUALITY[quality]
	max_per_side = int(p["figs"])
	shadows = bool(p["shadows"])
	save_cfg()

func trees() -> float:
	return float(QUALITY[quality]["trees"])

func dust() -> bool:
	return bool(QUALITY[quality]["dust"])

func mark_battle(on: bool) -> void:
	# a browser tab is closed without warning: "the app died in battle" would be always true there
	if OS.has_feature("headless") or OS.has_feature("web"):
		return
	in_battle = on
	battle_live = on
	if on and not crashed:
		# a fresh trace for each battle; after a crash the old one is kept to be read
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://battle_trace.txt"))
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://battle_stage.txt"))
	stage_start(on)
	save_cfg()

## the tail of the previous session's log (Godot keeps old logs in user://logs)
## one line in the battle trace, written and closed at once so it survives a hard crash
## the step the battle is on, overwritten in place at the start of a small file and flushed:
## after a hard crash it says which step of which frame was running
var stage_file: FileAccess
var stage_on := false

func stage(text: String) -> void:
	if not stage_on:
		return
	if stage_file == null:
		stage_file = FileAccess.open("user://battle_stage.txt", FileAccess.WRITE)
		if stage_file == null:
			stage_on = false
			return
	stage_file.seek(0)
	stage_file.store_string(("fotogramma %d: %s" % [Engine.get_process_frames(), text]).rpad(90) + "\n")
	stage_file.flush()

func stage_start(on: bool) -> void:
	stage_on = on and not OS.has_feature("headless")
	if not on and stage_file:
		stage_file.close()
		stage_file = null

static func last_stage() -> String:
	if not FileAccess.file_exists("user://battle_stage.txt"):
		return ""
	return FileAccess.get_file_as_string("user://battle_stage.txt").strip_edges()

## the battle trace with the newest line first (what matters after a crash is the end)
static func trace_newest(lines := 40) -> String:
	var tr := battle_trace(lines)
	if tr == "":
		return ""
	var a := tr.split("\n")
	a.reverse()
	return "\n".join(a)

## everything worth a screenshot after a crash: last step, newest trace lines, then the engine log
static func report() -> String:
	var out := ""
	var st := last_stage()
	if st != "":
		out += "ULTIMO PASSO PRIMA DELLA CHIUSURA\n" + st + "\n\n"
	var tr := trace_newest(40)
	if tr != "":
		out += "ULTIMA BATTAGLIA, DALLA RIGA PIU' RECENTE\n" + tr + "\n\n"
	return out + "REGISTRO DEL MOTORE\n" + last_log()

static func crumb(text: String) -> void:
	var p := "user://battle_trace.txt"
	var f := FileAccess.open(p, FileAccess.READ_WRITE if FileAccess.file_exists(p) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string("%d ms  %s\n" % [Time.get_ticks_msec(), text])
		f.close()

## the per-second trace of the last battle (written by the battle screen)
static func battle_trace(lines := 25) -> String:
	if not FileAccess.file_exists("user://battle_trace.txt"):
		return ""
	var all := FileAccess.get_file_as_string("user://battle_trace.txt").strip_edges().split("\n")
	return "\n".join(all.slice(maxi(0, all.size() - lines)))

static func last_log(lines := 70) -> String:
	var d := DirAccess.open("user://logs")
	if d == null:
		return "Nessun registro trovato."
	var best := ""
	var best_t := 0
	for f in d.get_files():
		if not f.ends_with(".log") or f == "godot.log":
			continue
		var t := FileAccess.get_modified_time("user://logs/" + f)
		if t > best_t:
			best_t = t
			best = f
	if best == "":
		best = "godot.log"
	var txt := FileAccess.get_file_as_string("user://logs/" + best)
	var all := txt.split("\n")
	var start := maxi(0, all.size() - lines)
	return best + "\n" + "\n".join(all.slice(start))

func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		# primo avvio: la lingua del telefono, se la sappiamo; gli strumenti restano in italiano
		if not OS.has_feature("headless") and OS.get_cmdline_user_args().is_empty():
			var device := OS.get_locale_language()
			lang = device if L_CODES.has(device) else "en"
		return
	var ver := int(c.get_value("game", "version", 1))
	if ver < 2:
		# new realistic look: drop the old pixel and outline choices once
		c.set_value("video", "pixel_scale", 1)
		c.set_value("video", "outline", false)
	quality = int(c.get_value("video", "quality", quality))
	in_battle = bool(c.get_value("run", "in_battle", false))
	if ver < 3 and OS.has_feature("mobile"):
		# battles crashed on some phones with shadows and many figures: start from medium
		c.set_value("video", "shadows", false)
		c.set_value("game", "max_per_side", 300)
		quality = 1
	if ver < 4:
		# pixel-art finish: start with slightly larger pixels (the soldiers stay readable)
		c.set_value("video", "pixel_scale", 2)
		c.set_value("video", "pixel_art", true)
	if ver < 5:
		# the open-air look: full resolution, no pixel finish, shadows from medium quality up
		c.set_value("video", "pixel_art", false)
		c.set_value("video", "shadows", quality >= 1)
	max_per_side = int(c.get_value("game", "max_per_side", max_per_side))
	pixel_scale = int(c.get_value("video", "pixel_scale", pixel_scale))
	outline = bool(c.get_value("video", "outline", outline))
	pixel_art = bool(c.get_value("video", "pixel_art", pixel_art))
	shadows = bool(c.get_value("video", "shadows", shadows))
	lang = str(c.get_value("game", "lang", lang))
	if not L_CODES.has(lang):
		lang = "it"
	sfx_volume = float(c.get_value("audio", "sfx", sfx_volume))
	music_volume = float(c.get_value("audio", "music", music_volume))
	battle_speed = float(c.get_value("game", "battle_speed", battle_speed))
	camera_invert = bool(c.get_value("game", "camera_invert", camera_invert))
	lean_battle = bool(c.get_value("video", "lean_battle", lean_battle))
	toured = bool(c.get_value("game", "toured", toured))
	# new in 0.4: on a phone the frame rate starts capped at 60
	fps_cap = int(c.get_value("video", "fps_cap", 60 if OS.has_feature("mobile") else 0))
	show_fps = bool(c.get_value("video", "show_fps", show_fps))
	render_scale = clampf(float(c.get_value("video", "render_scale", render_scale)), 0.5, 1.0)

func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("game", "version", 5)
	c.set_value("video", "quality", quality)
	c.set_value("run", "in_battle", in_battle)
	c.set_value("game", "max_per_side", max_per_side)
	c.set_value("video", "pixel_scale", pixel_scale)
	c.set_value("video", "outline", outline)
	c.set_value("video", "pixel_art", pixel_art)
	c.set_value("video", "shadows", shadows)
	c.set_value("game", "lang", lang)
	c.set_value("audio", "sfx", sfx_volume)
	c.set_value("audio", "music", music_volume)
	c.set_value("game", "battle_speed", battle_speed)
	c.set_value("game", "camera_invert", camera_invert)
	c.set_value("video", "lean_battle", lean_battle)
	c.set_value("game", "toured", toured)
	c.set_value("video", "fps_cap", fps_cap)
	c.set_value("video", "show_fps", show_fps)
	c.set_value("video", "render_scale", render_scale)
	c.save(PATH)
	changed.emit()
