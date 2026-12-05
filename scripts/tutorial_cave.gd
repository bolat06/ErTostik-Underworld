extends Node3D

signal closed(completed: bool)

const Models = preload("res://scripts/models.gd")
const Enemies = preload("res://scripts/enemies.gd")
const Vfx = preload("res://art/vfx/pack.gd")
const CombatFeedback = preload("res://scripts/combat_feedback.gd")
const Juice = preload("res://scripts/juice.gd")
const CueScene = preload("res://art/vfx/animation_cues.tscn")
const MAP := "res://art/environment/ertostik/tutorial/map/tutorial_cave.glb"
const Props = preload("res://art/environment/ertostik/interactives/interactive_prop.gd")
const SANDYK = preload("res://art/environment/ertostik/interactives/sandyk.tscn")
const HERO_MODEL := "res://art/characters/player/er_tostik_combat.glb"
const MARMOT_MODEL := "res://art/characters/npc/marmot_animated.glb"
const GUARD_MODEL := "res://art/characters/enemies/konayak_animated.glb"
const TALK := "res://narrative/dialogue/ch1_cave.dialogue"
const TILE := 2.0
const GRID := [
	"00000000000000000000", "00000000000000000000", "00011000000000000000", "00111100000000000000",
	"00011000000000000000", "00011000000000000000", "00111100000100100000", "00111100011111100000",
	"01111111111111100000", "01111111111111110000", "00111100001111100000", "00111100000011000000",
	"00100000000011000000", "00000000000011100000", "00001001000111100000", "00011111000111110000",
	"00011111111111110000", "00011111111111100000", "00011111000111100000", "00000110000100000000",
	"00000110000000000000", "00000110000000000000", "00001111000000000000", "00011111100000000000",
	"00001111000000000000", "00001111000000000000", "00000001000000000000", "00000000000000000000",
]
const LANDING_GRID := [
	"00000001000000000000",
	"00000001000000000000",
	"00000111111000000000",
	"00000111111000000000",
	"00000111111000000000",
	"00000111111000000000",
]
const LANDING := Vector3(15, 0, 63)
const LANDING_GUIDE := Vector3(16.4, 0, 61.9)
const SPACE = preload("res://scripts/dungeon_space.gd")
const NATURAL := "res://art/environment/ertostik/tutorial/natural/"
const COMMON_ART := "res://art/environment/ertostik/common/"
const SPAWN := Vector3(11, 0, 49)
const MARMOT := Vector3(12.4, 0, 47.7)
const RUN_MARK := Vector3(11, 0, 34)
const DUMMY := Vector3(27.2, 0, 34.5)
const DODGE_MARK := Vector3(25, 0, 17.3)
const CHECKPOINT := Vector3(25, 0, 20.4)
const CHEST := Vector3(7, 0, 15.5)
const EXIT := Vector3(8, 0, 5.1)
const MAX_HP := 100
const MAX_MANA := 100.0
const HEAVY_COST := 18.0
const MAGIC_COST := 30.0
const HEAVY_COOLDOWN := 1.35
const MAGIC_COOLDOWN := 4.2
const ROLL_COOLDOWN := 1.0
const MAGIC_RADIUS := 4.2
const BASE_DAMAGE := 10
const SWORD_REACH := 2.05
const SWORD_HALF_ANGLE := deg_to_rad(67.0)
const HEAVY_REACH := 2.35
const COMBO := ["Attack_1", "Attack_2", "Attack_3"]
const WALK_SPEED := 3.9
const RUN_SPEED := 6.3
const DASH_SPEED := 10.5

enum Lesson { TALK_TO_MARMOT, RUN, HIT_DUMMY, DODGE, FIGHT, OPEN_CHEST, EXIT_CAVE }

class Foe:
	extends RefCounted
	var body: Node3D
	var common: Node3D  # Common Monsters Pack brain, when the foe has one
	var player: AnimationPlayer
	var clips: Dictionary
	var home: Vector3
	var hp: int
	var attack_time := -1.0
	var recover := 0.0
	var target := Vector3.ZERO
	var guard := false
	var exposed := 0.0
	var warning: Node3D
	var resolved := false


@onready var geometry: Node3D = $Geometry
@onready var actors: Node3D = $Actors
@onready var effects: Node3D = $Effects
@onready var camera: Camera3D = $Camera

var lesson := Lesson.TALK_TO_MARMOT
var hero: Node3D
var hero_player: AnimationPlayer
var marmot: Node3D
var marmot_player: AnimationPlayer
var chest: Props
var hero_contact: CharacterBody3D
var prop_shapes: Array[CollisionShape3D] = []
var dummy: Node3D
var cues: Node
var marker: Node3D
var crumbs: Array[MeshInstance3D] = []
var path := AStarGrid2D.new()
var last_tile := Vector2i(-1, -1)
var foes: Array[Foe] = []
var guard_spawned := false
var hp := MAX_HP
var dressings := 1
var mana := MAX_MANA
var mana_pause := 0.0
var roll_cd := 0.0
var heavy_cd := 0.0
var magic_cd := 0.0
var dash_buffer := 0.0
var dash_direction := Vector3.FORWARD
var motion_velocity := Vector3.ZERO
var magic_zone: CombatFeedback
var opening := false
var descent: Tween
var inv := 0.0
var action := ""
var action_time := 0.0
var action_rate := 1.0
var action_length := 0.0
var damage_from := -1.0
var damage_to := -1.0
var crit_charge := 0
var critical_swing := false
var hit_targets: Array[Node3D] = []
var sword_zone: CombatFeedback
var heavy_zone: CombatFeedback
var swing_zone: CombatFeedback
var zone_time := 0.0
var saved_combo := -1
var combo_time := 0.0
var queued_attack := false
var queued_aim := Vector3.ZERO
var aim_point := Vector2.INF
# Isaac-style controls: WASD walk, arrows swing the sword that way, mouse aim only while the mouse is in use
var mouse_recent := 0.0
var arrow_repeat := 0.0
const TURN_RATE := 20.0
var practice_time := -1.0
var practice_target := Vector3.ZERO
var practice_dashed := false
var finished := false
var dialogue_resource: DialogueResource
var dialogue_line: DialogueLine
var reading := false
var fetching := false
var hint: Label
var hp_text: Label
## Armor from monster drops soaks damage before health (see loot_drops.gd).
var armor := 0


func hp_line() -> String:
	var line := Game.T("cave_hp", [hp, MAX_HP])
	if armor > 0:
		line += "   ·   %s %d" % [Game.T("armor_short"), armor]
	return line

var hp_bar: ProgressBar
var crit_text: Label
var crit_bar: ProgressBar
var mana_bar: ProgressBar
var mana_text: Label
var action_status: Label
var bar: RefCounted
var expanded_story := false


