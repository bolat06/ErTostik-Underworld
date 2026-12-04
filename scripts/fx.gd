extends RefCounted
## Stylized shaders (anime outline, rim light, portal vortex, floor runes) and ambient particle helpers.

const OUTLINE := """
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque;
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float width = 0.02;
void vertex() { VERTEX += NORMAL * width; }
void fragment() { ALBEDO = color.rgb; }
"""

const RIM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never;
uniform vec4 rim : source_color = vec4(0.4, 0.8, 1.0, 1.0);
uniform float power = 2.6;
uniform float strength = 0.9;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), power);
	ALBEDO = rim.rgb * f * strength;
}
"""

const VORTEX := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 c1 : source_color = vec4(0.45, 0.3, 1.0, 1.0);
uniform vec4 c2 : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform float speed = 2.5;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float a = atan(uv.y, uv.x);
	float sw = sin(a * 5.0 + r * 14.0 - TIME * speed) * 0.5 + 0.5;
	float sw2 = sin(a * 3.0 - r * 9.0 + TIME * speed * 0.7) * 0.5 + 0.5;
	float core = smoothstep(1.0, 0.05, r);
	vec3 col = mix(c1.rgb, c2.rgb, sw) * core * (0.45 + 0.7 * sw * sw2);
	col += vec3(0.9, 0.95, 1.0) * pow(core, 7.0);
	ALBEDO = col;
}
"""

const RUNE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.4, 0.7, 1.0, 1.0);
uniform float seed = 0.0;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float r = length(uv);
	float a = atan(uv.y, uv.x) + TIME * 0.25 + seed;
	float ring = smoothstep(0.035, 0.0, abs(r - 0.92)) + smoothstep(0.025, 0.0, abs(r - 0.74)) + smoothstep(0.02, 0.0, abs(r - 0.42));
	float ticks = step(0.75, r) * step(r, 0.9) * smoothstep(0.7, 1.0, sin(a * 28.0));
	float star = 0.0;
	for (int i = 0; i < 5; i++) {
		float an = float(i) * 1.2566 + TIME * -0.15 + seed;
		vec2 d = vec2(cos(an), sin(an));
		star += smoothstep(0.025, 0.0, abs(dot(uv, vec2(-d.y, d.x)))) * step(abs(dot(uv, d)), 0.62);
	}
	float v = (ring + ticks * 0.8 + star * 0.35 * step(r, 0.74)) * (0.55 + 0.45 * sin(TIME * 1.7 + seed));
	ALBEDO = col.rgb * v * 1.6;
}
"""

const ARC := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.6, 0.9, 1.0, 1.0);
uniform float t = 0.0;
void fragment() {
	float edge = smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.75, UV.y);
	float sweep = smoothstep(t * 1.2 - 0.25, t * 1.2, UV.x);
	ALBEDO = col.rgb * 2.6 * edge * (0.25 + 0.75 * UV.x) * sweep * (1.0 - t);
}
"""

const VIGNETTE := """
shader_type canvas_item;
uniform float hurt = 0.0;
uniform float low = 0.0;
uniform float vig = 0.38;
void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.0, 0.85));
	float v = smoothstep(0.32, 0.9, d);
	float hh = max(hurt, low);
	COLOR = vec4(mix(vec3(0.0, 0.0, 0.02), vec3(0.75, 0.0, 0.05), hh), clamp(v * (vig + hh * 0.9), 0.0, 1.0));
}
"""

static var _arcs := {}

static func arc_mesh(radius: float, arc: float) -> ArrayMesh:
	var key := "%.2f|%.2f" % [radius, arc]
	if _arcs.has(key): return _arcs[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	var r0 := radius * .45
	var r1 := radius * 1.1
	for k in n:
		var u0 := float(k) / n
		var u1 := float(k + 1) / n
		var a0 := -arc + 2 * arc * u0
		var a1 := -arc + 2 * arc * u1
		var p00 := Vector3(sin(a0) * r0, 0, cos(a0) * r0)
		var p01 := Vector3(sin(a0) * r1, 0, cos(a0) * r1)
		var p10 := Vector3(sin(a1) * r0, 0, cos(a1) * r0)
		var p11 := Vector3(sin(a1) * r1, 0, cos(a1) * r1)
		for v in [[p00, Vector2(u0, 0)], [p01, Vector2(u0, 1)], [p11, Vector2(u1, 1)], [p00, Vector2(u0, 0)], [p11, Vector2(u1, 1)], [p10, Vector2(u1, 0)]]:
			st.set_uv(v[1])
			st.add_vertex(v[0])
	var m := st.commit()
	_arcs[key] = m
	return m

static func slash_arc(parent: Node3D, pos: Vector3, ang: float, radius: float, arc: float, c: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = arc_mesh(radius, arc)
	var m := ShaderMaterial.new()
	m.shader = shader(ARC)
	m.set_shader_parameter("col", c)
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = ang
	mi.rotation.x = randf_range(-.15, .15)
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float): m.set_shader_parameter("t", v), 0.0, 1.0, .2)
	tw.tween_callback(mi.queue_free)

