extends RefCounted

const ENV := "res://art/environment/ertostik/"
const FLOOR := ENV + "common/00_common/"
const ROCK := ENV + "tutorial/natural/"
const STONE = preload("res://art/environment/ertostik/interactives/weathered_stone.gdshader")
const STONE_COLORS := {
	"cave": Color("#546166"), "mine": Color("#67584e"), "lake": Color("#4a6467"),
	"shadow": Color("#554f67"), "prison": Color("#5f514d"), "surface": Color("#64564c"),
}
const PALETTES := {
	"cave": Color("#68b4b6"), "mine": Color("#d29359"), "lake": Color("#59b6d0"),
	"shadow": Color("#a38aeb"), "prison": Color("#c66f57"), "surface": Color("#ed9b59"),
}

static func build(chapter: Node3D, style: String) -> void:
	var geo: Node3D = chapter.geometry
	var energy: Color = PALETTES[style]
	slabs(geo, Vector3(0, -.018, 2), Vector2(18, 12), style)
	inlay(geo, energy.lerp(Color("#b09358"), .7))
	for z in [-9, -7, -5, 9]:
		slabs(geo, Vector3(0, -.021, z), Vector2(2.32, 2), style)
		for side in [-1.0, 1.0]:
			chapter.load_model(geo, ROCK + "rock_scree.glb", Vector3(side * 1.9, -.06, z))
	for side: float in [-1.0, 1.0]:
		for z in range(-4, 9, 2):
			var rock: Node3D = chapter.load_model(geo, ROCK + "rock_boulder.glb", Vector3(side * 9.45, -.37, z))
			if rock:
				rock.scale = Vector3(1.6, 1.75 + float(posmod(z, 3)) * .32, 1.9)
				rock.rotation.y = .67 * z
			if z % 4 == 0:
				chapter.load_model(geo, FLOOR + "column_balbal.glb", Vector3(side * 8.73, -.10, z + .17))
		for x in range(2, 9, 2):
			var flank := side * x
			chapter.load_model(geo, ROCK + "natural_stalagmites.glb", Vector3(flank, -.06, -4.28))
			chapter.load_model(geo, ROCK + "rock_boulder.glb", Vector3(flank, -.34, 8.42))
		for z in [-2.0, 4.4]:
			var point := Vector3(side * 7.9, 0, z)
			chapter.load_model(geo, FLOOR + "crystal_cluster.glb", point)
			var beacon := OmniLight3D.new()
			beacon.position = point + Vector3.UP * 2.6
			beacon.light_color = energy if z < 0 else energy.lerp(Color("#ffb575"), .58)
			beacon.light_energy = 3.0
			beacon.omni_range = 9.0
			geo.add_child(beacon)
	chapter.get_node("Fill").light_energy = .78
	chapter.get_node("Lantern").light_energy = 1.15

static func slabs(parent: Node3D, at: Vector3, size: Vector2, style: String, grade := 0.0, natural := false) -> MeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(size.x, size.y * sqrt(1.0 + grade * grade))
	var material := ShaderMaterial.new()
	material.shader = STONE
	var tone: Color = STONE_COLORS[style]
	if natural:
		tone = tone.darkened(.49)
		material.set_shader_parameter("natural", true)
	material.set_shader_parameter("stone", tone)
	material.set_shader_parameter("biome", ["cave","mine","lake","shadow","prison","surface"].find(style))
	var seams := tone.darkened(.39)
	material.set_shader_parameter("joint", seams)
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = mesh
	# Expeditions V4 chapter-map look (visual only; see scripts/v4_look.gd).
	floor_node.material_override = preload("res://scripts/v4_look.gd").floor_material(style, natural)
	floor_node.position = at
	floor_node.rotation.x = -atan(grade)
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(floor_node)
	return floor_node


static func inlay(parent: Node3D, color: Color) -> void:
	var brass := StandardMaterial3D.new()
	brass.albedo_color = color.darkened(.28)
	brass.metallic = .64
	brass.roughness = .63
	for radius in [2.65, 3.1]:
		var ring := TorusMesh.new()
		ring.inner_radius = radius - .023
		ring.outer_radius = radius + .024
		ring.rings = 48
		ring.ring_segments = 5
		var trim := MeshInstance3D.new()
		trim.mesh = ring
		trim.material_override = brass
		trim.position = Vector3(0, .006, .75)
		parent.add_child(trim)


static func exit_grotto(chapter: Node3D) -> void:
	var geo: Node3D = chapter.geometry
	slabs(geo, Vector3(0, -.50, -12.9), Vector2(20, 11.5), "cave", 0.0, true)
	slabs(geo, Vector3(0, -.018, -12.25), Vector2(11.2, 5.7), "cave")
	for side in [-1.0, 1.0]:
		for z in [-14.55, -12.2, -9.78]:
			var stone: Node3D = chapter.load_model(geo, ROCK + "rock_boulder.glb", Vector3(side * 5.45, -.18, z))
			if stone:
				stone.scale = Vector3(2.0, 2.12, 1.7)
		var pos := Vector3(side * 3.72, 0, -12.1)
		chapter.load_model(geo, FLOOR + "column_balbal.glb", pos)
		chapter.load_model(geo, FLOOR + "crystal_cluster.glb", pos + Vector3.BACK * 1.6)
		var light := OmniLight3D.new()
		light.position = pos + Vector3.UP * 2.0
		light.light_color = Color("#72dbc2")
		light.light_energy = 2.7
		light.omni_range = 7.4
		geo.add_child(light)


static func contains(at: Vector3, radius: float, grotto := false) -> bool:
	for dx in [-radius, radius]:
		for dz in [-radius, radius]:
			var x: float = at.x + dx
			var z: float = at.z + dz
			var edge := 8.88 if z >= -3.87 and z <= 7.86 else 1.04
			if grotto and z < -9.38:
				if absf(x) > 5.35 or z < -14.8:
					return false
				continue
			if absf(x) > edge or z < -9.64:
				return false
	return true