func _ready() -> void:
	build_navigation()
	var cave := load_model(geometry, MAP, Vector3.ZERO)
	if not cave:
		for z in GRID.size():
			for x in String(GRID[z]).length():
				if GRID[z][x] == "1":
					Models.box(geometry, center(Vector2i(x, z)) - Vector3.UP * .21,
						Vector3(TILE, .4, TILE), Color("#4c473f"))
	if expanded_story:
		build_landing()
	spawn_hero(LANDING if expanded_story else SPAWN)
	marmot = actor_at(guide_position())
	face(marmot, hero.position - guide_position())
	var guide := load_model(marmot, MARMOT_MODEL, Vector3.ZERO)
	if not guide:
		Models.ball(marmot, Vector3.UP * .34, Vector3(.46, .67, .36), Color("#98724d"))
	marmot_player = animation_player(guide)
	play(marmot_player, "Idle")
	# The authored cave already includes the dummy at DUMMY.
	if not cave:
		dummy = object_at(DUMMY, "res://art/environment/ertostik/tutorial/props/training_dummy.glb")
	chest = place_prop(SANDYK, CHEST)
	chest.first_opened.connect(_restore_from_chest)
	marker = actor_at(Vector3.ZERO)
	var ring := TorusMesh.new()
	ring.inner_radius = .43
	ring.outer_radius = .5
	ring.rings = 24
	ring.ring_segments = 5
	var beacon := MeshInstance3D.new()
	beacon.mesh = ring
	beacon.material_override = flat_material(Color("#f3ca79"))
	marker.add_child(beacon)
	var dot := SphereMesh.new()
	dot.radius = .052
	dot.height = .11
	dot.radial_segments = 6
	dot.rings = 3
	var dot_material := flat_material(Color("#90ddcd"))
	for i in 5:
		var crumb := MeshInstance3D.new()
		crumb.mesh = dot
		crumb.material_override = dot_material
		geometry.add_child(crumb)
		crumbs.append(crumb)
	for at: Vector3 in [RUN_MARK, DUMMY, DODGE_MARK, CHEST, EXIT]:
		var torch := OmniLight3D.new()
		torch.position = at + Vector3(0, 2.1, 0)
		torch.light_color = Color("#ffc27d")
		torch.light_energy = 1.55
		torch.omni_range = 6.3
		geometry.add_child(torch)
	cues = CueScene.instantiate()
	add_child(cues)
	if ResourceLoader.exists(TALK):
		dialogue_resource = load(TALK) as DialogueResource
	build_ui()
	set_lesson(Lesson.TALK_TO_MARMOT)
	update_camera(1.0)
	Sfx.play_music("dungeon")
	if expanded_story:
		begin_descent()


func guide_position() -> Vector3:
	return LANDING_GUIDE if expanded_story else MARMOT


func build_landing() -> void:
	# The hole Er Tostik and the marmot fall through: a natural grotto lit by a shaft of daylight.
	SPACE.slabs(geometry, Vector3(16, -.06, 62), Vector2(12, 8), "cave")
	SPACE.slabs(geometry, Vector3(15, -.06, 56), Vector2(2, 4), "cave")
	for x in range(9, 24, 2):
		for z in range(57, 68, 2):
			var inside := x >= 11 and x <= 21 and z >= 59 and z <= 65
			var corridor := x == 15 and z < 59
			if inside or corridor or (absf(x - 16) < 9 and z == 67):
				load_model(geometry, NATURAL + "earth_floor_2m.glb", Vector3(x, -.02, z))
	var walls: Array = []
	for x in [11, 13, 17, 19, 21]:
		walls.append([Vector3(x, -.3, 58.05), 0.0])
	for z in [59, 61, 63, 65, 67]:
		walls.append([Vector3(9.95, -.3, z), PI * .5])
		walls.append([Vector3(22.05, -.3, z), -PI * .5])
	for wall: Array in walls:
		var rock := load_model(geometry, NATURAL + "rock_wall_2m.glb", wall[0])
		if rock:
			rock.rotation.y = wall[1]
			rock.scale = Vector3(1.04, 1.35 + .25 * sin(wall[0].x * 1.7 + wall[0].z), 1.0)
	# Silhouettes outside the walls so the grotto never ends in a black edge.
	var outer := [Vector3(8.2, -.2, 58.4), Vector3(7.6, -.2, 62.5), Vector3(8.0, -.2, 66.2), Vector3(23.9, -.2, 58.8),
		Vector3(24.4, -.2, 62.9), Vector3(23.8, -.2, 66.4), Vector3(12.5, -.2, 56.4), Vector3(19.5, -.2, 56.2)]
	for i in outer.size():
		var boulder := load_model(geometry, NATURAL + "rock_boulder.glb", outer[i])
		if boulder:
			boulder.rotation.y = i * 1.37
			boulder.scale = Vector3.ONE * (1.6 + (i % 3) * .35)
	for at: Vector3 in [Vector3(11.1, 0, 59.2), Vector3(20.8, 0, 59.4), Vector3(10.9, 0, 64.9)]:
		var spike := load_model(geometry, COMMON_ART + "01_caves/stalagmite_cluster.glb", at)
		if spike:
			spike.scale *= .8
	# Rubble from the collapse around the landing spot, low scree along the open south edge.
	for at: Vector3 in [Vector3(13.3, 0, 63.9), Vector3(16.9, 0, 64.4), Vector3(14.2, 0, 61.2), Vector3(12.2, 0, 66.6),
			Vector3(15.8, 0, 66.9), Vector3(19.9, 0, 66.5)]:
		var scree := load_model(geometry, NATURAL + "rock_scree.glb", at)
		if scree:
			scree.rotation.y = at.x * 2.3
	# Glowing crystals: cold light at the walls, warm light from the hole above.
	for at: Vector3 in [Vector3(20.9, 0, 61.0), Vector3(11.2, 0, 61.8), Vector3(20.5, 0, 65.0)]:
		var quartz := load_model(geometry, COMMON_ART + "00_common/crystal_cluster.glb", at)
		if quartz:
			quartz.scale *= .72
			quartz.rotation.y = at.z
		var glow := OmniLight3D.new()
		glow.position = at + Vector3.UP * 1.1
		glow.light_color = Color("#7fe6e0")
		glow.light_energy = 1.6
		glow.omni_range = 4.2
		geometry.add_child(glow)
	build_light_shaft(LANDING + Vector3(.4, 0, -.4))
	var hall := OmniLight3D.new()
	hall.position = Vector3(15, 3.2, 56.5)
	hall.light_color = Color("#f4b470")
	hall.light_energy = 2.2
	hall.omni_range = 7.0
	geometry.add_child(hall)


## Daylight falling through the hole: a spotlight, two soft beams and slow dust.
func build_light_shaft(at: Vector3) -> void:
	var sun := SpotLight3D.new()
	sun.position = at + Vector3.UP * 10.0
	sun.rotation_degrees = Vector3(-90, 0, 0)
	sun.light_color = Color("#ffe9c4")
	sun.light_energy = 6.0
	sun.spot_range = 14.0
	sun.spot_angle = 15.0
	sun.spot_attenuation = .6
	sun.shadow_enabled = true
	geometry.add_child(sun)
	for beam_size: Vector2 in [Vector2(.55, 1.55), Vector2(1.0, 2.5)]:
		var cone := CylinderMesh.new()
		cone.top_radius = beam_size.x
		cone.bottom_radius = beam_size.y
		cone.height = 11.0
		cone.cap_top = false
		cone.cap_bottom = false
		cone.radial_segments = 20
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		glow.albedo_color = Color(1, .88, .62, .045 if beam_size.x < .8 else .018)
		beam.material_override = glow
		beam.position = at + Vector3.UP * 5.4
		geometry.add_child(beam)
	var dust := CPUParticles3D.new()
	dust.position = at + Vector3.UP * 4.0
	dust.amount = 46
	dust.lifetime = 7.0
	dust.preprocess = 7.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.1, 3.6, 1.1)
	dust.direction = Vector3.DOWN
	dust.spread = 25.0
	dust.initial_velocity_min = .05
	dust.initial_velocity_max = .25
	dust.gravity = Vector3.ZERO
	var mote := SphereMesh.new()
	mote.radius = .025
	mote.height = .05
	mote.radial_segments = 5
	mote.rings = 2
	dust.mesh = mote
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color("#fff1d2")
	shine.emission_enabled = true
	shine.emission = Color("#fff1d2")
	shine.emission_energy_multiplier = 2.5
	dust.material_override = shine
	geometry.add_child(dust)


func begin_descent() -> void:
	opening = true
	var hero_landing := hero.position
	var marmot_landing := marmot.position
	hero.position += Vector3(-1.1, 7.8, 1.3)
	marmot.position += Vector3(.62, 6.6, .8)
	face(hero, Vector3.FORWARD)
	play(hero_player, "Jump")
	play(marmot_player, "Jump")
	update_camera(1.0)
	if bar:
		bar.say(Game.T("intro_falling"), Game.T("intro_marmot"))
	descent = create_tween().set_parallel(true)
	descent.tween_property(hero, "position", hero_landing, 1.43).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	descent.tween_property(marmot, "position", marmot_landing, 1.27).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	descent.tween_method(func(_progress: float): update_camera(.28), 0.0, 1.0, 1.43)
	descent.chain().tween_callback(finish_descent)


