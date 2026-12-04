extends RefCounted
## Hit and death feel, purely visual: white flash + squash on hit, screen kick on heavy hits,
## and a spirit burst (Kazakh steppe soul-light) when an enemy falls. Called from the chapter hooks.

static var _flash_material: StandardMaterial3D


static func flash(body: Node3D, strength := 1.0) -> void:
	if not is_instance_valid(body):
		return
	if not _flash_material:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.albedo_color = Color(1, 1, 1, .85)
		_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in meshes:
		if mesh.material_overlay == null or mesh.material_overlay == _flash_material:
			mesh.material_overlay = _flash_material
	var t := body.create_tween()
	t.tween_interval(.07 * strength)
	t.tween_callback(func():
		for mesh: MeshInstance3D in meshes:
			if is_instance_valid(mesh) and mesh.material_overlay == _flash_material:
				mesh.material_overlay = null)
	# squash & stretch on the visual root only
	var base: Vector3 = body.get_meta("juice_scale", body.scale)
	body.set_meta("juice_scale", base)
	var s := body.create_tween()
	s.tween_property(body, "scale", base * Vector3(1.14, .88, 1.14), .05)
	s.tween_property(body, "scale", base, .16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func kick(camera: Camera3D, power := .12) -> void:
	if not is_instance_valid(camera) or not Game.data.get("shake", true):
		return
	var t := camera.create_tween()
	for i in 5:
		var fade := 1.0 - i / 5.0
		t.tween_property(camera, "h_offset", randf_range(-power, power) * fade, .03)
		t.parallel().tween_property(camera, "v_offset", randf_range(-power, power) * fade, .03)
	t.tween_property(camera, "h_offset", 0.0, .04)
	t.parallel().tween_property(camera, "v_offset", 0.0, .04)


static func death(parent: Node3D, body: Node3D, tint := Color("#8ff0e0"), sink_body := true) -> void:
	if not is_instance_valid(parent) or not is_instance_valid(body):
		return
	var at := body.global_position + Vector3.UP * .8
	# rising soul wisps
	var wisps := CPUParticles3D.new()
	wisps.one_shot = true
	wisps.explosiveness = .85
	wisps.amount = 34
	wisps.lifetime = 1.4
	wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	wisps.emission_sphere_radius = .45
	wisps.direction = Vector3.UP
	wisps.spread = 55.0
	wisps.initial_velocity_min = 1.2
	wisps.initial_velocity_max = 3.4
	wisps.gravity = Vector3(0, 1.2, 0)
	wisps.damping_min = 1.5
	wisps.damping_max = 2.5
	var mote := SphereMesh.new()
	mote.radius = .06
	mote.height = .12
	mote.radial_segments = 6
	mote.rings = 3
	wisps.mesh = mote
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = tint
	glow.emission_enabled = true
	glow.emission = tint
	glow.emission_energy_multiplier = 4.0
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wisps.material_override = glow
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	wisps.scale_amount_curve = curve
	parent.add_child(wisps)
	wisps.global_position = at
	wisps.emitting = true
	# a soft flash of light
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = 4.0
	light.omni_range = 4.5
	parent.add_child(light)
	light.global_position = at
	var t := light.create_tween()
	t.tween_property(light, "light_energy", 0.0, .6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_interval(1.0)
	t.tween_callback(func():
		light.queue_free()
		wisps.queue_free())
	if not sink_body:
		return
	# the body sinks into the ground after its death clip
	var sink := body.create_tween()
	sink.tween_interval(.75)
	sink.tween_property(body, "position:y", body.position.y - 1.1, .35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## a few frames of near-freeze so a hit lands with weight; never stacks with slow-motion already running
static func hitstop(node: Node, seconds: float) -> void:
	if not Game.data.get("hitstop", true) or not is_equal_approx(Engine.time_scale, 1.0) or not node.is_inside_tree():
		return
	Engine.time_scale = .06
	node.get_tree().create_timer(seconds, true, false, true).timeout.connect(func():
		if is_equal_approx(Engine.time_scale, .06):
			Engine.time_scale = 1.0)
