class_name Look
extends RefCounted
## The air of the 3D scenes (menu, battle, campaign map): time of day and weather decide the sun, the
## blue of the shade, the sky and its clouds, the haze of distance and the wind. Everything is handed
## to the shaders as global parameters (shaders/air.gdshaderinc, shaders/sky.gdshader).

const INK := Color(0.09, 0.06, 0.05)

## keyframes of the day: [hour, sun height (degrees), sun, shade, sky top, horizon, haze, glow, rim]
const DAY := [
	[0.0, 48.0, Color(0.46, 0.58, 0.90), Color(0.27, 0.35, 0.62), Color(0.03, 0.06, 0.18), Color(0.15, 0.24, 0.44), Color(0.14, 0.22, 0.40), Color(0.24, 0.34, 0.60), Color(0.35, 0.50, 0.95)],
	[4.6, 44.0, Color(0.48, 0.58, 0.88), Color(0.30, 0.36, 0.62), Color(0.07, 0.11, 0.28), Color(0.30, 0.32, 0.55), Color(0.26, 0.30, 0.50), Color(0.45, 0.38, 0.60), Color(0.40, 0.50, 0.90)],
	[6.2, 14.0, Color(1.02, 0.74, 0.60), Color(0.55, 0.54, 0.76), Color(0.34, 0.50, 0.80), Color(0.99, 0.78, 0.66), Color(0.82, 0.70, 0.74), Color(1.0, 0.74, 0.55), Color(0.80, 0.55, 0.50)],
	[8.5, 33.0, Color(1.06, 0.98, 0.82), Color(0.57, 0.69, 0.82), Color(0.25, 0.54, 0.89), Color(0.77, 0.91, 0.96), Color(0.62, 0.79, 0.92), Color(0.96, 0.95, 0.82), Color(0.55, 0.66, 0.60)],
	[13.0, 54.0, Color(1.05, 1.01, 0.89), Color(0.56, 0.70, 0.83), Color(0.17, 0.47, 0.90), Color(0.70, 0.88, 0.98), Color(0.60, 0.79, 0.95), Color(0.92, 0.95, 0.92), Color(0.50, 0.64, 0.66)],
	[16.5, 30.0, Color(1.10, 0.93, 0.66), Color(0.56, 0.62, 0.80), Color(0.26, 0.48, 0.84), Color(0.95, 0.88, 0.72), Color(0.74, 0.77, 0.84), Color(1.0, 0.84, 0.54), Color(0.75, 0.62, 0.38)],
	[18.4, 16.0, Color(1.16, 0.78, 0.44), Color(0.52, 0.49, 0.74), Color(0.29, 0.40, 0.74), Color(1.0, 0.74, 0.45), Color(0.80, 0.64, 0.66), Color(1.0, 0.68, 0.34), Color(1.0, 0.62, 0.28)],
	[19.8, 8.0, Color(1.08, 0.56, 0.40), Color(0.45, 0.40, 0.68), Color(0.20, 0.24, 0.56), Color(0.98, 0.52, 0.40), Color(0.58, 0.42, 0.60), Color(1.0, 0.46, 0.28), Color(0.95, 0.45, 0.35)],
	[21.2, 38.0, Color(0.50, 0.56, 0.90), Color(0.29, 0.34, 0.60), Color(0.05, 0.09, 0.24), Color(0.24, 0.28, 0.52), Color(0.20, 0.25, 0.46), Color(0.34, 0.34, 0.62), Color(0.38, 0.50, 0.95)],
	[24.0, 48.0, Color(0.46, 0.58, 0.90), Color(0.27, 0.35, 0.62), Color(0.03, 0.06, 0.18), Color(0.15, 0.24, 0.44), Color(0.14, 0.22, 0.40), Color(0.24, 0.34, 0.60), Color(0.35, 0.50, 0.95)],
]

## grass colours per biome (green, autumn, snow): deep, bright, golden
static func grass(biome: String, clima := 0) -> Array:
	match biome:
		"snow": return [Color(0.56, 0.62, 0.48), Color(0.70, 0.73, 0.56), Color(0.80, 0.76, 0.56)]
	if clima > 0 and clima < CLIMA_GRASS.size():
		return CLIMA_GRASS[clima]
	match biome:
		"autumn": return [Color(0.46, 0.50, 0.18), Color(0.68, 0.60, 0.21), Color(0.76, 0.50, 0.22)]
	return [Color(0.25, 0.47, 0.18), Color(0.48, 0.65, 0.19), Color(0.78, 0.67, 0.28)]

