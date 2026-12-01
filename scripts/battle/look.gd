class_name Look
extends RefCounted
## Shared look of the 3D scenes (battle and campaign map): warm low sun, cool shadows, saturated
## painterly colours, ink outlines on every model (see MeshKit.material and the *_ink shaders).

const GRASS := Color(0.36, 0.53, 0.22)
const GRASS_HI := Color(0.48, 0.58, 0.26)
const INK := Color(0.09, 0.06, 0.05)

static func environment() -> WorldEnvironment:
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
	var we := WorldEnvironment.new()
	we.environment = env
	return we

static func sun(max_dist: float) -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = Vector3(-50, -38, 0)
	s.light_color = Color(1.0, 0.9, 0.74)
	s.light_energy = 1.3
	s.shadow_enabled = Settings.shadows
	s.shadow_blur = 1.5
	s.shadow_opacity = 0.8
	s.directional_shadow_max_distance = max_dist
	return s
