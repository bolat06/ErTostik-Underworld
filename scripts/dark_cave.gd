extends "res://scripts/combat_arena.gd"
## Chapter two uses the real Konayak encounter from the combat arena.

const ENTRY := Vector3(0, 0, 8.35)
const GATE := Vector3(0, 0, -4.0)
const EXIT_MARK := Vector3(0, 0, -8.4)
const ROUTE = preload("res://scripts/cave_route.gd")
const ARENAS = preload("res://scripts/chapter_arenas.gd")
const DUNGEON_SPACE = preload("res://scripts/dungeon_space.gd")
const MODULES := "res://art/environment/ertostik/corridors/"
const CAGE_POS := Vector3(-2.4, 0, .65)
const LEVER_POS := Vector3(2.45, 0, -1.05)
const GRILLE_POS := Vector3(0, 0, -6.1)
const SPIKES_POS := Vector3(2.2, 0, 1.15)
const STONE_DOORS = preload("res://art/environment/ertostik/interactives/stone_doors.tscn")
const CAGE = preload("res://art/environment/ertostik/interactives/prisoner_cage.tscn")
const LEVER = preload("res://art/environment/ertostik/interactives/lever.tscn")
const PORTCULLIS = preload("res://art/environment/ertostik/interactives/portcullis.tscn")
const SPIKE_TRAP = preload("res://art/environment/ertostik/interactives/spike_trap.tscn")
const PORTAL = preload("res://art/environment/ertostik/interactives/shanyrak_portal.tscn")
const PILLARS := [Vector2(-2.5, -2.5), Vector2(-2.5, 2.5), Vector2(2.5, -2.5), Vector2(2.5, 2.5)]

var gate: Props
var cage: Props
var lever: Props
var grille: Props
var spikes: Props
var portal: Props
var captive: Node3D
var encounter_started := false
var gate_open := false
var rescued := false
var approach: RefCounted
var trap_timer: Timer
var trap_phase := 0


func captive_site() -> Vector3:
	return Vector3(-6.1, 0, 1.65) if expanded_story else CAGE_POS


func winch_site() -> Vector3:
	return Vector3(6.25, 0, 3.3) if expanded_story else LEVER_POS


func hazard_site() -> Vector3:
	return Vector3(4.6, 0, 2.65) if expanded_story else SPIKES_POS


func portal_site() -> Vector3:
	return Vector3(0, 0, -12.45) if expanded_story else EXIT_MARK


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
	rescued = false
	for prop: Props in [gate, cage, lever, grille, spikes, portal]:
		prop.reset_state(false)
	captive.show()
	super.retry_fight()
	if approach:
		approach.reset_guard()
		foe.body.hide()
	if is_instance_valid(expedition):
		expedition.recovered()
	trap_phase = 0
	trap_timer.start(1.2)
	update_camera(1.0)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if is_instance_valid(expedition):
		expedition.tick(delta)
		if expedition.active():
			if approach and is_instance_valid(approach.map):
				approach.map.hide()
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
	super.remove_foe(opponent)
	reward_gold()
	gate.request_state(true, hero_contact)
	update_hud()


func interact() -> void:
	if boss_rules and boss_rules.interact(hero_contact):
		return
	if finished:
		return
	if hp > 0 and approach and approach.interact(hero_contact):
		return
	if hp <= 0:
		retry_fight()
	elif gate_open and not rescued and near(captive_site(), 1.93) and not cage.is_moving():
		cage.interact(hero_contact)
	elif rescued and near(winch_site(), 1.45) and not lever.is_moving():
		lever.interact(hero_contact)
	elif portal.is_active() and near(portal_site(), 1.45):
		portal.interact(hero_contact)


