extends Node3D
## Chapter exit portal (chapters 3–7): swirling floor rune, light column, a floating шаңырақ crown and rising sparks.
## It sits on the chapter's exit marker; it stays a faint rune until the way out is really open (captive freed).

const FLOOR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.3, 0.95, 0.85, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform float open = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float spiral = sin(a * 3.0 + r * 9.0 - TIME * 3.0) * 0.5 + 0.5;
	float ring = smoothstep(0.08, 0.0, abs(r - 0.92)) + smoothstep(0.05, 0.0, abs(r - 0.7)) * 0.6;
	float runes = step(0.82, fract(a * 2.546 + TIME * 0.15)) * smoothstep(0.06, 0.0, abs(r - 0.81));
	float body = spiral * smoothstep(1.0, 0.2, r) * (0.35 + 0.65 * open);
	vec3 col = mix(tint.rgb, core.rgb, smoothstep(0.5, 0.0, r)) * (body * 0.9 + ring * 1.6 + runes * 2.0);
	ALBEDO = col;
	ALPHA = clamp((body + ring + runes) * (r < 1.0 ? 1.0 : 0.0), 0.0, 1.0) * (0.35 + 0.65 * open);
}
"""

const COLUMN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.3, 0.95, 0.85, 1.0);
uniform float open = 1.0;
void fragment() {
	float fade = pow(1.0 - UV.y, 1.6) * smoothstep(0.0, 0.08, UV.y);
	float stripes = sin(UV.x * 62.8 + TIME * 2.0) * 0.5 + 0.5;
	float rise = fract(UV.y * 3.0 + TIME * 0.8);
	ALBEDO = tint.rgb * (0.6 + stripes * 0.6 + rise * 0.4);
	ALPHA = fade * (0.18 + stripes * 0.12) * open;
}
"""

var chapter: Node
var disk_mat: ShaderMaterial
var column_mat: ShaderMaterial
var crown: Node3D
var light: OmniLight3D
var sparks: CPUParticles3D
var label: Label3D
var amount := 0.0
var clock := 0.0


func _ready() -> void:
	var disk := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.3, 2.3)
	disk.mesh = plane
	disk_mat = _shader(FLOOR_SHADER)
	disk.material_override = disk_mat
	disk.position.y = .03
	add_child(disk)
	var column := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = .95
	tube.bottom_radius = 1.0
	tube.height = 3.4
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 32
	column.mesh = tube
	column_mat = _shader(COLUMN_SHADER)
	column.material_override = column_mat
	column.position.y = 1.7
	add_child(column)
	# floating шаңырақ: a golden ring with crossed spokes, slowly turning
	crown = Node3D.new()
	crown.position.y = 2.9
	add_child(crown)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("#e7b44c")
	gold.metallic = .8
	gold.roughness = .3
	gold.emission_enabled = true
	gold.emission = Color("#ffcf6a")
	gold.emission_energy_multiplier = 1.6
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .62
	torus.outer_radius = .74
	torus.rings = 32
	ring.mesh = torus
	ring.material_override = gold
	crown.add_child(ring)
	for k in 4:
		var spoke := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(1.3, .05, .07)
		spoke.mesh = bar
		spoke.material_override = gold
		spoke.rotation.y = k * PI * .25
		spoke.position.y = .12
		crown.add_child(spoke)
	sparks = CPUParticles3D.new()
	sparks.amount = 48
	sparks.lifetime = 2.2
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3.UP
	sparks.emission_ring_radius = .85
	sparks.emission_ring_inner_radius = .2
	sparks.emission_ring_height = .1
	sparks.direction = Vector3.UP
	sparks.spread = 8.0
	sparks.initial_velocity_min = .8
	sparks.initial_velocity_max = 1.8
	sparks.gravity = Vector3.ZERO
	var mote := SphereMesh.new()
	mote.radius = .045
	mote.height = .09
	mote.radial_segments = 6
	mote.rings = 3
	sparks.mesh = mote
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#bffff0")
	glow.emission_enabled = true
	glow.emission = Color("#9ff7e4")
	glow.emission_energy_multiplier = 4.0
	sparks.material_override = glow
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	sparks.scale_amount_curve = curve
	add_child(sparks)
	light = OmniLight3D.new()
	light.light_color = Color("#7ff3dc")
	light.omni_range = 5.0
	light.position.y = 1.4
	add_child(light)
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 44
	label.pixel_size = .006
	label.outline_size = 10
	label.modulate = Color("#e9fff8")
	label.position.y = 3.75
	if Game.font:
		label.font = Game.font
	add_child(label)


func _process(delta: float) -> void:
	clock += delta
	var open := _is_open()
	amount = move_toward(amount, 1.0 if open else 0.0, delta * 1.5)
	disk_mat.set_shader_parameter("open", amount)
	column_mat.set_shader_parameter("open", amount)
	crown.visible = amount > .02
	crown.scale = Vector3.ONE * maxf(.01, amount)
	crown.rotation.y += delta * .6
	crown.position.y = 2.9 + sin(clock * 1.7) * .08
	sparks.emitting = amount > .5
	light.light_energy = .6 + amount * 2.6 + sin(clock * 3.0) * .2 * amount
	label.text = Game.T("portal_exit") if open else ""


func _is_open() -> bool:
	if not chapter:
		return true
	var rescued = chapter.get("rescued")
	return rescued == null or bool(rescued)


static func _shader(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat
