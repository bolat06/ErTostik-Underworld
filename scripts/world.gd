extends Node3D
## Gameplay world. The host (server) owns enemies, loot and the portal;
## every peer owns its own hero and tells the host what it hit.

const Dungeon = preload("res://scripts/dungeon.gd")
const Models = preload("res://scripts/models.gd")
const Heroes = preload("res://scripts/heroes.gd")
const Fx = preload("res://scripts/fx.gd")
const CombatVfx = preload("res://art/vfx/pack.gd")
const MELEE_VFX := ["hero_sword", "hero_reverse", "hero_finish", "hero_finish"]
const HERO_VFX := ["hero_sword", "hero_reverse", "hero_finish", "heavy_shock", "dodge_dust", "block_spark", "healing"]
const BOSS_MELEE_VFX := {
	"zhalmora": "double_claw",
	"tepekron": "bull_horn",
	"zhezaria": "copper_claw",
	"erlikor": "ghost_spin",
}
const TS := 2.0

const Enemies = preload("res://scripts/enemies.gd")
const ET = Enemies.ET

func ename(kind: String) -> String: return ET[kind].n

class Hero:
	var peer := 0
	var nick := ""
	var node: Node3D
	var arm: Node3D
	var label: Label3D
	var x := 0.0
	var z := 0.0
	var ang := 0.0
	var hp := 100.0
	var maxhp := 100.0
	var mp := 50.0
	var r := 0.45
	var downed := false
	var swing := 0.0
	var atk_n := 0
	var walk := 0.0
	var moving := false
	var atk := 0.0
	var dash_cd := 0.0
	var dash_t := 0.0
	var dvx := 0.0
	var dvz := 0.0
	var inv := 0.0
	var q := 0.0
	var e := 0.0
	var pot_cd := 0.0
	var hid := "kael"
	var def: Dictionary = {}
	var flags := 0
	var buff_t := 0.0
	var buff: Dictionary = {}
	var taunt_t := 0.0
	var red := 0.0
	var invis := false
	var timers: Array = []
	var base_scale := 1.0
	var ap: AnimationPlayer
	var act_t := 0.0
	var anim := ""
	var last_slot := 0
	var combo := 0
	var combo_t := 0.0
	var anims: Dictionary = {}

class Enemy:
	var id := 0
	var kind := ""
	var node: Node3D
	var arm: Node3D
	var bar_root: Node3D
	var bar: MeshInstance3D
	var h := 2.0
	var x := 0.0
	var z := 0.0
	var rot := 0.0
	var r := 0.45
	var hp := 1.0
	var maxhp := 1.0
	var spd := 4.0
	var dmg := 5.0
	var xp := 5.0
	var cd := 0.0
	var atk_cd := 1.0
	var ranged := false
	var boss := false
	var elite := false
	var aggro := false
	var kx := 0.0
	var kz := 0.0
	var swing := 0.0
	var flash := 0.0
	var wob := 0.0
	var moving := false
	var tw := 3.0
	var ts := 7.0
	var tc := 5.0
	var mode := "chase"
	var mt := 0.0
	var cdx := 0.0
	var cdz := 0.0
	var ally := false
	var wind := 0.0
	var wind_tgt := 0
	var stun := 0.0
	var owner := 0
	var mult := 1.0
	var enraged := false
	var skills := {}
	var proj := {}
	var lifesteal := false
	var wings: Array = []
	var flyer := false
	var ap: AnimationPlayer
	var act_t := 0.0
	var anim := ""
	var atk_anim := "1H_Melee_Attack_Chop"
	var anims: Dictionary = {}

var main
var dg: Dungeon = Dungeon.new()
var running := false
var paused := false
var rank := 0
var floor_n := 1
var map_root: Node3D
var fx_root: Node3D
var heroes := {}
var enemies := {}
var projs := {}
var items := {}
var waves: Array = []
var portal = null
var cam: Camera3D
var me: Hero = null
var next_eid := 1
var next_pid := 0
var next_iid := 1
var flow := PackedInt32Array()
var flow_t := 0.0
var send_t := 0.0
var esend_t := 0.0
var shake := 0.0
var t := 0.0
var boss_id := -1
var revive_acc := {}
var host_rng := RandomNumberGenerator.new()
var gate_kills := 0
var menu_root: Node3D
var torch: OmniLight3D

# ============================================================ setup
func _ready() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(.008, .01, .025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(.3, .36, .6)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(.02, .025, .06)
	env.fog_density = 0.012
	# modern lighting: ambient occlusion, indirect light, volumetric fog with light shafts
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssil_enabled = true
	env.ssil_intensity = 1.2
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.011
	env.volumetric_fog_albedo = Color(.6, .7, 1)
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_length = 40
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.18
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(.55, .65, 1)
	sun.light_energy = 0.22
	sun.rotation_degrees = Vector3(-65, 20, 0)
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.current = true
	torch = OmniLight3D.new()
	torch.light_color = Color(.8, .88, 1)
	torch.light_energy = 3.4
	torch.omni_range = 19
	torch.omni_attenuation = 1.2
	torch.shadow_enabled = true
	add_child(torch)
	fx_root = Node3D.new()
	add_child(fx_root)
	build_menu_scene()

var menu_rings: Array = []
var menu_flags: Array = []
var fire_light: OmniLight3D

func build_menu_scene() -> void:
	menu_root = Node3D.new()
	add_child(menu_root)
	# steppe ground
	Models.box(menu_root, Vector3(0, -.5, 0), Vector3(60, 1, 60), Color(.09, .11, .07))
	for k in 70:
		var gx := randf_range(-16, 16)
		var gz := randf_range(-14, 6)
		if absf(gx) < 2.5 and gz > -6: continue
		Models.box(menu_root, Vector3(gx, .12, gz), Vector3(.08, randf_range(.2, .45), .08), Color(.25, .3, .15), 0.0, Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)))
	# the black gate
	for i in 4:
		var ring := torus(menu_root, Color(.35 + i * .05, .25 + i * .12, 1), 3.0 - i * .45, .06, 3.0)
		ring.position = Vector3(0, 3.4, -5)
		ring.rotation_degrees = Vector3(90, 0, 0)
		ring.scale = Vector3(1, 1, 1.3)
		menu_rings.append(ring)
	Models.ball(menu_root, Vector3(0, 3.4, -5.15), Vector3(5, 6.5, .2), Color(.02, .01, .05))
	Fx.vortex(menu_root, Vector3(0, 3.4, -5.05), Vector2(5.2, 6.8), Color(.45, .3, 1), Color(.25, .85, 1))
	Fx.ambient(menu_root, Vector3(2.5, 3, .5), Color(.6, .5, 1), 40, .05, Vector3(0, .6, .3), 4.0, 3.0).position = Vector3(0, 3.4, -4.6)
	# fireflies over the steppe
	Fx.ambient(menu_root, Vector3(12, 2, 8), Color(1, .9, .4), 60, .045, Vector3(.3, .2, .2), 5.0, 6.0).position = Vector3(0, 1.5, -2)
	# distant mountains
	for k in 9:
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		var h := randf_range(6, 14)
		pm.size = Vector3(randf_range(10, 18), h, 4)
		mi.mesh = pm
		mi.material_override = Models.mat(Color(.05, .06, .1))
		mi.position = Vector3(-40 + k * 10 + randf_range(-3, 3), h / 2 - .5, -28 + randf_range(-3, 3))
		menu_root.add_child(mi)
	# banners (tug) around the gate
	for sx in [-1, 1]:
		var bp := Vector3(sx * 5.2, 0, -3.2)
		Models.box(menu_root, bp + Vector3(0, 2.2, 0), Vector3(.12, 4.4, .12), Color(.35, .25, .15))
		Models.ball(menu_root, bp + Vector3(0, 4.5, 0), Vector3(.25, .25, .25), Color(1, .8, .3), 4.0)
		var flag := Models.box(menu_root, bp + Vector3(sx * -.45, 3.7, 0), Vector3(.8, 1.3, .03), Color(.12, .25, .7))
		flag.name = "flag"
		Models.box(flag, Vector3(0, 0, .02), Vector3(.35, .35, .02), Color(1, .8, .3), 3.0, Vector3(0, 0, 45))
		menu_flags.append(flag)
	for sx in [-1, 1]:
		Models.box(menu_root, Vector3(sx * 3.3, 1.6, -5), Vector3(.5, 3.6, .5), Color(.12, .1, .14))
		Models.box(menu_root, Vector3(sx * 3.3, 3.5, -5), Vector3(.7, .3, .7), Color(.6, .4, 1), 2.0)
	var gl := OmniLight3D.new()
	gl.light_color = Color(.4, .5, 1)
	gl.light_energy = 3
	gl.omni_range = 9
	gl.position = Vector3(0, 3, -4)
	menu_root.add_child(gl)
	# yurts
	for y in [[Vector3(-6, 0, -1), 1.0], [Vector3(-9.5, 0, -6), 1.2], [Vector3(7, 0, -3), 1.1], [Vector3(10, 0, -9), 1.3]]:
		yurt(y[0], y[1])
	# campfire
	var fp := Vector3(-2.8, 0, 2.6)
	for k in 6:
		var a := k * TAU / 6
		Models.box(menu_root, fp + Vector3(sin(a) * .6, .1, cos(a) * .6), Vector3(.25, .2, .25), Color(.3, .3, .32))
	for k in 3: Models.box(menu_root, fp + Vector3(0, .15, 0), Vector3(.12, .12, 1.0), Color(.3, .18, .08), 0.0, Vector3(0, k * 60, 0))
	Fx.fire(menu_root, fp + Vector3(0, .25, 0), Color(1, .45, .1), 1.6)
	var sparks := Fx.ambient(menu_root, Vector3(.3, .2, .3), Color(1, .6, .2), 25, .03, Vector3(0, 2.2, 0), 5.0, 2.0)
	sparks.position = fp + Vector3(0, .6, 0)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color(1, .55, .25)
	fire_light.light_energy = 3.0
	fire_light.omni_range = 9
	fire_light.position = fp + Vector3(0, 1.2, 0)
	fire_light.shadow_enabled = true
	menu_root.add_child(fire_light)
	# moon and stars
	Models.ball(menu_root, Vector3(-14, 16, -30), Vector3(4, 4, 4), Color(.85, .9, 1), 3.0)
	for k in 120:
		Models.ball(menu_root, Vector3(randf_range(-45, 45), randf_range(8, 30), randf_range(-40, -32)), Vector3.ONE * randf_range(.08, .2), Color(.9, .92, 1), 4.0)
	set_menu_hero(Game.data.hero)

