extends Node3D

var fill := StandardMaterial3D.new()
var outline := StandardMaterial3D.new()


func _init(radius: float, half_angle: float) -> void:
	var segments := 48
	var complete := is_equal_approx(half_angle, PI)
	var area := SurfaceTool.new()
	var edges := SurfaceTool.new()
	area.begin(Mesh.PRIMITIVE_TRIANGLES)
	edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segments):
		var start := lerpf(-half_angle, half_angle, float(i) / segments)
		var end := lerpf(-half_angle, half_angle, float(i + 1) / segments)
		var a := Vector3(sin(start), 0, -cos(start))
		var b := Vector3(sin(end), 0, -cos(end))
		triangle(area, Vector3.ZERO, a * radius, b * radius)
		strip(edges, a * (radius - .07), b * (radius - .07), a * radius, b * radius)
	if not complete:
		for angle in [-half_angle, half_angle]:
			var edge := Vector3(sin(angle), 0, -cos(angle))
			var normal := Vector3(-edge.z, 0, edge.x) * .07 * signf(-angle)
			strip(edges, Vector3.ZERO, edge * radius, normal, edge * radius + normal)
	add_mesh(area.commit(), fill, 0.0)
	add_mesh(edges.commit(), outline, .009)
	hide()


func add_mesh(mesh: Mesh, material: StandardMaterial3D, height: float) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position.y = height
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	part.material_override = material
	add_child(part)


func tint(color: Color, active: bool) -> void:
	fill.albedo_color = Color(color, .34 if active else .17)
	outline.albedo_color = Color(color, .96 if active else .73)


static func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


static func strip(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	triangle(surface, a, b, c)
	triangle(surface, c, b, d)


static func show_damage(parent: Node3D, at: Vector3, caption: String, tint_color: Color, critical := false) -> void:
	var label := Label3D.new()
	label.text = caption
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 62 if critical else 47
	label.outline_size = 15
	label.pixel_size = .006
	label.modulate = tint_color
	label.outline_modulate = Color("#151722")
	label.position = at + Vector3.UP * 1.55
	parent.add_child(label)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + .82, .9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, .27).set_delay(.63)
	tween.tween_property(label, "outline_modulate:a", 0.0, .27).set_delay(.63)
	tween.chain().tween_callback(label.queue_free)
