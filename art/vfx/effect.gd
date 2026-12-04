extends Node3D
## A one-shot procedural effect. Use VfxPack.spawn() to set it up.

const SURFACE = preload("res://art/vfx/procedural.gdshader")
const CLOUD_NOISE = preload("res://art/vfx/cloud_noise.png")
const DETAIL := 36
const PARTICLE_LIMIT := 32

static var mesh_cache: Dictionary = {}
var elapsed := 0.0
var lifetime := 1.0
var direction := 1.0
var layers: Array[Dictionary] = []
var motes: Array[Dictionary] = []
var batch: MultiMesh
var particle_mode := ""
var spread := 1.0
var travel := 0.0
var rng := RandomNumberGenerator.new()


func setup(preset: Dictionary, options: Dictionary) -> void:
	lifetime = maxf(0.06, float(options.get("duration", preset.duration)))
	direction = -1.0 if float(options.get("mirror", 1.0)) < 0.0 else 1.0
	rng.seed = int(options.get("seed", randi()))
	var radius := clampf(float(options.get("radius", preset.radius)), 0.1, 24.0)
	var palette: Color = options.get("tint", Color.html(str(preset.tint)))
	var core := Color.html(str(preset.core))
	var mode: String = preset.shape
	var height := float(preset.get("height", 0.0))
	var angle := deg_to_rad(clampf(float(options.get("angle_degrees", preset.get("angle", 145.0))), 5.0, 350.0))
	var count := int(preset.get("count", 18))
	travel = clampf(float(options.get("travel_m", radius * float(preset.get("travel", 0.0)))), -24.0, 24.0)
	spread = radius
	var center := Vector3(0, height, 0)
	match mode:
		"arc", "claw":
			var strokes := int(preset.get("strokes", 1))
			for i in range(strokes):
				var offset := center + Vector3(0, i * 0.13, -i * 0.065)
				var blade := layer(ribbon(angle), 0, palette, core, offset,
					Vector3(radius * (1.0 - 0.09 * i), 1, radius * (1.0 - 0.09 * i)), "sweep")
				blade.rotation = Vector3(float(preset.get("tilt", 0.0)) * direction, 0, i * 0.12 * direction)
			if preset.get("dust", false):
				add_cloud(palette.darkened(0.3), core, radius * 0.72, 3)
			particles(count, "burst", palette, core, center + Vector3(0, 0, -radius * 0.64))
		"impact", "guard":
			layer(card(), 7, palette, core, center, Vector3.ONE * radius, "flash", true)
			if mode == "guard":
				layer(card(), 6, palette, core, center, Vector3.ONE * radius * 1.28, "crest", true)
			particles(count, "burst", palette, core, center)
		"ring", "pound":
			layer(floor_card(), 9, palette, core, center + Vector3.UP * 0.055, Vector3.ONE * radius, "expand")
			layer(floor_card(), 9, palette, core, center + Vector3.UP * 0.043, Vector3.ONE * radius * 0.74, "echo")
			if mode == "pound":
				add_cloud(palette.darkened(0.42), core, radius * 0.72, 4)
			particles(count, "ground", palette, core, center)
		"dust", "cloud":
			add_cloud(palette, core, radius, 5 if mode == "cloud" else 4)
			if mode == "cloud":
				layer(floor_card(), 9, palette, core, Vector3.UP * 0.04, Vector3.ONE * radius, "zone")
			particles(count, "float" if mode == "cloud" else "ground", palette, core, center)
		"wave", "fire":
			var style_id := 10 if mode == "wave" else 1
			var crest := layer(ribbon(angle), style_id, palette, core, center, Vector3(radius, 1, radius), "wave")
			crest.rotation.x = 0.48
			var foam := layer(ribbon(angle), 0, core, palette, center - Vector3(0, 0.18, 0), Vector3(radius * 0.88, 1, radius * 0.88), "wave")
			foam.rotation.x = 0.24
			particles(count, "forward", palette, core, center)
		"vortex", "song":
			for i in range(3):
				layer(floor_card(), 4 if mode == "vortex" else 9, palette, core,
					center + Vector3.UP * (0.06 + i * 0.28), Vector3.ONE * radius * (1.0 - 0.16 * i),
					"orbit" if mode == "vortex" else "echo")
			particles(count, "spiral", palette, core, center)
		"bolt":
			for i in range(4):
				layer(card(), 8 if i == 0 else 2, palette, core, center + Vector3.BACK * (i * 0.31),
					Vector3.ONE * radius * (1.0 - i * 0.16), "bolt", true)
		"rune", "heal", "summon", "rage", "rescue", "illusion":
			layer(floor_card(), 6 if mode != "heal" else 9, palette, core, Vector3.UP * 0.06, Vector3.ONE * radius, "zone")
			if mode == "illusion":
				for side in [-1.0, 1.0]:
					layer(card(), 5, palette, core, center + Vector3(side * radius * 0.56, 0.8, 0),
						Vector3(radius * 0.55, radius * 1.09, 1), "ghost", true)
				add_cloud(palette, core, radius * 0.75, 3)
			elif mode == "summon" or mode == "rage":
				for i in range(3):
					var phase := i * TAU / 3.0
					layer(card(), 8 if mode == "rage" else 5, palette, core,
						Vector3(cos(phase) * radius * 0.51, 0.65, sin(phase) * radius * 0.51),
						Vector3(radius * 0.48, radius * 0.93, 1), "rise", true)
			elif mode == "rescue":
				for i in range(4):
					layer(card(), 7, palette, core, Vector2.from_angle(i * TAU / 4).x * Vector3.RIGHT * radius * 0.6
						+ Vector2.from_angle(i * TAU / 4).y * Vector3.BACK * radius * 0.6 + Vector3.UP * 0.86,
						Vector3.ONE * 0.31, "rise", true)
			particles(count, "spiral" if mode != "rune" else "float", palette, core, center)
		"warning_disk", "warning_sector", "warning_lane":
			var danger := Color("#ffab52")
			var edge := Color("#fff3cb")
			if mode == "warning_sector":
				var sector := layer(ribbon(angle, true), 11, danger, edge, Vector3.UP * 0.045,
					Vector3(radius, 1, radius), "warning")
				sector.rotation.y = float(options.get("offset_yaw", 0.0))
			elif mode == "warning_lane":
				var width := clampf(float(options.get("half_width_m", preset.get("width", 0.85))), 0.05, 12.0)
				layer(floor_card(), 12, danger, edge, Vector3(0, 0.045, -radius * 0.5),
					Vector3(width, 1, radius * 0.5), "warning")
			else:
				layer(floor_card(), 3, danger, edge, Vector3.UP * 0.045, Vector3.ONE * (radius / 0.88), "warning")
	animate(0.0)