func finish_descent() -> void:
	if not opening:
		return
	opening = false
	if descent and descent.is_running():
		descent.kill()
	hero.position = LANDING
	marmot.position = LANDING_GUIDE
	play(hero_player, "Land")
	if hero_player:
		hero_player.queue("Idle")
	play(marmot_player, "Idle")
	Vfx.spawn(effects, "dodge_dust", hero.global_transform, {"radius": 1.55})
	Sfx.play("quake")
	if bar:
		bar.quiet()
	update_camera(1.0)


func _physics_process(delta: float) -> void:
	if finished or opening:
		return
	tick_resources(delta)
	inv = maxf(0, inv - delta)
	combo_time = maxf(0, combo_time - delta)
	var mv := movement_input() if not reading and hp > 0 else Vector3.ZERO
	mouse_recent = maxf(0.0, mouse_recent - delta)
	var arrows := arrow_input() if not reading and hp > 0 else Vector3.ZERO
	var aim := Vector3.ZERO
	if not arrows.is_zero_approx():
		aim = arrows
	elif mouse_recent > 0.0 and not reading and hp > 0:
		aim = cursor_aim()
	# holding an arrow keeps swinging, like holding fire
	arrow_repeat = maxf(0.0, arrow_repeat - delta)
	if not arrows.is_zero_approx() and arrow_repeat <= 0.0 and action.is_empty():
		arrow_repeat = .05
		start_attack(arrows)
	step_player(delta, mv, Input.is_physical_key_pressed(KEY_SHIFT), aim)
	update_blade(delta)
	watch_death(delta)
	if hp > 0:
		if lesson == Lesson.DODGE:
			step_practice(delta)
		elif lesson == Lesson.FIGHT:
			step_fight(delta)
	update_camera(minf(1.0, delta * 8.0))
	highlight_prompts(delta)
	update_danger(delta)
	update_wayfinding()
	update_villagers()
	refresh_bar()
	if tile(hero.position) != last_tile:
		refresh_route()


const WAYFINDING = preload("res://scripts/wayfinding.gd")
var wayfinder: Node3D


## the objective the arrows lead to: {id, at, label, key?, reach?, marker?}; {} hides the guide
func wayfinding_goal() -> Dictionary:
	if lesson == Lesson.FIGHT:
		return {}
	var at := goal()
	var label := "way_train"
	if lesson == Lesson.TALK_TO_MARMOT:
		label = "way_talk"
	elif lesson == Lesson.OPEN_CHEST:
		label = "way_chest"
	elif lesson == Lesson.EXIT_CAVE:
		label = "way_exit"
	return {"id": "lesson%d" % lesson, "at": at, "label": Game.T(label), "marker": false}


## arrow trail on the floor + top card pointing at the current objective (ported from Expeditions V4)
func ensure_wayfinder() -> Node3D:
	if not is_instance_valid(wayfinder):
		wayfinder = WAYFINDING.new()
		wayfinder.name = "Wayfinding"
		add_child(wayfinder)
	wayfinder.hero = hero
	return wayfinder


func update_wayfinding() -> void:
	ensure_wayfinder()
	var trip = get("expedition")
	var upper: bool = is_instance_valid(trip) and trip.active()
	var target: Dictionary = {}
	if not reading and hp > 0:
		target = trip.upper_goal() if upper else wayfinding_goal()
	if not target.is_empty() and not target.has("reach"):
		target.reach = 1.2
	wayfinder.update_goal(camera, hero.position, target, walkable, ground_height, trip.topology() if is_instance_valid(trip) else "")
	for crumb in crumbs:
		crumb.visible = false


const VILLAGERS = preload("res://scripts/peaceful_npcs.gd")
var villagers: Node3D


## which peaceful-NPC zone this chapter shows (see art/characters/peaceful_npcs/dialogues.json)
func villager_zone() -> String:
	if not expanded_story:
		return ""
	var route = get("approach")
	if route:
		return str(route.get("style_name"))
	return "prologue" if get_script().resource_path.ends_with("tutorial_cave.gd") else ""


func update_villagers() -> void:
	if not is_instance_valid(villagers):
		var zone := villager_zone()
		if zone.is_empty():
			return
		villagers = VILLAGERS.new()
		villagers.name = "Villagers"
		add_child(villagers)
		villagers.populate(zone, int(Game.data.get("lang", 0)), "E")
		villagers.conversation_closed.connect(func(): reading = false)
	villagers.update_markers(hero.position)


## E inside an expedition zone: its controls, camps and caches
func expedition_interact() -> bool:
	var trip = get("expedition")
	return is_instance_valid(trip) and trip.interact()


## E next to a villager opens / pages their talk; returns false when nobody is near
func talk_to_villager() -> bool:
	if not is_instance_valid(villagers) or hp <= 0:
		return false
	if not villagers.active() and reading:
		return false
	if villagers.interact(hero.position, true):
		reading = villagers.active()
		if reading:
			motion_velocity = Vector3.ZERO
			Sfx.play("blip")
		return true
	return false


var step_clock := 0.0
var danger: ColorRect
const DANGER_SHADER := """
shader_type canvas_item;
uniform float amount = 0.0;
void fragment() {
	vec2 p = UV - 0.5;
	float edge = smoothstep(0.32, 0.75, length(p * vec2(1.2, 1.0)));
	COLOR = vec4(0.7, 0.04, 0.02, edge * amount);
}
"""


## red edges that pulse like a heartbeat when health drops low
func update_danger(delta: float) -> void:
	if not expanded_story:
		return
	if not is_instance_valid(danger):
		var layer := CanvasLayer.new()
		layer.layer = 4
		add_child(layer)
		danger = ColorRect.new()
		danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
		danger.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var shader := Shader.new()
		shader.code = DANGER_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = shader
		danger.material = mat
		layer.add_child(danger)
	var low := clampf(1.0 - float(hp) / (MAX_HP * .35), 0.0, 1.0) if hp > 0 else 0.0
	var beat := .55 + .45 * absf(sin(Time.get_ticks_msec() * .0045))
	var mat := danger.material as ShaderMaterial
	var raw = mat.get_shader_parameter("amount")
	var now: float = float(raw) if raw != null else 0.0
	mat.set_shader_parameter("amount", move_toward(now, low * beat * .8, delta * 3.0))


## "Name · E" signs light up and grow when Er Tostik is close enough to use them
var prompt_signs: Array[Label3D] = []
var prompt_clock := 0.0


func highlight_prompts(delta: float) -> void:
	prompt_clock -= delta
	if prompt_clock <= 0.0:
		prompt_clock = 2.0
		prompt_signs.clear()
		for node in find_children("*", "Label3D", true, false):
			if (node as Label3D).text.ends_with(" · E"):
				prompt_signs.append(node)
	for sign in prompt_signs:
		if not is_instance_valid(sign):
			continue
		var close := sign.is_visible_in_tree() and Vector2(sign.global_position.x - hero.global_position.x, sign.global_position.z - hero.global_position.z).length() < 2.8
		if not sign.has_meta("base_scale"):
			sign.set_meta("base_scale", sign.scale)
			sign.set_meta("base_tint", sign.modulate)
		var base: Vector3 = sign.get_meta("base_scale")
		sign.scale = sign.scale.lerp(base * (1.35 if close else 1.0), minf(1.0, delta * 10.0))
		sign.modulate = sign.modulate.lerp(Color("#ffd77a") if close else sign.get_meta("base_tint"), minf(1.0, delta * 10.0))
		sign.outline_modulate = Color("#5a3510") if close else Color.BLACK


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		if event is InputEventMouseButton or not aim_point.is_finite() or event.position.distance_squared_to(aim_point) > 4.0:
			mouse_recent = 2.5
		aim_point = event.position