func build_floor() -> void:
	var backdrop := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(72, 72)
	backdrop.mesh = plane
	backdrop.material_override = flat_material(Color("#151e27"))
	backdrop.position.y = -2.15 if expanded_story else -.39
	geometry.add_child(backdrop)
	if expanded_story:
		ARENAS.build(self, "cave")
		DUNGEON_SPACE.exit_grotto(self)
	else:
		place_module("08_special_rooms/combat_room.glb", Vector3.ZERO, Vector3(8, .3, 8))
		for z in [-7.0, 7.0]:
			place_module("01_caves/serpent_corridor.glb", Vector3(0, 0, z), Vector3(4, .3, 6))
		for x in [-3.94, 3.94]:
			Models.box(geometry, Vector3(x, .49, 0), Vector3(.28, 1.06, 1.86), Color("#465159"))
	if expanded_story:
		approach = ROUTE.new(self, "cave")
		start_expedition("cave")
	gate = place_prop(STONE_DOORS, GATE, .79)
	cage = place_prop(CAGE, captive_site(), .82)
	lever = place_prop(LEVER, winch_site(), .85)
	grille = place_prop(PORTCULLIS, GRILLE_POS, .83)
	spikes = place_prop(SPIKE_TRAP, hazard_site(), .78)
	portal = place_prop(PORTAL, portal_site(), .78)
	# keep the prop for its logic and colliders, show the stone-arch portal of chapters 3-7 instead
	for part in ["Frame/Model", "Aperture", "Glow"]:
		var node := portal.get_node_or_null(part)
		if node is Node3D:
			for child in node.get_children():
				if child is Node3D:
					child.visible = false
			if node is VisualInstance3D or part == "Frame/Model":
				node.visible = false
	var arch := preload("res://scripts/exit_portal.gd").new()
	arch.chapter = self
	arch.open_check = func(): return portal.is_active()
	arch.position = portal_site()
	geometry.add_child(arch)
	captive = Node3D.new()
	captive.position = Vector3(0, .24, -.19)
	cage.add_child(captive)
	Models.box(captive, Vector3.UP * .70, Vector3(.59, .65, .35), Color("#4a7265"))
	Models.box(captive, Vector3.UP * .57, Vector3(.62, .12, .37), Color("#af783b"))
	Models.ball(captive, Vector3.UP * 1.19, Vector3(.39, .44, .36), Color("#be8a60"))
	Models.ball(captive, Vector3.UP * 1.33, Vector3(.43, .21, .39), Color("#695039"))
	for side in [-1.0, 1.0]:
		Models.box(captive, Vector3(side * .38, .75, .02), Vector3(.15, .46, .18), Color("#4a7265"))
		Models.box(captive, Vector3(side * .16, .23, .055), Vector3(.22, .45, .28), Color("#312b29"))
	gate.state_changed.connect(_set_gate_open)
	cage.activated.connect(_release_captive)
	lever.state_changed.connect(_move_grille)
	grille.state_changed.connect(_set_portal)
	portal.state_changed.connect(func(_active: bool): update_hud())
	portal.portal_requested.connect(func(_actor: Node3D): exit(true))
	spikes.hazard_contact.connect(_on_spikes)
	trap_timer = Timer.new()
	trap_timer.one_shot = true
	trap_timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	add_child(trap_timer)
	trap_timer.timeout.connect(_advance_trap)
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


func _set_gate_open(active: bool) -> void:
	gate_open = active
	update_hud()


func _release_captive(_actor: Node3D) -> void:
	rescued = true
	captive.hide()
	Vfx.spawn(effects, "npc_rescue", cage.global_transform, {"radius": .8})
	Sfx.play("portal")
	update_hud()


func _move_grille(active: bool) -> void:
	if not grille.request_state(active) and grille.is_active() != active:
		lever.request_state(grille.is_active())


func _set_portal(active: bool) -> void:
	portal.request_state(active)
	update_hud()


func _advance_trap() -> void:
	if finished or hp <= 0:
		return
	match trap_phase:
		0:
			Vfx.spawn(effects, "warn_disk", spikes.global_transform, {"radius": 1.15 if boss_rules else .95, "duration": .75 if boss_rules else .58})
			trap_timer.start(.75 if boss_rules else .58)
		1:
			spikes.request_state(true)
			trap_timer.start(1.65 if boss_rules else .95)
		2:
			spikes.request_state(false)
			trap_timer.start(1.55 if boss_rules else 2.6)
	trap_phase = (trap_phase + 1) % 3


func _on_spikes(body: Node3D) -> void:
	if body == hero_contact and hp > 0 and not finished and inv <= 0.0 and not evading():
		take_arena_damage(8 if boss_rules else 12)


func place_module(file: String, point: Vector3, floor_size: Vector3) -> void:
	if not load_model(geometry, MODULES + file, point):
		Models.box(geometry, point - Vector3.UP * .16, floor_size, Color("#455552"))


func wayfinding_goal() -> Dictionary:
	if approach and not approach.boss_ready:
		return approach.next_goal()
	if portal.is_active():
		return {"id": "portal", "at": portal_site(), "label": Game.T("way_portal"), "key": "E"}
	if rescued:
		return {"id": "lever", "at": winch_site(), "label": Game.T("way_lever"), "key": "E"}
	if gate_open:
		return {"id": "cage", "at": captive_site(), "label": Game.T("way_cage"), "key": "E"}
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
		return ARENAS.contains(at, radius, "cave", true) and not blocked_by_prop(at, radius)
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
	elif portal.is_active():
		hint.text = Game.T("dark_cave_exit")
	elif rescued:
		hint.text = Game.T("dark_cave_lever")
	elif gate_open:
		hint.text = Game.T("dark_cave_cage")
	elif encounter_started and foe.hp <= 0:
		hint.text = Game.T("dark_cave_opening")
	elif encounter_started:
		var text := Game.T("dark_cave_combat", [foe.hp, OPPONENT_HP])
		hint.text = text.get_slice("\n", 1) if boss_rules else text
	else:
		hint.text = Game.T("dark_cave_entry")
	hp_text.text = hp_line()
	hp_bar.value = hp
	update_crit_hud()
