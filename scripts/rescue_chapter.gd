extends "res://scripts/story_encounter.gd"
## Shared «free a batyr» chapter: one guardian fight in the Chapter 2 rooms,
## a cage at the north end, rescue on F, the freed hero saved in Game.data.freed.
## A chapter overrides ally(), enemy(), text_key() and decorate().

const CAGE := Vector3(0, 0, -8.55)
const RESCUE_MARK := Vector3(0, 0, -6.7)
const NPC_DIR := "res://art/characters/npc/"
const SKIP_CLIPS := ["Charge_Loop", "Charge_End"]

const CAGE_SCENE = preload("res://art/environment/ertostik/interactives/prisoner_cage.tscn")
var cage_prop: Props
var rescue_walk: Tween
var ally_body: Node3D
var ally_player: AnimationPlayer
var rescued := false


func ally() -> String:
	return "zhelayak"


func enemy() -> String:
	return "kok_buka"


func text_key() -> String:
	return "zhelayak"


## Chapter-specific props, lights and environment.
func decorate() -> void:
	pass


func _ready() -> void:
	setup_combat()
	build_ui()
	enemy_id = enemy()
	for clip: String in Vfx.data().animations[enemy_id]:
		if not clip in SKIP_CLIPS:
			attack_choices.append(clip)
	rescued = Game.data.freed.has(ally())
	retry_fight()
	update_camera(1.0)


func retry_fight() -> void:
	super.retry_fight()
	show_cage()


func remove_foe(opponent: Foe) -> void:
	super.remove_foe(opponent)
	exit_marker.position = RESCUE_MARK + Vector3.UP * .075


func wayfinding_goal() -> Dictionary:
	if gate_open and (not approach or approach.boss_ready):
		if rescued:
			return {"id": "exit", "at": RESCUE_MARK, "label": Game.T("way_portal"), "key": "E"}
		return {"id": "cage", "at": RESCUE_MARK, "label": Game.T("way_cage"), "key": "E"}
	return super.wayfinding_goal()


func interact() -> void:
	if boss_rules and boss_rules.interact(hero_contact):
		return
	if hp > 0 and approach and approach.interact(hero_contact):
		return
	if hp <= 0:
		retry_fight()
	elif gate_open and near(RESCUE_MARK, 1.45):
		if rescued:
			exit(true)
		else:
			cage_prop.request_state(true, hero_contact)


func rescue() -> void:
	rescued = true
	if not Game.data.freed.has(ally()):
		Game.data.freed.append(ally())
		Game.save()
	face(hero, CAGE - hero.position)
	begin_action("Rescue", 1.0)
	if ally_player:
		play(ally_player, "Freed")
		ally_player.queue("Idle")
	# The freed batyr steps out of the open cage and stands beside Er Tostik.
	rescue_walk = ally_body.create_tween()
	rescue_walk.tween_interval(1.2)
	rescue_walk.tween_property(ally_body, "position", CAGE + Vector3(-.62, 0, 1.25), .6).set_trans(Tween.TRANS_SINE)
	rescue_walk.tween_callback(func(): face(ally_body, hero.position - ally_body.position))
	Vfx.spawn(effects, "npc_rescue", Transform3D(Basis.IDENTITY, CAGE), {"radius": 1.1})
	Sfx.play("reveal")
	update_hud()


func show_cage() -> void:
	if rescue_walk:
		rescue_walk.kill()
	cage_prop.reset_state(rescued)
	ally_body.position = CAGE + (Vector3(-.62, 0, 1.25) if rescued else Vector3.UP * .18)
	play(ally_player, "Idle" if rescued else "Trapped")


func build_floor() -> void:
	super.build_floor()
	exit_marker.position = RESCUE_MARK + Vector3.UP * .075
	cage_prop = place_prop(CAGE_SCENE, CAGE, .8)
	cage_prop.activated.connect(func(_actor: Node3D): rescue())
	ally_body = actor_at(CAGE)
	face(ally_body, Vector3.BACK)
	var model := load_model(ally_body, NPC_DIR + ally() + "_animated.glb", Vector3.ZERO)
	if not model:
		Models.box(ally_body, Vector3.UP * .9, Vector3(.45, 1.8, .4), Color("#6fb5c9"))
	ally_player = animation_player(model)
	var glow := OmniLight3D.new()
	glow.position = CAGE + Vector3(0, 1.6, .6)
	glow.light_color = Color("#9fd8ff")
	glow.light_energy = 1.0
	glow.omni_range = 3.4
	geometry.add_child(glow)
	decorate()


## Copy of the camera environment that a chapter may recolour.
func tint(background: Color, ambient: Color, energy: float) -> void:
	var environment := camera.environment.duplicate() as Environment
	environment.background_color = background
	environment.ambient_light_color = ambient
	environment.ambient_light_energy = energy
	camera.environment = environment


func walkable(at: Vector3, radius: float) -> bool:
	# The cage fills the far end of the north corridor.
	if at.z - radius < CAGE.z + 1.2:
		return false
	return super.walkable(at, radius)


func build_ui() -> void:
	build_chapter_hud(text_key() + "_title")


func update_hud() -> void:
	var key := text_key()
	if hp <= 0:
		hint.text = Game.T("dark_cave_retry")
	elif rescued and gate_open:
		hint.text = Game.T(key + "_freed")
	elif gate_open:
		hint.text = Game.T(key + "_cage")
	elif encounter_started:
		var text := Game.T(key + "_combat", [foe.hp, OPPONENT_HP])
		hint.text = text.get_slice("\n", 1) if boss_rules else text
	else:
		hint.text = Game.T(key + "_entry")
	hp_text.text = Game.T("cave_hp", [hp, MAX_HP])
	hp_bar.value = hp