func yurt(pos: Vector3, s: float) -> void:
	var y := Node3D.new()
	y.position = pos
	y.scale = Vector3.ONE * s
	y.rotation_degrees.y = randf_range(-30, 30)
	menu_root.add_child(y)
	var wall := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 1.6
	cm.height = 1.4
	cm.radial_segments = 20
	wall.mesh = cm
	wall.material_override = Models.mat(Color(.85, .8, .7))
	wall.position.y = .7
	y.add_child(wall)
	var band := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.63
	bm.bottom_radius = 1.63
	bm.height = .2
	bm.radial_segments = 20
	band.mesh = bm
	band.material_override = Models.mat(Color(.7, .12, .1), .5)
	band.position.y = 1.15
	y.add_child(band)
	var roof := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = .3
	rm.bottom_radius = 1.75
	rm.height = .9
	rm.radial_segments = 20
	roof.mesh = rm
	roof.material_override = Models.mat(Color(.78, .72, .62))
	roof.position.y = 1.85
	y.add_child(roof)
	var top := torus(y, Color(.5, .3, .15), .32, .08, 0.0)
	top.position.y = 2.32
	var smoke := Fx.ambient(y, Vector3(.15, .1, .15), Color(.35, .35, .42), 14, .18, Vector3(.15, .7, 0), 0.3, 4.0)
	smoke.position.y = 2.5
	(smoke.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(smoke.material_override as StandardMaterial3D).albedo_color = Color(.4, .4, .48, .35)
	Models.box(y, Vector3(0, .55, 1.58), Vector3(.7, 1.1, .1), Color(.75, .35, .1), .6)
	Models.box(y, Vector3(0, .55, 1.63), Vector3(.5, .9, .02), Color(1, .7, .3), 1.5)

var menu_hero: Node3D
var chest_root: Node3D
var chest_hero: Node3D

func set_menu_hero(hid: String) -> void:
	if menu_hero: menu_hero.queue_free()
	menu_hero = Node3D.new()
	Models.hero(menu_hero, Heroes.H[hid].look)
	style_hero(menu_hero, hid)
	level_aura(menu_hero, Game.data.lvl)
	menu_hero.position = Vector3(2.3, 0, 3.4)
	menu_hero.rotation_degrees = Vector3(0, -35, 0)
	menu_hero.scale = Vector3.ONE * 1.15
	menu_root.add_child(menu_hero)

## chest opening cinematic in the menu scene; calls main.on_chest_revealed() when the hero appears
func show_chest(rank: int, hid: String) -> void:
	hide_chest()
	menu_hero.visible = false
	chest_root = Node3D.new()
	chest_root.position = Vector3(0, 0, 3.5)
	chest_root.rotation_degrees.y = 0
	menu_root.add_child(chest_root)
	var lid := Models.chest(chest_root, Game.RANK_COL[rank])
	var rar: int = Heroes.H[hid].rar
	var rc: Color = Heroes.RARITY_COL[rar]
	var light := OmniLight3D.new()
	light.light_color = rc
	light.light_energy = 0
	light.omni_range = 9
	light.position = Vector3(0, 1.6, .6)
	chest_root.add_child(light)
	cam.position = Vector3(0, 2.8, 10.8)
	cam.look_at(Vector3(0, 1.3, 3.5))
	Sfx.play("chest")
	var tw := create_tween()
	for k in 8:
		tw.tween_property(chest_root, "rotation_degrees:z", 6.0 if k % 2 else -6.0, .08 + k * .01)
	tw.tween_property(chest_root, "rotation_degrees:z", 0.0, .06)
	tw.tween_property(lid, "rotation_degrees:x", -115.0, .3).set_trans(Tween.TRANS_BACK)
	tw.parallel().tween_property(light, "light_energy", 6.0, .3)
	tw.tween_callback(func():
		burst(Vector3(0, 1.4, 3.5), rc, 60, 9)
		Sfx.play("boom", -4.0, 1.4)
		Sfx.play("reveal", 0.0, 1.0 + rar * .08)
		fx_ring_local(0, 3.5, rc, 6, .6)
		chest_hero = Node3D.new()
		Models.hero(chest_hero, Heroes.H[hid].look)
		style_hero(chest_hero, hid)
		chest_hero.position = Vector3(0, .9, 3.5)
		chest_hero.scale = Vector3.ONE * .01
		menu_root.add_child(chest_hero)
		var tw2 := chest_hero.create_tween()
		tw2.tween_property(chest_hero, "scale", Vector3.ONE, .45).set_trans(Tween.TRANS_BACK)
		tw2.parallel().tween_property(chest_hero, "position:y", 1.0, .45)
		main.on_chest_revealed())
	tw.tween_property(chest_root, "scale", Vector3(.6, .6, .6), .4)
	tw.parallel().tween_property(chest_root, "position:y", -.5, .4)

func hide_chest() -> void:
	if chest_root: chest_root.queue_free()
	if chest_hero: chest_hero.queue_free()
	chest_root = null
	chest_hero = null
	if menu_hero: menu_hero.visible = true
	show_menu_scene(menu_root.visible)

func show_menu_scene(on: bool) -> void:
	menu_root.visible = on
	if on: Sfx.play_music("menu")
	if on:
		cam.position = Vector3(-2.4, 2.4, 9.2)
		cam.rotation_degrees = Vector3(-3, -8, 0)
		torch.position = Vector3(2.5, 3, 4)

func torus(p: Node3D, c: Color, radius: float, thick: float, glow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := TorusMesh.new()
	m.inner_radius = radius - thick
	m.outer_radius = radius
	m.rings = 48
	m.ring_segments = 6
	mi.mesh = m
	mi.material_override = Models.mat(c, glow)
	p.add_child(mi)
	return mi

# ============================================================ level build
func clear_level() -> void:
	Engine.time_scale = 1.0
	for a in allies.values(): free_enemy(a)
	allies.clear()
	for sp in spirits.values(): sp.node.queue_free()
	spirits.clear()
	lock_id = -1
	lock_ring = null
	if map_root: map_root.queue_free()
	map_root = null
	for h: Hero in heroes.values(): h.node.queue_free()
	for en: Enemy in enemies.values(): free_enemy(en)
	for p in projs.values(): p.node.queue_free()
	for it in items.values(): it.node.queue_free()
	for w in waves: w.node.queue_free()
	if portal: portal.node.queue_free()
	for c in fx_root.get_children(): c.queue_free()
	heroes.clear(); enemies.clear(); projs.clear(); items.clear(); waves.clear()
	portal = null
	me = null
	boss_id = -1
	revive_acc.clear()

func free_enemy(en: Enemy) -> void:
	en.node.queue_free()
	if en.bar_root: en.bar_root.queue_free()

var theme: Dictionary = {}
var env: Environment

func build_map() -> void:
	theme = Enemies.THEME[rank]
	env.ambient_light_color = theme.amb
	env.fog_light_color = theme.fog
	env.volumetric_fog_albedo = theme.amb.lightened(.4)
	seen = PackedByteArray()
	seen.resize(Dungeon.MW * Dungeon.MH)
	seen.fill(0)
	map_root = Node3D.new()
	add_child(map_root)
	var floors: Array = []
	var walls: Array = []
	for z in Dungeon.MH:
		for x in Dungeon.MW:
			if dg.is_floor(x, z):
				floors.append(Vector2i(x, z))
			else:
				var near := false
				for oz in [-1, 0, 1]:
					for ox in [-1, 0, 1]:
						if dg.is_floor(x + ox, z + oz): near = true
				if near: walls.append(Vector2i(x, z))
	if Models.kit_ok():
		build_kit(floors, walls)
	else:
		map_root.add_child(make_tiles(floors, Vector3(TS * .97, 1, TS * .97), true))
		map_root.add_child(make_tiles(walls, Vector3(TS, 1, TS), false))
	# glowing crystals and wall torches
	for f in floors:
		if randf() < .025:
			var c: Color = theme.cry[randi() % theme.cry.size()]
			var mi := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(.3, .8, .3)
			mi.mesh = pm
			mi.material_override = Models.mat(c, 3.0)
			mi.position = Vector3(f.x * TS + TS / 2 + randf_range(-.5, .5), .4, f.y * TS + TS / 2 + randf_range(-.5, .5))
			mi.rotation_degrees.y = randf() * 90
			map_root.add_child(mi)
	decorate(floors)
	for rm in dg.rooms:
		for k in 2:
			var tx: int = rm[0] + 1 + randi() % maxi(1, rm[2] - 2)
			var tz: int = rm[1] - 1
			if dg.is_floor(tx, tz) or not dg.is_floor(tx, tz + 1): continue
			var pos := Vector3(tx * TS + TS / 2, 1.6, tz * TS + TS - .05)
			Models.box(map_root, pos, Vector3(.12, .4, .12), Color(.3, .2, .1))
			Models.ball(map_root, pos + Vector3(0, .32, .05), Vector3(.22, .32, .22), theme.torch, 5.0)
			var l := OmniLight3D.new()
			l.light_color = theme.torch
			l.light_energy = 1.4
			l.omni_range = 6
			l.position = pos + Vector3(0, .3, .4)
			map_root.add_child(l)
			torch_lights.append(l)
			Fx.fire(map_root, pos + Vector3(0, .38, .05), theme.torch, .6)

func kit_multimesh(piece: String, xforms: Array, tint: Color) -> void:
	if xforms.is_empty():
		return
	for component in Models.kit_meshes(piece):
		var mesh: Mesh = component[0]
		var local: Transform3D = component[1]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = xforms.size()
		for i in xforms.size():
			multimesh.set_instance_transform(i, xforms[i] * local)
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = multimesh
		# Each component in these authored prefabs uses a single material.
		if mesh.get_surface_count() == 1:
			var original := mesh.surface_get_material(0) as BaseMaterial3D
			if original:
				var material := original.duplicate() as BaseMaterial3D
				material.albedo_color *= tint
				batch.material_override = material
		map_root.add_child(batch)


func build_kit(floors: Array, walls: Array) -> void:
	var floor_tint := Color.WHITE.lerp(theme.floor.lightened(.6), .32)
	var wall_tint := Color.WHITE.lerp(theme.wall.lightened(.6), .38)
	var floor_batches := {"floor_2m": [], "floor_ornament_2m": []}
	for cell: Vector2i in floors:
		var origin := Vector3(cell.x * TS + TS / 2, 0, cell.y * TS + TS / 2)
		var rotation := Basis(Vector3.UP, (randi() % 4) * PI / 2)
		var piece := "floor_ornament_2m" if randf() < .13 else "floor_2m"
		floor_batches[piece].append(Transform3D(rotation, origin))
	for piece in floor_batches:
		kit_multimesh(piece, floor_batches[piece], floor_tint)

	var wall_batches := {"wall_block_2m": [], "wall_ornament_2m": []}
	for cell: Vector2i in walls:
		var origin := Vector3(cell.x * TS + TS / 2, 0, cell.y * TS + TS / 2)
		var rotation := Basis.IDENTITY.scaled(Vector3(1, .88, .92))
		var piece := "wall_ornament_2m" if randf() < .17 else "wall_block_2m"
		wall_batches[piece].append(Transform3D(rotation, origin))
	for piece in wall_batches:
		kit_multimesh(piece, wall_batches[piece], wall_tint)

	var decorations := ["altar_tumar", "rock_low", "crystal_cluster", "column_balbal"]
	for cell: Vector2i in floors:
		if randf() > .041:
			continue
		for side in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if dg.is_floor(cell.x + side.x, cell.y + side.y):
				continue
			var point := Vector3(cell.x * TS + TS / 2 + side.x * .55, 0, cell.y * TS + TS / 2 + side.y * .55)
			Models.kit_prop(map_root, decorations.pick_random(), point, randf() * TAU, .44)
			break


func make_tiles(list: Array, size: Vector3, is_floor: bool) -> MultiMeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	bm.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bm
	mm.instance_count = list.size()
	for i in list.size():
		var p: Vector2i = list[i]
		var px := p.x * TS + TS / 2
		var pz := p.y * TS + TS / 2
		if is_floor:
			var v := 1.0 + ((p.x * 7 + p.y * 13) % 5) * .08 + ((p.x + p.y) % 2) * .12
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3(px, -.5, pz)))
			var fc: Color = theme.floor
			mm.set_instance_color(i, Color(fc.r * v, fc.g * v, fc.b * v))
		else:
			var hgt := 1.2 + randf() * .4
			var v2 := 1.0 + randf() * .3
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(1, hgt, 1)), Vector3(px, hgt / 2, pz)))
			var wc: Color = theme.wall
			mm.set_instance_color(i, Color(wc.r * v2, wc.g * v2, wc.b * v2))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi

func add_hero(peer: int, pinfo: Dictionary, pos: Vector2) -> Hero:
	var h := Hero.new()
	h.peer = peer
	h.nick = pinfo.get("nick", "?")
	var nick := h.nick
	h.hid = pinfo.get("hero", "kael")
	if not Heroes.H.has(h.hid): h.hid = "kael"
	h.def = Heroes.H[h.hid]
	h.node = Node3D.new()
	add_child(h.node)
	var info := Models.hero(h.node, h.def.look)
	h.arm = info.arm
	h.ap = info.get("ap")
	style_hero(h.node, h.hid)
	level_aura(h.node, Game.data.lvl if peer == multiplayer.get_unique_id() else int(pinfo.get("lvl", 1)))
	h.x = pos.x
	h.z = pos.y
	h.node.position = Vector3(h.x, 0, h.z)
	h.label = Label3D.new()
	h.label.text = nick
	h.label.font = Game.font
	h.label.font_size = 48
	h.label.pixel_size = .008
	h.label.outline_size = 10
	h.label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	h.label.no_depth_test = true
	h.label.position = Vector3(0, 2.5, 0)
	h.label.modulate = Color(1, 1, 1) if peer == multiplayer.get_unique_id() else Color(.55, .85, 1)
	h.node.add_child(h.label)
	if peer != multiplayer.get_unique_id():
		var l := OmniLight3D.new()
		l.light_color = Color(.6, .75, 1)
		l.light_energy = 1.2
		l.omni_range = 7
		l.position = Vector3(0, 3, 0)
		h.node.add_child(l)
	heroes[peer] = h
	return h

func add_enemy(e: Array) -> Enemy:
	var en := Enemy.new()
	en.id = e[0]
	en.kind = e[1]
	en.x = e[2]
	en.z = e[3]
	en.elite = e[4] == 1
	en.maxhp = e[5]
	en.hp = en.maxhp
	var mult: float = e[6]
	en.mult = mult
	var d: Dictionary = ET[en.kind]
	en.node = Node3D.new()
	add_child(en.node)
	var info := Models.build_from(d.model, en.node)
	en.arm = info.arm
	en.ap = info.get("ap")
	en.anims = info.get("anims", {})
	if en.anims.has("atk"): en.atk_anim = en.anims.atk
	if d.model.has("rig"): en.atk_anim = d.model.rig.get("atk", en.atk_anim)
	en.elite = e[4] == 1
	en.boss = d.get("boss", false)
	en.r = d.r
	style_enemy(en)
	en.h = info.h
	var sc := 1.25 if en.elite else 1.0
	en.node.scale = Vector3.ONE * sc
	en.r = d.r * sc
	en.spd = d.spd * randf_range(.9, 1.1)
	en.dmg = d.dmg * pow(mult, .8) * (1.4 if en.elite else 1.0)
	en.xp = d.xp * mult * (3.0 if en.elite else 1.0)
	en.atk_cd = d.cd
	en.cd = randf()
	en.ranged = d.ai == "ranged"
	en.boss = d.get("boss", false)
	en.proj = d.get("proj", {})
	en.lifesteal = d.get("lifesteal", false)
	en.flyer = d.model.b in ["flyer", "lumora"]
	for w in en.node.find_children("wing", "", true, false): en.wings.append(w)
	if en.boss:
		var sk: Dictionary = d.skills
		for k in sk: en.skills[k] = sk[k] * randf_range(.5, 1.0)
	en.wob = randf() * 6
	en.node.position = Vector3(en.x, 0, en.z)
	if en.elite:
		var ring := torus(en.node, Color(1, .82, .25), en.r / sc * 1.4, .05, 3.0)
		ring.position.y = .05
	if en.boss:
		boss_id = en.id
	enemies[en.id] = en
	return en

func make_bar(en: Enemy) -> void:
	if en.bar_root or en.boss: return
	en.bar_root = Node3D.new()
	en.bar_root.top_level = true
	add_child(en.bar_root)
	var bg := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.2, .12)
	bg.mesh = q
	var mb := StandardMaterial3D.new()
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.albedo_color = Color(0, 0, 0, .8)
	mb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mb.no_depth_test = true
	bg.material_override = mb
	en.bar_root.add_child(bg)
	en.bar = MeshInstance3D.new()
	var q2 := QuadMesh.new()
	q2.size = Vector2(1.16, .08)
	en.bar.mesh = q2
	var mf := StandardMaterial3D.new()
	mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf.albedo_color = Color(.9, .2, .28)
	mf.no_depth_test = true
	mf.render_priority = 1
	en.bar.material_override = mf
	en.bar.position.z = .01
	en.bar_root.add_child(en.bar)
	en.bar_root.rotation_degrees.x = -63

# ============================================================ host: gate flow
func host_start_gate(r: int) -> void:
	ally_specs.clear()
	ally_boost.clear()
	rank = r
	floor_n = 1
	host_new_floor()

func host_new_floor() -> void:
	var seed_ := randi()
	dg.generate(seed_)
	host_rng.seed = randi()
	var mult: float = Game.RANK_MULT[rank] * (1.0 + .3 * (floor_n - 1))
	var n_pl: int = maxi(1, main.players.size())
	var hpm := 1.0 + .6 * (n_pl - 1)
	var pool: Array = Enemies.RANK_POOL[rank]
	var elist: Array = []
	next_eid = 1
	var end_room: Array = dg.rooms[-1]
	for i in range(1, dg.rooms.size()):
		var rm: Array = dg.rooms[i]
		if rm == end_room:
			var c := dg.room_center(rm)
			if floor_n == 3:
				elist.append(enemy_entry(Enemies.RANK_BOSS[rank], c.x, c.y, false, mult, hpm))
				for k in [-1, 1]: elist.append(enemy_entry(pool[0], c.x + k * 3, c.y - 2, false, mult, hpm))
			else:
				for k in 3:
					var p := dg.rand_in_room(rm, host_rng)
					elist.append(enemy_entry(pool[host_rng.randi() % pool.size()], p.x, p.y, k == 0, mult, hpm))
		else:
			for k in host_rng.randi_range(2, 3) + floor_n:
				var p := dg.rand_in_room(rm, host_rng)
				elist.append(enemy_entry(pool[host_rng.randi() % pool.size()], p.x, p.y, host_rng.randf() < .07, mult, hpm))
	var pl: Dictionary = main.players.duplicate(true)
	var sr: Array = dg.rooms[clampi(1 + randi() % maxi(1, dg.rooms.size() - 2), 1, maxi(1, dg.rooms.size() - 2))]
	var scn := dg.room_center(sr)
	start_floor.rpc(seed_, rank, floor_n, elist, pl, {"shrine": [scn.x + 2.0, scn.y]})
	host_respawn_allies()

func enemy_entry(kind: String, x: float, z: float, elite: bool, mult: float, hpm: float) -> Array:
	var id := next_eid
	next_eid += 1
	var hp: float = ET[kind].hp * mult * hpm * (2.4 if elite else 1.0)
	return [id, kind, x, z, 1 if elite else 0, hp, mult]

@rpc("authority", "call_local", "reliable")
func start_floor(seed_: int, r: int, fl: int, elist: Array, pl: Dictionary, extra: Dictionary) -> void:
	var keep_hp := -1.0
	if me and fl > 1 and not me.downed: keep_hp = me.hp
	clear_level()
	show_menu_scene(false)
	rank = r
	floor_n = fl
	running = true
	paused = false
	if fl == 1:
		gate_kills = 0
		reset_run()
	second_used = false
	shrine_used = false
	shrine = null
	dots.clear()
	cine_t = 0.0
	dg.generate(seed_)
	build_map()
	if extra.has("shrine"): build_shrine(extra.shrine[0], extra.shrine[1])
	var start := dg.room_center(dg.rooms[0])
	var i := 0
	for id in pl:
		var off := Vector2(cos(i * 2.1), sin(i * 2.1)) * (1.2 if pl.size() > 1 else 0.0)
		var h := add_hero(id, pl[id], start + off)
		if dg.hits_wall(h.x, h.z, h.r):
			h.x = start.x
			h.z = start.y
		i += 1
	me = heroes.get(multiplayer.get_unique_id())
	if me:
		me.maxhp = Game.max_hp()
		me.hp = keep_hp if keep_hp > 0 else me.maxhp
		me.mp = Game.max_mp()
	for e in elist: add_enemy(e)
	flow.resize(Dungeon.MW * Dungeon.MH)
	build_flow()
	if me: cam.position = Vector3(me.x, 0, me.z) + cam_off()
	main.on_floor_started()
	Sfx.play_music("dungeon")
	if fl == 1:
		main.sys(Game.T("sys_enter", [Game.RANKS[r]]))
		if Game.data.lvl < Game.REC_LVL[r]: main.sys(Game.T("sys_warn_lvl", [Game.REC_LVL[r]]), "red")
	else:
		main.sys(Game.T("sys_floor", [fl]))
	if fl == 3: main.sys(Game.T("sys_boss_near"), "red")
	if fl == 1 and me: main.offer_boon.call_deferred()

