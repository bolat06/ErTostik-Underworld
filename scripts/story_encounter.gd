extends "res://scripts/combat_arena.gd"
## Chapter two uses the real Konayak encounter from the combat arena.

const COMMON := "res://art/environment/ertostik/common/00_common/"
const ROUTE = preload("res://scripts/story_route.gd")
const ARENAS = preload("res://scripts/chapter_arenas.gd")
const DUNGEON_SPACE = preload("res://scripts/dungeon_space.gd")
const STONE_DOORS = preload("res://art/environment/ertostik/interactives/stone_doors.tscn")
const ENTRY := Vector3(0, 0, 8.35)
const GATE := Vector3(0, 0, -4.0)
const EXIT_MARK := Vector3(0, 0, -8.4)
const MODULES := "res://art/environment/ertostik/corridors/"
const PILLARS := [Vector2(-2.5, -2.5), Vector2(-2.5, 2.5), Vector2(2.5, -2.5), Vector2(2.5, 2.5)]

var gate: Props
var approach: RefCounted
var exit_marker: MeshInstance3D
var encounter_started := false
var gate_open := false


func _ready() -> void:
	setup_combat()
	build_ui()
	enemy_id = "konayak"
	for clip: String in Vfx.data().animations[enemy_id]:
		attack_choices.append(clip)
	retry_fight()
	update_camera(1.0)


func starting_position() -> Vector3:
	if approach and not approach.reached_checkpoint:
		return expedition.starting_position(ROUTE.ENTRY) if is_instance_valid(expedition) else ROUTE.ENTRY
	return ENTRY


