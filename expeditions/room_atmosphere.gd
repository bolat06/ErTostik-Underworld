extends Node3D

const COLORWAYS := {
	"cave": ["#28685f", "#d19b58", "#132637", "#294655"],
	"mine": ["#31636a", "#bc6739", "#251c28", "#523936"],
	"lake": ["#246c78", "#a7c5b0", "#112c41", "#276277"],
	"shadow": ["#584580", "#a778c6", "#211b37", "#433252"],
	"prison": ["#54485b", "#d09b60", "#241d26", "#483441"],
	"surface": ["#6e6556", "#d1ae77", "#263645", "#4c6171"],
}
# Landmarks sit along the edge of the named room, away from its switches and path.
const VIGNETTES := {
	"cave": ["split", "lens", "deep", "01_caves/stalagmite_cluster.glb", "00_common/crystal_cluster.glb"],
	"mine": ["depot", "works", "yard", "03_copper_mines/copper_ore.glb", "03_copper_mines/mine_track_2m.glb"],
	"lake": ["bank", "island", "docks", "04_underground_lake/water_basin.glb", "04_underground_lake/wave_totem.glb"],
	"shadow": ["hub", "westmaze", "spiral", "05_shadow_realm/echo_stone.glb", "02_cursed_grove/hanging_charms.glb"],
	"prison": ["yard", "bunk", "mess", "06_ancient_prison/broken_pillar.glb", "06_ancient_prison/chain_anchor.glb"],
	"surface": ["crest", "exposed", "rim", "07_steppe_arena/steppe_menhir.glb", "00_common/rock_low.glb"],
}
const PROPS := "res://art/environment/ertostik/common/"
var generator := RandomNumberGenerator.new()


func build(route: Node3D) -> void:
	var colors: Array = COLORWAYS[route.style]
	generator.seed = hash(route.style + "_room_atmosphere")
	grade_geometry(route.art.get_node("Geometry/Trail"), "surface_story", .88, Color(colors[0]), Color(colors[1]))
	grade_geometry(route.art.get_node("Geometry/Ledges"), "cavern_tint", .66, Color(colors[0]), Color(colors[1]))
	build_depth(route, Color(colors[2]), Color(colors[3]))
	build_edges(route, Color(colors[0]), Color(colors[1]))
	build_vignettes(route, Color(colors[1]))


func grade_geometry(root: Node3D, parameter: String, amount: float, first: Color, second: Color) -> void:
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	var variants := {}
	for mesh: MeshInstance3D in meshes:
		var existing := mesh.material_override as ShaderMaterial
		if existing == null:
			continue
		if not variants.has(existing):
			var tone := existing.duplicate() as ShaderMaterial
			tone.set_shader_parameter(parameter, amount)
			if parameter == "surface_story":
				tone.set_shader_parameter("mineral_tint", first)
				tone.set_shader_parameter("vein_tint", second)
			else:
				tone.set_shader_parameter("trace_tint", first.lerp(second, .22).lightened(.25))
			variants[existing] = tone
		mesh.material_override = variants[existing]


func build_depth(route: Node3D, ink: Color, haze: Color) -> void:
	var area := Rect2()
	for rect: Rect2 in route.floor_rects:
		area = area.merge(rect) if area.has_area() else rect
	area = area.grow(25.0)
	area.size.y -= maxf(0.0, 61.0 - area.position.y)
	area.position.y = maxf(61.0, area.position.y)
	var terrain := PlaneMesh.new()
	terrain.size = area.size
	var plane := MeshInstance3D.new()
	plane.name = "CavernDepth"
	plane.mesh = terrain
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://expeditions/meshes/cavern_depth.gdshader")
	m.set_shader_parameter("depth_ink", ink.darkened(.46))
	m.set_shader_parameter("haze_ink", haze)
	plane.material_override = m
	add_child(plane)
	plane.position = Vector3(area.get_center().x, 1.0, area.get_center().y)

	var formations: Array[Transform3D] = []
	var tints: Array[Color] = []
	for room: Rect2 in route.room_rects.values():
		for i in 9:
			var theta := i * TAU / 9.0 + generator.randf_range(-.12,.12)
			var direction := Vector2.from_angle(theta)
			var spot := room.get_center() + direction * (room.size * .5 + Vector2(2.5,2.5))
			if spot.y < 65.0 or route._on_floor(spot):
				continue
			var profile := Vector3(generator.randf_range(1.0,3.0), generator.randf_range(.75,2.4), generator.randf_range(.9,2.8))
			var shape := Basis(Vector3.UP, theta).scaled(profile)
			formations.append(Transform3D(shape, Vector3(spot.x,1.55,spot.y)))
			tints.append(ink.lerp(haze, generator.randf_range(.16,.54)))
	var rock := SphereMesh.new()
	rock.radial_segments = 6
	rock.rings = 2
	make_batch("RiftRocks", rock, formations, tints, .19)