static var _shaders := {}
static var _mats := {}

static func shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]

## anime-style dark outline with a coloured rim light pass
static func style_mat(outline: Color, rim: Color, width: float, rim_strength: float) -> ShaderMaterial:
	var key := "%s|%s|%.3f|%.2f" % [outline.to_html(), rim.to_html(), width, rim_strength]
	if _mats.has(key): return _mats[key]
	var o := ShaderMaterial.new()
	o.shader = shader(OUTLINE)
	o.set_shader_parameter("color", outline)
	o.set_shader_parameter("width", width)
	var r := ShaderMaterial.new()
	r.shader = shader(RIM)
	r.set_shader_parameter("rim", rim)
	r.set_shader_parameter("strength", rim_strength)
	o.next_pass = r
	_mats[key] = o
	return o

static func apply_style(root: Node, mat: ShaderMaterial) -> void:
	var width: float = mat.get_shader_parameter("width")
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).emission_enabled: continue
		# outline width is in mesh space: compensate for the node's world scale (FBX monsters are scaled ~100x)
		var sc: float = mi.global_transform.basis.get_scale().x if mi.is_inside_tree() else 1.0
		if absf(sc - 1.0) < .25:
			mi.material_overlay = mat
			continue
		var key := "%d|%.5f" % [mat.get_instance_id(), width / maxf(sc, .0001)]
		if not _mats.has(key):
			var m2: ShaderMaterial = mat.duplicate()
			m2.set_shader_parameter("width", width / maxf(sc, .0001))
			m2.next_pass = mat.next_pass
			_mats[key] = m2
		mi.material_overlay = _mats[key]

static func vortex(parent: Node3D, pos: Vector3, size: Vector2, c1: Color, c2: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = shader(VORTEX)
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func rune(parent: Node3D, pos: Vector3, radius: float, c: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2, radius * 2)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = shader(RUNE)
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("seed", randf() * 10.0)
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees.x = -90
	parent.add_child(mi)
	return mi

## continuous ambient particles inside a box (dust, embers, snow, fireflies...)
static func ambient(parent: Node3D, extents: Vector3, c: Color, amount: int, size: float, vel: Vector3, glow: float = 3.0, life: float = 4.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	var m := SphereMesh.new()
	m.radius = size
	m.height = size * 2
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = glow
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = mat
	p.direction = vel.normalized() if vel.length() > 0 else Vector3.UP
	p.spread = 35
	p.initial_velocity_min = vel.length() * .5
	p.initial_velocity_max = vel.length()
	p.gravity = Vector3.ZERO
	p.scale_amount_min = .5
	p.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(.2, 1))
	curve.add_point(Vector2(.8, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	parent.add_child(p)
	return p

static func fire(parent: Node3D, pos: Vector3, c: Color, scale: float = 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = int(24 * scale) + 6
	p.lifetime = .8
	p.preprocess = .8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = .12 * scale
	var m := SphereMesh.new()
	m.radius = .09 * scale
	m.height = .18 * scale
	m.radial_segments = 6
	m.rings = 3
	p.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.emission_enabled = true
	mat.emission = c
	mat.emission_energy_multiplier = 5.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	p.material_override = mat
	p.direction = Vector3.UP
	p.spread = 15
	p.initial_velocity_min = .6 * scale
	p.initial_velocity_max = 1.4 * scale
	p.gravity = Vector3(0, .8, 0)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, .8))
	grad.set_color(1, c)
	p.color_ramp = grad
	p.position = pos
	parent.add_child(p)
	return p
