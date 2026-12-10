extends Node
## Sounds and music made in code (no audio files): clash of steel, volleys, horns, drums, clicks,
## and two short looping tunes (camp and battle) built from a small modal melody.

const RATE := 22050
var cache := {}
var players: Array = []
var music_player: AudioStreamPlayer
var current := ""

func _ready() -> void:
	for k in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	music_player = AudioStreamPlayer.new()
	add_child(music_player)
	# the tunes are not looped inside the stream: on some phones the app died exactly when the
	# battle tune wrapped around, so it is simply started again when it ends
	music_player.finished.connect(_music_again)

func _music_again() -> void:
	if current == "" or Settings.music_volume <= 0.01:
		return
	if Settings.battle_live:
		Settings.crumb("musica: ricomincia")
	music_player.play()

func play(name: String, vol := 1.0) -> void:
	if Settings.sfx_volume <= 0.01 or DisplayServer.get_name() == "headless":
		return
	if Settings.lean_battle and Settings.battle_live:
		return
	Settings.stage("suono " + name)
	if not cache.has(name):
		Settings.crumb("primo suono: " + name)
		cache[name] = _make(name)
	for p: AudioStreamPlayer in players:
		if not p.playing:
			p.stream = cache[name]
			p.volume_db = linear_to_db(clampf(vol * Settings.sfx_volume, 0.001, 1.0))
			p.pitch_scale = randf_range(0.92, 1.08)
			p.play()
			return

func music(name: String) -> void:
	if name == current or DisplayServer.get_name() == "headless":
		return
	current = name
	if name == "" or Settings.music_volume <= 0.01:
		music_player.stop()
		return
	var key := "music_" + name
	if not cache.has(key):
		cache[key] = _tune(name)
	music_player.stream = cache[key]
	music_player.volume_db = linear_to_db(Settings.music_volume * 0.5)
	music_player.play()

func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w

func _make(name: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	var d := PackedFloat32Array()
	match name:
		"clash":
			d.resize(int(RATE * 0.35))
			for i in d.size():
				var t := float(i) / RATE
				var env := exp(-t * 14.0)
				d[i] = (rng.randf_range(-1, 1) * 0.5 + sin(t * TAU * 2350.0) * 0.3 + sin(t * TAU * 3170.0) * 0.25) * env * 0.7
		"volley":
			d.resize(int(RATE * 0.9))
			var lp := 0.0
			for i in d.size():
				var t := float(i) / RATE
				lp = lerpf(lp, rng.randf_range(-1, 1), 0.08 + 0.2 * t)
				d[i] = lp * sin(PI * t / 0.9) * 1.4
		"horn":
			d.resize(int(RATE * 1.1))
			for i in d.size():
				var t := float(i) / RATE
				var f := 196.0 + 98.0 * smoothstep(0.0, 0.25, t)
				var env := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.8, 1.1, t))
				var ph := t * TAU * f
				d[i] = (sin(ph) * 0.5 + sin(ph * 2.0) * 0.25 + sin(ph * 3.0) * 0.12) * env * 0.6
		"drum":
			d.resize(int(RATE * 1.2))
			for i in d.size():
				var t := float(i) / RATE
				var tt := fmod(t, 0.4)
				d[i] = sin(tt * TAU * (90.0 - tt * 60.0)) * exp(-tt * 9.0) * 0.8
		"boom":
			# a stone against a wall: a low blow and the rubble after it
			d.resize(int(RATE * 0.9))
			var low := 0.0
			for i in d.size():
				var t := float(i) / RATE
				low = lerpf(low, rng.randf_range(-1, 1), 0.06)
				d[i] = sin(t * TAU * (62.0 - t * 30.0)) * exp(-t * 5.0) * 0.8 + low * exp(-t * 3.5) * 1.1
		"whoosh":
			d.resize(int(RATE * 0.22))
			var air := 0.0
			for i in d.size():
				var t := float(i) / RATE
				air = lerpf(air, rng.randf_range(-1, 1), 0.12 + 1.6 * t)
				d[i] = air * sin(PI * t / 0.22) * 0.9
		"clang":
			d.resize(int(RATE * 0.5))
			for i in d.size():
				var t := float(i) / RATE
				d[i] = (sin(t * TAU * 1480.0) * 0.4 + sin(t * TAU * 2230.0) * 0.3 + sin(t * TAU * 3550.0) * 0.2) * exp(-t * 9.0)
		"order":
			d.resize(int(RATE * 0.12))
			for i in d.size():
				var t := float(i) / RATE
				d[i] = sin(t * TAU * 660.0) * exp(-t * 30.0) * 0.4
		_:
			d.resize(int(RATE * 0.06))
			for i in d.size():
				var t := float(i) / RATE
				d[i] = sin(t * TAU * 900.0) * exp(-t * 60.0) * 0.35
	return _wav(d)

## A short dorian tune over a drone; battle = faster with drums.
func _tune(name: String) -> AudioStreamWAV:
	var battle := name == "battle"
	var bpm := 108.0 if battle else 76.0
	var beat := 60.0 / bpm
	var scale := [0, 2, 3, 5, 7, 9, 10, 12]
	var mel := [0, 2, 4, 3, 2, 1, 0, -1, 0, 4, 5, 4, 2, 3, 1, 0] if battle else [0, 2, 3, 2, 4, 3, 2, 0, 1, 2, 0, -1, 0, 2, 1, 0]
	var root := 146.83 if battle else 130.81
	var bars := mel.size()
	var total := int(RATE * beat * bars)
	var d := PackedFloat32Array()
	d.resize(total)
	for i in total:
		var t := float(i) / RATE
		var n := int(t / beat)
		var tn := t - n * beat
		var deg: int = mel[n % mel.size()]
		var semi: int = scale[posmod(deg, 7)]
		if deg < 0:
			semi -= 12
		elif deg >= 7:
			semi += 12
		var f := root * pow(2.0, semi / 12.0) * 2.0
		var env := smoothstep(0.0, 0.03, tn) * exp(-tn * (2.5 if battle else 1.6))
		var lead := (sin(t * TAU * f) * 0.6 + sin(t * TAU * f * 2.0) * 0.18 + sin(t * TAU * f * 3.0) * 0.08) * env
		var drone := (sin(t * TAU * root * 0.5) * 0.25 + sin(t * TAU * root * 0.75) * 0.12)
		var s := lead * 0.45 + drone * 0.35
		if battle:
			var tb := fmod(t, beat)
			var kick := sin(tb * TAU * (80.0 - tb * 50.0)) * exp(-tb * 10.0)
			var off := fmod(t + beat * 0.5, beat)
			s += kick * 0.45 + sin(off * TAU * 140.0) * exp(-off * 18.0) * 0.12
		d[i] = s * 0.6
	return _wav(d)