# ============================================================ per-frame
func _process(d: float) -> void:
	d = minf(d, .05)
	t += d
	if not running:
		if menu_root.visible:
			if chest_hero: chest_hero.rotate_y(d * .9)
			for i in menu_rings.size(): menu_rings[i].rotate_object_local(Vector3.UP, d * (0.4 + i * .25) * (1 if i % 2 else -1))
			fire_light.light_energy = 2.6 + sin(t * 13) * .35 + sin(t * 7.3) * .25
			for i in menu_flags.size(): menu_flags[i].rotation_degrees.y = sin(t * 2.2 + i) * 12
		return
	if paused: return
	if me:
		local_update(d)
		run_update(d)
	remote_heroes_update(d)
	if multiplayer.is_server(): host_update(d)
	decor_update(d)
	spirits_update(d)
	enemies_visual_update(d)
	fx_update(d)
	# camera follows own hero
	if me:
		var target := Vector3(me.x, 0, me.z) + cam_off()
		var look := Vector3.ZERO
		var cine := cine_t > 0
		if cine:
			cine_t -= d
			look = Vector3(cine_x, cine_h * .5, cine_z)
			target = look + Vector3(0, cine_h * .45 + 1.6, cine_h * 1.15 + 4.2)
		cam.position = cam.position.lerp(target, minf(1.0, d * (4.0 if cine else 8.0)))
		if shake > .01:
			cam.position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * shake
		shake *= pow(.02, d)
		cam.look_at(look if cine else cam.position - cam_off() + Vector3(0, 1.0, 0))
		cam.fov = lerpf(cam.fov, 58.0 if me.dash_t > 0 else 50.0, minf(1.0, d * 10))
		torch.position = Vector3(me.x, 3.2, me.z)
	send_t -= d
	if send_t <= 0 and me:
		send_t = .05
		hero_state.rpc(me.x, me.z, me.ang, me.hp, me.maxhp, me.atk_n * 4 + me.last_slot, me.downed, me.flags)

func local_update(d: float) -> void:
	var h := me
	var sc := h.base_scale * (float(h.buff.get("scale", 1.0)) if h.buff_t > 0 else 1.0)
	h.node.scale = h.node.scale.lerp(Vector3.ONE * sc, minf(1.0, d * 8))
	h.node.position = Vector3(h.x, absf(sin(h.walk)) * .1 if not h.downed and h.ap == null else 0.0, h.z)
	if h.downed:
		animate_swing(h, d)
		return
	h.hp = minf(Game.max_hp(), h.hp + (.5 + Game.data.vit * .05) * d)
	h.maxhp = Game.max_hp()
	h.mp = minf(Game.max_mp(), h.mp + Game.mp_reg() * (1.0 + .6 * bl("mana")) * d)
	h.atk = maxf(0, h.atk - d)
	h.dash_cd = maxf(0, h.dash_cd - d)
	h.inv = maxf(0, h.inv - d)
	h.q = maxf(0, h.q - d)
	h.e = maxf(0, h.e - d)
	h.pot_cd = maxf(0, h.pot_cd - d)
	if h.buff_t > 0:
		h.buff_t -= d
		if h.buff_t <= 0: end_buff(h)
	if h.taunt_t > 0:
		h.taunt_t -= d
		if h.taunt_t <= 0: h.red = 0.0
	h.flags = (1 if h.taunt_t > 0 else 0) | (2 if h.invis else 0) | (4 if sc > 1.01 else 0)
	process_timers(h, d)
	h.combo_t = maxf(0, h.combo_t - d)
	if buf_t > 0:
		buf_t -= d
		if (h.q if buf_slot == "q" else h.e) <= 0:
			buf_t = 0
			use_ability(buf_slot)
	var aim := mouse_ground()
	if Vector2(aim.x - h.x, aim.y - h.z).length() > .2:
		h.ang = atan2(aim.x - h.x, aim.y - h.z)
	var blocked: bool = main.ui_blocking()
	h.moving = false
	if h.dash_t > 0:
		h.dash_t -= d
		move(h, h.dvx * d, h.dvz * d)
		ghost_t -= d
		if ghost_t <= 0:
			ghost_t = .03
			afterimage(h)
	elif not blocked:
		var mv := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
		if mv.length() > 0:
			mv = mv.normalized() * Game.speed() * spd_mult(h) * (.75 if h.atk > 0 else 1.0) * d
			move(h, mv.x, mv.y)
			h.moving = true
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and h.atk <= 0: use_ability("lmb")
	h.walk += d * (13.0 if h.moving else 0.0)
	h.node.rotation.y = h.ang
	animate_swing(h, d)
	h.node.visible = not (h.inv > 0 and sin(t * 50) > 0)
	set_ghost(h.node, .6 if h.invis else 0.0)

func mouse_ground() -> Vector2:
	var lt = enemies.get(lock_id)
	if lt and me: return Vector2(lt.x, lt.z)
	var mp := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mp)
	var dir := cam.project_ray_normal(mp)
	if absf(dir.y) < .001: return Vector2(me.x, me.z)
	var p := from + dir * ((1.0 - from.y) / dir.y)
	var v := Vector2(p.x - me.x, p.z - me.z).limit_length(14.0)
	return Vector2(me.x, me.z) + v

func set_ghost(n: Node, a: float) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D and not (c is Label3D): c.transparency = a
		if c.get_child_count() > 0: set_ghost(c, a)

func hero_act(h: Hero, slot: int, combo: int = -1) -> void:
	if h.ap == null: return
	var rg: Dictionary = h.def.look.rig
	var ab: Dictionary = h.def[["lmb", "q", "e"][clampi(slot, 0, 2)]]
	var nm: String = rg.atk
	if combo > 0 and ab.t == "melee":
		var lst: Array = COMBO_DW if nm.begins_with("Dual") else (COMBO_2H if nm.begins_with("2H") else COMBO_1H)
		nm = lst[combo]
	if slot > 0: nm = rg.big if ab.t in ["melee", "nova", "leap", "blink", "taunt", "chain"] else rg.cast
	if not h.ap.has_animation(nm): return
	h.ap.play(nm, .08, 1.6)
	h.ap.seek(0.0, true)
	h.anim = nm
	h.act_t = h.ap.get_animation(nm).length / 1.6 * .8

func rig_anim(ap: AnimationPlayer, o, moving: bool, downed: bool, d: float, run_speed: float) -> void:
	if ap == null: return
	var want := ""
	var an: Dictionary = o.anims
	var run_n: String = an.get("run", "Running_A")
	if downed: want = an.get("death", "Death_A")
	elif o.act_t > 0:
		o.act_t -= d
		return
	else: want = run_n if moving else an.get("idle", "Idle")
	if o.anim != want and ap.has_animation(want):
		o.anim = want
		ap.play(want, .15, run_speed if want == run_n else 1.0)

func animate_swing(h: Hero, d: float) -> void:
	rig_anim(h.ap, h, h.moving, h.downed, d, Game.speed() / 6.5 if h == me else 1.2)
	if h.ap: return
	if h.swing > 0:
		h.swing = maxf(0, h.swing - d / .25)
		h.arm.rotation_degrees.y = 75 - (1 - h.swing) * 150
		h.arm.rotation_degrees.x = -20 * sin(h.swing * PI)
	else:
		h.arm.rotation_degrees.y = lerpf(h.arm.rotation_degrees.y, 0, d * 10)

func remote_heroes_update(d: float) -> void:
	for h: Hero in heroes.values():
		if h == me: continue
		var target := Vector3(h.x, 0, h.z)
		var moved := h.node.position.distance_to(target) > .02
		h.node.position = h.node.position.lerp(target, minf(1.0, d * 12))
		h.node.rotation.y = lerp_angle(h.node.rotation.y, h.ang, minf(1.0, d * 12))
		h.node.scale = h.node.scale.lerp(Vector3.ONE * (1.4 if h.flags & 4 else 1.0), minf(1.0, d * 8))
		set_ghost(h.node, .75 if h.flags & 2 else 0.0)
		h.moving = moved
		if moved and not h.downed:
			h.walk += d * 13
			if h.ap == null: h.node.position.y = absf(sin(h.walk)) * .1
		animate_swing(h, d)

func _unhandled_input(ev: InputEvent) -> void:
	if not running or me == null or me.downed or main.ui_blocking(): return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_Q: try_ability("q")
			KEY_E: try_ability("e")
			KEY_TAB: toggle_lock()
			KEY_F:
				if not use_shrine(): try_bind()
			KEY_R: use_ult()
			KEY_V: cam_mode = (cam_mode + 1) % CAM_OFFS.size()
			KEY_SPACE: do_dash()
			KEY_H: drink()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		try_ability("q")
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_MIDDLE:
		toggle_lock()

## input buffering: a press shortly before the cooldown ends fires automatically when it is ready
func try_ability(slot: String) -> void:
	var cd: float = me.q if slot == "q" else me.e
	if cd > 0 and cd <= .4:
		buf_slot = slot
		buf_t = .45
		return
	use_ability(slot)

func toggle_lock() -> void:
	if me == null: return
	var list: Array = []
	for en: Enemy in enemies.values():
		var dd := Vector2(en.x - me.x, en.z - me.z).length()
		if dd < 16: list.append([dd, en.id])
	list.sort_custom(func(a, b): return a[0] < b[0])
	if list.is_empty():
		lock_id = -1
		return
	var ids: Array = list.map(func(x): return x[1])
	var i := ids.find(lock_id)
	lock_id = ids[(i + 1) % ids.size()] if i >= 0 and i + 1 < ids.size() else (ids[0] if i < 0 else -1)
	Sfx.play("click", 0, 1.4)

func move(o, dx: float, dz: float) -> void:
	if not dg.hits_wall(o.x + dx, o.z, o.r): o.x += dx
	if not dg.hits_wall(o.x, o.z + dz, o.r): o.z += dz

# ============================================================ hero abilities (local, data-driven)
func dmg_mult(h: Hero) -> float:
	var m := float(h.buff.get("dmg", 1.0)) if h.buff_t > 0 else 1.0
	if h == me: m *= (1.0 + .2 * bl("power")) * (1.3 if ult_t > 0 else 1.0)
	return m

func spd_mult(h: Hero) -> float:
	var m := float(h.buff.get("spd", 1.0)) if h.buff_t > 0 else 1.0
	if h == me: m *= (1.0 + .12 * bl("swift")) * (1.2 if ult_t > 0 else 1.0)
	return m

func use_ability(slot: String) -> void:
	var h := me
	var ab: Dictionary = h.def[slot]
	if slot == "lmb":
		if h.atk > 0: return
		h.atk = Game.atk_cd() * float(ab.get("cd", 1.0))
	else:
		if (h.q if slot == "q" else h.e) > 0: return
		var mpc := float(ab.get("mp", 0))
		if h.mp < mpc:
			main.sys(Game.T("sys_nomana"), "red")
			if slot == "q": h.q = .4
			else: h.e = .4
			return
		h.mp -= mpc
		var cdf := 1.0 - .15 * bl("haste")
		if slot == "q": h.q = ab.cd * cdf
		else: h.e = ab.cd * cdf
	h.swing = 1.0
	h.atk_n += 1
	h.last_slot = ["lmb", "q", "e"].find(slot)
	var cmult := 1.0
	if slot == "lmb" and ab.t == "melee":
		h.combo = (h.combo + 1) % 4 if h.combo_t > 0 else 0
		h.combo_t = .95
		cmult = COMBO_MULT[h.combo]
		if h.combo == 3:
			ab = ab.duplicate()
			ab.arc = minf(PI, ab.arc * 1.6)
			ab.rng = ab.rng * 1.2
			ab.kb = ab.kb * 2.0
			shake = maxf(shake, .3)
			fx_ring.rpc(h.x, h.z, h.def.look.wcol, ab.rng + .4, .25)
	var rl := bl("reach")
	if rl > 0 and (ab.has("rng") or ab.has("r")):
		ab = ab.duplicate()
		if ab.has("rng"): ab.rng = ab.rng * (1.0 + .15 * rl)
		if ab.has("r"): ab.r = ab.r * (1.0 + .15 * rl)
	hero_act(h, h.last_slot, h.combo if slot == "lmb" else -1)
	var dmg := Game.power(ab.get("s", "str")) * float(ab.get("m", 1.0)) * dmg_mult(h) * cmult
	var col: Color = ab.get("col", Color(.6, .85, 1))
	var aim := mouse_ground()
	match ab.t:
		"melee":
			Sfx.play("slash")
			melee(h, ab, dmg, h.combo if slot == "lmb" else 3)
		"shot", "proj": shoot(h, ab, dmg, col)
		"nova": nova(h, ab, dmg, col)
		"heal":
			Sfx.play("heal")
			heal_area.rpc(h.x, h.z, ab.r, ab.pct)
			fx_ring.rpc(h.x, h.z, col, ab.r, .5)
		"taunt":
			h.taunt_t = ab.dur
			h.red = ab.red
			fx_ring.rpc(h.x, h.z, col, 6.0, .45)
			burst(Vector3(h.x, 1, h.z), col, 18, 5)
		"buff":
			Sfx.play("magic", 0, .7)
			start_buff(h, ab, col)
		"blink", "leap": jump(h, ab, dmg, aim, col)
		"chain":
			Sfx.play("crit", 0, 1.6)
			chain(h, ab, dmg, col)
		"field":
			fx_field.rpc(aim.x, aim.y, ab.r, ab.dur, col)
			h.timers.append({"k": "field", "x": aim.x, "z": aim.y, "r": ab.r, "dmg": dmg, "left": ab.dur, "tick": 0.0})
		"target":
			var n: int = ab.get("count", 1)
			for i in n:
				var off := Vector2.ZERO
				if ab.spread > 0: off = Vector2.from_angle(randf() * TAU) * randf() * ab.spread
				var px := aim.x + off.x
				var pz := aim.y + off.y
				var delay: float = ab.delay + i * .12
				fx_circle.rpc(px, pz, ab.r, col, delay)
				h.timers.append({"k": "strike", "x": px, "z": pz, "r": ab.r, "dmg": dmg, "t": delay})

func send_hit(en: Enemy, dmg: float, kx: float, kz: float, proc: bool = true) -> void:
	var crit: bool = randf() < Game.crit_c() + .12 * bl("crit") or (me.buff_t > 0 and me.buff.get("crit", false))
	var final := dmg * (2.0 if crit else 1.0) * randf_range(.9, 1.1)
	var ls := (float(me.buff.get("lifesteal", 0.0)) if me.buff_t > 0 else 0.0) + .04 * bl("vamp")
	if ls > 0: me.hp = minf(Game.max_hp(), me.hp + final * ls)
	run_dmg += final
	ult = minf(100.0, ult + (5.0 if crit else 2.5))
	to_server("req_hit", [en.id, final, crit, kx, kz])
	if not proc: return
	if bl("burn") > 0: dots[en.id] = {"left": 3.0, "tick": .5, "dps": dmg * .12 * bl("burn")}
	if bl("storm") > 0:
		hit_n += 1
		if hit_n % 4 == 0: storm_from(en, dmg * .5, 1 + bl("storm"))
	if crit and bl("blast") > 0:
		fx_ring.rpc(en.x, en.z, Color(1, .6, .2), 2.6, .22)
		for o: Enemy in enemies.values():
			if o != en and Vector2(o.x - en.x, o.z - en.z).length() < 2.6 + o.r: send_hit(o, dmg * .35 * bl("blast"), 0, 0, false)

func hit_radius(x: float, z: float, r: float, dmg: float, kb: float) -> void:
	for en: Enemy in enemies.values():
		var dx := en.x - x
		var dz := en.z - z
		var dist := maxf(.01, Vector2(dx, dz).length())
		if dist < r + en.r: send_hit(en, dmg, dx / dist * kb, dz / dist * kb)

func melee(h: Hero, ab: Dictionary, dmg: float, strike: int = 0) -> void:
	var rng: float = ab.rng
	var arc: float = ab.arc
	var kb: float = ab.kb
	slash_fx(h, rng * .78, arc, strike)
	for en: Enemy in enemies.values():
		var dx := en.x - h.x
		var dz := en.z - h.z
		var dist := maxf(.01, Vector2(dx, dz).length())
		if dist > rng + en.r: continue
		if absf(angle_difference(h.ang, atan2(dx, dz))) < arc or dist < en.r + h.r + .3:
			send_hit(en, dmg, dx / dist * kb, dz / dist * kb)