func build_edges(route: Node3D, wet: Color, mineral: Color) -> void:
	var formations: Array[Transform3D] = []
	var tints: Array[Color] = []
	var chunks: Array[Transform3D] = []
	var chunk_tints: Array[Color] = []
	for key: String in route.room_rects:
		var room: Rect2 = route.room_rects[key]
		if minf(room.size.x, room.size.y) < 4.5:
			continue
		var side := -1.0 if hash(key) % 2 == 0 else 1.0
		var corner := room.get_center() + room.size * Vector2(.31 * side, .31)
		var at := Vector3(corner.x,6.4,corner.y)
		if not route.contains(at, .44) or too_near_control(route, at):
			continue
		for i in 6:
			var theta := generator.randf_range(0,TAU)
			var r := generator.randf_range(.13,1.07)
			var spot := at + Vector3(cos(theta)*r,0,sin(theta)*r)
			if not route.contains(spot, .13):
				continue
			var size := generator.randf_range(.09,.27)
			var scale_at := Vector3(size * 1.4, size *.69, size)
			chunks.append(Transform3D(Basis(Vector3.UP,theta).scaled(scale_at), spot + Vector3.UP*.061))
			chunk_tints.append(wet.lerp(mineral, generator.randf_range(.10,.5)).darkened(.22))
			if i < 3:
				var height := generator.randf_range(.25,.62)
				var shape := Basis(Vector3.UP,theta).rotated(Vector3.FORWARD,.16).scaled(Vector3(size*.76,height,size*.81))
				formations.append(Transform3D(shape, spot + Vector3.UP * height*.39))
				tints.append(wet.lerp(mineral, float(i)/3.4).lightened(.18))
	var shard := PrismMesh.new()
	shard.size = Vector3.ONE
	make_batch("MineralVeins", shard, formations, tints, .33)
	var fragment := SphereMesh.new()
	fragment.radial_segments = 6
	fragment.rings = 2
	make_batch("FloorShards", fragment, chunks, chunk_tints, .045)


func build_vignettes(route: Node3D, accent: Color) -> void:
	var theme: Array = VIGNETTES[route.style]
	var anchor_asset := load(PROPS + str(theme[3])) as PackedScene
	var detail_asset := load(PROPS + str(theme[4])) as PackedScene
	var dust: Array[Transform3D] = []
	var dust_tints: Array[Color] = []
	for i in 3:
		var room: Rect2 = route.room_rects[theme[i]]
		var at: Vector3 = route.center(theme[i])
		var placed := false
		for corner in [Vector2(.35, .26), Vector2(-.36, .24), Vector2(.35, -.28), Vector2(-.35, -.28)]:
			var pad: Vector2 = room.size * corner
			var inset := at + Vector3(pad.x, 0, pad.y)
			if too_near_control(route, inset) or not route.contains(inset, .76):
				continue
			var vignette := Node3D.new()
			vignette.name = "Dressed_" + str(theme[i])
			add_child(vignette)
			vignette.position = inset
			var main := anchor_asset.instantiate() as Node3D
			vignette.add_child(main)
			main.rotation.y = -.7 + i
			main.scale = Vector3.ONE * (.82 if i == 0 else .67)
			var detail := detail_asset.instantiate() as Node3D
			vignette.add_child(detail)
			detail.position = Vector3(-signf(pad.x) * .88, .025, .45)
			detail.rotation.y = .4 + i * .7
			detail.scale = Vector3.ONE * (.51 if route.style != "cave" else .75)
			for j in 24:
				var offset := Vector3(generator.randf_range(-2.6, 2.6), generator.randf_range(.12, 1.95),
					generator.randf_range(-2.1, 2.1))
				var width := generator.randf_range(.022, .055)
				dust.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * width), inset + offset))
				dust_tints.append(accent.lightened(generator.randf_range(.10, .55)))
			placed = true
			break
		if i == 0 and placed:
			build_rosette(at + Vector3(-.9, .032, 1.6), accent)
	var mote := SphereMesh.new()
	mote.rings = 2
	mote.radial_segments = 4
	make_batch("DriftingMotes", mote, dust, dust_tints, .1)
	var cloud := get_node_or_null("DriftingMotes") as MultiMeshInstance3D
	if cloud:
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://expeditions/meshes/room_motes.gdshader")
		cloud.material_override = skin


func build_rosette(at: Vector3, accent: Color) -> void:
	var motif := MeshInstance3D.new()
	motif.name = "WeatheredStoneInlay"
	motif.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	skin.albedo_color = Color(accent.darkened(.42), .46)
	skin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, skin)
	for i in 8:
		var first := i * TAU / 8.0
		var last := (i + 1) * TAU / 8.0
		# Leave chipped gaps in the outer band.
		if i != 1 and i != 5:
			inlay_stroke(mesh, Vector2.from_angle(first) * 1.42, Vector2.from_angle(last) * 1.42, .026)
		var petal := Vector2.from_angle((first + last) * .5) * .42
		var tip := Vector2.from_angle(first) * 1.11
		inlay_stroke(mesh, petal, tip, .021)
		inlay_stroke(mesh, petal, Vector2.from_angle(last) * 1.11, .021)
	mesh.surface_end()
	motif.mesh = mesh
	add_child(motif)
	motif.position = at


func inlay_stroke(mesh: ImmediateMesh, from: Vector2, to: Vector2, width: float) -> void:
	var side := (to - from).normalized().orthogonal() * width
	for p: Vector2 in [from - side, from + side, to + side, from - side, to + side, to - side]:
		mesh.surface_add_vertex(Vector3(p.x, 0, p.y))


func too_near_control(route: Node3D, at: Vector3) -> bool:
	for key: String in route.data.actions:
		if at.distance_to(route.action_position(key)) < 2.3:
			return true
	for key: String in route.data.camps:
		if at.distance_to(route.camp_position(key)) < 2.4:
			return true
	return false


func make_batch(id: String, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color], glow: float) -> void:
	if transforms.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
		batch.set_instance_color(i, colors[i])
	var view := MultiMeshInstance3D.new()
	view.name = id
	view.multimesh = batch
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = .92
	skin.emission_enabled = true
	skin.emission = Color("#477070")
	skin.emission_energy_multiplier = glow
	view.material_override = skin
	add_child(view)
