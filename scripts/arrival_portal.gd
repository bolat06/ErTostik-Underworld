extends Node3D
## Arrival at the start of a chapter: a portal swirls open under Er Tostik, he steps out of the light,
## then the portal folds shut behind him and is gone. Purely visual; the hero can already move.

const SWIRL := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float open = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float spiral = sin(a * 4.0 + r * 11.0 - TIME * 6.0) * 0.5 + 0.5;
	float ring = smoothstep(0.07, 0.0, abs(r - 0.9)) * 1.6 + smoothstep(0.05, 0.0, abs(r - 0.62)) * 0.8;
	vec3 teal = vec3(0.25, 0.95, 0.85);
	vec3 gold = vec3(1.0, 0.82, 0.45);
	vec3 col = mix(teal, gold, smoothstep(0.55, 0.0, r)) * (spiral * smoothstep(1.0, 0.1, r) + ring);
	ALBEDO = col;
	ALPHA = clamp((spiral * 0.8 + ring) * step(r, 1.0), 0.0, 1.0) * open;
}
"""

var hero: Node3D
var disk_mat: ShaderMaterial
var column: MeshInstance3D
var light: OmniLight3D
var hero_scale := Vector3.ONE


func _ready() -> void:
	var disk := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.6, 2.6)
	disk.mesh = plane
	var shader := Shader.new()
	shader.code = SWIRL
	disk_mat = ShaderMaterial.new()
	disk_mat.shader = shader
	disk.material_override = disk_mat
	disk.position.y = .04
	add_child(disk)
	column = MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = .7
	tube.bottom_radius = 1.0
	tube.height = 3.6
	tube.cap_top = false
	tube.cap_bottom = false
	column.mesh = tube
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.albedo_color = Color(.5, 1.0, .9, .0)
	column.material_override = beam
	column.position.y = 1.8
	add_child(column)
	light = OmniLight3D.new()
	light.light_color = Color("#8ff6e2")
	light.omni_range = 6.0
	light.light_energy = 0.0
	light.position.y = 1.2
	add_child(light)
	if is_instance_valid(hero):
		hero_scale = hero.scale
		hero.scale = hero_scale * .05
	Sfx.play("portal", -2.0, 1.1)
	var t := create_tween()
	# open
	t.tween_method(_open, 0.0, 1.0, .45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Er Tostik steps out of the light
	if is_instance_valid(hero):
		t.tween_property(hero, "scale", hero_scale, .4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(.7)
	# fold shut and vanish
	t.tween_method(_open, 1.0, 0.0, .5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_callback(func(): Sfx.play("click", -6.0, .6))
	t.tween_callback(queue_free)


func _open(v: float) -> void:
	disk_mat.set_shader_parameter("open", v)
	(column.material_override as StandardMaterial3D).albedo_color.a = v * .28
	column.scale = Vector3(maxf(.01, v), 1.0, maxf(.01, v))
	light.light_energy = v * 3.2


func _exit_tree() -> void:
	if is_instance_valid(hero) and hero.scale != hero_scale:
		hero.scale = hero_scale