func shoot(h: Hero, ab: Dictionary, dmg: float, col: Color) -> void:
	var n: int = ab.get("count", 1)
	var spread: float = ab.get("spread", 0.0)
	var spd: float = ab.spd
	for i in n:
		var a := h.ang + (0.0 if n == 1 else lerpf(-spread / 2, spread / 2, float(i) / (n - 1)))
		next_pid += 1
		var pid := multiplayer.get_unique_id() * 100000 + next_pid
		var st := {"col": col, "shape": ab.get("shape", "bolt"), "size": ab.get("size", 1.0), "pierce": ab.get("pierce", false),
			"splash": ab.get("splash", 0.0), "life": 1.3, "team": "p"}
		spawn_proj.rpc(pid, h.x, h.z, sin(a) * spd, cos(a) * spd, dmg, multiplayer.get_unique_id(), st)

func nova(h: Hero, ab: Dictionary, dmg: float, _col: Color) -> void:
	shake = maxf(shake, .3)
	hero_combat_vfx.rpc("heavy_shock", Vector3(h.x, 0, h.z), h.ang, ab.r + .2)
	hit_radius(h.x, h.z, ab.r, dmg, ab.get("kb", 10.0))
	if ab.has("heal"): heal_area.rpc(h.x, h.z, ab.r + 2.0, ab.heal)

func start_buff(h: Hero, ab: Dictionary, col: Color) -> void:
	h.buff = ab
	h.buff_t = ab.dur
	h.invis = ab.get("invis", false)
	fx_ring.rpc(h.x, h.z, col, 3.0, .4)
	burst(Vector3(h.x, 1, h.z), col, 20, 5)

func end_buff(h: Hero) -> void:
	h.buff = {}
	h.buff_t = 0.0
	h.invis = false

func jump(h: Hero, ab: Dictionary, dmg: float, aim: Vector2, col: Color) -> void:
	var v := Vector2(aim.x - h.x, aim.y - h.z)
	if v.length() < .1: v = Vector2(sin(h.ang), cos(h.ang))
	var dist := minf(v.length(), ab.dist)
	var dir := v.normalized()
	var s := 0.0
	var k := 0
	while s < dist:
		var nx := h.x + dir.x * .25
		var nz := h.z + dir.y * .25
		if dg.hits_wall(nx, nz, h.r): break
		h.x = nx
		h.z = nz
		s += .25
		k += 1
		if k % 4 == 0: afterimage(h)
	h.inv = maxf(h.inv, .3)
	shake = maxf(shake, .35)
	fx_ring.rpc(h.x, h.z, col, ab.r + .3, .3)
	burst(Vector3(h.x, .5, h.z), col, 20, 6)
	hit_radius(h.x, h.z, ab.r, dmg, 14.0)

func chain(h: Hero, ab: Dictionary, dmg: float, col: Color) -> void:
	var pts: Array = [Vector3(h.x, 1.2, h.z)]
	var hit := {}
	var cx := h.x
	var cz := h.z
	var rng: float = ab.rng
	for k in int(ab.n_hits):
		var best: Enemy = null
		var bd := rng
		for en: Enemy in enemies.values():
			if hit.has(en.id): continue
			var dd := Vector2(en.x - cx, en.z - cz).length()
			if dd < bd:
				bd = dd
				best = en
		if best == null: break
		hit[best.id] = true
		send_hit(best, dmg * (1.0 - k * .1), 0, 0)
		pts.append(Vector3(best.x, 1.2, best.z))
		cx = best.x
		cz = best.z
		rng = 6.0
	if pts.size() > 1: fx_chain.rpc(pts, col)

func process_timers(h: Hero, d: float) -> void:
	for tm in h.timers:
		if tm.k == "strike":
			tm.t -= d
			if tm.t <= 0:
				hit_radius(tm.x, tm.z, tm.r, tm.dmg, 12.0)
				tm.done = true
		else:
			tm.left -= d
			tm.tick -= d
			if tm.tick <= 0:
				tm.tick = .5
				hit_radius(tm.x, tm.z, tm.r, tm.dmg, 0.0)
			if tm.left <= 0: tm.done = true
	h.timers = h.timers.filter(func(x): return not x.get("done", false))

func do_dash() -> void:
	var h := me
	if h.dash_cd > 0: return
	var mv := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	if mv.length() == 0: mv = Vector2(sin(h.ang), cos(h.ang))
	mv = mv.normalized() * 30
	h.dvx = mv.x
	h.dvz = mv.y
	h.dash_t = .16
	h.dash_cd = 1.1 * (1.0 - .2 * bl("swift"))
	ghost_t = 0.0
	hero_combat_vfx.rpc("dodge_dust", Vector3(h.x, 0, h.z), atan2(mv.x, mv.y))
	afterimage(h)
	Sfx.play("shoot", -6.0, .5)

func drink() -> void:
	var h := me
	if h.pot_cd > 0 or h.hp >= Game.max_hp(): return
	if Game.data.pot <= 0:
		main.sys(Game.T("sys_nopot"), "red")
		h.pot_cd = .5
		return
	Game.data.pot -= 1
	Game.save()
	Sfx.play("heal")
	h.pot_cd = 1
	var heal := Game.max_hp() * .5
	h.hp = minf(Game.max_hp(), h.hp + heal)
	number(Vector3(h.x, 2.4, h.z), "+%d" % heal, Color(.4, .95, .5), true)
	hero_combat_vfx.rpc("healing", Vector3(h.x, 0, h.z), h.ang)

func take_damage(dmg: float) -> void:
	if me == null or me.inv > 0 or me.dash_t > 0 or me.downed or not running: return
	if bl("guard") > 0 and guard_cd <= 0:
		guard_cd = 17.0 - 3.0 * bl("guard")
		me.inv = .5
		var contact := Vector3(me.x + sin(me.ang) * .42, 1.05, me.z + cos(me.ang) * .42)
		hero_combat_vfx.rpc("block_spark", contact, me.ang)
		number(Vector3(me.x, 2.3, me.z), Game.T("blocked"), Color(.5, .9, 1), true)
		Sfx.play("pickup", 0, .6)
		return
	dmg = round(dmg * randf_range(.9, 1.1) * (1.0 - me.red) * (1.0 - .15 * bl("iron")))
	run_taken += dmg
	ult = minf(100.0, ult + 3.0)
	me.hp -= dmg
	me.inv = .45
	Sfx.play("hurt")
	main.hurt_flash(clampf(dmg / Game.max_hp() * 4.0, .35, 1.0))
	shake = maxf(shake, .35)
	number(Vector3(me.x, 2.3, me.z), str(int(dmg)), Color(1, .3, .36), false)
	burst(Vector3(me.x, 1, me.z), Color(1, .25, .3), 8, 5)
	if me.hp <= 0 and bl("second") > 0 and not second_used:
		second_used = true
		me.hp = Game.max_hp() * [.4, .7, 1.0][bl("second") - 1]
		me.inv = 2.0
		main.sys(Game.T("sys_second"), "gold")
		main.flash(Color(.5, 1, .6), .4, .6)
		fx_ring.rpc(me.x, me.z, Color(.5, 1, .6), 5.0, .5)
		Sfx.play("heal")
		return
	if me.hp <= 0:
		me.hp = 0
		run_downs += 1
		end_buff(me)
		hero_down.rpc(me.peer)

func to_server(method: String, args: Array) -> void:
	if multiplayer.is_server():
		callv(method, args)
	else:
		rpc_id.callv([1, method] + args)

# ============================================================ RPCs: ability effects
@rpc("any_peer", "call_local", "reliable")
func heal_area(x: float, z: float, r: float, pct: float) -> void:
	if me == null or me.downed: return
	if Vector2(me.x - x, me.z - z).length() > r: return
	var previous_hp := float(me.hp)
	var amount := Game.max_hp() * pct
	me.hp = minf(Game.max_hp(), me.hp + amount)
	if me.hp > previous_hp:
		number(Vector3(me.x, 2.4, me.z), "+%d" % (me.hp - previous_hp), Color(.4, .95, .5), false)
		hero_combat_vfx.rpc("healing", Vector3(me.x, 0, me.z), me.ang)

@rpc("any_peer", "call_local", "reliable")
func fx_chain(pts: Array, col: Color) -> void:
	for i in range(1, pts.size()):
		var a: Vector3 = pts[i - 1]
		var b: Vector3 = pts[i]
		var seg := Models.box(fx_root, (a + b) / 2, Vector3(.08, .08, a.distance_to(b)), col, 6.0)
		seg.look_at_from_position((a + b) / 2, b, Vector3.UP)
		burst(b, col, 6, 4)
		var tw := seg.create_tween()
		tw.tween_property(seg, "scale", Vector3(.1, .1, 1), .25)
		tw.tween_callback(seg.queue_free)

@rpc("any_peer", "call_local", "reliable")
func fx_circle(x: float, z: float, r: float, col: Color, delay: float) -> void:
	var disc := flat_disc(Vector3(x, .06, z), r, Color(col, .3), 1.5)
	var tw := disc.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func():
		fx_ring_local(x, z, col, r + .3, .3)
		Sfx.play("boom", -2.0)
		burst(Vector3(x, .6, z), col, 16, 7)
		Models.ball(fx_root, Vector3(x, 6, z), Vector3(.5, .5, .5), col, 6.0).queue_free()
		shake = maxf(shake, .2))
	tw.tween_callback(disc.queue_free)

@rpc("any_peer", "call_local", "reliable")
func fx_field(x: float, z: float, r: float, dur: float, col: Color) -> void:
	var disc := flat_disc(Vector3(x, .06, z), r, Color(col, .35), 2.5)
	var ring := torus(fx_root, col, r, .06, 4.0)
	ring.position = Vector3(x, .15, z)
	var tw := disc.create_tween()
	tw.tween_interval(dur)
	tw.tween_callback(disc.queue_free)
	tw.tween_callback(ring.queue_free)

