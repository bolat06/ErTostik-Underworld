extends "res://scripts/tutorial_cave.gd"
## An isolated encounter with the same player controller and VFX as Chapter 1.

const BOSS_RULES = preload("res://scripts/boss_rules.gd")
var boss_rules: RefCounted

const ENEMY_IDS := [
	"konayak", "mystan_kempir", "zheztyrnak", "ubbe", "su_perisi",
	"albasty", "kok_buka", "duley_zhyn", "zhalmauyz_kempir", "kuldirgish",
]
const NPCS := {
	"marmot": "Point", "zhelayak": "Freed", "koltausar": "WaterWave", "sakkulak": "Freed",
	"tolagay": "Freed", "aldar_kose": "Trick", "bai": "CountCoins",
}
const ARENA_SPAWN := Vector3(0, 0, 3.7)
const OPPONENT_SPAWN := Vector3(0, 0, -0.4)
const OPPONENT_HP := BASE_DAMAGE * 10
const PRIMARY_CLIPS := {
	"konayak": "TailSweep", "mystan_kempir": "PoisonCloud", "zheztyrnak": "TripleSlash",
	"ubbe": "WaterWave", "su_perisi": "WaterBolt", "albasty": "GroundPound",
	"kok_buka": "Charge", "duley_zhyn": "FireWave", "zhalmauyz_kempir": "DoubleClaw", "kuldirgish": "Spin",
}

var enemy_cues: Node
var npc_cues: Node
var enemy_id := ""
var foe: Foe
var loaded_npcs: Dictionary = {}
var selected_npc := "marmot"
var attack_choices: Array[String] = []
var selected_attack := 0
var rotation_index := 0
var active_track: Dictionary = {}
var active_clip := ""
var enemy_rate := 1.0
var locked_target := Vector3.ZERO
var charge_remaining := 0.0
var contact_checks: Array[Dictionary] = []
var npc_time := 0.0
var npc_duration := 0.0
var npc_clip := ""
var npc_playing_body: Node3D

var enemy_picker: OptionButton
var attack_picker: OptionButton
var npc_picker: OptionButton
var npc_animation_picker: OptionButton
var foe_label: Label
var clip_label: Label
var foe_hp_bar: ProgressBar
var npc_marker: MeshInstance3D


func _ready() -> void:
	setup_combat()
	build_npc_gallery()
	build_ui()
	select_npc(0)
	select_enemy(0)


func setup_combat() -> void:
	lesson = Lesson.FIGHT
	build_floor()
	if is_instance_valid(expedition) and expedition.get("style"):
		var details := preload("res://expeditions/dungeon_details.gd").new()
		details.name = "ArenaDressing"
		geometry.add_child(details)
		details.dress_arena(self, expedition.style)
	spawn_hero(starting_position())
	cues = CueScene.instantiate()
	enemy_cues = CueScene.instantiate()
	npc_cues = CueScene.instantiate()
	add_child(cues)
	add_child(enemy_cues)
	add_child(npc_cues)
	enemy_cues.cue_played.connect(on_enemy_cue)
	Sfx.play_music("dungeon")


func starting_position() -> Vector3:
	return ARENA_SPAWN


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	bow_cd = maxf(0.0, bow_cd - delta)
	if expanded_story:
		wind_time = maxf(0, wind_time-delta)
		echo_guard = maxf(0, echo_guard-delta)
		for i in summon_cd.size():
			summon_cd[i] = maxf(0, summon_cd[i]-delta)
	else:
		ally_wave(delta)
	if npc_duration > 0.0:
		npc_time = minf(npc_duration, npc_time + delta)
		npc_cues.sample(npc_time)
		if npc_time >= npc_duration:
			npc_duration = 0.0
			if is_instance_valid(npc_playing_body):
				play(animation_player(npc_playing_body), "Idle")


## Батырлар бірлігі: freed Koltausar sends a water wave around Er Tostik every
## WAVE_PERIOD seconds; an enemy inside WAVE_RADIUS loses 1 HP.
const WAVE_PERIOD := 6.0
const WAVE_RADIUS := 3.2
var wave_time := WAVE_PERIOD


func speed_bonus() -> float:
	return super.speed_bonus() * (1.65 if wind_time > 0 else 1.0) * (boss_rules.movement_factor(hero.position) if boss_rules and hero else 1.0)


func nearby_enemy(max_range: float) -> Foe:
	var best: Foe
	var range_to := max_range
	for candidate in foes:
		if is_instance_valid(candidate.body) and candidate.body.visible and candidate.hp > 0 and absf(candidate.body.position.y - hero.position.y) < 1.3:
			var dist := candidate.body.position.distance_to(hero.position)
			if dist < range_to:
				range_to = dist
				best = candidate
	return best


