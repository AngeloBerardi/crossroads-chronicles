class_name Look
extends RefCounted
## Shared look of the 3D scenes (battle and campaign map): warm low sun, cool shadows, saturated
## painterly colours, ink outlines on every model (see MeshKit.material and the *_ink shaders).

const GRASS := Color(0.27, 0.43, 0.15)
const GRASS_HI := Color(0.4, 0.5, 0.19)
const INK := Color(0.09, 0.06, 0.05)

## grass colours per biome (green, autumn, snow)
static func grass(biome: String) -> Array:
	match biome:
		"snow": return [Color(0.3, 0.36, 0.22), Color(0.4, 0.42, 0.28)]
		"autumn": return [Color(0.4, 0.42, 0.18), Color(0.55, 0.48, 0.22)]
	return [Color(0.23, 0.37, 0.12), Color(0.35, 0.45, 0.16)]

static func environment(weather := "Sereno", haze := false) -> WorldEnvironment:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.4, 0.58, 0.82)
	sm.sky_horizon_color = Color(0.8, 0.82, 0.76)
	sm.ground_horizon_color = Color(0.62, 0.62, 0.52)
	sm.ground_bottom_color = Color(0.3, 0.32, 0.25)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.56, 0.62, 0.78)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.04
	env.adjustment_contrast = 1.06
	if not haze:
		# battle: a light haze that pushes the far hills back
		env.fog_enabled = true
		env.fog_light_color = Color(0.74, 0.79, 0.84)
		env.fog_density = 0.0009
		env.fog_sky_affect = 0.0
	if haze:
		env.fog_enabled = true
		env.fog_light_color = Color(0.78, 0.8, 0.82)
		env.fog_density = 0.0008
		env.fog_sky_affect = 0.3
	if weather == "Nebbia":
		env.fog_enabled = true
		env.fog_light_color = Color(0.78, 0.8, 0.8)
		env.fog_density = 0.012
	elif weather == "Pioggia" or weather == "Nuvoloso" or weather == "Neve":
		env.adjustment_saturation = 0.85
		env.ambient_light_energy = 0.75
		sm.sky_top_color = Color(0.5, 0.55, 0.6)
		sm.sky_horizon_color = Color(0.7, 0.72, 0.72)
	if Settings.pixel_art:
		# painted look: the shade is a cool blue-teal colour, the sun warm; flat, rich colours
		var dull := weather == "Pioggia" or weather == "Nuvoloso" or weather == "Neve"
		# faint: painted surfaces make their own shade colour and take this off again (TOON_AMB in
		# toon.gdshaderinc); the few plain materials (markers) keep a little fill
		env.ambient_light_color = Color(0.5, 0.64, 0.92)
		env.ambient_light_energy = 0.06
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED   # no milky sky sheen
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.0
		env.adjustment_saturation = 1.1 if not dull else 0.95
		env.adjustment_contrast = 1.0
		env.fog_density *= 0.3
		env.fog_light_color = Color(0.7, 0.78, 0.9)
		sm.sky_top_color = Color(0.36, 0.6, 0.9) if not dull else sm.sky_top_color
		sm.sky_horizon_color = Color(0.72, 0.84, 0.9) if not dull else sm.sky_horizon_color
	var we := WorldEnvironment.new()
	we.environment = env
	return we

static func sun(max_dist: float, weather := "Sereno") -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-50, -38, 0)
	s.light_color = Color(1.0, 0.9, 0.74)
	s.light_energy = 1.3 if weather == "Sereno" else 0.75
	s.shadow_enabled = Settings.shadows
	s.shadow_blur = 1.5
	s.shadow_opacity = 0.8
	s.directional_shadow_max_distance = max_dist
	if Settings.pixel_art:
		# painted look: warm sun, firm shadow edges (the cool ambient fills the shade)
		s.light_color = Color(1.0, 0.86, 0.5)
		s.rotation_degrees = Vector3(-38, -38, 0)   # lower sun: longer, bolder shadows
		s.light_energy = 0.9 if weather == "Sereno" else 0.4
		s.shadow_blur = 0.0
		s.shadow_opacity = 1.0
	return s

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