func flat_disc(pos: Vector3, r: float, c: Color, glow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = .03
	mi.mesh = m
	mi.material_override = Models.mat(c, glow)
	mi.position = pos
	fx_root.add_child(mi)
	return mi

# ============================================================ RPCs: heroes
@rpc("any_peer", "call_remote", "unreliable_ordered")
func hero_state(x: float, z: float, ang: float, hp: float, maxhp: float, atk_n: int, downed: bool, flags: int) -> void:
	var h = heroes.get(multiplayer.get_remote_sender_id())
	if h == null: return
	h.x = x
	h.z = z
	h.ang = ang
	h.hp = hp
	h.maxhp = maxhp
	h.flags = flags
	if atk_n != h.atk_n:
		h.atk_n = atk_n
		h.swing = 1.0
		hero_act(h, atk_n % 4)
	if downed != h.downed: set_downed(h, downed)

@rpc("any_peer", "call_local", "reliable")
func hero_down(peer: int) -> void:
	var h = heroes.get(peer)
	if h == null: return
	set_downed(h, true)
	Sfx.play("down")
	main.sys(Game.T("sys_down", [h.nick]), "red")
	if multiplayer.is_server():
		var all_down := true
		for o: Hero in heroes.values():
			if not o.downed: all_down = false
		if all_down: gate_end.rpc(false)

@rpc("authority", "call_local", "reliable")
func hero_revived(peer: int) -> void:
	var h = heroes.get(peer)
	if h == null: return
	set_downed(h, false)
	Sfx.play("heal")
	if h == me:
		me.hp = Game.max_hp() * .35
		me.inv = 1.5
	main.sys(Game.T("sys_revived", [h.nick]), "gold")
	play_combat_vfx("npc_rescue", Vector3(h.x, 0, h.z), h.ang)

func set_downed(h: Hero, on: bool) -> void:
	h.downed = on
	if h.ap == null: h.node.rotation_degrees.x = 80 if on else 0
	else: h.act_t = 0.0
	h.label.text = ("%s  [%s]" % [h.nick, Game.T("downed")]) if on else h.nick
	h.label.modulate = Color(1, .35, .4) if on else (Color(1, 1, 1) if h == me else Color(.55, .85, 1))

@rpc("authority", "call_local", "reliable")
func hero_hit(peer: int, dmg: float) -> void:
	if me and peer == me.peer: take_damage(dmg)

# ============================================================ RPCs: enemies
@rpc("any_peer", "call_local", "reliable")
func req_hit(eid: int, dmg: float, crit: bool, kx: float, kz: float) -> void:
	if not multiplayer.is_server(): return
	var en = enemies.get(eid)
	if en == null or en.hp <= 0: return
	en.hp -= dmg
	en.aggro = true
	var kb := .12 if en.boss else 1.0
	en.kx += kx * kb
	en.kz += kz * kb
	if en.hp <= 0:
		host_kill(en, dmg, crit)
	else:
		enemy_hurt.rpc(eid, en.hp, dmg, crit)

@rpc("authority", "call_local", "reliable")
func enemy_hurt(eid: int, hp: float, dmg: float, crit: bool) -> void:
	var en = enemies.get(eid)
	if en == null: return
	en.hp = hp
	en.flash = .08
	Sfx.play("crit" if crit else "hit", -3.0)
	if crit: hitstop(.045, .08)
	make_bar(en)
	number(Vector3(en.x + randf_range(-.3, .3), en.h * en.node.scale.y, en.z), ("CRIT! %d" % dmg) if crit else str(int(dmg)), Color(1, .82, .25) if crit else Color(1, 1, 1), crit)
	burst(Vector3(en.x, 1, en.z), Color(.9, .25, .3), 4, 4)
	play_combat_vfx("hit_sparks", Vector3(en.x, minf(en.h * .62, 1.55), en.z), 0.0,
		{"radius": .76 if crit else .51})
	if crit: fx_ring_local(en.x, en.z, Color(1, .8, .3), 1.6, .18)

func host_kill(en: Enemy, dmg: float, crit: bool) -> void:
	var drops: Array = []
	if host_rng.randf() < (.6 if en.elite else .07): drops.append("pot")
	if host_rng.randf() < .18: drops.append("mp")
	enemy_died.rpc(en.id, dmg, crit, en.xp)
	if en.elite or en.boss:
		spawn_spirit.rpc(next_sid, en.kind, en.x, en.z, en.mult)
		next_sid += 1
	var k := 0
	for dtype in drops:
		spawn_item.rpc(next_iid, dtype, en.x + k * .5, en.z)
		next_iid += 1
		k += 1
	if enemies.is_empty():
		var c := dg.room_center(dg.rooms[-1])
		open_portal.rpc(c.x, c.y)

@rpc("authority", "call_local", "reliable")
func enemy_died(eid: int, dmg: float, crit: bool, xp: float) -> void:
	var en = enemies.get(eid)
	if en == null: return
	number(Vector3(en.x, en.h * en.node.scale.y, en.z), ("CRIT! %d" % dmg) if crit else str(int(dmg)), Color(1, .82, .25) if crit else Color(1, 1, 1), crit)
	burst(Vector3(en.x, 1, en.z), Color(.75, .2, .3) if not en.boss else Color(.8, .3, 1), 40 if en.boss else 14, 9 if en.boss else 6)
	play_combat_vfx("hit_sparks", Vector3(en.x, minf(en.h * .62, 1.55), en.z), 0.0,
		{"radius": .76 if crit else .51})
	var death_n: String = en.anims.get("death", "Death_A")
	if en.ap and en.ap.has_animation(death_n):
		en.ap.play(death_n, .05)
		if en.bar_root: en.bar_root.queue_free()
		var tw: Tween = en.node.create_tween()
		tw.tween_interval(1.1)
		tw.tween_property(en.node, "scale", Vector3.ONE * .01, .3)
		tw.tween_callback(en.node.queue_free)
	else:
		free_enemy(en)
	enemies.erase(eid)
	Sfx.play("roar" if en.boss else "kill", 0.0 if en.boss else -4.0, .6 if en.boss else 1.0)
	if en.boss: hitstop(.9, .2)
	else: hitstop(.03, .1)
	gate_kills += 1
	Game.data.kills += 1
	Game.daily_kill(main)
	var gold := int(ceil(xp * .5))
	Game.data.gold += gold
	if me and Vector2(me.x - en.x, me.z - en.z).length() < 16:
		number(Vector3(en.x, en.h * en.node.scale.y + .6, en.z), "+%d ◆" % gold, Color(1, .85, .3), false)
	if en.boss:
		shake = 1.2
		main.sys(Game.T("sys_boss_dead", [ename(en.kind)]), "gold")
		Game.data.pot += 1
		fx_ring_local(en.x, en.z, Color(.8, .3, 1), 14, 1.2)
	var ups := Game.add_xp(xp)
	if ups > 0 and me:
		me.hp = Game.max_hp()
		me.mp = Game.max_mp()
		main.sys(Game.T("sys_lvlup", [Game.data.lvl]), "gold")
		main.banner(Game.T("lvl_banner"), "→  %d" % Game.data.lvl, Color(1, .85, .35), 1.2)
		Sfx.play("levelup")
		main.sys(Game.T("sys_pts"))
		fx_ring_local(me.x, me.z, Color(1, .82, .25), 6, .8)
		burst(Vector3(me.x, 1, me.z), Color(1, .82, .25), 30, 6)

@rpc("authority", "call_local", "reliable")
func spawn_enemies(elist: Array) -> void:
	for e in elist:
		var en := add_enemy(e)
		en.aggro = true
		burst(Vector3(en.x, 1, en.z), Color(.69, .42, 1), 10, 4)

@rpc("authority", "call_remote", "unreliable_ordered")
func enemy_states(data: PackedFloat32Array) -> void:
	var i := 0
	while i + 5 < data.size():
		var en = enemies.get(int(data[i]))
		if en:
			en.x = data[i + 1]
			en.z = data[i + 2]
			en.rot = data[i + 3]
			en.hp = data[i + 4]
			var fl := int(data[i + 5])
			if fl & 1 and en.swing <= 0: en.swing = 1.0
			en.moving = fl & 2 != 0
			if fl & 4 and not en.aggro:
				en.aggro = true
			if en.hp < en.maxhp: make_bar(en)
		i += 6

# ============================================================ host simulation
func host_update(d: float) -> void:
	flow_t -= d
	if flow_t <= 0:
		flow_t = .3
		build_flow()
	for en: Enemy in enemies.values(): enemy_ai(en, d)
	host_allies_update(d)
	separate()
	# items pickup
	for it in items.values():
		for h: Hero in heroes.values():
			if not h.downed and Vector2(h.x - it.x, h.z - it.z).length() < 1.0:
				take_item.rpc(it.id, h.peer)
				break
	# revive downed heroes when a teammate stands close
	for h: Hero in heroes.values():
		if not h.downed:
			revive_acc.erase(h.peer)
			continue
		var near := false
		for o: Hero in heroes.values():
			if o != h and not o.downed and Vector2(o.x - h.x, o.z - h.z).length() < 1.8: near = true
		revive_acc[h.peer] = revive_acc.get(h.peer, 0.0) + d if near else 0.0
		if revive_acc[h.peer] >= 2.5:
			revive_acc[h.peer] = 0.0
			hero_revived.rpc(h.peer)
	# portal
	if portal:
		for h: Hero in heroes.values():
			if not h.downed and Vector2(h.x - portal.x, h.z - portal.z).length() < 1.4:
				if floor_n < 3:
					floor_n += 1
					host_new_floor()
				else:
					gate_end.rpc(true)
				return
	esend_t -= d
	if esend_t <= 0:
		esend_t = .066
		var arr := PackedFloat32Array()
		for en: Enemy in enemies.values():
			var fl := (1 if en.swing > .9 else 0) | (2 if en.moving else 0) | (4 if en.aggro else 0)
			for v in [en.id, en.x, en.z, en.rot, en.hp, fl]: arr.append(v)
		enemy_states.rpc(arr)

func build_flow() -> void:
	flow.fill(9999)
	var q: Array[int] = []
	for h: Hero in heroes.values():
		if h.downed: continue
		var tx := dg.tile_of(h.x)
		var tz := dg.tile_of(h.z)
		if dg.is_floor(tx, tz):
			flow[tz * Dungeon.MW + tx] = 0
			q.append(tz * Dungeon.MW + tx)
	var head := 0
	while head < q.size():
		var c := q[head]
		head += 1
		var cx := c % Dungeon.MW
		var cz := c / Dungeon.MW
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + o.x
			var nz: int = cz + o.y
			if dg.is_floor(nx, nz):
				var n := nz * Dungeon.MW + nx
				if flow[n] > flow[c] + 1:
					flow[n] = flow[c] + 1
					q.append(n)

func path_dir(en: Enemy, tx: float, tz: float) -> Vector3:
	## returns (dx, dz, can_see)
	if dg.los(en.x, en.z, tx, tz): return Vector3(tx - en.x, tz - en.z, 1)
	var ex := dg.tile_of(en.x)
	var ez := dg.tile_of(en.z)
	if not dg.is_floor(ex, ez): return Vector3(tx - en.x, tz - en.z, 0)
	var best := flow[ez * Dungeon.MW + ex]
	var bx := ex
	var bz := ez
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = ex + o.x
		var nz: int = ez + o.y
		if dg.is_floor(nx, nz) and flow[nz * Dungeon.MW + nx] < best:
			best = flow[nz * Dungeon.MW + nx]
			bx = nx
			bz = nz
	var c := dg.tile_center(bx, bz)
	return Vector3(c.x - en.x, c.y - en.z, 0)

func enemy_ai(en: Enemy, d: float) -> void:
	en.cd -= d
	if en.stun > 0:
		en.stun -= d
		en.moving = false
		return
	if en.wind > 0:
		en.wind -= d
		en.moving = false
		if en.wind <= 0:
			var effect: String = BOSS_MELEE_VFX.get(en.kind, "")
			if not effect.is_empty():
				boss_combat_vfx.rpc(effect, Vector3(en.x, 0, en.z), en.rot, en.r + 1.15)
			var wt = heroes.get(en.wind_tgt)
			if wt and not wt.downed and Vector2(wt.x - en.x, wt.z - en.z).length() < en.r + wt.r + 1.15:
				hero_hit.rpc(wt.peer, en.dmg)
				if en.lifesteal: en.hp = minf(en.maxhp, en.hp + en.dmg * .5)
		move(en, en.kx * d, en.kz * d)
		var kw := maxf(0, 1 - 9 * d)
		en.kx *= kw
		en.kz *= kw
		return
	var tgt: Hero = null
	var td := 1e9
	for h: Hero in heroes.values():
		if h.downed or h.flags & 2: continue
		var dd := Vector2(h.x - en.x, h.z - en.z).length()
		if h.flags & 1 and dd < 14: dd -= 100.0
		if dd < td:
			td = dd
			tgt = h
	if tgt: td = Vector2(tgt.x - en.x, tgt.z - en.z).length()
	en.moving = false
	var vx := 0.0
	var vz := 0.0
	if tgt == null:
		pass
	elif not en.aggro:
		if td < 13 and dg.los(en.x, en.z, tgt.x, tgt.z):
			en.aggro = true
			if en.boss: sys_msg.rpc("sys_boss_awake", "red", [ename(en.kind)])
			if en.boss:
				boss_music.rpc()
				en.stun = 2.4
				boss_intro.rpc(en.id)
			for o: Enemy in enemies.values():
				if not o.aggro and Vector2(o.x - en.x, o.z - en.z).length() < 7: o.aggro = true
		vx = cos(en.wob * .1) * .8
		vz = sin(en.wob * .13) * .8
	else:
		var pd := path_dir(en, tgt.x, tgt.z)
		var see := pd.z > .5
		var l := maxf(.01, Vector2(pd.x, pd.y).length())
		var want := 1.0
		if en.ranged and see: want = -.8 if td < 5.5 else (1.0 if td > 9 else 0.0)
		if en.boss:
			boss_ai(en, d, td, tgt)
			if en.mode != "chase": want = 0.0
		if td < en.r + tgt.r + .2 and not en.ranged: want = 0.0
		var sp := en.spd * (1.3 if en.boss and en.hp < en.maxhp / 2 else 1.0)
		vx = pd.x / l * sp * want
		vz = pd.y / l * sp * want
		en.moving = want != 0.0
		en.rot = atan2(tgt.x - en.x, tgt.z - en.z)
		if en.ranged:
			if see and en.cd <= 0 and td < 14:
				en.cd = en.atk_cd
				en.swing = 1.0
				next_pid += 1
				enemy_shoot(en, atan2(tgt.x - en.x, tgt.z - en.z))
		elif td < en.r + tgt.r + .45 and en.cd <= 0:
			en.cd = en.atk_cd
			en.swing = 1.0
			en.wind = .55 if en.boss else .42
			en.wind_tgt = tgt.peer
			enemy_windup.rpc(en.id, en.wind)
	en.wob += d * (12.0 if en.moving else 3.0)
	move(en, (vx + en.kx) * d, (vz + en.kz) * d)
	var k := maxf(0, 1 - 9 * d)
	en.kx *= k
	en.kz *= k

func enemy_shoot(en: Enemy, a: float) -> void:
	var st: Dictionary = en.proj
	var n: int = st.get("count", 1)
	var spread: float = st.get("spread", 0.0)
	var spd: float = st.get("spd", 11.0)
	for i in n:
		var aa := a + (0.0 if n == 1 else lerpf(-spread / 2, spread / 2, float(i) / (n - 1)))
		next_pid += 1
		spawn_proj.rpc(100000000 + next_pid, en.x, en.z, sin(aa) * spd, cos(aa) * spd, en.dmg, 1,
			{"col": st.get("col", Color(1, .5, .15)), "shape": st.get("shape", "ball"), "size": st.get("size", 1.0), "team": "e", "life": 2.4})

func boss_proj(en: Enemy, a: float, spd: float, col: Color, size: float, dmg: float) -> void:
	next_pid += 1
	spawn_proj.rpc(100000000 + next_pid, en.x, en.z, sin(a) * spd, cos(a) * spd, dmg, 1,
		{"col": col, "shape": "ball", "size": size, "team": "e", "life": 3.0})

func boss_ai(en: Enemy, d: float, dist: float, tgt: Hero) -> void:
	var enr := en.hp < en.maxhp / 2
	if enr and not en.enraged:
		en.enraged = true
		boss_enrage.rpc(en.id)
	if en.mode == "tele":
		en.mt -= d
		if en.mt <= 0:
			en.mode = "charge"
			en.mt = .5
			boss_combat_vfx.rpc("bull_charge", Vector3(en.x, 0, en.z), atan2(en.cdx, en.cdz), en.r)
		return
	if en.mode == "charge":
		en.mt -= d
		move(en, en.cdx * 22 * d, en.cdz * 22 * d)
		for h: Hero in heroes.values():
			if not h.downed and Vector2(h.x - en.x, h.z - en.z).length() < en.r + h.r:
				hero_hit.rpc(h.peer, en.dmg * 1.5)
		if en.mt <= 0: en.mode = "chase"
		return
	var base: Dictionary = ET[en.kind].skills
	var col: Color = ET[en.kind].model.get("c2", Color(1, .4, .7))
	var a := atan2(tgt.x - en.x, tgt.z - en.z)
	for k in en.skills:
		en.skills[k] -= d
		if en.skills[k] > 0: continue
		en.skills[k] = base[k] * (.65 if enr else 1.0)
		en.swing = 1.0
		match k:
			"wave":
				boss_wave.rpc(en.x, en.z, en.r, 17.0 if enr else 13.0, 10.0 if enr else 8.0, en.dmg * 1.2)
				var effect := "bull_stomp" if en.kind == "tepekron" else "heavy_shock"
				boss_combat_vfx.rpc(effect, Vector3(en.x, 0, en.z), a, en.r + .8)
			"summon":
				var n := 4 if enr else 3
				var elist: Array = []
				var mult: float = Game.RANK_MULT[rank] * 1.5
				var pool: Array = Enemies.RANK_POOL[rank]
				for i in n:
					var aa := i * TAU / n
					var px := en.x + sin(aa) * 2.5
					var pz := en.z + cos(aa) * 2.5
					if dg.hits_wall(px, pz, .5):
						px = en.x
						pz = en.z
					elist.append(enemy_entry(pool[i % pool.size()], px, pz, false, mult, 1.0))
				spawn_enemies.rpc(elist)
				var effect := "dulei_summon" if en.kind == "erlikor" else "albasty_summon"
				boss_combat_vfx.rpc(effect, Vector3(en.x, 0, en.z), a, en.r + 1.0)
				sys_msg.rpc("sys_summon", "red", [ename(en.kind)])
			"charge":
				if dist > 20: continue
				en.mode = "tele"
				en.mt = .75
				var l := maxf(.01, Vector2(tgt.x - en.x, tgt.z - en.z).length())
				en.cdx = (tgt.x - en.x) / l
				en.cdz = (tgt.z - en.z) / l
				boss_tele.rpc(en.x, en.z, en.cdx, en.cdz, en.r * 2)
				return
			"rocks":
				for h: Hero in heroes.values():
					if h.downed: continue
					boss_proj(en, atan2(h.x - en.x, h.z - en.z) + randf_range(-.1, .1), 9.0, Color(.6, .5, .4), 2.4, en.dmg * 1.3)
			"fan":
				var n2 := 16 if enr else 11
				for i in n2: boss_proj(en, i * TAU / n2 + t, 9.0, col, 1.1, en.dmg * .8)
				if en.kind == "morvessa":
					boss_combat_vfx.rpc("mystan_magic", Vector3(en.x, 0, en.z), a, en.r)
				elif en.kind == "kharvos":
					boss_combat_vfx.rpc("ubbe_whirlpool", Vector3(en.x, 0, en.z), a, en.r)
			"breath":
				boss_combat_vfx.rpc("dulei_fire", Vector3(en.x, 0, en.z), a, en.r)
				for i in 9: boss_proj(en, a + (i - 4) * .09, 13.0 + randf() * 3, Color(1, .45, .1), 1.3, en.dmg * .7)
			"teleport":
				for tries in 10:
					var aa := randf() * TAU
					var px := tgt.x + sin(aa) * randf_range(3.5, 6)
					var pz := tgt.z + cos(aa) * randf_range(3.5, 6)
					if not dg.hits_wall(px, pz, en.r):
						boss_combat_vfx.rpc("ghost_illusion", Vector3(en.x, 0, en.z), a, en.r)
						en.x = px
						en.z = pz
						boss_combat_vfx.rpc("ghost_illusion", Vector3(px, 0, pz), a, en.r)
						break
		return

func separate() -> void:
	var al: Array = enemies.values()
	for i in al.size():
		var a: Enemy = al[i]
		for j in range(i + 1, al.size()):
			var b: Enemy = al[j]
			var dx := b.x - a.x
			var dz := b.z - a.z
			if absf(dx) > 3 or absf(dz) > 3: continue
			var dist := Vector2(dx, dz).length()
			var m := a.r + b.r
			if dist > 0 and dist < m:
				var p := (m - dist) / 2 / dist * .5
				move(a, -dx * p, -dz * p)
				move(b, dx * p, dz * p)

func enemies_visual_update(d: float) -> void:
	var server := multiplayer.is_server()
	for en: Enemy in enemies.values() + allies.values():
		var target := Vector3(en.x, 0, en.z)
		if server: en.node.position = Vector3(en.x, en.node.position.y, en.z)
		else:
			var p := en.node.position.lerp(target, minf(1.0, d * 12))
			en.node.position = Vector3(p.x, en.node.position.y, p.z)
		if not server: en.wob += d * (12.0 if en.moving else 3.0)
		en.node.rotation.y = lerp_angle(en.node.rotation.y, en.rot, minf(1.0, d * 10))
		for w in en.wings: w.rotation_degrees.z = sin(t * 10 + en.wob) * 25 * signf(w.position.x)
		if en.flyer:
			en.arm.position.y = (1.3 if en.kind == "lumora" else 1.4) + sin(en.wob * .5) * .2
		else:
			en.node.position.y = absf(sin(en.wob)) * .1 if en.moving else 0.0
		if en.ap:
			if en.swing >= .99 and en.ap.has_animation(en.atk_anim):
				en.ap.play(en.atk_anim, .08, 1.4)
				en.ap.seek(0.0, true)
				en.anim = en.atk_anim
				en.act_t = en.ap.get_animation(en.atk_anim).length / 1.4 * .8
			rig_anim(en.ap, en, en.moving, false, d, en.spd / 4.5)
			en.node.position.y = 0.0
		if en.swing > 0:
			en.swing = maxf(0, en.swing - d * 4)
			if not en.flyer and en.ap == null: en.arm.rotation_degrees.x = -sin(en.swing * PI) * (25 if en.kind == "azhdrak" else 85)
		if en.flash > 0:
			en.flash -= d
			en.node.scale = Vector3.ONE * (1.25 if en.elite else 1.0) * (1.08 if en.flash > 0 else 1.0)
		if en.bar_root:
			en.bar_root.global_position = en.node.position + Vector3(0, en.h * en.node.scale.y + .45, 0)
			var f := clampf(en.hp / en.maxhp, 0, 1)
			en.bar.scale.x = maxf(.001, f)
			en.bar.position.x = -(1 - f) * .58

# ============================================================ projectiles, waves, items, portal
@rpc("any_peer", "call_local", "reliable")
func spawn_proj(pid: int, x: float, z: float, vx: float, vz: float, dmg: float, owner: int, st: Dictionary) -> void:
	var node: MeshInstance3D
	var col: Color = st.get("col", Color.WHITE)
	var sz: float = st.get("size", 1.0)
	if st.get("shape", "bolt") == "bolt":
		node = Models.box(fx_root, Vector3(x, 1.1, z), Vector3(.12, .12, 1.0) * sz, col, 5.0)
		node.rotation.y = atan2(vx, vz)
	else:
		node = Models.ball(fx_root, Vector3(x, 1.2, z), Vector3.ONE * .45 * sz, col, 5.0)
	if st.get("team", "p") == "p": Sfx.play("shoot", -4.0 if owner != multiplayer.get_unique_id() else 0.0, 1.0 / sz)
	else: Sfx.play("shoot", -6.0, .55)
	projs[pid] = {"node": node, "x": x, "z": z, "vx": vx, "vz": vz, "dmg": dmg, "owner": owner, "team": st.get("team", "p"),
		"life": st.get("life", 1.3), "r": .3 * sz, "pierce": st.get("pierce", false), "splash": st.get("splash", 0.0), "col": col, "hit": {}}

@rpc("any_peer", "call_local", "reliable")
func kill_proj(pid: int) -> void:
	var p = projs.get(pid)
	if p == null: return
	p.node.queue_free()
	projs.erase(pid)

@rpc("authority", "call_local", "reliable")
func boss_wave(x: float, z: float, r0: float, maxr: float, spd: float, dmg: float) -> void:
	var ring := torus(fx_root, Color(1, .35, .7), 1.0, .06, 4.0)
	ring.position = Vector3(x, .25, z)
	Sfx.play("quake")
	waves.append({"node": ring, "x": x, "z": z, "r": r0, "max": maxr, "spd": spd, "dmg": dmg, "hit": false})
	shake = maxf(shake, .3)

@rpc("authority", "call_local", "reliable")
func boss_tele(x: float, z: float, dx: float, dz: float, w: float) -> void:
	Sfx.play("roar", -2.0, 1.2)
	play_combat_vfx("warn_charge", Vector3(x, 0, z), atan2(dx, dz),
		{"radius": 12.0, "half_width_m": w * .5, "duration": .75})

@rpc("authority", "call_local", "reliable")
func spawn_item(iid: int, kind: String, x: float, z: float) -> void:
	var node := Models.ball(fx_root, Vector3(x, .5, z), Vector3(.35, .35, .35), Color(1, .25, .3) if kind == "pot" else Color(.3, .75, 1), 4.0)
	items[iid] = {"id": iid, "node": node, "x": x, "z": z, "kind": kind}

@rpc("authority", "call_local", "reliable")
func take_item(iid: int, peer: int) -> void:
	var it = items.get(iid)
	if it == null: return
	it.node.queue_free()
	items.erase(iid)
	if me and peer == me.peer:
		Sfx.play("pickup")
		if it.kind == "pot":
			Game.data.pot += 1
			Game.save()
			number(Vector3(me.x, 2.4, me.z), "+1 ♥", Color(.4, .95, .5), false)
		else:
			me.mp = minf(Game.max_mp(), me.mp + 25)
			number(Vector3(me.x, 2.4, me.z), "+25 MP", Color(.35, .78, 1), false)

@rpc("authority", "call_local", "reliable")
func open_portal(x: float, z: float) -> void:
	var node := Node3D.new()
	node.position = Vector3(x, 0, z)
	fx_root.add_child(node)
	for i in 3:
		var ring := torus(node, Color(.45, .82, 1), 1.4 - i * .3, .07, 4.0)
		ring.position.y = 1.7
		ring.rotation_degrees.x = 90
	var vq := Fx.vortex(node, Vector3(0, 1.7, 0), Vector2(2.6, 3.4), Color(.3, .5, 1), Color(.5, 1, 1))
	vq.rotation_degrees.y = 0
	Fx.ambient(node, Vector3(1.2, 1.5, .4), Color(.5, .9, 1), 30, .04, Vector3(0, .8, 0), 4.0, 1.5).position.y = 1.7
	var l := OmniLight3D.new()
	l.light_color = Color(.4, .75, 1)
	l.light_energy = 3
	l.omni_range = 8
	l.position.y = 2
	node.add_child(l)
	portal = {"node": node, "x": x, "z": z}
	Sfx.play("portal")
	main.sys(Game.T("sys_portal"))
	if floor_n < 3 and me and not me.downed: main.offer_boon.call_deferred()

@rpc("authority", "call_local", "reliable")
func gate_end(win: bool) -> void:
	running = false
	var lost := 0
	last_run = run_summary(win)
	if win:
		if Game.data.unl == rank and rank < Game.PLAYABLE_RANKS - 1: Game.data.unl += 1
		Game.data.pts += 3
		Game.data.pot += 2
		Game.data.chests.append(rank)
		Game.data.gold += int(100 * (rank + 1) * (1.0 + last_run.bonus))
	else:
		lost = int(Game.data.xp * .3)
		Game.data.xp -= lost
	Game.save()
	main.on_gate_end(win, lost)

@rpc("authority", "call_local", "reliable")
func boss_music() -> void:
	Sfx.play("roar")
	Sfx.play_music("boss")

@rpc("authority", "call_local", "reliable")
func sys_msg(key: String, kind: String, args: Array) -> void:
	main.sys(Game.T(key, args), kind)

# ============================================================ effects
func fx_update(d: float) -> void:
	var my_id := multiplayer.get_unique_id()
	for pid in projs.keys():
		var p = projs.get(pid)
		if p == null: continue
		p.x += p.vx * d
		p.z += p.vz * d
		p.life -= d
		p.node.position = Vector3(p.x, p.node.position.y, p.z)
		var dead: bool = p.life <= 0 or dg.wall(dg.tile_of(p.x), dg.tile_of(p.z))
		if not dead and p.team == "p" and p.owner == my_id:
			for en: Enemy in enemies.values():
				if p.hit.has(en.id): continue
				if Vector2(en.x - p.x, en.z - p.z).length() < en.r + p.r:
					send_hit(en, p.dmg, p.vx * .25, p.vz * .25)
					if p.splash > 0:
						for o: Enemy in enemies.values():
							if o != en and Vector2(o.x - p.x, o.z - p.z).length() < p.splash + o.r: send_hit(o, p.dmg * .5, 0, 0)
						fx_ring.rpc(p.x, p.z, p.col, p.splash, .25)
					if p.pierce:
						p.hit[en.id] = true
					else:
						kill_proj.rpc(pid)
						break
		elif p.team == "v":
			pass
		elif not dead and p.team == "e" and multiplayer.is_server():
			for h: Hero in heroes.values():
				if not h.downed and Vector2(h.x - p.x, h.z - p.z).length() < h.r + p.r:
					hero_hit.rpc(h.peer, p.dmg)
					kill_proj.rpc(pid)
					break
		if dead and projs.has(pid):
			burst(Vector3(p.x, 1, p.z), p.col, 5, 3)
			p.node.queue_free()
			projs.erase(pid)
	for w in waves:
		w.r += w.spd * d
		w.node.scale = Vector3(w.r, 1, w.r)
		if me and not w.hit and not me.downed and absf(Vector2(me.x - w.x, me.z - w.z).length() - w.r) < .55:
			w.hit = true
			take_damage(w.dmg)
		if w.r >= w.max: w.node.queue_free()
	waves = waves.filter(func(w): return w.r < w.max)
	for it in items.values():
		it.node.position.y = .5 + sin(t * 4 + it.id) * .15
	if portal:
		var i := 0
		for c in portal.node.get_children():
			if c is MeshInstance3D and i < 3:
				c.rotate_object_local(Vector3.UP, d * (1.0 + i * .8))
				i += 1

@rpc("any_peer", "call_local", "reliable")
func fx_ring(x: float, z: float, c: Color, size: float, life: float) -> void:
	Sfx.play("magic", -3.0, clampf(4.0 / maxf(size, 1.0), .5, 1.6))
	fx_ring_local(x, z, c, size, life)

func fx_ring_local(x: float, z: float, c: Color, size: float, life: float) -> void:
	var ring := torus(fx_root, c, 1.0, .08, 4.0)
	ring.position = Vector3(x, .2, z)
	ring.scale = Vector3(.3, 1, .3)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(size, 1, size), life)
	tw.tween_callback(ring.queue_free)

