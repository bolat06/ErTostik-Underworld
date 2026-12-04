extends "res://scripts/story_encounter.gd"
## Финал кампании. Маяки и рикошеты разрушают огненный щит.

const STEPPE := "res://art/environment/ertostik/common/07_steppe_arena/"
const NPC_DIR := "res://art/characters/npc/"
const BOSS_HP := 150
const PHASE_HP := 75
const PHASE_RECOVER := .3
const RICOCHET_DAMAGE := 1
const SUN_GATE := Vector3(0, 0, -9.35)
const ALLY_SPOTS := {
	"zhelayak": Vector3(-3.05, 0, 3.05), "koltausar": Vector3(3.05, 0, 3.05),
	"sakkulak": Vector3(-3.05, 0, -3.05), "tolagay": Vector3(3.05, 0, -3.05),
}
const BRAZIERS := [Vector3(-3.15, 0, 0), Vector3(3.15, 0, 0)]

var phase_two := false
var victory := false
var ricochets := 0
var ricochet_time := 0.0
var allies: Dictionary = {}


func _ready() -> void:
	setup_combat()
	build_ui()
	enemy_id = "duley_zhyn"
	for clip: String in ["FireWave", "Summon", "FireWave", "PhaseShift"]:
		attack_choices.append(clip)
	retry_fight()
	update_camera(1.0)


func retry_fight() -> void:
	phase_two = false
	victory = false
	ricochets = 0
	ricochet_time = 0.0
	super.retry_fight()
	if not boss_rules:
		foe.hp = BOSS_HP
	for id: String in allies:
		play(allies[id].player, "Guard" if allies[id].player and allies[id].player.has_animation("Guard") else "Idle")
	tint(Color("#1b1012"), Color("#c98a70"), .5)
	update_hud()


func step_fight(delta: float) -> void:
	if ricochet_time > 0.0:
		ricochet_time = maxf(0.0, ricochet_time - delta)
		if ricochet_time == 0.0:
			update_hud()
	super.step_fight(delta)
	if foes.is_empty() or not foe or foe.hp <= 0:
		return
	if not phase_two and foe.hp <= (boss_rules.half_health() if boss_rules else PHASE_HP):
		enter_phase_two()
	if not boss_rules and phase_two and foe.attack_time < 0.0:
		foe.recover = minf(foe.recover, PHASE_RECOVER)


## Second phase: Duley Zhyn rages, the hall turns red and Tolagay strikes once on his own.
func enter_phase_two() -> void:
	phase_two = true
	Vfx.spawn(effects, "dulei_rage", Transform3D(Basis.IDENTITY, foe.body.position), {"radius": 2.4})
	Sfx.play("roar")
	tint(Color("#2a0c0c"), Color("#ff7058"), .62)
	if not expanded_story and tolagay_strike():
		tolagay_ready = true
	if boss_rules and foe.hp > 0:
		boss_rules.start_final_ward()
	update_hud()


## «Рикошет»: rolling through an attack sends it back to the boss.
func tick_contacts(delta: float) -> void:
	if evading() and hp > 0 and not foes.is_empty() and foe and foe.hp > 0:
		for contact in contact_checks:
			var elapsed := float(contact.elapsed)
			if not contact.hit and overlaps(contact, elapsed, elapsed + delta):
				contact.hit = true
				ricochet()
				break
	super.tick_contacts(delta)


func ricochet() -> void:
	ricochets += 1
	ricochet_time = 1.4
	Vfx.spawn(effects, "block_spark", Transform3D(Basis.IDENTITY, hero.position + Vector3.UP), {})
	Sfx.play("crit")
	# Auction item «Желбағар»: +1 ricochet damage.
	var damage := 7 if boss_rules else RICOCHET_DAMAGE
	if boss_rules:
		boss_rules.reflect()
	if Game.data.items.has("weathervane"):
		damage += 1
	if boss_rules:
		damage = boss_rules.limit_phase_damage(damage)
	foe.hp = maxi(0, foe.hp - damage)
	impact(foe.body.position)
	if foe.hp == 0:
		remove_foe(foe)
	update_hud()


func remove_foe(opponent: Foe) -> void:
	super.remove_foe(opponent)
	celebrate()


## Victory scene: Er Tostik raises his sword, the batyrs thank him, dawn light.
func celebrate() -> void:
	victory = true
	cues.cancel()
	action = "Victory"
	action_rate = 1.0
	action_time = 0.0
	action_length = 2.4
	damage_from = -1.0
	damage_to = -1.0
	play(hero_player, "Victory")
	if expanded_story:
		var rank := 0
		for id: String in SUMMON_IDS:
			if not Game.data.freed.has(id):
				continue
			var runner := actor_at(Vector3(-.37 if rank%2 == 0 else .37,0,3.8+rank*1.2))
			face(runner,Vector3.FORWARD)
			var model := load_model(runner,NPC_DIR+id+"_animated.glb",Vector3.ZERO)
			var ap := animation_player(model)
			play(ap,"Run" if ap and ap.has_animation("Run") else "Walk")
			var walk := runner.create_tween()
			walk.tween_property(runner,"position:z",-9.3,4.1+rank*.35)
			walk.tween_callback(runner.queue_free)
			rank += 1
	for id: String in allies:
		var body: Node3D = allies[id].body
		face(body, hero.position - body.position)
		if allies[id].player:
			play(allies[id].player, "Thank")
			allies[id].player.queue("Idle")
	Vfx.spawn(effects, "npc_rescue", Transform3D(Basis.IDENTITY, SUN_GATE), {"radius": 1.6})
	Sfx.play("levelup")
	tint(Color("#f2b98a"), Color("#fff0d0"), .9)
	update_hud()


func interact() -> void:
	if boss_rules and boss_rules.interact(hero_contact):
		return
	if hp > 0 and approach and approach.interact(hero_contact):
		return
	if hp <= 0:
		retry_fight()
	elif victory and near(EXIT_MARK, 1.45):
		exit(true)


func build_floor() -> void:
	super.build_floor()
	var sun := object_at(SUN_GATE, STEPPE + "final_sun_gate.glb")
	if sun:
		sun.scale = Vector3.ONE * .8
	for point: Vector3 in BRAZIERS:
		object_at(point, STEPPE + "fire_brazier.glb").scale = Vector3.ONE * .7
		var fire := OmniLight3D.new()
		fire.position = point + Vector3.UP * 1.6
		fire.light_color = Color("#ff8a3d")
		fire.light_energy = 1.5
		fire.omni_range = 4.2
		geometry.add_child(fire)
	for point: Vector3 in [Vector3(-2.3, 0, 6.4), Vector3(2.3, 0, 7.6)]:
		object_at(point, STEPPE + "steppe_menhir.glb").rotation.y = point.x
	for id: String in ALLY_SPOTS:
		if expanded_story:
			break
		if not Game.data.freed.has(id):
			continue
		var body := actor_at(ALLY_SPOTS[id])
		face(body, -body.position)
		var model := load_model(body, NPC_DIR + id + "_animated.glb", Vector3.ZERO)
		if not model:
			Models.box(body, Vector3.UP * .9, Vector3(.45, 1.8, .4), Color("#6fb5c9"))
		allies[id] = {"body": body, "player": animation_player(model)}


## Copy of the camera environment, recoloured per phase.
func tint(background: Color, ambient: Color, energy: float) -> void:
	var environment := camera.environment.duplicate() as Environment
	environment.background_color = background
	environment.ambient_light_color = ambient
	environment.ambient_light_energy = energy
	camera.environment = environment


func walkable(at: Vector3, radius: float) -> bool:
	for point: Vector3 in BRAZIERS:
		if Vector2(at.x, at.z).distance_to(Vector2(point.x, point.z)) < radius + .38:
			return false
	for id: String in allies:
		var spot: Vector3 = ALLY_SPOTS[id]
		if Vector2(at.x, at.z).distance_to(Vector2(spot.x, spot.z)) < radius + .3:
			return false
	return super.walkable(at, radius)


func build_ui() -> void:
	build_chapter_hud("duley_title")


func update_hud() -> void:
	if hp <= 0:
		hint.text = Game.T("dark_cave_retry")
	elif victory:
		hint.text = Game.T("duley_victory")
	elif encounter_started:
		var text := Game.T("duley_phase2" if phase_two else "duley_combat", [foe.hp, BOSS_HP])
		hint.text = text
		if boss_rules:
			hint.text = Game.T("boss_final_rage") if phase_two else text.get_slice("\n", 1)
		if ricochet_time > 0.0:
			hint.text = Game.T("duley_ricochet") + "\n" + hint.text
	else:
		hint.text = Game.T("duley_entry")
	hp_text.text = Game.T("cave_hp", [hp, MAX_HP])
	hp_bar.value = hp


func approach_style() -> String:
	return "surface"