func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if opening:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode in [KEY_SPACE, KEY_F]:
				finish_descent()
			elif event.physical_keycode == KEY_ESCAPE:
				exit(false)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode != 0 else event.keycode:
			KEY_ESCAPE:
				if is_instance_valid(villagers) and villagers.dismiss():
					reading = false
					get_viewport().set_input_as_handled()
					return
				# story chapters pause; the old developer scenes still leave at once
				if expanded_story:
					var pause := preload("res://scripts/pause_menu.gd").new()
					pause.chapter = self
					add_child(pause)
				else:
					exit(false)
			KEY_E, KEY_F:
				if not talk_to_villager() and not expedition_interact():
					interact()
			KEY_SPACE:
				if not reading:
					var direction := movement_input()
					start_dash(direction if not direction.is_zero_approx() else facing_aim())
			KEY_V:
				if expanded_story and not reading and hp > 0 and hp < MAX_HP and dressings > 0:
					dressings -= 1
					hp = mini(MAX_HP, hp + 32)
					Vfx.spawn(effects, "healing", hero.global_transform)
					Sfx.play("heal")
					update_hud()
			KEY_Q:
				# Expeditions V4 controls: Q is the heavy strike.
				use_heavy(facing_aim())
			KEY_R:
				cast_magic()
			_: return
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not reading:
		start_attack(mouse_floor(event.position) - hero.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		cast_magic()
	else:
		return
	get_viewport().set_input_as_handled()


func movement_input() -> Vector3:
	return Vector3(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		0,
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()


func arrow_input() -> Vector3:
	return Vector3(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		0,
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))).normalized()


## where a keyboard action goes: arrows first, then the mouse if it was just used, else the way Er Tostik faces
func facing_aim() -> Vector3:
	var arrows := arrow_input()
	if not arrows.is_zero_approx():
		return arrows
	return cursor_aim() if mouse_recent > 0.0 else -hero.basis.z


func mouse_floor(point: Vector2) -> Vector3:
	var origin := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	return origin - ray * ((origin.y - hero.position.y) / ray.y) if not is_zero_approx(ray.y) else hero.position


func cursor_aim() -> Vector3:
	var point := aim_point if aim_point.is_finite() else get_viewport().get_mouse_position()
	if get_viewport().get_visible_rect().has_point(point):
		var direction := mouse_floor(point) - hero.position
		if direction.length_squared() >= .05:
			return direction
	return -hero.basis.z


func tick_resources(delta: float) -> void:
	roll_cd = maxf(0.0, roll_cd - delta)
	heavy_cd = maxf(0.0, heavy_cd - delta)
	magic_cd = maxf(0.0, magic_cd - delta)
	dash_buffer = maxf(0.0, dash_buffer - delta)
	mana_pause = maxf(0.0, mana_pause - delta)
	if mana_pause <= 0 and hp > 0:
		mana = minf(MAX_MANA, mana + delta * (12.0 if expanded_story else 9.0))


func reset_combat_resources() -> void:
	mana = MAX_MANA
	mana_pause = 0.0
	roll_cd = 0.0
	heavy_cd = 0.0
	magic_cd = 0.0
	dash_buffer = 0.0
	motion_velocity = Vector3.ZERO


func use_heavy(direction: Vector3) -> bool:
	if reading or hp <= 0 or lesson != Lesson.FIGHT or not action.is_empty() or heavy_cd > 0 or mana < HEAVY_COST:
		return false
	mana -= HEAVY_COST
	mana_pause = 1.0 if expanded_story else 1.4
	heavy_cd = 1.05 if expanded_story else HEAVY_COOLDOWN
	face(hero, direction)
	begin_action("Heavy_Attack", 1.37)
	return true


func cast_magic() -> bool:
	if reading or hp <= 0 or lesson != Lesson.FIGHT or not action.is_empty() or magic_cd > 0 or mana < MAGIC_COST:
		return false
	mana -= MAGIC_COST
	mana_pause = 1.0 if expanded_story else 1.4
	magic_cd = 3.10 if expanded_story else MAGIC_COOLDOWN
	begin_action("Special_Ability", 1.45)
	return true


func ground_height(_at: Vector3) -> float:
	return 0.0


func side_enemy_defeated(_foe: Foe) -> bool:
	return false


func step_player(delta: float, movement: Vector3, sprinting: bool, aim := Vector3.ZERO) -> void:
	if hp <= 0:
		return
	if dash_buffer > 0 and roll_cd <= 0 and (action.is_empty() or (damage_to >= 0 and action_time >= damage_to)):
		start_dash(dash_direction)
	if swing_zone and swing_zone.visible:
		zone_time -= delta
		if zone_time <= 0:
			swing_zone.hide()
	if not action.is_empty():
		var previous_time := action_time
		action_time = minf(action_length, action_time + delta * action_rate)
		if action == "Dodge_Roll":
			if action_time < .60:
				move_body(hero, -hero.basis.z * DASH_SPEED * speed_bonus() * delta, .32)
		elif previous_time < damage_from:
			face(hero, aim)
			move_body(hero, movement * WALK_SPEED * .61 * delta, .32)
			swing_zone.position = hero.position + Vector3.UP * .045
			swing_zone.rotation.y = hero.rotation.y
		elif previous_time > damage_to:
			move_body(hero, movement * WALK_SPEED * .76 * delta, .32)
		cues.sample(action_time, false, action_rate)
		if damage_from >= 0 and previous_time < damage_to and action_time >= damage_from:
			if previous_time < damage_from:
				if action.begins_with("Attack"):
					Sfx.play("slash", -2.0, 1.0 + saved_combo * .09)  # each combo step a little higher
				else:
					Sfx.play("magic" if action == "Special_Ability" else "quake")
				if action == "Special_Ability":
					Vfx.spawn(effects, "heavy_shock", hero.global_transform, {"radius": MAGIC_RADIUS})
				swing_zone.tint(attack_color(), true)
				zone_time = (damage_to - damage_from) / action_rate + .32
			strike()
		if action_time >= action_length:
			action = ""
			combo_time = .58
			if queued_attack:
				queued_attack = false
				start_attack(aim if aim.length_squared() > .0001 else queued_aim)
		return
	if aim.length_squared() > .0001:
		turn_toward(hero, aim, delta)
	elif not movement.is_zero_approx():
		turn_toward(hero, movement, delta)
	var target := movement * (RUN_SPEED if sprinting else WALK_SPEED) * speed_bonus()
	var response := 70.0 if target.is_zero_approx() or motion_velocity.dot(target) < 0.0 else 52.0
	motion_velocity = motion_velocity.move_toward(target, response * delta)
	if motion_velocity.length_squared() > .025:
		var moved := move_body(hero, motion_velocity * delta, .32)
		step_clock -= delta
		if moved and step_clock <= 0.0:
			step_clock = .26 if sprinting else .36
			Sfx.play("step", -10.0, 1.15 if sprinting else 1.0)
		play(hero_player, "Run" if sprinting else "Walk")
		if moved and sprinting and lesson == Lesson.RUN and near(RUN_MARK, 1.8):
			set_lesson(Lesson.HIT_DUMMY)
	else:
		play(hero_player, "Idle")


## Батырлар бірлігі: freed Zhelayak makes Er Tostik 20% faster (walk, run and roll).
func speed_bonus() -> float:
	var bonus := 1.2 if Game.data.get("freed", []).has("zhelayak") else 1.0
	# Auction item «Жел етік»: +15% speed.
	return bonus * (1.15 if Game.data.items.has("boots") else 1.0)


func start_attack(direction: Vector3) -> void:
	if hp <= 0:
		return
	if not action.is_empty():
		if action.begins_with("Attack") and action_time >= damage_from:
			queued_attack = true
			queued_aim = direction
		return
	if direction.length_squared() >= .05:
		face(hero, direction)
	saved_combo = (saved_combo + 1) % COMBO.size() if combo_time > 0 else 0
	begin_action(COMBO[saved_combo], 1.48)


func start_dash(direction: Vector3) -> void:
	if hp <= 0 or reading or roll_cd > 0:
		return
	var can_cancel := damage_to >= 0 and action_time >= damage_to
	if not action.is_empty() and not can_cancel:
		dash_buffer = .20
		dash_direction = direction
		return
	if action.is_empty() or can_cancel:
		dash_buffer = 0.0
		roll_cd = .80 if expanded_story else ROLL_COOLDOWN
		motion_velocity = Vector3.ZERO
		queued_attack = false
		face(hero, direction)
		begin_action("Dodge_Roll", 1.52)
		if lesson == Lesson.DODGE and practice_time > 0:
			practice_dashed = true