func slash_fx(h: Hero, radius: float = 1.9, arc: float = 1.1, strike: int = 0) -> void:
	var effect: String = MELEE_VFX[clampi(strike, 0, MELEE_VFX.size() - 1)]
	hero_combat_vfx.rpc(effect, Vector3(h.x, 0, h.z), h.ang, radius, rad_to_deg(arc) * 2.0)


func play_combat_vfx(effect: String, point: Vector3, angle: float = 0.0, options: Dictionary = {}) -> Node3D:
	var facing := Basis(Vector3.UP, angle + PI)
	return CombatVfx.spawn(fx_root, effect, Transform3D(facing, point), options)


@rpc("any_peer", "call_local", "unreliable")
func hero_combat_vfx(effect: String, point: Vector3, angle: float, radius: float = 0.0, arc: float = 0.0) -> void:
	if not running or not HERO_VFX.has(effect):
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender == 0:
		sender = multiplayer.get_unique_id()
	var h: Hero = heroes.get(sender)
	if h == null or not point.is_finite() or not is_finite(angle) or not is_finite(radius) or not is_finite(arc):
		return
	if Vector2(h.x, h.z).distance_to(Vector2(point.x, point.z)) > 8.0:
		return
	var options := {}
	if radius > 0.0:
		options["radius"] = minf(radius, 12.0)
	if arc > 0.0:
		options["angle_degrees"] = arc
	if effect.begins_with("hero_") or effect == "heavy_shock":
		options["tint"] = h.def.look.wcol
	if effect == "hero_reverse":
		options["mirror"] = -1.0
	play_combat_vfx(effect, point, angle, options)


@rpc("authority", "call_local", "unreliable")
func boss_combat_vfx(effect: String, point: Vector3, angle: float, radius: float) -> void:
	if running:
		play_combat_vfx(effect, point, angle, {"radius": radius})


func afterimage(h: Hero) -> void:
	if h.ap and h.node.is_inside_tree():
		var g: Node3D = h.node.duplicate()
		g.name = "dash_ghost"
		for n in g.find_children("*", "AnimationPlayer", true, false):
			n.get_parent().remove_child(n)
			n.free()
		for n in g.find_children("*", "Label3D", true, false): n.visible = false
		for n in g.find_children("*", "CPUParticles3D", true, false): n.visible = false
		for n in g.find_children("*", "Light3D", true, false): n.visible = false
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(.35, .45, 1, .55)
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = m
			mi.material_overlay = null
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx_root.add_child(g)
		g.global_transform = h.node.global_transform
		var tw := g.create_tween()
		tw.tween_property(m, "albedo_color", Color(.5, .3, 1, 0), .4)
		tw.tween_callback(g.queue_free)
		return
	var b := Models.box(fx_root, Vector3(h.x, 1, h.z), Vector3(.6, 1.6, .4), Color(.25, .6, 1, .4), 2.0)
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector3(.1, 1, .1), .22)
	tw.tween_callback(b.queue_free)

func burst(pos: Vector3, c: Color, n: int, spd: float) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = n
	p.lifetime = .6
	var m := BoxMesh.new()
	m.size = Vector3(.12, .12, .12)
	p.mesh = m
	p.material_override = Models.mat(c, 3.0)
	p.direction = Vector3.UP
	p.spread = 180
	p.initial_velocity_min = spd * .4
	p.initial_velocity_max = spd
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = .5
	p.scale_amount_max = 1.3
	p.position = pos
	fx_root.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

func number(pos: Vector3, txt: String, c: Color, big: bool) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font = Game.font
	l.font_size = 72 if big else 52
	l.pixel_size = .008
	l.outline_size = 14
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = pos
	fx_root.add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position", pos + Vector3(0, 1.2, 0), .9)
	tw.tween_property(l, "modulate:a", 0.0, .9).set_delay(.4)
	tw.chain().tween_callback(l.queue_free)

# ============================================================ helpers for the HUD
func boss() -> Enemy:
	return enemies.get(boss_id)

# ============================================================ lively dungeon decoration
var torch_lights: Array = []
var cam_mode := 0
const CAM_OFFS := [Vector3(0, 11.5, 11.0), Vector3(0, 16, 8)]
func cam_off() -> Vector3: return CAM_OFFS[cam_mode]

const COMBO_MULT := [1.0, 1.1, 1.25, 1.9]
const COMBO_1H := ["1H_Melee_Attack_Slice_Horizontal", "1H_Melee_Attack_Slice_Diagonal", "1H_Melee_Attack_Chop", "2H_Melee_Attack_Spin"]
const COMBO_2H := ["2H_Melee_Attack_Slice", "2H_Melee_Attack_Chop", "2H_Melee_Attack_Stab", "2H_Melee_Attack_Spin"]
const COMBO_DW := ["Dualwield_Melee_Attack_Slice", "Dualwield_Melee_Attack_Chop", "Dualwield_Melee_Attack_Stab", "2H_Melee_Attack_Spin"]
var lock_id := -1
var lock_ring: MeshInstance3D
var buf_slot := ""
var buf_t := 0.0
var ghost_t := 0.0
var seen := PackedByteArray()
var _hitstop := false

