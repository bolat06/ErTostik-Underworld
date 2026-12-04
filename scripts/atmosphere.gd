extends Node
## Visual mood for every chapter (all chapter scenes inherit tutorial_cave.tscn, which holds this node).
## - upgrades whatever Environment the camera uses (chapters swap/duplicate it at runtime): ACES, glow, SSAO, grading
## - a screen overlay: vignette, light grain, chapter colour wash
## - drifting motes around the hero, gentle flicker on the chapter's lights
## Purely visual: never touches gameplay state.

const PALETTES := {
	# key: [background, fog/wash, mote colour, mote drift, saturation, contrast, exposure]
	"TutorialCave":   [Color("#0a1216"), Color("#1d3a3a"), Color("#ffd9a0"), Vector3(0, .12, 0), 1.10, 1.08, 1.05],
	"DarkCave":       [Color("#070d14"), Color("#123048"), Color("#8ff3ff"), Vector3(0, .10, 0), 1.12, 1.10, 1.02],
	"ZhelayakPrison": [Color("#140c08"), Color("#4a2a14"), Color("#ffb060"), Vector3(.25, .18, 0), 1.14, 1.08, 1.06],
	"KoltausarLake":  [Color("#061219"), Color("#0f3a4a"), Color("#a8f0ff"), Vector3(0, .08, 0), 1.16, 1.06, 1.05],
	"AuctionRoom":    [Color("#140f08"), Color("#4a3414"), Color("#ffe08a"), Vector3(0, .10, 0), 1.15, 1.06, 1.08],
	"SakkulakSecret": [Color("#0e0814"), Color("#2e1a48"), Color("#c99bff"), Vector3(0, .09, 0), 1.12, 1.10, 1.02],
	"TolagayPrison":  [Color("#0c0b10"), Color("#3a1a20"), Color("#ff9a7a"), Vector3(0, .10, 0), 1.08, 1.12, 1.02],
	"DuleyFinale":    [Color("#160606"), Color("#5a1408"), Color("#ff7a30"), Vector3(0, .45, 0), 1.18, 1.12, 1.06],
}
const DEFAULT := "TutorialCave"

const OVERLAY := """
shader_type canvas_item;
uniform vec4 wash : source_color = vec4(0.1, 0.2, 0.2, 1.0);
uniform float vignette = 0.55;
uniform float grain = 0.035;
uniform float pulse = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV - 0.5;
	uv.x *= 1.25;
	float d = length(uv);
	float v = smoothstep(0.32, 0.92, d) * (vignette + pulse * 0.35);
	float n = fract(sin(dot(SCREEN_UV * 431.7 + TIME * 7.13, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	vec3 tint = mix(vec3(0.0), wash.rgb, 0.65);
	COLOR = vec4(tint, clamp(v, 0.0, 0.92));
	COLOR.rgb += n * grain;
	COLOR.a = max(COLOR.a, abs(n) * grain * 1.6);
}
"""

var chapter: Node3D
var palette: Array
var overlay: ColorRect
var motes: CPUParticles3D
var embers: CPUParticles3D
var lights: Array[OmniLight3D] = []
var light_scan := 0.0
var clock := 0.0


func _ready() -> void:
	chapter = get_parent() as Node3D
	palette = PALETTES.get(String(chapter.name), PALETTES[DEFAULT])
	_build_overlay()
	# Chapters build their geometry in _ready, after ours: wait one frame.
	await get_tree().process_frame
	if not is_instance_valid(chapter):
		return
	_build_motes()