## «Жын ақылы»: every fighting action in a story fight is counted (boss_mind.gd).
const BOSS_MIND = preload("res://scripts/boss_mind.gd")


func note_style(clip: String) -> void:
	if not expanded_story or not is_instance_valid(hero):
		return
	var target: Foe = null
	var best := INF
	for other in foes:
		if other.hp > 0 and is_instance_valid(other.body) and other.body.visible:
			var d := hero.position.distance_to(other.body.position)
			if d < best:
				best = d
				target = other
	if target == null or best > 12.0:
		return  # only real fights teach the demon
	var kind := ""
	if clip.begins_with("Attack"):
		kind = "sword"
	elif clip == "Heavy_Attack":
		kind = "heavy"
	elif clip == "Special_Ability":
		kind = "magic"
	elif clip == "Bow":
		kind = "bow"
	elif clip == "Dodge_Roll":
		var to: Vector3 = target.body.position - hero.position
		to.y = 0
		var dir := -hero.basis.z
		dir.y = 0
		if to.length() > .1 and absf(to.normalized().dot(dir.normalized())) < .75:
			learn("roll_left" if to.cross(dir).y > 0.0 else "roll_right")
		return
	if kind.is_empty():
		return
	learn(kind)
	if best < 2.6:
		learn("near")
	elif best > 4.0:
		learn("far")


func learn(kind: String) -> void:
	BOSS_MIND.record(kind)


func begin_action(clip: String, rate: float) -> void:
	note_style(clip)
	var track := Vfx.binding("er_tostik", clip)
	motion_velocity = Vector3.ZERO
	action = clip
	action_rate = rate
	action_time = 0
	action_length = float(track.duration_seconds)
	damage_from = -1.0
	damage_to = -1.0
	hit_targets.clear()
	for window: Dictionary in track.windows:
		if window.type == "damage":
			damage_from = float(window.from)
			damage_to = float(window.to)
			break
	if damage_from >= 0:
		if swing_zone:
			swing_zone.hide()
		critical_swing = crit_charge == 100
		swing_zone = magic_zone if clip == "Special_Ability" else (heavy_zone if clip == "Heavy_Attack" else sword_zone)
		swing_zone.position = hero.position + Vector3.UP * .045
		swing_zone.rotation.y = hero.rotation.y
		swing_zone.tint(attack_color(), false)
		zone_time = action_length / rate
		swing_zone.show()
	cues.begin("er_tostik", clip, effects, hero_anchor)
	cues.sample(0.0, false, rate)
	play(hero_player, clip, rate)


func clear_player_action() -> void:
	cues.cancel()
	action = ""
	queued_attack = false
	combo_time = 0.0
	if swing_zone:
		swing_zone.hide()


func attack_color() -> Color:
	return Color("#ffd267") if critical_swing else Color("#83ecff")


func hero_anchor(_kind: String) -> Transform3D:
	return hero.global_transform


func strike() -> void:
	if lesson == Lesson.HIT_DUMMY and within_swing(DUMMY):
		impact(DUMMY)
		if is_instance_valid(dummy):
			var tw := dummy.create_tween()
			tw.tween_property(dummy, "rotation:x", -.18, .07)
			tw.tween_property(dummy, "rotation:x", 0, .22)
		set_lesson(Lesson.DODGE)
	elif lesson == Lesson.FIGHT:
		for foe in foes.duplicate():
			if not hit_targets.has(foe.body) and within_swing(foe.body.position):
				hit_foe(foe)


func filtered_foe_damage(foe: Foe, amount: int) -> int:
	return maxi(1, roundi(amount * .48)) if expanded_story and foe.guard and foe.exposed <= 0 else amount


func hit_foe(foe: Foe) -> void:
	var damage := filtered_foe_damage(foe, hero_damage((25 if action == "Special_Ability" else BASE_DAMAGE * (2 if action == "Heavy_Attack" else 1)) * (2 if critical_swing else 1)))
	if damage > 0 and hit_targets.is_empty():
		crit_charge = 0 if critical_swing else mini(100, crit_charge + 25)
	hit_targets.append(foe.body)
	# the copper guard raises its shield: quick swings bounce off, a heavy blow breaks through
	if is_instance_valid(foe.common) and action.begins_with("Attack") and foe.common.blocks(hero.position):
		damage = 0
	if damage <= 0:
		CombatFeedback.show_damage(effects, foe.body.position, Game.T("blocked"), Color("#adcae4"))
		return
	if action.begins_with("Attack"):
		mana = minf(MAX_MANA, mana + 5.0)
	foe.hp = maxi(0, foe.hp - damage)
	impact(foe.body.position)
	Juice.flash(foe.body, 1.6 if critical_swing else 1.0)
	var heavy := critical_swing or action == "Heavy_Attack" or action == "Special_Ability"
	Juice.hitstop(self, .09 if heavy else .045)
	if foe != get("foe") and Game.data.get("knockback", true):
		# ordinary monsters are shoved back and flinch; bosses stand their ground
		var push := foe.body.position - hero.position
		push.y = 0
		if push.length_squared() > .001:
			move_body(foe.body, push.normalized() * (1.1 if heavy else .55), .3)
		if foe.hp > 0 and is_instance_valid(foe.common):
			foe.common.hurt()
		elif foe.hp > 0 and foe.player and foe.player.has_animation("Hit"):
			foe.player.play("Hit", .05)
	if critical_swing or action == "Heavy_Attack" or action == "Special_Ability":
		Juice.kick(camera, .16 if critical_swing else .1)
	var caption := Game.T("combat_critical_damage", [damage]) if critical_swing else str(damage)
	CombatFeedback.show_damage(effects, foe.body.position, caption, attack_color() if critical_swing else Color.WHITE, critical_swing)
	if foe.hp == 0 and not side_enemy_defeated(foe):
		remove_foe(foe)
	else:
		update_hud()


## Auction item «Қуат мүйізі»: 20% chance that a hit lands twice as hard.
func hero_damage(base: int) -> int:
	if Game.data.items.has("horn") and randf() < .2:
		Sfx.play("crit")
		return base * 2
	return base


## Chapter boss reward (auction gold): 40, plus 5 with «Сиқырлы асық» 20% of the time. Once per chapter visit.
const BOSS_GOLD := 40
var gold_given := false


func reward_gold() -> void:
	if gold_given:
		return
	gold_given = true
	var amount := BOSS_GOLD
	if Game.data.items.has("asyk") and randf() < .2:
		amount += 5
	Game.data.gold += amount
	Game.save()
	Sfx.play("coin")
	refresh_bar()


## Gold and ally icons in the chapter HUD (scripts/chapter_hud.gd).
func refresh_bar() -> void:
	if not bar:
		return
	refresh_resources()
	bar.set_gold(Game.data.gold)
	for id: String in ["zhelayak", "koltausar", "sakkulak", "tolagay"]:
		bar.set_slot(id, ally_state(id), ally_cooldown(id))


func ally_state(id: String) -> String:
	return "ready" if Game.data.freed.has(id) else "locked"


func ally_cooldown(_id: String) -> float:
	return 0.0


func within_swing(target: Vector3) -> bool:
	var offset := target - swing_zone.position
	if absf(offset.y) > 1.55:
		return false
	offset.y = 0
	if action == "Special_Ability":
		return offset.length_squared() <= MAGIC_RADIUS * MAGIC_RADIUS
	if action == "Heavy_Attack":
		return offset.length_squared() <= HEAVY_REACH * HEAVY_REACH
	return offset.length_squared() <= SWORD_REACH * SWORD_REACH and (
		offset.is_zero_approx() or (-swing_zone.basis.z).dot(offset.normalized()) >= cos(SWORD_HALF_ANGLE))