func retry_fight() -> void:
	encounter_started = false
	gate_open = false
	gate.reset_state(false)
	exit_marker.hide()
	super.retry_fight()
	if approach:
		approach.reset_guard()
		foe.body.hide()
	if is_instance_valid(expedition):
		expedition.recovered()
	update_camera(1.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_instance_valid(expedition):
		expedition.tick(delta)
		if expedition.active():
			if approach and is_instance_valid(approach.chart):
				approach.chart.hide()
			return
	if approach:
		approach.tick(delta)


func step_fight(delta: float) -> void:
	if approach and not approach.boss_ready:
		return
	if not encounter_started:
		if hero.position.z >= 2.8:
			return
		encounter_started = true
		if approach and is_instance_valid(foe.body):
			foe.body.show()
		update_hud()
	super.step_fight(delta)


func remove_foe(opponent: Foe) -> void:
	reward_gold()
	open_gate()
	super.remove_foe(opponent)
	Vfx.spawn(effects, "npc_rescue", Transform3D(Basis.IDENTITY, GATE), {"radius": .8})
	Sfx.play("portal")


func strike() -> void:
	super.strike()
	if approach:
		approach.hit_hatchery()

func open_gate() -> void:
	gate.request_state(true, hero_contact)


func _unhandled_input(event: InputEvent) -> void:
	if approach and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B:
		if approach.buy_dressing():
			get_viewport().set_input_as_handled()
			return
	super._unhandled_input(event)

func interact() -> void:
	if boss_rules and boss_rules.interact(hero_contact):
		return
	if hp > 0 and approach and approach.interact(hero_contact):
		return
	if hp <= 0:
		retry_fight()
	elif gate_open and near(EXIT_MARK, 1.45):
		exit(true)


func build_floor() -> void:
	var backdrop := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(72, 72)
	backdrop.mesh = plane
	backdrop.material_override = flat_material(Color("#151e27"))
	backdrop.position.y = -2.15 if expanded_story else -.39
	geometry.add_child(backdrop)
	if has_approach():
		ARENAS.build(self, approach_style())
	else:
		place_module("08_special_rooms/combat_room.glb", Vector3.ZERO, Vector3(8, .3, 8))
		for z in [-7.0, 7.0]:
			place_module("01_caves/serpent_corridor.glb", Vector3(0, 0, z), Vector3(4, .3, 6))
		for x in [-3.94, 3.94]:
			Models.box(geometry, Vector3(x, .49, 0), Vector3(.28, 1.06, 1.86), Color("#465159"))
	gate = place_prop(STONE_DOORS, GATE, .79)
	gate.state_changed.connect(func(active: bool):
		gate_open = active
		exit_marker.visible = active
		update_hud())
	if has_approach():
		approach = ROUTE.new(self, approach_style())
		start_expedition(approach_style())
	var ring := TorusMesh.new()
	ring.inner_radius = .41
	ring.outer_radius = .49
	ring.rings = 24
	exit_marker = MeshInstance3D.new()
	exit_marker.mesh = ring
	exit_marker.material_override = flat_material(Color("#9eefd2"))
	exit_marker.position = EXIT_MARK + Vector3.UP * .075
	geometry.add_child(exit_marker)
	# the flat ring becomes a real portal
	var portal_fx := preload("res://scripts/exit_portal.gd").new()
	portal_fx.chapter = self
	exit_marker.add_child(portal_fx)
	exit_marker.mesh = null
	for point: Vector3 in [Vector3(-1, 1.8, 7), Vector3(-2.75, 2.1, 1.9),
			Vector3(2.75, 2.1, -1.5), Vector3(1.0, 1.9, -7)]:
		var torch := OmniLight3D.new()
		torch.position = point
		torch.light_color = Color("#e7a67a") if point.x < 0 else Color("#8dddce")
		torch.light_energy = 1.65
		torch.omni_range = 5.3
		geometry.add_child(torch)
	camera.size = 13.3 if approach else 9.7
	var environment := camera.environment.duplicate() as Environment
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#131d23")
	environment.ambient_light_color = Color("#92afb7")
	if approach:
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_energy = .37 if approach else .55
	camera.environment = environment


func place_module(file: String, point: Vector3, floor_size: Vector3) -> void:
	if not load_model(geometry, MODULES + file, point):
		Models.box(geometry, point - Vector3.UP * .16, floor_size, Color("#455552"))


func has_approach() -> bool:
	return expanded_story


func approach_style() -> String:
	return "prison"


func speed_bonus() -> float:
	return super.speed_bonus() * (approach.speed_factor(hero.position) if approach and hero else 1.0)


func wayfinding_goal() -> Dictionary:
	if approach and not approach.boss_ready:
		return approach.next_goal()
	if gate_open or get("victory") == true:
		return {"id": "exit", "at": EXIT_MARK, "label": Game.T("way_portal"), "key": "E"}
	return {}


func ground_height(at: Vector3) -> float:
	return ROUTE.height(at.z) if approach else 0.0


func side_enemy_defeated(target: Foe) -> bool:
	var at: Vector3 = target.body.global_position if is_instance_valid(target.body) else hero.position
	var handled := false
	if is_instance_valid(expedition) and expedition.defeat(target):
		handled = true
	elif approach:
		handled = approach.defeat_guard(target)
	if handled and expanded_story:
		drop_loot(at)
	return handled



func walkable(at: Vector3, radius: float) -> bool:
	var upper := expedition_floor(at, radius)
	if upper >= 0:
		return upper == 1
	if approach and at.z > 8.9:
		return approach.walkable(at, radius)
	# The gate is thinner than the hero. A corner-only check can miss it at the centre.
	if not gate_open and absf(at.z - GATE.z) <= radius + .18 and absf(at.x) <= .89 + radius:
		return false
	if approach:
		if not approach.boss_ready and at.z < 8.9 and at.z > 7.6:
			return false
		return ARENAS.contains(at, radius, approach_style(), false) and not blocked_by_prop(at, radius)
	# The modules meet at their two-metre-wide ports. Check the actor's bounds at each corner.
	for dx in [-radius, radius]:
		for dz in [-radius, radius]:
			var x: float = at.x + dx
			var z: float = at.z + dz
			if absf(z) <= 3.73:
				if absf(x) >= 3.72:
					return false
				for pillar: Vector2 in PILLARS:
					if Vector2(x, z).distance_squared_to(pillar) < .28:
						return false
			elif absf(z) <= 4.23:
				if absf(x) >= .89:
					return false
			elif absf(x) >= 1.22 or absf(z) >= 9.65:
				return false
	return not blocked_by_prop(at, radius)


func update_camera(weight: float) -> void:
	if approach:
		camera.size = lerpf(camera.size, 15.0 if hero.position.z >= 16 else 15.2, weight)
	var offset := Vector3(0, 9.2, 10.4) if approach else Vector3(0, 8.4, 7.2)
	camera.position = camera.position.lerp(hero.position + offset, weight)
	camera.look_at(hero.position + Vector3(0, .58, -.75))
	$Lantern.position = hero.position + Vector3.UP * 2.8


func build_ui() -> void:
	build_chapter_hud("dark_cave_title")


func update_hud() -> void:
	if hp <= 0:
		hint.text = Game.T("dark_cave_retry")
	elif gate_open:
		hint.text = Game.T("dark_cave_exit")
	elif encounter_started:
		hint.text = Game.T("dark_cave_combat", [foe.hp, OPPONENT_HP])
	else:
		hint.text = Game.T("dark_cave_entry")
	hp_text.text = hp_line()
	hp_bar.value = hp