## the same, for the lands of other climates (the index is Mappa.biome): temperate (not used: the
## three above), mediterranean, boreal, tundra, steppe, desert, savannah, rainforest
const CLIMA_GRASS := [[], [Color(0.34, 0.38, 0.14), Color(0.52, 0.50, 0.20), Color(0.82, 0.70, 0.32)],
	[Color(0.12, 0.28, 0.14), Color(0.20, 0.38, 0.20), Color(0.45, 0.50, 0.28)],
	[Color(0.34, 0.35, 0.22), Color(0.46, 0.45, 0.30), Color(0.60, 0.52, 0.36)],
	[Color(0.56, 0.50, 0.20), Color(0.72, 0.62, 0.27), Color(0.86, 0.72, 0.36)],
	[Color(0.82, 0.62, 0.30), Color(0.90, 0.72, 0.40), Color(0.95, 0.80, 0.50)],
	[Color(0.60, 0.46, 0.15), Color(0.74, 0.58, 0.22), Color(0.86, 0.70, 0.30)],
	[Color(0.05, 0.24, 0.07), Color(0.12, 0.38, 0.10), Color(0.30, 0.50, 0.15)]]

static func _lin(c: Color) -> Vector3:
	return Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2))

static func _glob(name: String, v: Variant) -> void:
	RenderingServer.global_shader_parameter_set(name, v)

static func sun_vector(hour: float, height_deg: float) -> Vector3:
	# the sun swings from the left of the usual view to its right, never straight behind the scene
	var t := clampf((hour - 6.0) / 14.0, 0.0, 1.0)
	var az := lerpf(-1.9, 1.9, t)   # 0 = behind the camera of the usual view (+z)
	if hour > 20.5 or hour < 5.0:
		az = -0.8
	var h := deg_to_rad(height_deg)
	return Vector3(sin(az) * cos(h), sin(h), cos(az) * cos(h)).normalized()