func impact(at: Vector3) -> void:
	Vfx.spawn(effects, "hit_sparks", Transform3D(Basis.IDENTITY, at + Vector3.UP * .77))
	Sfx.play("hit")


func step_practice(delta: float) -> void:
	if practice_time < 0.0:
		if near(DODGE_MARK, 1.7):
			practice_target = hero.position
			practice_time = .66
			practice_dashed = false
			Vfx.spawn(effects, "warn_disk", Transform3D(Basis.IDENTITY, practice_target),
				{"radius": 1.27, "duration": practice_time})
		return
	practice_time -= delta
	if practice_time > 0.0:
		return
	Vfx.spawn(effects, "heavy_shock", Transform3D(Basis.IDENTITY, practice_target), {"radius": 1.27})
	practice_time = -1.0
	if practice_dashed and (evading() or not near(practice_target, 1.27)):
		set_lesson(Lesson.FIGHT)
		spawn_grunts()


func evading() -> bool:
	return action == "Dodge_Roll" and action_time >= .208 and action_time <= .792


func spawn_grunts() -> void:
	guard_spawned = false
	spawn_foe(Vector3(23, 0, 15.6), "albra")
	spawn_foe(Vector3(28.1, 0, 17.6), "vorgal")


func spawn_foe(at: Vector3, kind: String) -> void:
	var foe := Foe.new()
	foe.body = actor_at(at)
	foe.home = at
	foe.guard = kind == "konayak"
	foe.hp = 58 if expanded_story and foe.guard else BASE_DAMAGE * (4 if foe.guard else 2)
	if foe.guard:
		var visual := load_model(foe.body, GUARD_MODEL, Vector3.ZERO)
		if not visual:
			Models.box(foe.body, Vector3.UP * .58, Vector3(.8, 1.16, .68), Color("#925b67"))
		foe.player = animation_player(visual)
		foe.clips = {"idle": "Idle", "run": "Crawl", "atk": "TailSweep", "death": "Death"}
	elif expanded_story:
		var is_witch := kind == "albra"
		var skin := "mystan_kempir" if is_witch else "zheztyrnak"
		var visual := load_model(foe.body,"res://art/characters/enemies/%s_animated.glb" % skin,Vector3.ZERO)
		visual.scale *= .78
		foe.player = animation_player(visual)
		foe.clips = {"idle":"Idle","run":"Walk","atk":"StaffSlam" if is_witch else "TripleSlash","death":"Death"}
	else:
		var info := Models.build_from(Enemies.ET[kind].model, foe.body)
		# Legacy rigs face +Z. Their parent follows the chapter's -Z convention.
		var rig: Node3D = info.arm
		rig.rotation.y += PI
		foe.player = info.get("ap")
		foe.clips = info.get("anims", {"idle": "Idle", "run": "Run", "atk": "", "death": ""}).duplicate()
		foe.clips["atk"] = Enemies.ET[kind].model.get("rig", {}).get("atk", foe.clips.get("atk", ""))
	foe.recover = .55 if foes.is_empty() else 1.02
	face(foe.body, hero.position - at)
	play(foe.player, foe.clips.idle)
	foes.append(foe)
	update_hud()


func step_fight(delta: float) -> void:
	for foe in foes:
		var was_exposed := foe.exposed > 0
		foe.exposed = maxf(0, foe.exposed - delta)
		if was_exposed and foe.exposed == 0:
			update_hud()
		var offset := hero.position - foe.body.position
		if foe.attack_time >= 0.0:
			foe.attack_time += delta
			var contact := .578 if foe.guard else .64
			if not foe.resolved and foe.attack_time >= contact:
				foe.resolved = true
				resolve_enemy_strike(foe)
			if foe.attack_time > (1.23 if foe.guard else .83):
				foe.attack_time = -1.0
				foe.recover = (1.10 if expanded_story else .62) if foe.guard else .87
			continue
		foe.recover -= delta
		if offset.length() > 7.0 or foe.body.position.distance_to(foe.home) > 5.2:
			face(foe.body, foe.home - foe.body.position)
			move_body(foe.body, (foe.home - foe.body.position).limit_length(delta * 2), .32)
			play(foe.player, foe.clips.idle)
			continue
		face(foe.body, offset)
		if offset.length() < (2.0 if foe.guard else 1.34):
			if foe.recover <= 0.0:
				start_enemy_strike(foe)
		else:
			var separated := offset.normalized()
			for other in foes:
				if other != foe and foe.body.position.distance_to(other.body.position) < .82:
					separated += (foe.body.position - other.body.position).normalized() * .7
			move_body(foe.body, separated.normalized() * delta * 2.2, .32)
			play(foe.player, foe.clips.get("run", foe.clips.idle))


func start_enemy_strike(foe: Foe) -> void:
	foe.attack_time = 0.0
	foe.resolved = false
	foe.target = foe.body.position if foe.guard else foe.body.position - foe.body.basis.z * .82
	play(foe.player, foe.clips.get("atk", ""))
	var warning := "warn_tail" if foe.guard else "warn_disk"
	var transform_at := Transform3D(foe.body.basis, foe.target)
	foe.warning = Vfx.spawn(effects, warning, transform_at,
		{"radius": 2.08 if foe.guard else 1.1, "duration": .578 if foe.guard else .64})


func resolve_enemy_strike(foe: Foe) -> void:
	if foe.guard:
		Vfx.spawn(effects, "tail_sweep", foe.body.global_transform, {"radius": 2.08})
	else:
		Vfx.spawn(effects, "hit_sparks", Transform3D(Basis.IDENTITY, foe.target + Vector3.UP * .45), {"radius": .36})
	var offset := hero.position - foe.target
	var in_range := offset.length() <= (2.08 if foe.guard else 1.1)
	if foe.guard and offset.length() > .1:
		in_range = in_range and (-foe.body.basis.z).dot(offset.normalized()) >= -.052
	if expanded_story and foe.guard and (not in_range or evading()):
		foe.exposed = 3.2
		Vfx.spawn(effects, "block_spark", foe.body.global_transform, {"radius": 1.18})
		update_hud()
	if in_range and not evading() and inv <= 0:
		var damage := (9 if foe.guard else 7) if expanded_story else (28 if foe.guard else 18)
		damage = soak_armor(damage)
		hp = maxi(0, hp - damage)
		if damage > 0:
			CombatFeedback.show_damage(effects, hero.position, str(damage), Color("#ff8980"))
		inv = .48
		impact(hero.position)
		Sfx.play("hurt")
		if hp == 0:
			clear_player_action()
			play(hero_player, "Death")
		update_hud()


func remove_foe(foe: Foe) -> void:
	foes.erase(foe)
	if expanded_story and is_instance_valid(foe.body):
		drop_loot(foe.body.global_position)
	Juice.death(effects, foe.body)
	if is_instance_valid(foe.warning):
		foe.warning.hide()
		foe.warning.queue_free()
	if play(foe.player, foe.clips.get("death", "")):
		var tw := foe.body.create_tween()
		tw.tween_interval(1.15)
		tw.tween_callback(foe.body.queue_free)
	else:
		foe.body.queue_free()
	if foes.is_empty():
		if guard_spawned:
			reward_gold()
			set_lesson(Lesson.OPEN_CHEST)
		else:
			guard_spawned = true
			spawn_foe(Vector3(25, 0, 16.8), "konayak")
			play(marmot_player, "Alert")
	update_hud()


func interact() -> void:
	if finished or fetching:
		return
	if reading:
		if dialogue_line:
			show_dialogue(dialogue_line.next_id)
		else:
			finish_talk()
		return
	if hp <= 0:
		retry_fight()
		return
	match lesson:
		Lesson.TALK_TO_MARMOT:
			if near(guide_position(), 1.6):
				reading = true
				face(marmot, hero.position - guide_position())
				play(marmot_player, "Talk")
				show_dialogue("intro_" + Game.LANGS[Game.data.lang])
		Lesson.OPEN_CHEST:
			if near(CHEST, 1.65) and not chest.is_moving():
				chest.interact(hero_contact)
		Lesson.EXIT_CAVE:
			if near(EXIT, 1.6):
				exit(true)


