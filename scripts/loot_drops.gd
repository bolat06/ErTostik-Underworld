extends Node3D
## Monster drops: every regular monster leaves one pickup where it falls —
## a red heart (health), a steel shield (armor) or a gold coin. Walk close and it flies to you.
## A glowing ring under each pickup makes it read from the iso camera.

const Vfx = preload("res://art/vfx/pack.gd")
const CombatFeedback = preload("res://scripts/combat_feedback.gd")
const MAGNET := 2.3
const TAKE := .55
const LIFETIME := 30.0
const HEAL := 20
const ARMOR := 15
const MAX_ARMOR := 50
const KINDS := {
	"health": {"color": Color("#ff4d5e"), "glow": Color("#ff7a86")},
	"armor": {"color": Color("#8fc4ff"), "glow": Color("#b9dcff")},
	"gold": {"color": Color("#ffc94a"), "glow": Color("#ffe08a")},
}

var chapter: Node3D
var items: Array[Dictionary] = []
var clock := 0.0


## Pick a drop that helps: hurt heroes see more hearts, and armor never overfills.
func choose() -> String:
	var weights := {"health": 34.0, "armor": 28.0, "gold": 38.0}
	if chapter.hp < chapter.MAX_HP * .5:
		weights.health = 60.0
	elif chapter.hp >= chapter.MAX_HP:
		weights.health = 12.0
	if chapter.armor >= MAX_ARMOR:
		weights.armor = 0.0
	var total := 0.0
	for w in weights.values():
		total += w
	var roll := randf() * total
	for kind: String in weights:
		roll -= weights[kind]
		if roll <= 0.0:
			return kind
	return "gold"