## set the whole air for an hour of the day; `map` = the far-seeing campaign map
static func apply(hour: float, weather := "Sereno", map := false, sun: DirectionalLight3D = null, env: Environment = null) -> void:
	hour = fposmod(hour, 24.0)
	var i := 0
	while i < DAY.size() - 2 and hour >= float(DAY[i + 1][0]):
		i += 1
	var a: Array = DAY[i]
	var b: Array = DAY[i + 1]
	var t := clampf((hour - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	var height := lerpf(a[1], b[1], t)
	var c: Array = []
	for k in range(2, 9):
		c.append((a[k] as Color).lerp(b[k], t))
	var night := clampf(maxf((hour - 20.0) / 1.2, (5.6 - hour) / 1.0), 0.0, 1.0)
	var sun_c: Color = c[0]
	var shade_c: Color = c[1]
	var top: Color = c[2]
	var low: Color = c[3]
	var haze: Color = c[4]
	var glow: Color = c[5]
	var rim: Color = c[6]
	# the campaign map must stay readable even in the dead of night
	if map and night > 0.0:
		sun_c = sun_c.lerp(Color(0.72, 0.80, 1.0), 0.45 * night)
		shade_c = shade_c.lerp(Color(0.48, 0.58, 0.86), 0.45 * night)
	if map:
		shade_c = shade_c.lerp(Color.WHITE, 0.07)
	var cover := 0.44
	var cloud_shadow := 0.62
	var cloud_lit := Color(1, 1, 1).lerp(sun_c, 0.55).lerp(glow, 0.12).lerp(low, night)
	var cloud_dim := low.lerp(top, 0.45).lerp(Color(0.62, 0.68, 0.82), 0.35 * (1.0 - night))
	var start := 150.0 if map else 105.0
	var density := 0.0011 if map else 0.0026
	var most := 0.86 if map else 0.80
	var windy := 1.0
	var overcast := weather == "Pioggia" or weather == "Nuvoloso" or weather == "Neve" or weather == "Temporale"
	if overcast:
		var grey := Color(0.72, 0.76, 0.82) * (1.0 - night * 0.6)
		grey.a = 1.0
		sun_c = sun_c.lerp(grey * 1.08, 0.75)
		shade_c = shade_c.lerp(Color(0.60, 0.65, 0.74), 0.55)
		top = top.lerp(grey.darkened(0.2), 0.8)
		low = low.lerp(grey, 0.75)
		haze = haze.lerp(grey.darkened(0.06), 0.8)
		glow = glow.lerp(grey, 0.7)
		rim = rim.darkened(0.5)
		cloud_lit = grey.lightened(0.15)
		cloud_dim = grey.darkened(0.25)
		cover = 0.66
		cloud_shadow = 0.35
		density *= 1.6
		windy = 1.6
		if weather == "Pioggia" or weather == "Temporale":
			windy = 2.0
			# wet and heavy: the light drops, the colours go cold
			sun_c = Color(sun_c.r * 0.74, sun_c.g * 0.78, sun_c.b * 0.86)
			shade_c = Color(shade_c.r * 0.76, shade_c.g * 0.80, shade_c.b * 0.88)
			haze = haze.darkened(0.14)
			low = low.darkened(0.14)
			density *= 1.3
		if weather == "Neve":
			haze = haze.lightened(0.12)
			density *= 1.2
	if weather == "Nebbia":
		haze = haze.lerp(Color(0.80, 0.83, 0.85), 0.7)
		start = 40.0 if map else 14.0
		density = 0.006 if map else 0.017
		most = 0.93
		cover = 0.6
	_glob("sun_col", _lin(sun_c) * 0.92)
	_glob("shade_col", _lin(shade_c))
	_glob("rim_col", _lin(rim))
	_glob("fog_col", _lin(haze))
	_glob("glow_col", _lin(glow))
	_glob("sky_top", _lin(top))
	_glob("sky_low", _lin(low))
	_glob("cloud_lit", _lin(cloud_lit))
	_glob("cloud_dim", _lin(cloud_dim))
	_glob("cloud_cover", cover)
	_glob("cloud_amt", cloud_shadow * (1.0 - night * 0.7))
	_glob("fog_par", Vector4(start, density, most, 0.004 if map else 0.012))
	_glob("night", night)
	var dir := sun_vector(hour, height)
	_glob("sun_dir", dir)
	_glob("wind", Vector4(0.86, 0.51, windy, 0.0))
	if sun and is_instance_valid(sun):
		sun.basis = Basis.looking_at(-dir, Vector3.UP)
		sun.light_color = sun_c
		sun.shadow_opacity = 0.65 if overcast else 1.0
	if env:
		env.ambient_light_color = shade_c.lerp(Color.WHITE, 0.2)

static func environment(weather := "Sereno", map := false, hour := 10.0) -> WorldEnvironment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sm
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.sky = sky
	# painted surfaces ignore the ambient light; it only fills the few plain materials (markers)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 0.4
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	apply(hour, weather, map, null, env)
	var we := WorldEnvironment.new()
	we.environment = env
	return we

static func sun(max_dist: float, weather := "Sereno", hour := 10.0, map := false) -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.light_energy = 1.0
	s.shadow_enabled = Settings.shadows
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if Settings.quality < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	s.directional_shadow_split_1 = 0.28
	s.directional_shadow_blend_splits = false
	s.directional_shadow_max_distance = max_dist
	s.shadow_blur = 0.8
	s.shadow_normal_bias = 1.4
	s.shadow_bias = 0.06
	apply(hour, weather, map, s)
	return s

## the viewport of a 3D view: smooth edges and the final grade (or the optional pixel finish)
static func finish(svc: SubViewportContainer, vp: SubViewport) -> void:
	if vp:
		vp.msaa_3d = Viewport.MSAA_2X if (Settings.quality > 0 and not Settings.pixel_art) else Viewport.MSAA_DISABLED
		vp.scaling_3d_scale = 1.0 if Settings.pixel_art else Settings.render_scale

## rain or snow falling around a point (battle and map). CPU particles: steadier on phones.
static func precipitation(weather: String, extent: float) -> CPUParticles3D:
	var fx := CPUParticles3D.new()
	var snow := weather == "Neve"
	fx.amount = 400
	fx.lifetime = 3.0 if snow else 1.4
	fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	fx.emission_box_extents = Vector3(extent, 1, extent)
	fx.direction = Vector3(0.15, -1, 0)
	fx.spread = 6.0
	fx.gravity = Vector3(0, -9.8, 0)
	fx.initial_velocity_min = 10.0 if snow else 40.0
	fx.initial_velocity_max = 14.0 if snow else 50.0
	var q := BoxMesh.new()
	q.size = Vector3(0.3, 0.3, 0.3) if snow else Vector3(0.06, 1.4, 0.06)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.albedo_color = Color(1, 1, 1, 0.9) if snow else Color(0.75, 0.82, 0.95, 0.55)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = qm
	fx.mesh = q
	fx.emitting = weather == "Pioggia" or snow
	return fx