func _restore_from_chest(_actor: Node3D) -> void:
	if finished or lesson != Lesson.OPEN_CHEST:
		return
	hp = MAX_HP
	Vfx.spawn(effects, "healing", hero.global_transform)
	Sfx.play("chest")
	set_lesson(Lesson.EXIT_CAVE)


func show_dialogue(key: String) -> void:
	if not dialogue_resource:
		hint.text = Game.T("cave_marmot_fallback")
		return
	fetching = true
	dialogue_line = await DialogueManager.get_next_dialogue_line(dialogue_resource, key)
	fetching = false
	if not dialogue_line:
		finish_talk()
	else:
		hint.text = "%s\n%s\n%s" % [dialogue_line.character, dialogue_line.text, Game.T("cave_dialogue_next")]
		if bar:
			bar.say(dialogue_line.text, dialogue_line.character)


func finish_talk() -> void:
	if bar:
		bar.quiet()
	reading = false
	dialogue_line = null
	play(marmot_player, "Idle")
	set_lesson(Lesson.RUN)


## Every regular monster leaves a heart, a shield or a coin (loot_drops.gd), in all chapters.
const LOOT = preload("res://scripts/loot_drops.gd")
var loot: Node3D


func drop_loot(at: Vector3, kind := "") -> void:
	if not is_instance_valid(loot):
		loot = LOOT.new()
		loot.name = "Loot"
		loot.chapter = self
		effects.add_child(loot)
	loot.drop(at, kind)


## Armor from drops soaks a hit first; returns what is left for health.
func soak_armor(amount: int) -> int:
	if armor <= 0 or amount <= 0:
		return amount
	var soaked := mini(armor, amount)
	armor -= soaked
	Sfx.play("armor", -9.0, 1.3)
	if soaked >= amount:
		CombatFeedback.show_damage(effects, hero.position, "-%d %s" % [soaked, Game.T("armor_short")], Color("#9fcbff"))
	return amount - soaked


## After the fall animation a death menu offers Restart (checkpoint) or Exit (main menu).
var death_menu: CanvasLayer
var dead_time := 0.0


func watch_death(delta: float) -> void:
	if hp > 0:
		dead_time = 0.0
		if is_instance_valid(death_menu):
			death_menu.queue_free()
		return
	if not expanded_story or is_instance_valid(death_menu):
		return
	dead_time += delta
	if dead_time >= 1.3:
		death_menu = preload("res://scripts/pause_menu.gd").new()
		death_menu.mode = "death"
		death_menu.chapter = self
		add_child(death_menu)


func retry_fight() -> void:
	for foe in foes:
		if is_instance_valid(foe.warning):
			foe.warning.hide()
			foe.warning.queue_free()
		foe.body.queue_free()
	foes.clear()
	hero.position = CHECKPOINT
	face(hero, Vector3.FORWARD)
	clear_player_action()
	crit_charge = 0
	hp = MAX_HP
	reset_combat_resources()
	inv = 1.2
	spawn_grunts()
	set_lesson(Lesson.FIGHT)
	update_camera(1.0)


func exit(completed: bool) -> void:
	finished = true
	cues.cancel()
	closed.emit(completed)


func set_lesson(next: Lesson) -> void:
	lesson = next
	update_hud()
	refresh_route()


func goal() -> Vector3:
	return [guide_position(), RUN_MARK, DUMMY, DODGE_MARK, DODGE_MARK, CHEST, EXIT][lesson]


func refresh_route() -> void:
	last_tile = tile(hero.position)
	var target := goal()
	marker.visible = lesson != Lesson.FIGHT
	marker.position = target + Vector3.UP * .08
	var route := path.get_id_path(last_tile, tile(target))
	for i in crumbs.size():
		var waypoint := i * 2 + 1
		crumbs[i].visible = marker.visible and waypoint < route.size() - 1
		if crumbs[i].visible:
			crumbs[i].position = center(route[waypoint]) + Vector3.UP * .11


func build_navigation() -> void:
	var layout := GRID.slice(0, GRID.size() - 1) + LANDING_GRID if expanded_story else GRID
	path.region = Rect2i(0, 0, String(layout[0]).length(), layout.size())
	path.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	path.update()
	for z in layout.size():
		for x in String(layout[z]).length():
			path.set_point_solid(Vector2i(x, z), layout[z][x] != "1")


func move_body(body: Node3D, offset: Vector3, radius: float) -> bool:
	var before := body.position
	var increments := maxi(1, ceili(Vector2(offset.x, offset.z).length() / .12))
	var stride := offset / increments
	# Something already overlaps us (a prop that just closed, a push): let the body slide back out.
	var stuck := not walkable(body.position, radius)
	for _i in increments:
		for step in [Vector3(stride.x, 0, 0), Vector3(0, 0, stride.z)]:
			var at: Vector3 = body.position + step
			at.y = ground_height(at)
			if walkable(at, radius) or (stuck and walkable(at, radius * .3)):
				body.position = at
	return body.position.distance_squared_to(before) > .000001


func walkable(at: Vector3, radius: float) -> bool:
	for x in [-radius, radius]:
		for z in [-radius, radius]:
			var cell := tile(at + Vector3(x, 0, z))
			if not path.region.has_point(cell) or path.is_point_solid(cell):
				return false
	return not blocked_by_prop(at, radius)


func near(point: Vector3, radius: float) -> bool:
	return hero.position.distance_squared_to(point) < radius * radius


func update_camera(weight: float) -> void:
	camera.position = camera.position.lerp(hero.position + Vector3(0, 8.2, 7.7), weight)
	camera.look_at(hero.position + Vector3(0, .58, -.55))
	$Lantern.position = hero.position + Vector3.UP * 2.75


func spawn_hero(at: Vector3) -> void:
	sword_zone = CombatFeedback.new(SWORD_REACH, SWORD_HALF_ANGLE)
	heavy_zone = CombatFeedback.new(HEAVY_REACH, PI)
	magic_zone = CombatFeedback.new(MAGIC_RADIUS, PI)
	add_child(magic_zone)
	add_child(sword_zone)
	add_child(heavy_zone)
	hero = actor_at(at)
	hero_contact = CharacterBody3D.new()
	hero_contact.name = "InteractionBody"
	hero_contact.collision_layer = 2
	hero_contact.collision_mask = 0
	var contact_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.6
	contact_shape.shape = capsule
	contact_shape.position.y = .8
	hero_contact.add_child(contact_shape)
	hero.add_child(hero_contact)
	# The GLB faces +Z, while the controller and VFX use the actor's -Z.
	var visual_pivot := Node3D.new()
	visual_pivot.rotation.y = PI
	hero.add_child(visual_pivot)
	var visual := load_model(visual_pivot, HERO_MODEL, Vector3.ZERO)
	if not visual:
		Models.box(hero, Vector3.UP * .8, Vector3(.55, 1.6, .42), Color("#b98857"))
	hero_player = animation_player(visual)
	if visual:
		hero_blade = visual.find_child("Attack_Sword", true, false) as Node3D


## The drawn blade only shows in a fight; walking around, Er Tostik carries it in the scabbard.
var hero_blade: Node3D
var blade_time := 0.0


func update_blade(delta: float) -> void:
	if not is_instance_valid(hero_blade):
		return
	if not action.is_empty() or hp <= 0:
		blade_time = 2.4
	else:
		for other in foes:
			if is_instance_valid(other.body) and other.body.visible and other.hp > 0 and other.body.position.distance_to(hero.position) < 6.0:
				blade_time = 2.4
				break
	blade_time = maxf(0.0, blade_time - delta)
	var drawn := blade_time > 0.0
	if hero_blade.visible != drawn:
		hero_blade.visible = drawn


func place_prop(scene: PackedScene, at: Vector3, size := 1.0) -> Props:
	var prop := scene.instantiate() as Props
	prop.position = at
	prop.scale = Vector3.ONE * size
	geometry.add_child(prop)
	for child in prop.get_children():
		if child is PhysicsBody3D:
			for node in child.get_children():
				if node is CollisionShape3D and node.shape is BoxShape3D:
					prop_shapes.append(node)
	return prop