func ally_wave(delta: float) -> void:
	if not Game.data.freed.has("koltausar") or foes.is_empty() or hp <= 0 or not foe or not is_instance_valid(foe.body):
		return
	var target := nearby_enemy(WAVE_RADIUS) if expanded_story else foe
	if expanded_story and not target:
		return
	wave_time -= delta
	if wave_time > 0.0:
		return
	wave_time = WAVE_PERIOD
	Vfx.spawn(effects, "npc_wave", Transform3D(Basis.IDENTITY, hero.position), {"radius": WAVE_RADIUS})
	Sfx.play("magic")
	if target and near(target.body.position, WAVE_RADIUS):
		target.hp = maxi(0, target.hp - filtered_foe_damage(target, 5 if expanded_story else 1))
		impact(target.body.position)
		if target.hp == 0 and not side_enemy_defeated(target):
			remove_foe(target)
	update_hud()


const SUMMON_IDS := ["zhelayak","koltausar","sakkulak","tolagay"]
const SUMMON_CLIPS := ["Run","Wave","Listen","Smash"]
var summon_cd := [0.0,0.0,0.0,0.0]
var wind_time := 0.0
var echo_guard := 0.0

var selected_ally := ""


## the ally Q will call: the one picked with 1–4, else the first freed one
func chosen_ally() -> String:
	if Game.data.freed.has(selected_ally):
		return selected_ally
	for id: String in SUMMON_IDS:
		if Game.data.freed.has(id):
			return id
	return ""


func select_ally(id: String) -> void:
	if not Game.data.freed.has(id):
		Sfx.play("click", -8.0, .7)
		return
	selected_ally = id
	Sfx.play("click")
	refresh_bar()


func refresh_bar() -> void:
	super.refresh_bar()
	if bar and bar.has_method("set_selected"):
		bar.set_selected(chosen_ally() if expanded_story else "")


func summon_ally(id: String) -> bool:
	var slot := SUMMON_IDS.find(id)
	if slot < 0 or not expanded_story or not Game.data.freed.has(id) or hp <= 0 or finished or reading or summon_cd[slot] > 0:
		return false
	if slot == 3:
		if not tolagay_strike():
			return false
		tolagay_ready = true
		summon_cd[slot] = 16.0
		return true
	var target := hero.position
	if slot == 0:
		wind_time = 4.0
		summon_cd[slot] = 10.0
		Vfx.spawn(effects, "dodge_dust", hero.global_transform, {"radius":1.3})
	elif slot == 1:
		if not nearby_enemy(4.8):
			return false
		summon_cd[slot] = 9.0
		Vfx.spawn(effects, "npc_wave", hero.global_transform, {"radius":4.8})
		for enemy in foes.duplicate():
			if enemy.hp > 0 and enemy.body.visible and enemy.body.position.distance_to(target) < 4.8:
				enemy.hp = maxi(0, enemy.hp - filtered_foe_damage(enemy,22))
				impact(enemy.body.position)
				if enemy.hp == 0 and not side_enemy_defeated(enemy):
					remove_foe(enemy)
	else:
		echo_guard = 4.0
		summon_cd[slot] = 12.0
		Vfx.spawn(effects,"warn_disk",hero.global_transform,{"radius":1.35,"duration":.65})
	var ally := actor_at(target + hero.basis.x * .86)
	ally.rotation.y = hero.rotation.y
	var visual := load_model(ally,"res://art/characters/npc/%s_animated.glb" % id,Vector3.ZERO)
	var player := animation_player(visual)
	play(player,SUMMON_CLIPS[slot] if player and player.has_animation(SUMMON_CLIPS[slot]) else "Idle")
	var departure := ally.create_tween()
	if slot == 0:
		var destination := ally.position-hero.basis.z*2.4
		if walkable(destination,.26):
			departure.tween_property(ally,"position",destination,.68)
		else:
			departure.tween_interval(.68)
	else:
		departure.tween_interval(.83)
	departure.tween_callback(ally.queue_free)
	Sfx.play("ping")
	refresh_bar()
	return true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode != 0 else event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				# 1–4 choose the ally, T calls the chosen one
				if expanded_story:
					var key: int = event.physical_keycode if event.physical_keycode else event.keycode
					select_ally(SUMMON_IDS[key-KEY_1])
					get_viewport().set_input_as_handled()
					return
			KEY_T:
				# Expeditions V4 controls: T calls the ally (Tolagay's strike in V4).
				if expanded_story:
					if not summon_ally(chosen_ally()):
						Sfx.play("click", -8.0, .7)
				else:
					tolagay_strike()
				get_viewport().set_input_as_handled()
				return
			KEY_X:
				if expanded_story:
					shoot_bow(facing_aim())
					get_viewport().set_input_as_handled()
					return
			KEY_R:
				if not expanded_story or hp <= 0:
					retry_fight()
					get_viewport().set_input_as_handled()
					return
	super._unhandled_input(event)


const BOW = preload("res://scripts/bow.gd")
const BOW_COST := BOW.COST
var bow: Node3D
var bow_cd := 0.0


## X: loose an arrow along the aim. Short draw time and a little mana, so the sword stays primary.
func shoot_bow(direction: Vector3) -> bool:
	if reading or hp <= 0 or finished or bow_cd > 0.0 or mana < BOW.COST or not action.is_empty():
		Sfx.play("click", -10.0, .7)
		return false
	if not is_instance_valid(bow):
		bow = BOW.new()
		bow.name = "Bow"
		bow.chapter = self
		effects.add_child(bow)
	mana -= BOW.COST
	mana_pause = .8
	bow_cd = BOW.DRAW
	face(hero, direction)
	note_style("Bow")
	show_held_bow()
	bow.shoot(hero.global_position, direction)
	refresh_resources()
	return true