func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= lifetime:
		hide()
		queue_free()
		return
	animate(elapsed / lifetime)


func animate(t: float) -> void:
	var remain := 1.0 - smoothstep(0.37, 1.0, t)
	var growth := 1.0 - pow(1.0 - t, 3.0)
	for entry in layers:
		var piece: MeshInstance3D = entry.node
		var material: ShaderMaterial = entry.material
		var base: Vector3 = entry.position
		var size: Vector3 = entry.scale
		var opacity := remain
		match entry.motion:
			"sweep":
				piece.rotation.y = direction * lerpf(-0.67, 0.74, growth)
				piece.scale = size * lerpf(0.8, 1.06, growth)
			"flash":
				piece.scale = size * lerpf(0.3, 1.05, growth)
				opacity = pow(1.0 - t, 2.0)
			"crest":
				piece.scale = size * lerpf(0.47, 1.12, growth)
				piece.rotation.z = t * 0.78
			"expand", "echo":
				var offset := 0.14 if entry.motion == "echo" else 0.0
				var u := clampf((t - offset) / (1.0 - offset), 0.0, 1.0)
				piece.scale = size * lerpf(0.12, 1.0, u)
				opacity = (1.0 - smoothstep(0.68, 1.0, u)) * (0.68 if offset > 0.0 else 1.0)
			"cloud":
				var drift := Vector3(base.x * 0.58, 0.37, base.z * 0.58 + travel)
				piece.position = base + drift * t
				piece.scale = size * lerpf(0.49, 1.24, growth)
				opacity = smoothstep(0.0, 0.13, t) * (1.0 - smoothstep(0.53, 1.0, t))
			"wave":
				piece.position = base + Vector3.FORWARD * travel * t
				piece.scale = size * lerpf(0.56, 1.0, growth)
			"orbit":
				piece.rotation.y = t * TAU * (1.2 - base.y)
				piece.scale = size * lerpf(0.73, 1.0, growth)
				opacity = 1.0 - smoothstep(0.67, 1.0, t)
			"bolt":
				piece.position = base + Vector3.FORWARD * travel * t
				opacity = 1.0 - smoothstep(0.85, 1.0, t)
			"rise", "ghost":
				piece.position = base + Vector3(base.x * 0.33, t * 0.7, base.z * 0.33) * t
				piece.scale = size * lerpf(0.53, 1.18, growth)
				opacity = smoothstep(0.0, 0.16, t) * remain
			"zone":
				piece.rotation.y = t * 0.5
				piece.scale = size * lerpf(0.8, 1.0, growth)
			"warning":
				opacity = 0.78 + t * 0.22
		material.set_shader_parameter("phase", t)
		material.set_shader_parameter("opacity", opacity)
	if batch:
		animate_particles(t)


