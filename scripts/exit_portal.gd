extends Node3D
## Chapter exit (chapters 3–7): a stone archway with steps climbing out of the hall, warm daylight
## spilling through it and a golden шаңырақ set into the keystone. An iron grille blocks it until the
## way out is really open (captive freed); the sign says why it is shut, then turns into "Exit · E".

## swirling portal surface that fills the arch once the grille has lifted
const PORTAL := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float open = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, 2.6);
	float r = length(p) / 1.3;
	float a = atan(p.y, p.x);
	float swirl = sin(a * 3.0 + r * 10.0 - TIME * 4.0) * 0.5 + 0.5;
	vec3 teal = vec3(0.25, 0.9, 0.8);
	vec3 gold = vec3(1.0, 0.85, 0.5);
	vec3 col = mix(teal, gold, smoothstep(0.6, 0.0, r)) * (0.35 + swirl * 0.8);
	float edge = smoothstep(1.0, 0.75, r);
	ALBEDO = col;
	ALPHA = edge * open * (0.55 + swirl * 0.45);
}
"""

var chapter: Node
## optional override: returns true when the way out is open (chapter 2 uses its portal prop)
var open_check: Callable
var grille: Node3D
var light: OmniLight3D
var glow: MeshInstance3D
var dust: CPUParticles3D
var label: Label3D
var crown: Node3D
var amount := 0.0
var clock := 0.0
var was_open := false


func _ready() -> void:
	var stone := _mat(Color("#6b625a"), .9)
	var dark := _mat(Color("#3c3631"), .95)
	# two pillars and a heavy lintel; the opening is centred on the marker
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 1.25, 1.35, -.2), Vector3(.5, 2.7, .62), stone)
		_box(Vector3(side * 1.25, .12, -.2), Vector3(.66, .24, .78), dark)
	_box(Vector3(0, 2.86, -.2), Vector3(3.1, .42, .7), stone)
	_box(Vector3(0, 3.12, -.2), Vector3(2.4, .14, .56), dark)
	# steps going up and away through the arch
	for i in 4:
		_box(Vector3(0, .09 + i * .17, -.55 - i * .34), Vector3(1.95, .18 + i * .34, .34), dark if i % 2 else stone)
	# daylight behind the opening
	glow = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.6)
	glow.mesh = quad
	var shader := Shader.new()
	shader.code = PORTAL
	var sky := ShaderMaterial.new()
	sky.shader = shader
	glow.material_override = sky
	glow.position = Vector3(0, 1.32, -.24)
	add_child(glow)
	light = OmniLight3D.new()
	light.light_color = Color("#ffd89a")
	light.omni_range = 6.0
	light.position = Vector3(0, 1.6, -.9)
	add_child(light)
	# golden шаңырақ in the keystone
	crown = Node3D.new()
	crown.position = Vector3(0, 2.86, .17)
	crown.rotation.x = PI * .5
	add_child(crown)
	var gold := _mat(Color("#e7b44c"), .3)
	gold.metallic = .8
	gold.emission_enabled = true
	gold.emission = Color("#ffcf6a")
	gold.emission_energy_multiplier = .6
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = .2
	torus.outer_radius = .26
	ring.mesh = torus
	ring.material_override = gold
	crown.add_child(ring)
	for k in 2:
		var spoke := MeshInstance3D.new()
		var bar := BoxMesh.new()
		bar.size = Vector3(.46, .04, .04)
		spoke.mesh = bar
		spoke.material_override = gold
		spoke.rotation.y = PI * .25 + k * PI * .5
		crown.add_child(spoke)
	# iron grille that lifts when the way opens
	grille = Node3D.new()
	add_child(grille)
	var iron := _mat(Color("#2b2d30"), .5)
	iron.metallic = .7
	for i in 7:
		var rod := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(.07, 2.55, .07)
		rod.mesh = box
		rod.material_override = iron
		rod.position = Vector3(-.9 + i * .3, 1.32, -.2)
		grille.add_child(rod)
	for y in [.5, 1.7]:
		var rail := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(2.0, .08, .09)
		rail.mesh = box
		rail.material_override = iron
		rail.position = Vector3(0, y, -.2)
		grille.add_child(rail)
	dust = CPUParticles3D.new()
	dust.amount = 26
	dust.lifetime = 2.6
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(.9, 1.2, .3)
	dust.position = Vector3(0, 1.3, -.8)
	dust.direction = Vector3(0, .3, 1)
	dust.spread = 25.0
	dust.initial_velocity_min = .1
	dust.initial_velocity_max = .35
	dust.gravity = Vector3.ZERO
	var mote := SphereMesh.new()
	mote.radius = .025
	mote.height = .05
	mote.radial_segments = 4
	mote.rings = 2
	dust.mesh = mote
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color("#fff0c8")
	dust.material_override = shine
	dust.emitting = false
	add_child(dust)
	label = Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 40
	label.pixel_size = .006
	label.outline_size = 10
	label.modulate = Color("#fff3da")
	label.position.y = 3.65
	if Game.font:
		label.font = Game.font
	add_child(label)


func _process(delta: float) -> void:
	clock += delta
	var open := _is_open()
	if open and not was_open and amount > .0:
		Sfx.play("chest", -4.0, .7)  # the grille grinds upward
	was_open = open
	amount = move_toward(amount, 1.0 if open else 0.0, delta * .8)
	grille.position.y = amount * 2.5
	grille.visible = amount < .99
	(glow.material_override as ShaderMaterial).set_shader_parameter("open", amount)
	light.light_energy = .3 + amount * 2.4 + sin(clock * 1.3) * .1 * amount
	dust.emitting = amount > .5
	crown.rotation.y = sin(clock * .8) * .08
	label.text = Game.T("portal_exit") if open else Game.T("portal_lever" if chapter and chapter.get("rescued") == true else "portal_locked")
	label.modulate = Color("#fff3da") if open else Color("#c9b9a4")


func _is_open() -> bool:
	if open_check.is_valid():
		return bool(open_check.call())
	if not chapter:
		return true
	var rescued = chapter.get("rescued")
	return rescued == null or bool(rescued)


func _box(at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = at
	add_child(mesh)


static func _mat(color: Color, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	return mat