## The bow appears in Er Tostik's left hand when he shoots (the sword is sheathed meanwhile),
## its string snaps forward on release, then it hangs ready for a moment before he puts it away.
const BOW_HOLD := 1.6
var held_bow: Node3D
var bow_show := 0.0


func attach_held_bow() -> void:
	if is_instance_valid(held_bow) or not is_instance_valid(hero):
		return
	# Held upright in front of the chest in a shooting stance (the actor's -Z is forward),
	# so it reads from the iso camera whatever the idle arms are doing.
	held_bow = BOW.held_bow()
	held_bow.name = "HeldBow"
	held_bow.position = BOW_GRIP_OFFSET
	held_bow.rotation_degrees = BOW_GRIP_TURN
	hero.add_child(held_bow)
	held_bow.hide()


const BOW_GRIP_OFFSET := Vector3(-.10, .92, -.40)
const BOW_GRIP_TURN := Vector3(0, 0, -12)
const BOW_SCALE := 1.25


func show_held_bow() -> void:
	attach_held_bow()
	if not is_instance_valid(held_bow):
		return
	bow_show = BOW_HOLD
	held_bow.show()
	held_bow.scale = Vector3.ONE * BOW_SCALE * .6
	var t := held_bow.create_tween()
	t.tween_property(held_bow, "scale", Vector3.ONE * BOW_SCALE, .08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# quick draw, snap release, a small quiver of the string
	t.tween_method(func(v: float) -> void: BOW.set_draw(held_bow, v), 1.0, 1.0, .01)
	t.tween_method(func(v: float) -> void: BOW.set_draw(held_bow, v), 1.0, -.12, .06)
	t.tween_method(func(v: float) -> void: BOW.set_draw(held_bow, v), -.12, .05, .07)
	t.tween_method(func(v: float) -> void: BOW.set_draw(held_bow, v), .05, 0.0, .08)


func update_blade(delta: float) -> void:
	super.update_blade(delta)
	if bow_show <= 0.0:
		return
	bow_show = maxf(0.0, bow_show - delta)
	if not action.is_empty() and action != "bow":
		bow_show = 0.0  # a sword swing puts the bow away at once
	if is_instance_valid(hero_blade):
		hero_blade.visible = false
	if bow_show <= 0.0 and is_instance_valid(held_bow):
		held_bow.hide()


var bow_hitting := false


func bow_hit(target: Foe, at: Vector3) -> void:
	bow_hitting = true
	var damage := filtered_foe_damage(target, hero_damage(BOW.DAMAGE))
	bow_hitting = false
	if is_instance_valid(target.common) and target.common.blocks(hero.position):
		damage = 0
	if damage <= 0:
		CombatFeedback.show_damage(effects, target.body.position, Game.T("blocked"), Color("#adcae4"))
		return
	target.hp = maxi(0, target.hp - damage)
	impact(at)
	Juice.flash(target.body, 1.0)
	if target.hp > 0 and is_instance_valid(target.common):
		target.common.hurt()
	CombatFeedback.show_damage(effects, target.body.position, str(damage), Color("#ffe3a0"))
	if target.hp == 0 and not side_enemy_defeated(target):
		remove_foe(target)
	else:
		update_hud()


## ---------------------------------------------------------------- expeditions (from V4)
const EXPEDITION = preload("res://expeditions/expedition_route.gd")
const COMMON_MONSTER = preload("res://scripts/common_monster.gd")
var expedition: Node3D


func start_expedition(style: String) -> void:
	if not expanded_story or not Game.expeditions_enabled:
		return
	expedition = EXPEDITION.new(self, style)
	expedition.name = "ExpeditionRoute"
	add_child(expedition)


## true while the hero walks the upper expedition (the chapter route below waits)
func in_expedition() -> bool:
	return is_instance_valid(expedition) and expedition.active()


## walkable() helper: 1 = yes, 0 = no, -1 = not the expedition's business
func expedition_floor(at: Vector3, radius: float) -> int:
	if not is_instance_valid(expedition):
		return -1
	if at.z > expedition.SEAM:
		return int(expedition.contains(at, radius))
	# the connector overlaps the plaza; keep it walkable while crossing the seam after unlocking
	if expedition.finished and at.z >= expedition.SEAM - 1.0 and expedition.contains(at, radius):
		return 1
	return -1


func spawn_common_guard(id: String, at: Vector3, clear: Callable) -> Foe:
	var guard := Foe.new()
	var actor := CharacterBody3D.new()
	actor.name = id
	actor.collision_layer = 4
	actor.collision_mask = 0
	actors.add_child(actor, true)
	actor.position = at
	guard.body = actor
	guard.common = COMMON_MONSTER.new()
	actor.add_child(guard.common)
	guard.common.setup(id, hero, effects,
		func(offset: Vector3, radius: float) -> bool: return move_common_guard(guard, offset, radius),
		clear, try_common_damage, 12.5, 1.6)
	guard.player = guard.common.animation
	actor.scale = Vector3.ONE * {"uly_ormekshi": 1.6, "kolenke_bori": 1.45, "su_ruhy": 1.3}.get(id, 1.2)
	foes.append(guard)
	return guard


func move_common_guard(guard: Foe, offset: Vector3, radius: float) -> bool:
	var from := guard.body.position
	var to := from + offset
	if COMMON_MONSTER.flat(to - hero.position).length() < radius + COMMON_MONSTER.HERO_HIT_RADIUS \
			and COMMON_MONSTER.flat(to - hero.position).length_squared() < COMMON_MONSTER.flat(from - hero.position).length_squared():
		return false
	for other in foes:
		if other == guard or not is_instance_valid(other.common):
			continue
		var other_at := other.body.position
		if COMMON_MONSTER.flat(to - other_at).length() < radius + other.common.move_radius \
				and COMMON_MONSTER.flat(to - other_at).length_squared() < COMMON_MONSTER.flat(from - other_at).length_squared():
			return false
	return move_body(guard.body, offset, radius)


func try_common_damage(amount: int) -> bool:
	if hp <= 0 or evading() or inv > 0:
		return false
	take_arena_damage(amount)
	return true


func select_enemy(index: int) -> void:
	enemy_picker.select(index)
	enemy_id = ENEMY_IDS[index]
	attack_choices.clear()
	var bindings: Dictionary = Vfx.data().animations[enemy_id]
	attack_choices.append(PRIMARY_CLIPS[enemy_id])
	for clip: String in bindings:
		if clip != PRIMARY_CLIPS[enemy_id]:
			attack_choices.append(clip)
	attack_picker.clear()
	attack_picker.add_item(Game.T("arena_cycle"))
	for clip: String in attack_choices:
		attack_picker.add_item(clip)
	selected_attack = 0
	attack_picker.select(0)
	retry_fight()


func retry_fight() -> void:
	tolagay_ready = true
	summon_cd.fill(0.0)
	wind_time = 0.0
	echo_guard = 0.0
	wave_time = WAVE_PERIOD
	for child in effects.get_children():
		child.hide()
		child.queue_free()
	for opponent in foes:
		opponent.body.hide()
		opponent.body.queue_free()
	foes.clear()
	if foe and is_instance_valid(foe.body) and not foe.body.is_queued_for_deletion():
		foe.body.hide()
		foe.body.queue_free()
	enemy_cues.cancel()
	npc_cues.cancel()
	npc_duration = 0
	if is_instance_valid(npc_playing_body):
		play(animation_player(npc_playing_body), "Idle")
	clear_player_action()
	active_clip = ""
	active_track = {}
	contact_checks.clear()
	rotation_index = 0
	hp = MAX_HP
	reset_combat_resources()
	inv = 0.0
	crit_charge = 0
	hero.position = starting_position()
	face(hero, Vector3.FORWARD)
	play(hero_player, "Idle")
	foe = Foe.new()
	foe.body = actor_at(OPPONENT_SPAWN)
	foe.hp = OPPONENT_HP
	foe.recover = .65
	var model := load_model(foe.body, "res://art/characters/enemies/%s_animated.glb" % enemy_id, Vector3.ZERO)
	if not model:
		Models.box(foe.body, Vector3.UP * .75, Vector3(.85, 1.5, .7), Color("#a96261"))
	if model and expanded_story:
		model.scale *= 1.20 if enemy_id == "duley_zhyn" else 1.12
	foe.player = animation_player(model)
	face(foe.body, hero.position - foe.body.position)
	play(foe.player, "Idle")
	foes.append(foe)
	if expanded_story and BOSS_RULES.ROTATIONS.has(enemy_id):
		if not boss_rules:
			boss_rules = BOSS_RULES.new(self, enemy_id)
		boss_rules.reset()
		foe.hp = boss_rules.health_total()
		foe.recover = 1.05
	update_hud()


func rest_for_arena() -> void:
	var needed := hp < MAX_HP or mana < MAX_MANA
	hp = MAX_HP
	reset_combat_resources()
	if needed:
		Vfx.spawn(effects, "healing", hero.global_transform, {"radius": 1.25})
		Sfx.play("heal")
	update_hud()
	refresh_bar()


const SIDE_GUARD_HP := 55


## Route monsters (scripts/route_monsters.gd) build their own bodies; this only registers the target.
func spawn_beast(at: Vector3, total: int) -> Foe:
	var beast := Foe.new()
	beast.body = actor_at(at)
	beast.hp = total
	foes.append(beast)
	return beast



func spawn_side_guard(id: String, at: Vector3) -> Foe:
	var guard := Foe.new()
	guard.body = actor_at(at)
	guard.hp = SIDE_GUARD_HP
	var visual := load_model(guard.body, "res://art/characters/enemies/%s_animated.glb" % id, Vector3.ZERO)
	if not visual:
		Models.box(guard.body, Vector3.UP * .7, Vector3(.75, 1.4, .6), Color("#c18465"))
	guard.player = animation_player(visual)
	play(guard.player, "Idle")
	foes.append(guard)
	return guard


func step_fight(delta: float) -> void:
	tick_contacts(delta)
	if not foe or foe.hp <= 0 or not is_instance_valid(foe.body) or hp <= 0:
		return
	if boss_rules:
		boss_rules.tick(delta)
		if boss_rules.opened > 0:
			foe.recover = maxf(0, foe.recover - delta)
			return
	var offset := hero.position - foe.body.position
	if foe.attack_time >= 0.0:
		foe.attack_time = minf(foe.attack_time + delta * enemy_rate, float(active_track.duration_seconds))
		if active_clip in ["Charge", "Lunge"] and charge_remaining > 0.0:
			var velocity := 7.0 if active_clip == "Charge" else 6.1
			var advance := minf(charge_remaining, delta * velocity)
			var previous := foe.body.position
			move_body(foe.body, -foe.body.basis.z * advance, .38)
			charge_remaining -= advance
			if boss_rules and boss_rules.after_charge(previous):
				return
		enemy_cues.sample(foe.attack_time, false, enemy_rate)
		if foe.attack_time >= float(active_track.duration_seconds):
			foe.attack_time = -1.0
			foe.recover = boss_rules.recovery_time() if boss_rules else .58
			if boss_rules:
				boss_rules.attack_finished(active_clip)
			play(foe.player, "Combat_Idle" if foe.player and foe.player.has_animation("Combat_Idle") else "Idle")
		return
	foe.recover -= delta
	face(foe.body, offset)
	var clip := next_clip()
	var reach := opening_range(clip)
	if offset.length() <= reach and (not boss_rules or boss_rules.clear_lane(foe.body.position,hero.position)):
		if foe.recover <= 0.0:
			start_enemy_strike(foe)
	else:
		var pursue: Vector3 = boss_rules.chase_direction(delta,hero.position) if boss_rules else offset.normalized()
		move_body(foe.body, pursue * delta * 2.1, .38)
		var movement := {"konayak": "Crawl", "ubbe": "Float", "su_perisi": "Float"}
		play(foe.player, movement.get(enemy_id, "Walk"))


func next_clip() -> String:
	if boss_rules:
		return boss_rules.choose_attack(rotation_index,hero.position.distance_to(foe.body.position))
	return attack_choices[selected_attack - 1] if selected_attack > 0 else attack_choices[rotation_index % attack_choices.size()]


## Батырлар бірлігі: freed Tolagay appears and smashes the enemy (E, once per fight).
const TOLAGAY_DAMAGE := 4
var tolagay_ready := true


func tolagay_strike() -> bool:
	if not Game.data.freed.has("tolagay") or not tolagay_ready or foes.is_empty() or hp <= 0 \
			or not foe or not is_instance_valid(foe.body):
		return false
	var victim := nearby_enemy(6.2) if expanded_story else foe
	if not victim:
		return false
	tolagay_ready = false
	var target := victim.body.position
	# Tolagay steps in beside the enemy and plays his Smash clip.
	var giant := actor_at(target + (hero.position - target).normalized() * 1.4 + Vector3(.6, 0, 0))
	face(giant, target - giant.position)
	var model := load_model(giant, "res://art/characters/npc/tolagay_animated.glb", Vector3.ZERO)
	play(animation_player(model), "Smash")
	var leave := giant.create_tween()
	leave.tween_interval(1.6)
	leave.tween_callback(giant.queue_free)
	Vfx.spawn(effects, "heavy_shock", Transform3D(Basis.IDENTITY, target), {"radius": 2.2})
	Sfx.play("quake")
	Sfx.play("boom")
	victim.hp = maxi(0, victim.hp - filtered_foe_damage(victim, 18 if expanded_story else TOLAGAY_DAMAGE))
	impact(target)
	if victim.hp == 0 and not side_enemy_defeated(victim):
		remove_foe(victim)
	update_hud()
	return true


## HUD ally icons: Koltausar shows his wave timer during a fight, Tolagay is spent after E.
func ally_state(id: String) -> String:
	if not Game.data.freed.has(id):
		return "locked"
	if expanded_story and SUMMON_IDS.has(id):
		return "cooldown" if ally_cooldown(id) > 0 else "ready"
	if id == "tolagay" and not tolagay_ready:
		return "cooldown"
	if id == "koltausar" and not foes.is_empty() and hp > 0:
		return "cooldown"
	return "ready"


func ally_cooldown(id: String) -> float:
	if expanded_story and SUMMON_IDS.has(id):
		return summon_cd[SUMMON_IDS.find(id)]
	return wave_time if id == "koltausar" else 0.0


## Батырлар бірлігі: freed Sakkulak hears every enemy attack coming —
## a sound cue and a ring around Er Tostik before the strike lands.
func danger_alert() -> void:
	if not Game.data.freed.has("sakkulak") or not hero:
		return
	Sfx.play("ping", 2.0, 1.4)
	Vfx.spawn(effects, "warn_disk", Transform3D(Basis.IDENTITY, hero.position), {"radius": 1.3})


func start_enemy_strike(_opponent: Foe) -> void:
	danger_alert()
	active_clip = next_clip()
	rotation_index += 1
	active_track = Vfx.binding(enemy_id, active_clip)
	enemy_rate = boss_rules.playback_rate() if boss_rules else 1.0
	foe.attack_time = 0.0
	charge_remaining = 0.0
	locked_target = strike_target()
	face(foe.body, locked_target - foe.body.position)
	enemy_cues.begin(enemy_id, active_clip, effects, enemy_anchor)
	play(foe.player, active_clip, enemy_rate)
	enemy_cues.sample(0.0, false, enemy_rate)
	if boss_rules:
		boss_rules.attack_started(active_clip)
	update_hud()


## Where a targeted boss attack lands; the final boss leads the hero's habitual roll.
func strike_target() -> Vector3:
	return hero.position


## Which weapon is dealing the current hit (for bosses that learn the player's style).
func hit_source() -> String:
	if bow_hitting:
		return "bow"
	match action:
		"Heavy_Attack": return "heavy"
		"Special_Ability": return "magic"
	return "sword"


func opening_range(clip: String) -> float:
	for cue: Dictionary in Vfx.binding(enemy_id, clip).cues:
		if cue.has("until"):
			var preset: Dictionary = Vfx.data().effects[cue.effect]
			var extent := float(cue.options.get("radius", preset.radius))
			if cue.anchor == "target":
				return 4.7
			return extent * .82
	return 2.15


func enemy_anchor(anchor: String) -> Transform3D:
	var position_at := foe.body.position
	if anchor == "target":
		position_at = locked_target
	elif anchor == "socket":
		position_at.y = 1.13
	elif anchor == "rear":
		position_at += foe.body.basis.z * .58
	return Transform3D(foe.body.basis, position_at)


func on_enemy_cue(cue: Dictionary, _instance: Node3D) -> void:
	if cue.has("until"):
		return
	for window: Dictionary in active_track.windows:
		if not is_equal_approx(float(window.from), float(cue.at)):
			continue
		for warning: Dictionary in active_track.cues:
			if is_equal_approx(float(warning.get("until", -1)), float(window.from)):
				add_contact(cue, warning, float(window.to) - float(window.from))
				return


func add_contact(cue: Dictionary, warning: Dictionary, duration: float) -> void:
	var shapes: Dictionary = Vfx.data().effects
	var preset: Dictionary = shapes[warning.effect]
	var visual: Dictionary = shapes[cue.effect]
	var origin := enemy_anchor(warning.anchor)
	var options: Dictionary = warning.options
	var radius := float(options.get("radius", preset.radius))
	var angle := float(options.get("angle_degrees", preset.get("angle", 360.0)))
	var yaw := float(options.get("offset_yaw", 0.0))
	origin.basis = origin.basis.rotated(Vector3.UP, yaw)
	var contact := {"origin": origin, "shape": preset.shape, "radius": radius,
		"angle": angle, "width": float(options.get("half_width_m", preset.get("width", .83))),
		"duration": duration / enemy_rate, "elapsed": 0.0, "travel": 0.0, "hit": false,
		"damage": boss_rules.damage_for(active_clip) if boss_rules else 13}
	if visual.shape in ["bolt", "wave", "fire"]:
		var visual_radius := float(cue.options.get("radius", visual.radius))
		contact.shape = visual.shape
		contact.origin = enemy_anchor(cue.anchor)
		contact.radius = visual_radius
		contact.travel = visual_radius * float(visual.travel)
		contact.duration = float(visual.duration)
		contact.angle = float(visual.get("angle", 130.0))
	elif active_clip == "Charge" or (active_clip == "Lunge" and boss_rules):
		charge_remaining = radius if active_clip == "Charge" else minf(2.6, radius)
		contact.shape = "charge"
		contact.radius = 1.02
		contact.duration = maxf(duration, charge_remaining / 7.0)
	contact_checks.append(contact)


func tick_contacts(delta: float) -> void:
	if contact_checks.is_empty():
		return
	for contact in contact_checks:
		var elapsed := float(contact.elapsed)
		contact.elapsed += delta
		if not contact.hit and hp > 0 and not evading() and inv <= 0.0 and overlaps(contact, elapsed, contact.elapsed):
			contact.hit = true
			take_arena_damage(contact.get("damage", 13))
	contact_checks = contact_checks.filter(func(hit: Dictionary): return hit.elapsed <= hit.duration and not hit.hit)


func overlaps(contact: Dictionary, from: float, to: float) -> bool:
	var transform_at: Transform3D = contact.origin
	var point: Vector3 = transform_at.basis.inverse() * (hero.position - transform_at.origin)
	var offset := Vector2(point.x, -point.z)
	var radius: float = contact.radius
	var length := offset.length()
	match contact.shape:
		"warning_sector":
			return length <= radius and (length < .001 or offset.y / length >= cos(deg_to_rad(contact.angle * .5)))
		"warning_lane":
			return absf(offset.x) <= contact.width and offset.y >= 0 and offset.y <= radius
		"bolt":
			var speed: float = contact.travel / contact.duration
			return absf(offset.x) <= radius and offset.y >= maxf(0.0, from * speed - radius) and offset.y <= to * speed + radius
		"wave", "fire":
			var phase := clampf(to / contact.duration, 0.0, 1.0)
			offset.y -= contact.travel * phase
			var size := radius * lerpf(.56, 1.0, 1.0 - pow(1.0 - phase, 3.0))
			var distance := offset.length()
			return distance >= size * .55 and distance <= size + .14 and offset.y / distance >= cos(deg_to_rad(contact.angle * .5))
		"charge":
			return Vector2(hero.position.x, hero.position.z).distance_to(Vector2(foe.body.position.x, foe.body.position.z)) <= radius
	return length <= radius


func take_arena_damage(amount: int) -> void:
	if echo_guard > 0 and hp > 0:
		echo_guard = 0
		inv = .70
		Vfx.spawn(effects,"block_spark",hero.global_transform)
		return
	if Game.data.items.has("amulet"):
		amount = maxi(1, roundi(amount * .8))
	amount = soak_armor(amount)
	if amount <= 0:
		inv = .64 if expanded_story else .12
		update_hud()
		return
	hp = maxi(0, hp - amount)
	CombatFeedback.show_damage(effects, hero.position, str(amount), Color("#ff8980"))
	# Combo windows can land independently. This short grace period only prevents frame overlap.
	inv = .64 if expanded_story else .12
	impact(hero.position)
	Sfx.play("hurt")
	if hp == 0:
		clear_player_action()
		enemy_cues.cancel()
		if boss_rules:
			boss_rules.panel.hide()
		play(hero_player, "Death")
	update_hud()


func filtered_foe_damage(target: Foe, amount: int) -> int:
	if boss_rules and target == foe:
		return boss_rules.filter_damage(amount)
	return super.filtered_foe_damage(target, amount)


func strike() -> void:
	if boss_rules:
		boss_rules.hit_anchors()
	super.strike()


func remove_foe(opponent: Foe) -> void:
	if boss_rules and opponent == foe:
		boss_rules.finish()
	foes.erase(opponent)
	Juice.death(effects, opponent.body, Color("#ffd27a"), false)
	Juice.kick(camera, .25)
	enemy_cues.cancel()
	contact_checks.clear()
	play(opponent.player, "Death")
	update_hud()


func interact() -> void:
	if hp <= 0:
		retry_fight()
		return
	var closest := ""
	var range_to := 2.45
	for id: String in loaded_npcs:
		var body: Node3D = loaded_npcs[id].body
		var dist := hero.position.distance_to(body.position)
		if dist < range_to:
			closest = id
			range_to = dist
	if not closest.is_empty():
		select_npc(NPCS.keys().find(closest))
	play_npc()


func build_npc_gallery() -> void:
	var rail := TorusMesh.new()
	rail.inner_radius = .45
	rail.outer_radius = .52
	rail.rings = 24
	npc_marker = MeshInstance3D.new()
	npc_marker.mesh = rail
	npc_marker.material_override = flat_material(Color("#eac682"))
	geometry.add_child(npc_marker)
	for i in NPCS.size():
		var id: String = NPCS.keys()[i]
		var body := actor_at(Vector3(-6.3 + i * 2.1, 0, -5.6))
		face(body, Vector3.BACK)
		var model := load_model(body, "res://art/characters/npc/%s_animated.glb" % id, Vector3.ZERO)
		if not model:
			Models.box(body, Vector3.UP * .36, Vector3(.38, .72, .38), Color("#827760"))
		var player := animation_player(model)
		loaded_npcs[id] = {"body": body, "player": player}
		play(player, "Idle")
		var label := Label3D.new()
		label.text = Game.T("arena_npc_" + id)
		label.position.y = 1.0 if id == "marmot" else (2.75 if id == "tolagay" else 2.35)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 29
		label.pixel_size = .009
		label.outline_size = 11
		body.add_child(label)


func select_npc(index: int) -> void:
	if is_instance_valid(npc_playing_body):
		play(animation_player(npc_playing_body), "Idle")
	npc_cues.cancel()
	npc_duration = 0.0
	selected_npc = NPCS.keys()[index]
	npc_picker.select(index)
	var entry: Dictionary = loaded_npcs[selected_npc]
	npc_marker.position = entry.body.position + Vector3.UP * .055
	npc_animation_picker.clear()
	var player: AnimationPlayer = entry.player
	if player:
		for clip in player.get_animation_list():
			npc_animation_picker.add_item(clip)
			if clip == NPCS[selected_npc]:
				npc_animation_picker.select(npc_animation_picker.item_count - 1)


func play_npc() -> void:
	if npc_animation_picker.selected < 0:
		return
	if is_instance_valid(npc_playing_body):
		play(animation_player(npc_playing_body), "Idle")
	var entry: Dictionary = loaded_npcs[selected_npc]
	var player: AnimationPlayer = entry.player
	npc_clip = npc_animation_picker.get_item_text(npc_animation_picker.selected)
	npc_playing_body = entry.body
	npc_time = 0.0
	npc_duration = player.get_animation(npc_clip).length
	play(player, npc_clip)
	npc_cues.begin(selected_npc, npc_clip, effects, npc_anchor)
	npc_cues.sample(0.0)


func npc_anchor(_anchor: String) -> Transform3D:
	return npc_playing_body.global_transform


func build_floor() -> void:
	for x in range(-4, 4):
		for z in range(-4, 4):
			var shade := Color("#34404a") if (x + z) % 2 == 0 else Color("#394650")
			if z < -2:
				shade = Color("#28383b")
			Models.box(geometry, Vector3(x * 2 + 1, -.16, z * 2 + 1), Vector3(1.97, .31, 1.97), shade)
	for x in range(-7, 8, 2):
		Models.box(geometry, Vector3(x, .37, -7.92), Vector3(1.8, .75, .20), Color("#4d6066"))
	for x in [-7.6, 7.6]:
		for z in [-5.8, -.3, 5.2]:
			Models.box(geometry, Vector3(x, .45, z), Vector3(.28, .9, .32), Color("#596a70"))
			var torch := OmniLight3D.new()
			torch.position = Vector3(x, 2, z)
			torch.light_energy = 1.4
			torch.omni_range = 6.5
			torch.light_color = Color("#ffd39c")
			geometry.add_child(torch)
	camera.size = 15.6
	camera.position = Vector3(1.75, 15.5, 12.8)
	camera.look_at(Vector3(1.75, 0, -1.0))
	$Lantern.omni_range = 9.5


func walkable(at: Vector3, radius: float) -> bool:
	return absf(at.x) + radius < 7.65 and at.z - radius > -3.85 and at.z + radius < 7.7


func update_camera(_weight: float) -> void:
	$Lantern.position = hero.position + Vector3.UP * 3.2


func refresh_route() -> void:
	last_tile = tile(hero.position)


func build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#101c29f5")
	style.border_color = Color("#415660")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 15
	panel.add_theme_stylebox_override("panel", style)
	canvas.add_child(panel)
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -290
	panel.offset_right = -18
	panel.offset_top = 20
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	panel.add_child(col)
	make_label(col, Game.T("arena_title"), 25).add_theme_color_override("font_color", Color("#f3cd8b"))
	make_label(col, Game.T("arena_enemy"), 15)
	enemy_picker = make_picker(col)
	for id in ENEMY_IDS:
		enemy_picker.add_item(Vfx.data().actor_labels[id])
	enemy_picker.item_selected.connect(select_enemy)
	make_label(col, Game.T("arena_attack"), 15)
	attack_picker = make_picker(col)
	attack_picker.item_selected.connect(func(i: int):
		selected_attack = i
		retry_fight())
	clip_label = make_label(col, "", 14)
	clip_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foe_label = make_label(col, "", 13)
	foe_hp_bar = make_bar(col, OPPONENT_HP, Color("#ddb77e"))
	add_button(col, Game.T("arena_reset"), retry_fight)
	col.add_child(HSeparator.new())
	make_label(col, Game.T("arena_npc"), 15)
	npc_picker = make_picker(col)
	for id: String in NPCS:
		npc_picker.add_item(Game.T("arena_npc_" + id))
	npc_picker.item_selected.connect(select_npc)
	npc_animation_picker = make_picker(col)
	add_button(col, Game.T("arena_play_npc"), play_npc)
	add_button(col, Game.T("arena_back"), func(): exit(false))
	var status := PanelContainer.new()
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_theme_stylebox_override("panel", style)
	canvas.add_child(status)
	status.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	status.offset_left = 21
	status.offset_bottom = -18
	status.offset_top = -154
	var lines := VBoxContainer.new()
	status.add_child(lines)
	hp_text = make_label(lines, "", 16)
	hp_bar = make_bar(lines, MAX_HP, Color("#e58075"))
	add_crit_hud(lines)
	hint = make_label(lines, Game.T("arena_controls"), 14)
	hint.add_theme_color_override("font_color", Color("#b8c9d3"))


func update_hud() -> void:
	hp_text.text = hp_line()
	hp_bar.value = hp
	update_crit_hud()
	foe_label.text = Game.T("arena_enemy_hp", [foe.hp, OPPONENT_HP])
	foe_hp_bar.value = foe.hp
	if hp == 0:
		clip_label.text = Game.T("arena_lost")
	elif foes.is_empty():
		clip_label.text = Game.T("arena_won")
	else:
		clip_label.text = active_clip if not active_clip.is_empty() else "—"


func make_picker(parent: Control) -> OptionButton:
	var picker := OptionButton.new()
	picker.focus_mode = Control.FOCUS_NONE
	picker.custom_minimum_size.y = 36
	picker.fit_to_longest_item = false
	parent.add_child(picker)
	return picker


func make_label(parent: Control, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func make_bar(parent: Control, maximum: int, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#354453")
	track.set_corner_radius_all(3)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = color
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	bar.max_value = maximum
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	parent.add_child(bar)
	return bar


func add_button(parent: Control, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.custom_minimum_size.y = 34
	button.focus_mode = Control.FOCUS_NONE
	button.text = caption
	button.pressed.connect(callback)
	parent.add_child(button)