func drop(at: Vector3, kind := "") -> void:
	if kind.is_empty():
		kind = choose()
	var node := build(kind)
	add_child(node)
	var floor_y: float = chapter.ground_height(at) if chapter.has_method("ground_height") else at.y
	var rest := Vector3(at.x, maxf(floor_y, at.y), at.z)
	node.global_position = rest + Vector3.UP * .9
	# a small hop out of the body, then it settles and bobs
	var land := node.create_tween()
	land.tween_property(node, "global_position", rest + Vector3.UP * .05, .45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	items.append({"node": node, "kind": kind, "age": 0.0, "rest": rest, "flying": false})


func _physics_process(delta: float) -> void:
	clock += delta
	if not is_instance_valid(chapter) or not is_instance_valid(chapter.hero):
		return
	var hero_at: Vector3 = chapter.hero.global_position
	for item in items.duplicate():
		var node: Node3D = item.node
		if not is_instance_valid(node):
			items.erase(item)
			continue
		item.age += delta
		var icon: Node3D = node.get_node("Icon")
		icon.rotation.y += delta * 2.4
		icon.position.y = .62 + sin(clock * 3.2 + item.rest.x) * .08
		var ring: Node3D = node.get_node("Ring")
		var pulse := 1.5 * (.9 + sin(clock * 4.0) * .12)
		ring.scale = Vector3(pulse, 1, pulse)
		var gap := hero_at - node.global_position
		var same_floor := absf(gap.y) < 1.3
		gap.y = 0
		if chapter.hp > 0 and same_floor and (item.flying or gap.length() < MAGNET) and item.age > .45:
			item.flying = true
			node.global_position += gap.normalized() * minf(gap.length(), delta * (6.0 + item.age * 4.0))
			if gap.length() < TAKE:
				collect(item)
				continue
		if item.age > LIFETIME - 3.0:
			node.visible = fmod(item.age * 8.0, 1.0) > .35
		if item.age > LIFETIME:
			items.erase(item)
			node.queue_free()


func collect(item: Dictionary) -> void:
	items.erase(item)
	var node: Node3D = item.node
	var at: Vector3 = chapter.hero.position + Vector3.UP * 1.0
	var label := ""
	var tint: Color = KINDS[item.kind].glow
	match item.kind:
		"health":
			var before: int = chapter.hp
			chapter.hp = mini(chapter.MAX_HP, chapter.hp + HEAL)
			label = "+%d ♥" % maxi(chapter.hp - before, 0)
			Sfx.play("heal", -4.0)
			Vfx.spawn(chapter.effects, "healing", chapter.hero.global_transform, {"radius": .9})
		"armor":
			chapter.armor = mini(MAX_ARMOR, chapter.armor + ARMOR)
			label = "+%d %s" % [ARMOR, Game.T("armor_short")]
			Sfx.play("armor", -3.0)
		"gold":
			var amount := 8 + int(chapter.get("tier_bonus") if chapter.get("tier_bonus") != null else 0) + randi() % 5
			Game.data.gold += amount
			label = "+%d ◆" % amount
			Sfx.play("coin", -2.0)
			if chapter.has_method("refresh_bar"):
				chapter.refresh_bar()
	CombatFeedback.show_damage(chapter.effects, at, label, tint)
	chapter.update_hud()
	node.queue_free()


func clear() -> void:
	for item in items:
		if is_instance_valid(item.node):
			item.node.queue_free()
	items.clear()


static func unshaded(color: Color, energy := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if energy != 1.0:
		mat.albedo_color = color * energy
	return mat


static func lit(color: Color, metal := .3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = .35
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = .55
	return mat


static func ring(inner: float, outer: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		var a := Vector3(cos(TAU * i / 40.0), 0, sin(TAU * i / 40.0))
		var b := Vector3(cos(TAU * (i + 1) / 40.0), 0, sin(TAU * (i + 1) / 40.0))
		for v in [a * inner, a * outer, b * outer, a * inner, b * outer, b * inner]:
			tool.add_vertex(v)
	return tool.commit()


static func part(parent: Node3D, mesh: Mesh, mat: Material, at := Vector3.ZERO, turn := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = at
	m.rotation = turn
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Loot_" + kind
	var info: Dictionary = KINDS[kind]
	var halo := Node3D.new()
	halo.name = "Ring"
	root.add_child(halo)
	part(halo, ring(.30, .40), unshaded(info.glow, 1.3), Vector3(0, .04, 0))
	part(halo, ring(.40, .44), unshaded(Color("#141c22")), Vector3(0, .035, 0))
	var icon := Node3D.new()
	icon.name = "Icon"
	root.add_child(icon)
	match kind:
		"health":
			# two spheres and a turned box make a chunky heart
			var mat := lit(info.color, .1)
			var ball := SphereMesh.new()
			ball.radius = .12
			ball.height = .24
			part(icon, ball, mat, Vector3(-.085, .06, 0))
			part(icon, ball, mat, Vector3(.085, .06, 0))
			var tip := BoxMesh.new()
			tip.size = Vector3(.2, .2, .2)
			part(icon, tip, mat, Vector3(0, -.035, 0), Vector3(0, 0, PI * .25))
			var cross := BoxMesh.new()
			cross.size = Vector3(.14, .04, .26)
			var white := lit(Color.WHITE, 0.0)
			part(icon, cross, white, Vector3(0, .05, .125), Vector3(PI * .5, 0, 0))
			part(icon, cross, white, Vector3(0, .05, .125), Vector3(PI * .5, PI * .5, 0))
		"armor":
			# a kite shield with a gold boss
			var face := CylinderMesh.new()
			face.top_radius = .2
			face.bottom_radius = .2
			face.height = .05
			face.radial_segments = 6
			part(icon, face, lit(info.color, .8), Vector3.ZERO, Vector3(PI * .5, 0, 0))
			var rim := TorusMesh.new()
			rim.inner_radius = .17
			rim.outer_radius = .22
			part(icon, rim, lit(Color("#d8e6f5"), .9), Vector3.ZERO, Vector3(PI * .5, 0, 0))
			var boss := SphereMesh.new()
			boss.radius = .06
			boss.height = .09
			part(icon, boss, lit(Color("#ffcf5a"), .9), Vector3(0, 0, .04))
		"gold":
			var coin := CylinderMesh.new()
			coin.top_radius = .17
			coin.bottom_radius = .17
			coin.height = .05
			var gold := lit(info.color, .95)
			part(icon, coin, gold, Vector3.ZERO, Vector3(PI * .5, 0, 0))
			var hole := BoxMesh.new()
			hole.size = Vector3(.07, .07, .06)
			part(icon, hole, lit(Color("#7a5310"), .6), Vector3.ZERO, Vector3(0, 0, PI * .25))
			part(icon, coin, gold, Vector3(.16, -.22, -.05), Vector3(PI * .5, .4, 0)).scale = Vector3.ONE * .7
	var light := OmniLight3D.new()
	light.light_color = info.glow
	light.light_energy = .9
	light.omni_range = 1.5
	light.position.y = .5
	root.add_child(light)
	icon.scale = Vector3.ONE * 1.7
	halo.scale = Vector3.ONE * 1.5
	return root