func hitstop(dur: float, scale: float) -> void:
	if _hitstop or Engine.time_scale < 1.0: return
	_hitstop = true
	Engine.time_scale = scale
	await get_tree().create_timer(dur, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop = false
var amb_fx: CPUParticles3D

const AMB := [
	{"c": Color(.5, .7, 1), "n": 40, "s": .035, "v": Vector3(0, .25, 0), "life": 6.0},
	{"c": Color(.9, .75, .5), "n": 50, "s": .03, "v": Vector3(.3, -.1, 0), "life": 6.0},
	{"c": Color(.6, 1, .3), "n": 45, "s": .04, "v": Vector3(0, .35, 0), "life": 5.0},
	{"c": Color(.4, 1, .6), "n": 35, "s": .05, "v": Vector3(.2, .2, .1), "life": 5.0},
	{"c": Color(1, .5, .15), "n": 60, "s": .045, "v": Vector3(0, 1.2, 0), "life": 3.5},
	{"c": Color(.95, .97, 1), "n": 90, "s": .045, "v": Vector3(.2, -1.0, 0), "life": 5.0},
	{"c": Color(.75, .35, 1), "n": 45, "s": .05, "v": Vector3(0, .5, 0), "life": 4.5},
]

func decorate(floors: Array) -> void:
	torch_lights.clear()
	var tc: Color = theme.torch
	# ambient particles that follow the camera target
	var a: Dictionary = AMB[rank]
	amb_fx = Fx.ambient(map_root, Vector3(14, 4, 10), a.c, a.n, a.s, a.v, 3.0, a.life)
	# collect tiles touching walls
	var edge: Array = []
	for f in floors:
		var n := 0
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not dg.is_floor(f.x + o.x, f.y + o.y): n += 1
		if n > 0: edge.append(f)
	for i in range(dg.rooms.size()):
		var rm: Array = dg.rooms[i]
		var x0: int = rm[0]
		var z0: int = rm[1]
		var x1: int = rm[0] + rm[2] - 1
		var z1: int = rm[1] + rm[3] - 1
		# corner pillars sitting on wall tiles
		for c in [Vector2i(x0 - 1, z0 - 1), Vector2i(x1 + 1, z0 - 1), Vector2i(x0 - 1, z1 + 1), Vector2i(x1 + 1, z1 + 1)]:
			if dg.is_floor(c.x, c.y): continue
			var p := Vector3(c.x * TS + TS / 2, 0, c.y * TS + TS / 2)
			Models.box(map_root, p + Vector3(0, 1.6, 0), Vector3(.9, 3.2, .9), theme.wall.lightened(.15))
			Models.box(map_root, p + Vector3(0, 3.25, 0), Vector3(1.15, .25, 1.15), theme.wall.lightened(.3))
			Models.box(map_root, p + Vector3(0, .15, 0), Vector3(1.15, .3, 1.15), theme.wall.lightened(.3))
			Models.box(map_root, p + Vector3(0, 2.6, 0), Vector3(.95, .06, .95), tc, 2.0)
		# banner on the north wall
		var bx: int = x0 + 1 + randi() % maxi(1, rm[2] - 2)
		if not dg.is_floor(bx, z0 - 1) and dg.is_floor(bx, z0):
			var bp := Vector3(bx * TS + TS / 2, 1.9, z0 * TS - .04)
			var rc: Color = Game.RANK_COL[rank]
			Models.box(map_root, bp + Vector3(0, .85, 0), Vector3(1.1, .06, .06), Color(.3, .2, .1))
			Models.box(map_root, bp, Vector3(.85, 1.7, .03), rc.darkened(.55))
			Models.box(map_root, bp + Vector3(0, .05, .02), Vector3(.35, .35, .02), rc, 3.0, Vector3(0, 0, 45))
			Models.box(map_root, bp + Vector3(0, -.9, 0), Vector3(.85, .12, .035), rc.darkened(.2))
		# glowing rune circle in some rooms
		if i > 0 and randf() < .55:
			var c := dg.room_center(rm)
			Fx.rune(map_root, Vector3(c.x, .03, c.y), minf(rm[2], rm[3]) * .55, Game.RANK_COL[rank].lerp(tc, .4))
	# small and big props along the walls
	for f in edge:
		if randf() > .16: continue
		var p := Vector3(f.x * TS + TS / 2 + randf_range(-.5, .5), 0, f.y * TS + TS / 2 + randf_range(-.5, .5))
		# push toward the nearest wall so props do not stand in the middle of the path
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not dg.is_floor(f.x + o.x, f.y + o.y):
				p += Vector3(o.x, 0, o.y) * .55
				break
		prop(p, randf() < .35)

func prop(p: Vector3, big: bool) -> void:
	var r := map_root
	var tc: Color = theme.torch
	if randf() < .12:
		# barrels & crates exist everywhere
		if randf() < .5:
			var b := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = .32
			cm.bottom_radius = .32
			cm.height = .8
			b.mesh = cm
			b.material_override = Models.mat(Color(.4, .26, .14))
			b.position = p + Vector3(0, .4, 0)
			r.add_child(b)
			Models.box(r, p + Vector3(0, .55, 0), Vector3(.67, .05, .67), Color(.25, .25, .27))
		else:
			Models.box(r, p + Vector3(0, .3, 0), Vector3(.6, .6, .6), Color(.45, .32, .18), 0.0, Vector3(0, randf() * 40, 0))
		return
	match rank:
		0:
			if big:
				Models.box(r, p + Vector3(0, .55, 0), Vector3(.55, 1.1, .16), Color(.32, .33, .38), 0.0, Vector3(randf_range(-8, 8), randf() * 30, randf_range(-6, 6)))
				Models.ball(r, p + Vector3(0, 1.1, 0), Vector3(.55, .3, .16), Color(.32, .33, .38))
			else:
				candle(p, Color(.9, .9, .8), tc)
		1:
			if big: spike(p, Color(.35, .26, .18), 1.8 + randf(), 0.0)
			else:
				for k in 3: Models.ball(r, p + Vector3(randf_range(-.3, .3), .1, randf_range(-.3, .3)), Vector3.ONE * randf_range(.15, .35), Color(.35, .28, .2))
		2:
			if big:
				var d := Models.box(r, p + Vector3(0, .02, 0), Vector3(1.6, .02, 1.2), Color(.3, .6, .15, .6), 1.0, Vector3(0, randf() * 90, 0))
				d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for k in 4: Models.box(r, p + Vector3(randf_range(-.6, .6), .5, randf_range(-.4, .4)), Vector3(.05, 1.0, .05), Color(.3, .45, .15), 0.0, Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)))
			else: mushroom(p, Color(.5, 1, .3))
		3:
			if big:
				Models.box(r, p + Vector3(0, 1.2, 0), Vector3(.45, 2.4, .45), Color(.2, .15, .1), 0.0, Vector3(0, 0, randf_range(-8, 8)))
				for k in 3: Models.box(r, p + Vector3(randf_range(-.4, .4), 1.6 + k * .3, 0), Vector3(.9, .1, .1), Color(.2, .15, .1), 0.0, Vector3(0, randf() * 180, randf_range(-30, 30)))
			else: mushroom(p, [Color(.4, .6, 1), Color(.8, .4, 1)][randi() % 2])
		4:
			if big:
				var lava := Models.box(r, p + Vector3(0, .02, 0), Vector3(1.4, .03, 1.1), Color(1, .4, .05), 4.0, Vector3(0, randf() * 90, 0))
				lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if randf() < .5: Fx.fire(r, p + Vector3(0, .2, 0), Color(1, .4, .1), .7)
			else: spike(p, Color(.08, .06, .07), 1.0 + randf() * .8, 0.0)
		5:
			if big: spike(p, Color(.6, .85, 1, .85), 1.6 + randf(), 2.0)
			else: Models.ball(r, p + Vector3(0, .05, 0), Vector3(.9, .25, .7), Color(.92, .95, 1))
		6:
			if big:
				for k in 6: Models.ball(r, p + Vector3(randf_range(-.4, .4), .12 + k * .05, randf_range(-.3, .3)), Vector3.ONE * .22, Color(.85, .82, .72))
				spike(p + Vector3(.3, 0, 0), Color(.7, .3, 1), 1.2, 3.0)
			else: candle(p, Color(.2, .15, .25), Color(.8, .3, 1))

func candle(p: Vector3, wax: Color, flame: Color) -> void:
	for k in randi_range(1, 3):
		var o := Vector3(randf_range(-.25, .25), 0, randf_range(-.25, .25))
		var h := randf_range(.15, .35)
		Models.box(map_root, p + o + Vector3(0, h / 2, 0), Vector3(.08, h, .08), wax)
		Models.ball(map_root, p + o + Vector3(0, h + .06, 0), Vector3(.07, .12, .07), flame, 6.0)

func mushroom(p: Vector3, c: Color) -> void:
	for k in randi_range(1, 3):
		var o := Vector3(randf_range(-.3, .3), 0, randf_range(-.3, .3))
		var s := randf_range(.6, 1.2)
		Models.box(map_root, p + o + Vector3(0, .15 * s, 0), Vector3(.06, .3, .06) * s, Color(.85, .85, .75))
		Models.ball(map_root, p + o + Vector3(0, .32 * s, 0), Vector3(.28, .14, .28) * s, c, 3.0)

func spike(p: Vector3, c: Color, h: float, glow: float) -> void:
	for k in randi_range(1, 3):
		var mi := MeshInstance3D.new()
		var pm := PrismMesh.new()
		var hh := h * randf_range(.5, 1.0)
		pm.size = Vector3(.45, hh, .45)
		mi.mesh = pm
		mi.material_override = Models.mat(c, glow)
		mi.position = p + Vector3(randf_range(-.3, .3), hh / 2, randf_range(-.3, .3))
		mi.rotation_degrees = Vector3(randf_range(-10, 10), randf() * 90, randf_range(-10, 10))
		map_root.add_child(mi)

func decor_update(d: float) -> void:
	var lt = enemies.get(lock_id)
	if lt == null: lock_id = -1
	if lock_ring == null or not is_instance_valid(lock_ring):
		lock_ring = torus(fx_root, Color(1, .25, .3), 1.0, .06, 5.0)
	lock_ring.visible = lt != null
	if lt:
		lock_ring.position = Vector3(lt.x, .12, lt.z)
		var s: float = lt.r * 1.7 + .25 + sin(t * 8) * .06
		lock_ring.scale = Vector3(s, 1, s)
		lock_ring.rotate_y(d * 3)
	for i in torch_lights.size():
		var l: OmniLight3D = torch_lights[i]
		if is_instance_valid(l): l.light_energy = 1.3 + sin(t * 11 + i * 1.7) * .18 + sin(t * 6.3 + i) * .12
	if amb_fx and is_instance_valid(amb_fx) and me:
		amb_fx.global_position = Vector3(me.x, 2.5, me.z)
	if me and not seen.is_empty():
		var cx := dg.tile_of(me.x)
		var cz := dg.tile_of(me.z)
		for z in range(maxi(0, cz - 6), mini(Dungeon.MH, cz + 7)):
			for x in range(maxi(0, cx - 8), mini(Dungeon.MW, cx + 9)):
				seen[z * Dungeon.MW + x] = 1

