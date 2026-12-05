extends Node3D
## Room-edge dressing only. Mechanisms and the authored floor remain in the route.

const THEMES := {
	"cave": ["#374051", "#76d9c9", "#cbc1a1"], "mine": ["#503c37", "#ef9e60", "#ba9a85"],
	"lake": ["#2c4960", "#4bd7e3", "#c9dbc9"], "shadow": ["#3c3153", "#be90ef", "#c4abc8"],
	"prison": ["#443d51", "#f1b273", "#d5c1a3"], "surface": ["#5d4f47", "#f6c07c", "#e5d3a0"],
}
const SET_PIECES := {
	"cave": "01_caves/stalagmite_cluster.glb", "mine": "03_copper_mines/copper_ore.glb",
	"lake": "04_underground_lake/wave_totem.glb", "shadow": "05_shadow_realm/echo_stone.glb",
	"prison": "06_ancient_prison/broken_pillar.glb", "surface": "07_steppe_arena/steppe_menhir.glb",
}
var materials := {}
var random := RandomNumberGenerator.new()


func dress_route(route: Node3D) -> void:
	random.seed = hash(str(route.style) + "_dressing")
	var colors: Array = THEMES[route.style]
	var rooms: Array = route.room_rects.keys()
	var lamps := 0
	for i in rooms.size():
		var room: Rect2 = route.room_rects[rooms[i]]
		if minf(room.size.x, room.size.y) < 4.0:
			continue
		var outward := [Vector2.LEFT, Vector2.UP, Vector2.RIGHT, Vector2.DOWN]
		for pass_index in 4:
			var side: Vector2 = outward[(i + pass_index) % 4]
			var edge := room.get_center() + side * room.size * .5
			var tangent := Vector2(-side.y, side.x)
			for j in [-1, 0, 1]:
				var center: Vector2 = edge + tangent * float(j) * 1.38 + side * .88
				if boundary_gap(route, center, tangent):
					wall(Vector3(center.x, 6.4, center.y), side, Color(colors[0]), j == 0 and i % 3 == 0)
			var spot := edge - side * .71 + tangent * minf(2.18, maxf(room.size.x, room.size.y) * .20)
			if not route.contains(Vector3(spot.x, 6.4, spot.y), .18):
				continue
			var at := Vector3(spot.x, 6.4, spot.y)
			var facing := Vector3(-side.x, 0, -side.y)
			dress_cluster(at, facing, colors, i)
			if room.size.x * room.size.y > 78.0:
				var second: Vector3 = at - Vector3(tangent.x, 0, tangent.y) * 3.1
				if route.contains(second, .29):
					dress_cluster(second, facing, colors, i + 1)
					if i % 3 == 0:
						set_piece(route.style, second + facing * .39, facing)
			if lamps < 6 and i % 2 == 0:
				lantern(at + facing * .32, Color(colors[1]))
				lamps += 1
			break


func dress_arena(host: Node3D, style: String) -> void:
	random.seed = hash(style + "_arena")
	var colors: Array = THEMES[style]
	for candidate: Vector3 in [Vector3(-3.7, .03, -.82), Vector3(3.7, .03, -.48),
			Vector3(-3.9, .03, -2.95), Vector3(3.9, .03, -2.45)]:
		if host.walkable(candidate, .3):
			var facing := Vector3(-candidate.x, 0, 0).normalized()
			dress_cluster(candidate, facing, colors, int(absf(candidate.z)))


func set_piece(style: String, at: Vector3, facing: Vector3) -> void:
	var asset := load("res://art/environment/ertostik/common/" + str(SET_PIECES[style])) as PackedScene
	var prop := asset.instantiate() as Node3D
	add_child(prop)
	prop.position = at
	prop.rotation.y = atan2(facing.x, facing.z)
	prop.scale = Vector3.ONE * .48


func boundary_gap(route: Node3D, edge: Vector2, tangent: Vector2) -> bool:
	for offset in [-.64, 0.0, .64]:
		var at: Vector2 = edge + tangent * offset
		if route._on_floor(at):
			return false
		for path in route.data.get("detours", []):
			for row: Array in path.rects:
				var area := Rect2(row[0], row[1], row[2], row[3]).grow(.45)
				if area.has_point(at):
					return false
	return true


func dress_prologue() -> void:
	random.seed = 3921
	var colors: Array = THEMES.cave
	for point: Vector3 in [Vector3(-1.6, .01, 8.3), Vector3(2.3, .01, 1.7), Vector3(-1.1, .05, -15.2), Vector3(-1.45, .10, -20.7)]:
		dress_cluster(point, Vector3.BACK, colors, int(absf(point.z)))