func blocked_by_prop(at: Vector3, radius: float) -> bool:
	# Story movement uses a grid. Test its footprint against the current prop poses.
	for collider in prop_shapes:
		var half: Vector3 = collider.shape.size * .5
		var transform := collider.global_transform
		var scale_factor := transform.basis.x.length()
		var inverse := transform.affine_inverse()
		for height in [.34, 1.12]:
			var sample: Vector3 = inverse * (at + Vector3.UP * height)
			if absf(sample.y) > half.y:
				continue
			var nearest := Vector2(clampf(sample.x, -half.x, half.x), clampf(sample.z, -half.z, half.z))
			if nearest.distance_squared_to(Vector2(sample.x, sample.z)) < pow(radius / scale_factor, 2):
				return true
	return false


func actor_at(at: Vector3) -> Node3D:
	var actor := Node3D.new()
	actors.add_child(actor)
	actor.position = at
	return actor


func object_at(at: Vector3, asset: String) -> Node3D:
	var node := load_model(geometry, asset, at)
	if node:
		return node
	return Models.box(geometry, at + Vector3.UP * .33, Vector3(.7, .66, .55), Color("#9e7549"))


static func tile(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.z / TILE))


static func center(cell: Vector2i) -> Vector3:
	return Vector3((cell.x + .5) * TILE, 0, (cell.y + .5) * TILE)


static func load_model(parent: Node3D, asset: String, at: Vector3) -> Node3D:
	if not ResourceLoader.exists(asset, "PackedScene"):
		return null
	var packed := load(asset) as PackedScene
	var model := packed.instantiate() as Node3D
	parent.add_child(model)
	model.position = at
	return model


static func animation_player(model: Node3D) -> AnimationPlayer:
	if not model:
		return null
	var players := model.find_children("*", "AnimationPlayer", true, false)
	return players[0] as AnimationPlayer if not players.is_empty() else null


static func play(player: AnimationPlayer, clip: String, speed := 1.0) -> bool:
	if not player or not player.has_animation(clip):
		return false
	if player.current_animation != clip:
		player.play(clip, .09, speed)
	return true


## smooth turn for the hero (enemies still snap with face())
static func turn_toward(body: Node3D, direction: Vector3, delta: float) -> void:
	if direction.length_squared() > .0001:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-direction.x, -direction.z), minf(1.0, delta * TURN_RATE))


static func face(body: Node3D, direction: Vector3) -> void:
	if direction.length_squared() > .0001:
		body.rotation.y = atan2(-direction.x, -direction.z)


static func flat_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat


func build_ui() -> void:
	build_chapter_hud("cave_title")


func build_chapter_hud(title_id: String) -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(20, 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#171f26e8")
	style.border_color = Color("#777469")
	style.set_border_width_all(1)
	style.set_corner_radius_all(11)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 9
	style.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", style)
	canvas.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	card.add_child(col)
	var chapter := Label.new()
	chapter.text = Game.T(title_id)
	chapter.add_theme_font_size_override("font_size", 19)
	chapter.add_theme_color_override("font_color", Color("#f3ca79"))
	col.add_child(chapter)
	hint = Label.new()
	hint.custom_minimum_size.x = 365
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 15)
	col.add_child(hint)
	var stats := PanelContainer.new()
	stats.name = "CombatStatus"
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(stats)
	stats.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stats.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stats.offset_left = 20
	stats.offset_bottom = -18
	stats.add_theme_stylebox_override("panel", style)
	var meters := VBoxContainer.new()
	meters.custom_minimum_size.x = 358
	meters.add_theme_constant_override("separation", 4)
	stats.add_child(meters)
	hp_text = Label.new()
	hp_text.add_theme_font_size_override("font_size", 14)
	hp_text.add_theme_color_override("font_color", Color("#cdd8e4"))
	meters.add_child(hp_text)
	hp_bar = ProgressBar.new()
	hp_bar.max_value = MAX_HP
	hp_bar.show_percentage = false
	hp_bar.custom_minimum_size.y = 8
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#3b4757")
	track.set_corner_radius_all(3)
	hp_bar.add_theme_stylebox_override("background", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("#db6d67")
	hp_bar.add_theme_stylebox_override("fill", fill)
	meters.add_child(hp_bar)
	mana_text = Label.new()
	mana_text.add_theme_color_override("font_color", Color("#9fdbed"))
	mana_text.add_theme_font_size_override("font_size", 13)
	meters.add_child(mana_text)
	mana_bar = make_meter(meters, MAX_MANA, Color("#4ab5ce"))
	action_status = Label.new()
	action_status.add_theme_font_size_override("font_size", 13)
	meters.add_child(action_status)
	bar = preload("res://scripts/chapter_hud.gd").new()
	bar.build(canvas, hint, stats)
	# clear key-cap action bar instead of the old text line
	var actions := preload("res://scripts/action_bar.gd").new()
	actions.host = self
	actions.dialogue = bar.box
	canvas.add_child(actions)
	action_status.hide()
	if has_method("summon_ally"):
		bar.ally_requested.connect(Callable(self,"summon_ally"))
	refresh_bar()
	add_crit_hud(meters)


func make_meter(parent: Control, capacity: float, color: Color) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.max_value = capacity
	meter.show_percentage = false
	meter.custom_minimum_size.y = 7
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#34454b")
	track.set_corner_radius_all(3)
	meter.add_theme_stylebox_override("background", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = color
	meter.add_theme_stylebox_override("fill", fill)
	parent.add_child(meter)
	return meter


func refresh_resources() -> void:
	if not is_instance_valid(mana_bar):
		return
	mana_bar.value = mana
	mana_text.text = Game.T("mana_stat", [roundi(mana), roundi(MAX_MANA)])
	action_status.text = "%s   ·   %s   ·   %s" % [
		Game.T("hud_roll", [_cooldown(roll_cd, 0.0)]),
		Game.T("hud_heavy", [_cooldown(heavy_cd, HEAVY_COST)]),
		Game.T("hud_magic", [_cooldown(magic_cd, MAGIC_COST)]),
	]


func _cooldown(seconds: float, price: float) -> String:
	if seconds > 0:
		return "%.1f" % (ceilf(seconds * 10.0) * .1)
	if mana < price:
		return Game.T("hud_low_mana")
	return Game.T("hud_ready")


func add_crit_hud(parent: Control) -> void:
	crit_text = Label.new()
	crit_text.add_theme_font_size_override("font_size", 14)
	crit_text.add_theme_color_override("font_color", Color("#ffd267"))
	parent.add_child(crit_text)
	crit_bar = ProgressBar.new()
	crit_bar.max_value = 100
	crit_bar.show_percentage = false
	crit_bar.custom_minimum_size.y = 7
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#3b4757")
	track.set_corner_radius_all(3)
	crit_bar.add_theme_stylebox_override("background", track)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("#ffd267")
	crit_bar.add_theme_stylebox_override("fill", fill)
	parent.add_child(crit_bar)
	update_crit_hud()


func update_crit_hud() -> void:
	crit_bar.value = crit_charge
	crit_text.text = Game.T("combat_crit_ready") if crit_charge == 100 else Game.T("combat_crit_meter", [str(crit_charge) + "%"])


func update_hud() -> void:
	var keys := ["cave_talk", "cave_run", "cave_dummy", "cave_dodge", "cave_fight", "cave_chest", "cave_exit"]
	if hp == 0:
		hint.text = Game.T("cave_retry")
	elif lesson == Lesson.FIGHT:
		hint.text = Game.T("cave_guard_story" if expanded_story else "cave_guard") if guard_spawned else Game.T("cave_fight", [foes.size()])
		if expanded_story and guard_spawned and not foes.is_empty() and foes[0].exposed > 0:
			hint.text = Game.T("boss_open", [foes[0].exposed])
	else:
		hint.text = Game.T(keys[lesson])
	hp_text.text = hp_line()
	hp_bar.value = hp
	update_crit_hud()