# ============================================================ hero / enemy styling
func style_hero(node: Node3D, hid: String) -> void:
	var rar: int = Heroes.H[hid].rar
	var rc: Color = Heroes.RARITY_COL[rar]
	Fx.apply_style(node, Fx.style_mat(Color(.02, .02, .05), rc.lerp(Color(.6, .85, 1), .3), .018, .7 + rar * .15))
	var ring := torus(node, rc, .75, .03, 3.0 + rar)
	ring.position.y = .04
	ring.name = "aura_ring"
	if rar >= 1:
		var g := Models.ball(node, Vector3(0, .02, 0), Vector3(1.6, .02, 1.6), Color(rc, .25), 2.0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if rar >= 2:
		var p := Fx.ambient(node, Vector3(.5, .8, .5), rc, 10 + rar * 6, .035, Vector3(0, .9, 0), 4.0, 1.4)
		p.position.y = 1.0
		p.local_coords = true

func style_enemy(en) -> void:
	var rim := Color(.7, .12, .1)
	var strength := .45
	if en.elite:
		rim = Color(1, .8, .25)
		strength = .8
	if en.boss:
		rim = ET[en.kind].model.get("c2", Color(1, .3, .5))
		strength = 1.0
		var p := Fx.ambient(en.node, Vector3(1.4, 1.5, 1.4), rim, 30, .06, Vector3(0, 1.2, 0), 4.0, 1.8)
		p.position.y = 1.5
		p.local_coords = true
		var ring := torus(en.node, rim, en.r * 1.6, .06, 4.0)
		ring.position.y = .05
	Fx.apply_style(en.node, Fx.style_mat(Color(.03, 0, .02), rim, .02, strength))


# ============================================================ spirit binding: defeated elites/bosses can be bound as shadow allies
var spirits := {}
var allies := {}
var next_sid := 1
var next_aid := 1
var ally_specs: Array = []
var asend_t := 0.0
const MAX_ALLIES := 3
var shadow_mat: StandardMaterial3D

@rpc("authority", "call_local", "reliable")
func spawn_spirit(sid: int, kind: String, x: float, z: float, mult: float) -> void:
	var node := Node3D.new()
	node.position = Vector3(x, 0, z)
	fx_root.add_child(node)
	var smoke := Fx.ambient(node, Vector3(.5, .3, .5), Color(.45, .15, .8), 40, .14, Vector3(0, 1.4, 0), 2.5, 1.6)
	smoke.position.y = .3
	smoke.local_coords = true
	var core := Models.ball(node, Vector3(0, 1.2, 0), Vector3(.45, .7, .45), Color(.6, .25, 1), 5.0)
	core.name = "core"
	var ring := torus(node, Color(.7, .3, 1), 1.0, .05, 4.0)
	ring.position.y = .06
	var l := Label3D.new()
	l.text = Game.T("bind_label")
	l.font = Game.font
	l.font_size = 46
	l.pixel_size = .008
	l.outline_size = 10
	l.modulate = Color(.85, .6, 1)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position.y = 2.3
	node.add_child(l)
	spirits[sid] = {"node": node, "x": x, "z": z, "kind": kind, "mult": mult, "life": 12.0}
	main.sys(Game.T("sys_spirit", [ename(kind)]), "gold")

func spirits_update(d: float) -> void:
	for sid in spirits.keys():
		var sp: Dictionary = spirits[sid]
		sp.life -= d
		var core: Node3D = sp.node.get_node_or_null("core")
		if core: core.position.y = 1.2 + sin(t * 3 + sid) * .15
		if sp.life <= 0:
			sp.node.queue_free()
			spirits.erase(sid)

func try_bind() -> void:
	if me == null: return
	var best := -1
	var bd := 2.8
	for sid in spirits:
		var dd := Vector2(spirits[sid].x - me.x, spirits[sid].z - me.z).length()
		if dd < bd:
			bd = dd
			best = sid
	if best >= 0: to_server("req_bind", [best, multiplayer.get_unique_id()])

@rpc("any_peer", "call_local", "reliable")
func req_bind(sid: int, peer: int) -> void:
	if not multiplayer.is_server() or not spirits.has(sid): return
	var owned := 0
	for a: Enemy in allies.values():
		if a.owner == peer: owned += 1
	if owned >= MAX_ALLIES:
		if peer == multiplayer.get_unique_id(): main.sys(Game.T("sys_full"), "red")
		else: sys_msg.rpc_id(peer, "sys_full", "red", [])
		return
	var sp: Dictionary = spirits[sid]
	var mult: float = sp.mult
	if ET[sp.kind].get("boss", false): mult *= .35
	ally_specs.append({"kind": sp.kind, "owner": peer, "mult": mult})
	bind_spirit.rpc(sid, [next_aid, sp.kind, sp.x, sp.z, peer, mult])
	next_aid += 1

@rpc("authority", "call_local", "reliable")
func bind_spirit(sid: int, entry: Array) -> void:
	var sp = spirits.get(sid)
	if sp:
		sp.node.queue_free()
		spirits.erase(sid)
	var a := add_ally(entry)
	var h = heroes.get(entry[4])
	main.sys(Game.T("sys_bound", [ename(a.kind)]) + ("" if h == null else "  (" + h.nick + ")"), "gold")
	Sfx.play("reveal", 0, .7)
	Sfx.play("roar", -6, 1.6)
	fx_ring_local(a.x, a.z, Color(.7, .3, 1), 5.0, .6)
	burst(Vector3(a.x, 1, a.z), Color(.6, .25, 1), 40, 6)

@rpc("authority", "call_local", "reliable")
func spawn_ally(entry: Array) -> void:
	var a := add_ally(entry)
	burst(Vector3(a.x, 1, a.z), Color(.6, .25, 1), 20, 4)

func add_ally(e: Array) -> Enemy:
	var a := Enemy.new()
	a.id = e[0]
	a.kind = e[1]
	a.x = e[2]
	a.z = e[3]
	a.owner = e[4]
	a.ally = true
	var mult: float = e[5]
	var d: Dictionary = ET[a.kind]
	a.node = Node3D.new()
	add_child(a.node)
	var info := Models.build_from(d.model, a.node)
	a.arm = info.arm
	a.h = info.h
	a.ap = info.get("ap")
	a.anims = info.get("anims", {})
	if a.anims.has("atk"): a.atk_anim = a.anims.atk
	elif d.model.has("rig"): a.atk_anim = d.model.rig.get("atk", a.atk_anim)
	var boss: bool = d.get("boss", false)
	var sc := .55 if boss else 1.0
	a.node.scale = Vector3.ONE * sc
	a.r = d.r * sc
	a.spd = d.spd * 1.15
	a.dmg = d.dmg * pow(mult, .8) * (1.6 if boss else 1.2)
	a.atk_cd = d.cd
	a.ranged = d.ai == "ranged"
	a.flyer = d.model.b in ["flyer", "lumora"]
	a.wob = randf() * 6
	a.node.position = Vector3(a.x, 0, a.z)
	# shadow-soldier look: dark violet body, glowing rim and drifting smoke
	if shadow_mat == null:
		shadow_mat = StandardMaterial3D.new()
		shadow_mat.albedo_color = Color(.09, .04, .16)
		shadow_mat.emission_enabled = true
		shadow_mat.emission = Color(.35, .1, .7)
		shadow_mat.emission_energy_multiplier = .6
		shadow_mat.roughness = .4
	for mi in a.node.find_children("*", "MeshInstance3D", true, false):
		var old: Material = mi.material_override
		if old is StandardMaterial3D and (old as StandardMaterial3D).emission_enabled and (old as StandardMaterial3D).emission_energy_multiplier > 2.5:
			mi.material_override = Models.mat(Color(.8, .4, 1), 5.0)
		else:
			mi.material_override = shadow_mat
	Fx.apply_style(a.node, Fx.style_mat(Color(.02, 0, .05), Color(.7, .3, 1), .02, 1.1))
	var p := Fx.ambient(a.node, Vector3(.5, .7, .5), Color(.5, .2, .9), 16, .07, Vector3(0, .9, 0), 2.0, 1.4)
	p.position.y = .8
	p.local_coords = true
	allies[a.id] = a
	return a

func host_damage(en: Enemy, dmg: float) -> void:
	if en.hp <= 0: return
	en.hp -= dmg
	en.aggro = true
	if en.hp <= 0: host_kill(en, dmg, false)
	else: enemy_hurt.rpc(en.id, en.hp, dmg, false)

func ally_ai(a: Enemy, d: float) -> void:
	a.cd -= d
	var tgt: Enemy = null
	var td := 11.0
	for en: Enemy in enemies.values():
		var dd := Vector2(en.x - a.x, en.z - a.z).length()
		if dd < td:
			td = dd
			tgt = en
	var vx := 0.0
	var vz := 0.0
	a.moving = false
	if tgt:
		var dx := tgt.x - a.x
		var dz := tgt.z - a.z
		var l := maxf(.01, td)
		var reach := (7.0 if a.ranged else a.r + tgt.r + .4)
		if td > reach:
			vx = dx / l * a.spd
			vz = dz / l * a.spd
			a.moving = true
		a.rot = atan2(dx, dz)
		if td <= reach + .1 and a.cd <= 0:
			a.cd = a.atk_cd
			a.swing = 1.0
			if a.ranged:
				next_pid += 1
				spawn_proj.rpc(200000000 + next_pid, a.x, a.z, dx / l * 16, dz / l * 16, 0.0, 1, {"col": Color(.7, .3, 1), "shape": "ball", "size": .9, "team": "v", "life": td / 16.0})
			host_damage(tgt, a.dmg * ally_boost.get(a.owner, 1.0))
	else:
		var h = heroes.get(a.owner)
		if h == null:
			for hh in heroes.values():
				h = hh
				break
		if h:
			var dx: float = h.x - a.x
			var dz: float = h.z - a.z
			var dd := Vector2(dx, dz).length()
			if dd > 18:
				a.x = h.x + randf_range(-1, 1)
				a.z = h.z + randf_range(-1, 1)
			elif dd > 2.6:
				vx = dx / dd * a.spd * 1.2
				vz = dz / dd * a.spd * 1.2
				a.moving = true
				a.rot = atan2(dx, dz)
	a.wob += d * (12.0 if a.moving else 3.0)
	move(a, vx * d, vz * d)

@rpc("authority", "call_remote", "unreliable_ordered")
func ally_states(data: PackedFloat32Array) -> void:
	var i := 0
	while i + 4 < data.size():
		var a = allies.get(int(data[i]))
		if a:
			a.x = data[i + 1]
			a.z = data[i + 2]
			a.rot = data[i + 3]
			var fl := int(data[i + 4])
			if fl & 1 and a.swing <= 0: a.swing = 1.0
			a.moving = fl & 2 != 0
		i += 5

func host_allies_update(d: float) -> void:
	for a: Enemy in allies.values(): ally_ai(a, d)
	asend_t -= d
	if asend_t <= 0 and not allies.is_empty():
		asend_t = .066
		var arr := PackedFloat32Array()
		for a: Enemy in allies.values():
			for v in [a.id, a.x, a.z, a.rot, (1 if a.swing > .9 else 0) | (2 if a.moving else 0)]: arr.append(v)
		ally_states.rpc(arr)

## host: re-summon bound spirits next to their owners on each new floor
func host_respawn_allies() -> void:
	for spec in ally_specs:
		var h = heroes.get(spec.owner)
		var px: float = h.x if h else 0.0
		var pz: float = h.z if h else 0.0
		var ox := randf_range(-1.5, 1.5)
		var oz := randf_range(-1.5, 1.5)
		if not dg.hits_wall(px + ox, pz + oz, .5):
			px += ox
			pz += oz
		spawn_ally.rpc([next_aid, spec.kind, px, pz, spec.owner, spec.mult])
		next_aid += 1

# ============================================================ boss enrage + level aura
@rpc("authority", "call_local", "reliable")
func boss_enrage(eid: int) -> void:
	var en = enemies.get(eid)
	if en == null: return
	main.sys(Game.T("sys_enrage", [ename(en.kind)]), "red")
	Sfx.play("roar", 2.0, .7)
	shake = maxf(shake, 1.0)
	play_combat_vfx("dulei_rage", Vector3(en.x, 0, en.z), en.rot, {"radius": en.r * 1.4})
	var ring := torus(en.node, Color(1, .1, .1), en.r * 2.1, .09, 6.0)
	ring.position.y = .08
	var tw: Tween = en.node.create_tween()
	tw.tween_property(en.node, "scale", en.node.scale * 1.12, .4).set_trans(Tween.TRANS_BACK)
	Sfx.play_music("boss", 1.12)

func level_aura(node: Node3D, lvl: int) -> void:
	if lvl < 10: return
	var tier := mini(3, lvl / 10)
	var c: Color = [Color(.5, .3, 1), Color(.45, .15, .9), Color(.3, .05, .6)][tier - 1]
	var p := Fx.ambient(node, Vector3(.45, .9, .45), c, 10 + tier * 10, .05 + tier * .015, Vector3(0, 1.2, 0), 3.0, 1.2)
	p.position.y = .9
	p.local_coords = true
	if tier >= 2:
		var r := torus(node, c, 1.05, .04, 3.0)
		r.position.y = .05
	if tier >= 3:
		var fl := Fx.fire(node, Vector3(0, .2, 0), Color(.4, .1, .9), 1.4)
		fl.local_coords = true


# ============================================================ run state: blessings, ultimate, shrine, results (local player)
const Boons = preload("res://scripts/boons.gd")
var boons := {}
var ult := 0.0
var ult_t := 0.0
var dots := {}
var hit_n := 0
var guard_cd := 0.0
var second_used := false
var shrine = null
var shrine_used := false
var ally_boost := {}
var run_time := 0.0
var run_dmg := 0.0
var run_taken := 0.0
var run_downs := 0
var last_run := {}
var cine_t := 0.0
var cine_x := 0.0
var cine_z := 0.0
var cine_h := 2.0

func bl(id: String) -> int:
	return boons.get(id, 0)

func reset_run() -> void:
	boons.clear()
	ult = 0.0
	ult_t = 0.0
	hit_n = 0
	guard_cd = 0.0
	run_time = 0.0
	run_dmg = 0.0
	run_taken = 0.0
	run_downs = 0

func add_boon(id: String) -> void:
	boons[id] = mini(Boons.MAX_LV, bl(id) + 1)
	var L: int = Game.data.lang
	for b in Boons.LIST:
		if b.id == id:
			main.sys(Game.T("sys_boon", [b.n[L], Boons.ROMAN[boons[id] - 1]]), "gold")
			if me:
				fx_ring_local(me.x, me.z, b.c, 4.0, .5)
				burst(Vector3(me.x, 1, me.z), b.c, 30, 6)
	if id == "spirit": to_server("req_ally_boost", [multiplayer.get_unique_id(), 1.0 + .4 * bl("spirit")])
	Sfx.play("levelup", -2, 1.2)

@rpc("any_peer", "call_local", "reliable")
func req_ally_boost(peer: int, mult: float) -> void:
	if multiplayer.is_server(): ally_boost[peer] = clampf(mult, 1.0, 2.5)

## burn damage-over-time and the timers of blessings
func run_update(d: float) -> void:
	run_time += d
	ult_t = maxf(0, ult_t - d)
	guard_cd = maxf(0, guard_cd - d)
	for eid in dots.keys():
		var dt: Dictionary = dots[eid]
		var en = enemies.get(eid)
		if en == null:
			dots.erase(eid)
			continue
		dt.left -= d
		dt.tick -= d
		if dt.tick <= 0:
			dt.tick = .5
			run_dmg += dt.dps * .5
			to_server("req_hit", [eid, dt.dps * .5, false, 0.0, 0.0])
			burst(Vector3(en.x, 1.2, en.z), Color(1, .5, .1), 4, 3)
		if dt.left <= 0: dots.erase(eid)

func storm_from(src: Enemy, dmg: float, n: int) -> void:
	var pts: Array = [Vector3(src.x, 1.2, src.z)]
	var hit := {src.id: true}
	var cx := src.x
	var cz := src.z
	for k in n:
		var best: Enemy = null
		var bd := 6.5
		for en: Enemy in enemies.values():
			if hit.has(en.id): continue
			var dd := Vector2(en.x - cx, en.z - cz).length()
			if dd < bd:
				bd = dd
				best = en
		if best == null: break
		hit[best.id] = true
		send_hit(best, dmg, 0, 0, false)
		pts.append(Vector3(best.x, 1.2, best.z))
		cx = best.x
		cz = best.z
	if pts.size() > 1:
		fx_chain.rpc(pts, Color(.65, .8, 1))
		Sfx.play("crit", -4, 1.7)

# ------------------------------------------------------------ ultimate
func use_ult() -> void:
	var h := me
	if h == null or h.downed or ult < 100.0: return
	ult = 0.0
	ult_t = 8.0
	h.inv = maxf(h.inv, 1.3)
	h.hp = minf(Game.max_hp(), h.hp + Game.max_hp() * .25)
	var col: Color = h.def.look.wcol
	h.swing = 1.0
	h.atk_n += 1
	h.last_slot = 2
	hero_act(h, 2)
	main.banner(Boons.ULT.get(h.hid, ["", "", ""])[Game.data.lang], "", col, .9)
	main.flash(col, .28, .5)
	fx_ult.rpc(h.x, h.z, col)
	hitstop(.35, .12)
	var dmg := Game.power(h.def.lmb.get("s", "str")) * 6.0 * dmg_mult(h)
	for en: Enemy in enemies.values():
		var dx := en.x - h.x
		var dz := en.z - h.z
		var dist := maxf(.01, Vector2(dx, dz).length())
		if dist < 9.0 + en.r: send_hit(en, dmg, dx / dist * 30, dz / dist * 30, false)
	ult = 0.0

@rpc("any_peer", "call_local", "reliable")
func fx_ult(x: float, z: float, col: Color) -> void:
	play_combat_vfx("heavy_shock", Vector3(x, 0, z), 0.0, {"radius": 9.0, "tint": col})
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.3
	cm.bottom_radius = 1.3
	cm.height = 16
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(col, .75)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.position = Vector3(x, 8, z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_root.add_child(mi)
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(3.2, 1, 3.2), .7).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color", Color(col, 0), .7)
	tw.chain().tween_callback(mi.queue_free)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 14
	l.omni_range = 16
	l.position = Vector3(x, 3, z)
	fx_root.add_child(l)
	var tl := l.create_tween()
	tl.tween_property(l, "light_energy", 0.0, .9)
	tl.tween_callback(l.queue_free)
	for i in 3:
		var tr := create_tween()
		tr.tween_interval(i * .12)
		tr.tween_callback(fx_ring_local.bind(x, z, col, 5.0 + i * 3.0, .45))
	burst(Vector3(x, 1, z), col, 70, 12)
	Sfx.play("boom", 2)
	Sfx.play("reveal", 0, .8)
	if me and Vector2(me.x - x, me.z - z).length() < 18: shake = maxf(shake, 1.0)

# ------------------------------------------------------------ shrine of Tengri
func build_shrine(x: float, z: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(x, 0, z)
	map_root.add_child(n)
	var stone: Color = theme.wall.lightened(.35)
	Models.box(n, Vector3(0, .2, 0), Vector3(1.7, .4, 1.7), stone)
	Models.box(n, Vector3(0, .6, 0), Vector3(1.1, .5, 1.1), stone.lightened(.15))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			Models.box(n, Vector3(sx * .7, .7, sz * .7), Vector3(.18, 1.0, .18), stone.lightened(.1))
			Models.ball(n, Vector3(sx * .7, 1.28, sz * .7), Vector3(.2, .2, .2), Color(1, .82, .3), 4.0)
	var core := Models.ball(n, Vector3(0, 1.35, 0), Vector3(.5, .7, .5), Color(.35, .85, 1), 6.0)
	var flame := Fx.fire(n, Vector3(0, 1.0, 0), Color(.3, .8, 1), 1.5)
	Fx.rune(n, Vector3(0, .04, 0), 2.4, Color(.35, .8, 1))
	var l := OmniLight3D.new()
	l.light_color = Color(.4, .8, 1)
	l.light_energy = 2.5
	l.omni_range = 7
	l.position.y = 2
	n.add_child(l)
	var lb := Label3D.new()
	lb.text = Game.T("shrine_label")
	lb.font = Game.font
	lb.font_size = 46
	lb.pixel_size = .008
	lb.outline_size = 10
	lb.modulate = Color(.6, .92, 1)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.no_depth_test = true
	lb.position.y = 2.6
	n.add_child(lb)
	shrine = {"node": n, "x": x, "z": z, "label": lb, "flame": flame, "core": core, "light": l}

func use_shrine() -> bool:
	if shrine == null or shrine_used or me == null: return false
	if Vector2(shrine.x - me.x, shrine.z - me.z).length() > 2.6: return false
	shrine_used = true
	shrine.label.visible = false
	shrine.flame.emitting = false
	shrine.core.visible = false
	shrine.light.light_energy = .4
	main.offer_boon()
	return true

# ------------------------------------------------------------ telegraphed enemy attacks + boss intro
@rpc("authority", "call_local", "unreliable")
func enemy_windup(eid: int, dur: float) -> void:
	var en = enemies.get(eid)
	if en == null: return
	var a: float = en.rot
	var point := Vector3(en.x, 0, en.z)
	var radius: float = en.r + 1.15 + .38
	play_combat_vfx("warn_disk", point, a, {"radius": radius, "duration": dur})
	en.flash = dur

@rpc("authority", "call_local", "reliable")
func boss_intro(eid: int) -> void:
	var en = enemies.get(eid)
	if en == null: return
	cine_t = 2.3
	cine_x = en.x
	cine_z = en.z
	cine_h = en.h
	if me: me.inv = maxf(me.inv, 2.6)
	var col: Color = ET[en.kind].model.get("c2", Color(1, .3, .4))
	if ET[en.kind].model.has("mon"): col = ET[en.kind].model.mon.get("tint", col)
	main.banner(ename(en.kind).to_upper(), Boons.BOSS_TITLE.get(en.kind, ["", "", ""])[Game.data.lang], col.lightened(.3), 1.7, true)
	fx_ring_local(en.x, en.z, col, 9.0, .9)
	burst(Vector3(en.x, 1.5, en.z), col, 50, 9)

func run_summary(win: bool) -> Dictionary:
	var pts := 0
	if run_downs == 0: pts += 2
	var ratio := run_taken / maxf(1.0, Game.max_hp())
	pts += 2 if ratio < 1.0 else (1 if ratio < 2.5 else 0)
	pts += 2 if run_time < 300.0 else (1 if run_time < 480.0 else 0)
	var g := "S" if pts >= 6 else ("A" if pts >= 4 else ("B" if pts >= 2 else "C"))
	if not win: g = "-"
	var bonus: float = {"S": 1.0, "A": .5, "B": .2}.get(g, 0.0)
	var nb := 0
	for k in boons: nb += boons[k]
	return {"grade": g, "bonus": bonus, "time": run_time, "dmg": run_dmg, "taken": run_taken, "kills": gate_kills, "boons": nb, "downs": run_downs}