func _process(delta: float) -> void:
	clock += delta
	var camera := chapter.get("camera") as Camera3D
	if camera and camera.environment and not camera.environment.has_meta("atmo"):
		upgrade(camera.environment, palette)
	var hero := chapter.get("hero") as Node3D
	if hero and is_instance_valid(hero):
		if motes:
			motes.global_position = hero.global_position + Vector3(0, 1.2, -1.0)
		if embers:
			embers.global_position = hero.global_position + Vector3(0, .2, -1.0)
	light_scan -= delta
	if light_scan <= 0.0:
		light_scan = 1.5
		_collect_lights()
	for light in lights:
		if not is_instance_valid(light):
			continue
		# The game may change a light on purpose (beacons, phases): follow its new level.
		if not is_equal_approx(light.light_energy, light.get_meta("atmo_last")):
			light.set_meta("atmo_base", light.light_energy)
		var base: float = light.get_meta("atmo_base")
		var seed: float = light.get_meta("atmo_seed")
		var wobble := sin(clock * 7.3 + seed) * .5 + sin(clock * 12.9 + seed * 2.1) * .3 + sin(clock * 3.1 + seed * .7) * .2
		light.light_energy = base * (1.0 + wobble * .09)
		light.set_meta("atmo_last", light.light_energy)
	if overlay:
		var hp = chapter.get("hp")
		var danger := 0.0
		if hp != null and int(hp) > 0 and int(hp) <= 30:
			danger = (sin(clock * 6.0) * .5 + .5) * (1.0 - float(hp) / 30.0)
		(overlay.material as ShaderMaterial).set_shader_parameter("pulse", danger)


static func upgrade(environment: Environment, colours: Array) -> void:
	environment.set_meta("atmo", true)
	if environment.background_mode == Environment.BG_COLOR or environment.background_mode == Environment.BG_CLEAR_COLOR:
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = environment.background_color.lerp(colours[0], .7)
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = colours[6]
	environment.tonemap_white = 6.0
	environment.glow_enabled = true
	environment.glow_intensity = .75
	environment.glow_strength = 1.0
	environment.glow_bloom = .06
	environment.glow_hdr_threshold = .95
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.set_glow_level(2, 1.0)
	environment.set_glow_level(3, .8)
	environment.set_glow_level(4, .5)
	environment.ssao_enabled = true
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 2.2
	environment.ssao_power = 1.6
	environment.adjustment_enabled = true
	environment.adjustment_saturation = colours[4]
	environment.adjustment_contrast = colours[5]
	environment.adjustment_brightness = 1.0


func _build_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4  # under the HUD (5) and shop (20)
	add_child(layer)
	overlay = ColorRect.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = OVERLAY
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("wash", palette[1])
	overlay.material = material
	layer.add_child(overlay)


func _build_motes() -> void:
	var holder := Node3D.new()
	holder.name = "AtmosphereMotes"
	chapter.add_child(holder)
	var mote_colour: Color = palette[2]
	motes = _particles(holder, Vector3(9, 2.2, 7), mote_colour, 70, .028, palette[3], 2.6, 6.0)
	if String(chapter.name) in ["DuleyFinale", "ZhelayakPrison", "TolagayPrison"]:
		embers = _particles(holder, Vector3(8, .2, 6), Color("#ff8a3a"), 40, .035, Vector3(0, .7, 0), 4.0, 3.5)


static func _particles(parent: Node3D, extents: Vector3, c: Color, amount: int, size: float, drift: Vector3, glow: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	p.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = glow
	mat.vertex_color_use_as_albedo = true
	p.material_override = mat
	p.direction = drift.normalized() if drift.length() > 0 else Vector3.UP
	p.spread = 40.0
	p.initial_velocity_min = drift.length() * .4
	p.initial_velocity_max = drift.length() * 1.1
	p.gravity = Vector3.ZERO
	p.scale_amount_min = .4
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(.25, 1))
	curve.add_point(Vector2(.75, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(.3, Color(1, 1, 1, .9))
	fade.add_point(.7, Color(1, 1, 1, .9))
	p.color_ramp = fade
	parent.add_child(p)
	return p


func _collect_lights() -> void:
	for node in chapter.find_children("*", "OmniLight3D", true, false):
		var light := node as OmniLight3D
		if light.has_meta("atmo_base") or light.name == "Lantern":
			continue
		# Warm lights are fire: flicker. Cold ones (crystals, water) stay calm.
		if light.light_color.r < light.light_color.b:
			continue
		light.set_meta("atmo_base", light.light_energy)
		light.set_meta("atmo_seed", randf() * 50.0)
		light.set_meta("atmo_last", light.light_energy)
		lights.append(light)