func wall(at: Vector3, side: Vector2, tint: Color, tall: bool) -> void:
	var wall_root := Node3D.new()
	wall_root.name = "RaisedWall"
	add_child(wall_root, true)
	wall_root.position = at
	wall_root.rotation.y = atan2(side.x, side.y)
	var height := random.randf_range(.83, 1.12) + (.23 if tall else 0.0)
	var footing := BoxMesh.new()
	footing.size = Vector3(1.37, .74, 1.32)
	piece(wall_root, footing, Vector3(0, -.34, -.39), tint.darkened(.30))
	var lower := BoxMesh.new()
	lower.size = Vector3(1.34, .57, .48)
	piece(wall_root, lower, Vector3(0, .285, 0), tint.darkened(.15))
	for i in 2:
		var block := BoxMesh.new()
		block.size = Vector3(.62, height - .55 + random.randf_range(-.07, .07), .47)
		var stone := piece(wall_root, block, Vector3(-.33 + i * .66, .55 + block.size.y * .5, 0), tint.lightened(random.randf_range(.02, .14)))
		stone.rotation_degrees.y = random.randf_range(-3, 3)
	var cap := BoxMesh.new()
	cap.size = Vector3(1.34, .095, .51)
	piece(wall_root, cap, Vector3(0, height + .045, 0), tint.lightened(.21))
	var boundary := StaticBody3D.new()
	boundary.collision_layer = 1
	boundary.collision_mask = 0
	wall_root.add_child(boundary)
	var collision := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(1.30, height, .45)
	collision.shape = bounds
	collision.position.y = height * .5
	boundary.add_child(collision)


func dress_cluster(at: Vector3, facing: Vector3, colors: Array, variant: int) -> void:
	var cluster := Node3D.new()
	cluster.name = "RoomDetail"
	add_child(cluster, true)
	cluster.position = at
	cluster.rotation.y = atan2(facing.x, facing.z)
	for j in 3:
		var pebble := SphereMesh.new()
		pebble.radial_segments = 5
		pebble.rings = 2
		var chip := piece(cluster, pebble, Vector3(random.randf_range(-.59, .59), .06, random.randf_range(-.27, .24)), Color(colors[0]).lightened(.09))
		chip.scale = Vector3(.12 + j * .05, .10, .16 + j * .03)
	if variant % 3 != 2:
		skull(cluster, Color(colors[2]))
	if variant % 3 != 1:
		web(cluster, Color(colors[2]).lightened(.48))
	if variant % 2 == 0:
		for j in 3:
			var gem := PrismMesh.new()
			gem.size = Vector3(.12 + .05 * j, .24 + .085 * j, .12 + .04 * j)
			var mineral := piece(cluster, gem, Vector3(.47 + .13 * j, gem.size.y * .5, .11), Color(colors[1]), .25)
			mineral.rotation_degrees.z = 12.0 - j * 13.0


func skull(parent: Node3D, tint: Color) -> void:
	var bone := SphereMesh.new()
	bone.radial_segments = 8
	bone.rings = 4
	var cranium := piece(parent, bone, Vector3(-.23, .27, .13), tint)
	cranium.scale = Vector3(.29, .28, .28)
	var jaw := BoxMesh.new()
	jaw.size = Vector3(.18, .10, .16)
	piece(parent, jaw, Vector3(-.23, .16, .27), tint.darkened(.08))
	var socket := SphereMesh.new()
	socket.radial_segments = 6
	socket.rings = 3
	for x in [-.061, .061]:
		piece(parent, socket, Vector3(-.23 + x, .27, .245), Color("#22202b")).scale = Vector3(.078, .075, .026)
	var shard := BoxMesh.new()
	shard.size = Vector3(.31, .047, .056)
	piece(parent, shard, Vector3(-.50, .08, .18), tint.darkened(.08)).rotation.y = .60
	piece(parent, shard, Vector3(.04, .065, .22), tint.darkened(.12)).rotation.y = -1.18


func web(parent: Node3D, tint: Color) -> void:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var origin := Vector3(-.56, .92, .10)
	var tips: Array[Vector3] = []
	for i in 7:
		var angle := i * PI / 12.0
		var tip := origin + Vector3(cos(angle) * 1.02, -sin(angle) * .82, .06 * i / 7.0)
		tips.append(tip)
		mesh.surface_add_vertex(origin)
		mesh.surface_add_vertex(tip)
	for radius in [.30, .55, .81, .98]:
		for i in tips.size() - 1:
			mesh.surface_add_vertex(origin.lerp(tips[i], radius))
			mesh.surface_add_vertex(origin.lerp(tips[i + 1], radius + .03))
	mesh.surface_end()
	piece(parent, mesh, Vector3.ZERO, tint, .34)


func lantern(at: Vector3, shade: Color) -> void:
	var source := OmniLight3D.new()
	source.light_color = shade
	source.light_energy = 1.33
	source.omni_range = 4.1
	add_child(source)
	source.position = at + Vector3.UP * 1.0


func piece(parent: Node3D, mesh: Mesh, at: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var key := str(color) + "/" + str(glow)
	if not materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = .96
		if glow > 0.0:
			material.emission_enabled = true
			material.emission = color
			material.emission_energy_multiplier = glow
		materials[key] = material
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	item.material_override = materials[key]
	parent.add_child(item)
	item.position = at
	return item
