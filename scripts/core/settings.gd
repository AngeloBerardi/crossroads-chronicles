extends Node
## Player settings, saved in user://settings.cfg

signal changed

const PATH := "user://settings.cfg"
var max_per_side := 400      # figures per side on the field (each figure may stand for more men)
var pixel_scale := 1         # 1 = sharp, 4 = chunky pixels
var outline := false
var shadows := true
var lang := "it"
var sfx_volume := 0.8
var music_volume := 0.6
var battle_speed := 1.0
var camera_invert := false

func _ready() -> void:
	load_cfg()
	if OS.has_feature("headless"):
		return
	if not FileAccess.file_exists(PATH):
		# first launch: lighter defaults on phones with few cores
		if OS.get_processor_count() <= 4:
			max_per_side = 250
			shadows = false

func load_cfg() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	if int(c.get_value("game", "version", 1)) < 2:
		# new realistic look: drop the old pixel and outline choices once
		c.set_value("video", "pixel_scale", 1)
		c.set_value("video", "outline", false)
	max_per_side = int(c.get_value("game", "max_per_side", max_per_side))
	pixel_scale = int(c.get_value("video", "pixel_scale", pixel_scale))
	outline = bool(c.get_value("video", "outline", outline))
	shadows = bool(c.get_value("video", "shadows", shadows))
	lang = str(c.get_value("game", "lang", lang))
	sfx_volume = float(c.get_value("audio", "sfx", sfx_volume))
	music_volume = float(c.get_value("audio", "music", music_volume))
	battle_speed = float(c.get_value("game", "battle_speed", battle_speed))
	camera_invert = bool(c.get_value("game", "camera_invert", camera_invert))

func save_cfg() -> void:
	var c := ConfigFile.new()
	c.set_value("game", "version", 2)
	c.set_value("game", "max_per_side", max_per_side)
	c.set_value("video", "pixel_scale", pixel_scale)
	c.set_value("video", "outline", outline)
	c.set_value("video", "shadows", shadows)
	c.set_value("game", "lang", lang)
	c.set_value("audio", "sfx", sfx_volume)
	c.set_value("audio", "music", music_volume)
	c.set_value("game", "battle_speed", battle_speed)
	c.set_value("game", "camera_invert", camera_invert)
	c.save(PATH)
	changed.emit()