func layer(mesh: Mesh, style: int, tint: Color, core: Color, at: Vector3,
		size: Vector3, motion: String, billboard := false) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = SURFACE
	mat.set_shader_parameter("cloud_noise", CLOUD_NOISE)
	mat.set_shader_parameter("style", style)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("core", core)
	mat.set_shader_parameter("seed", rng.randf_range(0.0, 80.0))
	piece.mesh = mesh
	piece.material_override = mat
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position = at
	piece.scale = size
	add_child(piece)
	if billboard and get_viewport().get_camera_3d():
		var camera := get_viewport().get_camera_3d()
		# Face the camera once. The effect keeps its world orientation during playback.
		if camera.global_position.distance_squared_to(piece.global_position) > 0.01:
			var view := (camera.global_position - piece.global_position).normalized()
			var up := Vector3.RIGHT if absf(view.dot(Vector3.UP)) > 0.98 else Vector3.UP
			piece.look_at(camera.global_position, up, true)
	layers.append({"node": piece, "material": mat, "position": at, "scale": size, "motion": motion})
	return piece


func add_cloud(tint: Color, core: Color, radius: float, count: int) -> void:
	for i in range(count):
		var a := TAU * i / count + rng.randf_range(-0.24, 0.24)
		var at := Vector3(cos(a) * radius * 0.35, rng.randf_range(0.22, 0.58), sin(a) * radius * 0.35)
		var size := radius * rng.randf_range(0.49, 0.72)
		layer(card(), 2, tint, core, at, Vector3(size, size * 0.72, 1), "cloud", true)


func particles(count: int, mode: String, tint: Color, core: Color, origin: Vector3) -> void:
	particle_mode = mode
	batch = MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = particle_mesh()
	batch.instance_count = clampi(count, 0, PARTICLE_LIMIT)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var extent := spread * 2.0 + travel + 2.0
	instance.custom_aabb = AABB(Vector3.ONE * -extent, Vector3.ONE * extent * 2.0)
	add_child(instance)
	for i in range(batch.instance_count):
		var a := rng.randf_range(0.0, TAU)
		var distance := rng.randf_range(0.25, 1.0) * spread
		motes.append({"angle": a, "distance": distance, "origin": origin, "size": rng.randf_range(0.027, 0.084),
			"lift": rng.randf_range(0.35, 1.38), "color": tint.lerp(core, rng.randf_range(0.12, 0.88))})


func animate_particles(t: float) -> void:
	for i in range(motes.size()):
		var mote := motes[i]
		var a: float = mote.angle
		var point: Vector3 = mote.origin
		var distance: float = mote.distance
		var lift: float = mote.lift
		var size: float = mote.size * maxf(0.001, 1.0 - smoothstep(0.39, 1.0, t))
		var radial := Vector3(cos(a), 0, sin(a))
		var speed := 1.0 - pow(1.0 - t, 2)
		match particle_mode:
			"ground", "burst":
				point += radial * distance * (0.09 + 0.87 * speed)
				point.y += sin(t * PI) * lift * (0.7 if particle_mode == "ground" else 0.48)
			"spiral":
				a += t * 5.3
				point += Vector3(cos(a) * distance * 0.73, (0.1 + t) * lift, sin(a) * distance * 0.73)
			"float":
				point += radial * distance * (0.47 + t * 0.32) + Vector3.UP * (0.16 + t * lift)
			"forward":
				point += Vector3(radial.x * distance * speed, sin(t * PI) * lift, -travel * t - distance * 0.35)
		var shape := Vector3(size, size * (3.8 if particle_mode == "burst" else 1.9), size)
		var orient := Basis.from_euler(Vector3(a * 1.25 + t, a, a * 0.5 - t))
		batch.set_instance_transform(i, Transform3D(orient.scaled_local(shape), point))
		batch.set_instance_color(i, mote.color)


static func card() -> Mesh:
	if not mesh_cache.has("card"):
		var quad := QuadMesh.new()
		quad.size = Vector2(2, 2)
		mesh_cache["card"] = quad
	return mesh_cache["card"]


static func floor_card() -> Mesh:
	if not mesh_cache.has("floor"):
		var plane := PlaneMesh.new()
		plane.size = Vector2(2, 2)
		mesh_cache["floor"] = plane
	return mesh_cache["floor"]


static func particle_mesh() -> Mesh:
	if not mesh_cache.has("particle"):
		var gem := SphereMesh.new()
		gem.radius = 0.52
		gem.height = 1.2
		gem.radial_segments = 4
		gem.rings = 1
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		gem.material = mat
		mesh_cache["particle"] = gem
	return mesh_cache["particle"]


static func ribbon(angle: float, sector := false) -> ArrayMesh:
	var key := "%s:%s" % [angle, sector]
	if mesh_cache.has(key):
		return mesh_cache[key]
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(DETAIL + 1):
		var u := float(i) / DETAIL
		var a := (u - 0.5) * angle
		var edge := Vector3(sin(a), 0, -cos(a))
		var inner := 0.015 if sector else 1.0 - sin(u * PI) * 0.34
		vertices.append(edge * inner)
		vertices.append(edge)
		uv.append(Vector2(u, 0))
		uv.append(Vector2(u, 1))
		if i < DETAIL:
			var index := i * 2
			indices.append_array([index, index + 1, index + 2, index + 1, index + 3, index + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh_cache[key] = mesh
	return mesh
