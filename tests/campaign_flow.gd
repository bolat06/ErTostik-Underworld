extends SceneTree

var campaign: Node
var game: Node
var failed := 0
var checks := 0

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	game = root.get_node("Game")
	game.save_path = "user://save_test_campaign_flow.json"
	game.data = game.defaults()
	game.data.lang = 1
	game.data.sound = false
	campaign = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(campaign)
	await process_frame
	_check(campaign.menu.visible and campaign.menu.find_children("*", "Button", true, false)[0].text == "Начать путешествие",
		"Campaign starts at the story menu")
	campaign._continue()
	_check(campaign.stage.name == "TutorialCave", "New game opens Chapter 1")
	var intro: Node3D = campaign.stage
	_check(intro.opening and intro.hero.position.y > 6 and intro.marmot.position.y > 5, "Both characters fall in the opening")
	await _settle(1.65)
	_check(not intro.opening and intro.hero.position == intro.LANDING and intro.marmot.position == intro.LANDING_GUIDE, "The pair lands before the tutorial")
	_check(not intro.path.get_id_path(intro.tile(intro.LANDING), intro.tile(intro.RUN_MARK)).is_empty(), "The landing court connects to the tutorial")
	intro.hero.position = intro.LANDING_GUIDE + Vector3.LEFT
	intro.interact()
	await _settle(.15)
	_check(intro.reading and intro.bar.talking() and intro.bar.box.offset_bottom < 0, "Dialogue opens at the bottom after landing")
	_test_tutorial_guard(intro)
	intro.exit(true)
	await _settle(.08)
	await _await_next(intro)

	for index in range(1, 7):
		if campaign.auction_active:
			await _auction()
		var stage: Node3D = campaign.stage
		_check(is_instance_valid(stage) and campaign.selection == index, "Correct chapter opened in campaign order")
		if not is_instance_valid(stage):
			break
		stage.set_physics_process(false)
		await _walk_approach(stage, index)
		stage.step_fight(.01)
		_check(stage.encounter_started, "Guardian encounter starts after the rooms")
		await _defeat_guardian(stage, index)
		if index == 1:
			await _dark_exit(stage)
		elif index == 6:
			_check(stage.victory and stage.phase_two, "Finale has second phase and victory")
			stage.hero.position = stage.EXIT_MARK
			stage.interact()
		else:
			await _rescue(stage, index)
		await _settle(.12)
		await _await_next(stage)
		if campaign.selection == index and is_instance_valid(campaign.stage) and campaign.stage == stage:
			_check(false, "Chapter %d did not advance" % (index + 1))
			break
	_check(game.data.chapter == 7 and campaign.menu.visible, "Campaign returned to the new menu after victory")
	var gold: int = game.data.gold
	game.load_save()
	_check(game.data.chapter == 7 and game.data.freed.size() == 4 and game.data.gold == gold, "Victory, allies and gold survived reloading")
	await _test_boss_retry()
	print("CAMPAIGN: %d checks, %d failures" % [checks, failed])
	quit(0 if failed == 0 else 1)

func _test_tutorial_guard(intro: Node3D) -> void:
	intro.set_physics_process(false)
	intro.spawn_foe(Vector3(25, 0, 16.8), "konayak")
	var guard = intro.foes.back()
	intro.hero.position = guard.body.position + Vector3.BACK * 1.2
	intro.face(guard.body, intro.hero.position - guard.body.position)
	intro.start_enemy_strike(guard)
	_check(intro.filtered_foe_damage(guard, 20) < 20, "The tutorial guardian wears armor")
	intro.action = "Dodge_Roll"
	intro.action_time = .4
	var hp_before: int = intro.hp
	intro.step_fight(.59)
	_check(intro.hp == hp_before and guard.exposed > 2.5 and intro.filtered_foe_damage(guard, 20) == 20,
		"Rolling through the tutorial tail sweep exposes the guard")

func _test_boss_retry() -> void:
	campaign.open_chapter(3, false)
	var stage: Node3D = campaign.stage
	stage.set_physics_process(false)
	stage.approach.boss_ready = true
	stage.approach.reached_checkpoint = true
	stage.hero.position = Vector3(0, 0, 2.3)
	stage.step_fight(.02)
	var rules = stage.boss_rules
	await _open_sluices(stage)
	stage.take_arena_damage(200)
	_check(stage.hp == 0 and not rules.panel.visible, "Defeat hides the boss HUD")
	stage.interact()
	_check(stage.hp == stage.MAX_HP and stage.foe.hp == rules.health_total() and rules.used.count(true) == 0,
		"Retry restores both fighters and both arena sluices")
	_check(not rules.nodes[0].is_active() and not rules.nodes[1].is_active(), "Both valve models close on retry")
	_check_player_cooldowns(stage)
	stage.exit(false)
	await process_frame

func _check_player_cooldowns(stage: Node3D) -> void:
	_check(stage.use_heavy(Vector3.FORWARD) and is_equal_approx(stage.heavy_cd, 1.05),
		"Q uses its campaign cooldown")
	stage.clear_player_action()
	_check(not stage.use_heavy(Vector3.FORWARD), "Q cannot be used during the cooldown")
	stage.start_dash(Vector3.FORWARD)
	_check(is_equal_approx(stage.roll_cd, .80), "Roll uses its campaign cooldown")
	stage.clear_player_action()
	_check(stage.cast_magic() and is_equal_approx(stage.magic_cd, 3.10), "Magic uses its campaign cooldown")
	stage.tick_resources(1.0)
	var previous_mana: float = stage.mana
	stage.tick_resources(1.0)
	_check(is_equal_approx(stage.mana - previous_mana, 12.0), "Campaign mana regenerates after its delay")

func _walk_approach(stage: Node3D, index: int) -> void:
	if index > 1:
		await _chapter_route(stage, index)
		return
	var route = stage.approach
	_check(stage.hero.position == route.ENTRY and stage.hero.position.y > 6, "Chapter starts on the upper level")
	_check(not stage.foe.body.visible and not stage.encounter_started, "Boss is hidden before any exploration")
	_check(not stage.walkable(Vector3(0, 2.8, 15.3), .32), "The lower floor cannot be reached without a seal")
	_check(is_instance_valid(route.map) and route.groups[0].size() == 2 and route.groups[1].size() == 3,
		"Map and two distinct enemy patrols are present")
	_walk(stage, Vector3(-1.47, 0, 48.3))
	stage.interact()
	_check(stage.reading and stage.bar.talking(), "Guide interaction opens a real dialogue")
	stage.interact()
	_check(not stage.reading and not stage.bar.talking(), "Guide dialogue closes and hands control back")
	_walk(stage, Vector3(0, 0, 42))
	_walk(stage, Vector3(0, 0, 37))
	_check(stage.hero.position.y > 4.2 and stage.hero.position.y < 5.5, "The descent has real elevation")
	_walk(stage, Vector3(0, 0, 32))
	_check(not stage.walkable(Vector3(0, 3.2, 27.2), .32), "Central collapse forces a genuine fork")

	var wing := 0 if index % 2 == 1 else 1
	var side := -1.0 if wing == 0 else 1.0
	_walk(stage, Vector3(side * 9.6, 0, 32))
	_walk(stage, Vector3(side * 9.6, 0, 25))
	if wing == 1:
		_walk(stage, Vector3(10.85, 0, 29.0))
		stage.interact()
		await _settle(.55)
		_check(route.trap_disabled, "The eastern trap can be disabled with its own lever")
		_walk(stage, Vector3(9.4, 0, 25.5))
	_check(not stage.foe.body.visible and not stage.encounter_started, "Fighting regular enemies does not summon the boss")
	await _clear_wing(stage, wing, true)
	_check(route.charged[wing] and not route.charged[1 - wing], "One wing can be finished without touching the other")
	_check(route.groups[1 - wing].size() > 0 and route.lower_gate.is_active() and not route.boss_ready,
		"One seal unlocks the descent while the other wing remains optional")

	if index == 1:
		_walk(stage, Vector3(side * 9.7, 0, 23))
		_walk(stage, Vector3(0, 0, 23))
		_walk(stage, Vector3(-side * 9.3, 0, 23))
		await _clear_wing(stage, 1 - wing, false)
		_check(route.charged[0] and route.charged[1] and route.vault_gate.is_active(), "The cross-link leads to the other wing and both seals open the vault")
		_walk(stage, Vector3(10, 0, 23))
		_walk(stage, Vector3(10, 0, 32))
		_walk(stage, Vector3(16.65, 0, 32))
		var balance: int = game.data.gold
		stage.interact()
		await _settle(.74)
		stage.interact()
		_check(game.data.gold == balance + 35 and route.bonus.is_active(), "The optional vault pays its reward once")
		_walk(stage, Vector3(10, 0, 32))
		_walk(stage, Vector3(10, 0, 23))
		_walk(stage, Vector3(9.5, 0, 17.1))
	else:
		_walk(stage, Vector3(side * 9.1, 0, 20.25))
		_walk(stage, Vector3(side * 9.1, 0, 17.1))

	_walk(stage, Vector3(0, 0, 17.1))
	_walk(stage, Vector3(0, 0, 12.95))
	_walk(stage, Vector3(0, 0, 9.47))
	_check(not route.boss_ready and not stage.foe.body.visible, "The boss foyer waits for an explicit interaction")
	stage.hp = 52
	stage.mana = 35
	stage.interact()
	_check(stage.hp == stage.MAX_HP and stage.mana == stage.MAX_MANA, "Cave checkpoint restores health and mana")
	await _settle(1.02)
	_check(route.boss_ready and route.boss_gate.is_active() and not route.checkpoint_label.visible, "F opens the hall and hides the completed checkpoint prompt")
	_walk(stage, Vector3(0, 0, 2.3))
	_check(stage.hero.position.y == 0 and stage.walkable(Vector3(6, 0, 1), .32), "The bottom arena is wide and reachable")

func _clear_wing(stage: Node3D, wing: int, test_magic: bool) -> void:
	var route = stage.approach
	var patrols: Array = route.groups[wing].duplicate()
	if test_magic:
		var member = patrols[0].actor
		var life := int(member.hp)
		var boss_health := int(stage.foe.hp)
		stage.hero.position = member.body.position + Vector3.BACK * 1.1
		stage.face(stage.hero, member.body.position - stage.hero.position)
		stage.inv = 0.0
		var hp := int(stage.hp)
		route.tick(.52)
		route.tick(.66)
		_check(stage.hp < hp, "The patrol can telegraph and deal damage before the boss")
		var right_click := InputEventMouseButton.new()
		right_click.button_index = MOUSE_BUTTON_RIGHT
		right_click.pressed = true
		root.push_input(right_click, true)
		_check(stage.action == "Special_Ability" and stage.mana < 100, "Right mouse button casts magic against regular enemies (action %s mana %s cd %s reading %s hp %s)" % [stage.action, stage.mana, stage.magic_cd, stage.reading, stage.hp])
		for j in 10:
			stage.step_player(.12, Vector3.ZERO, false)
		_check(member.hp < life and stage.foe.hp == boss_health, "Magic damages the local patrol without hitting the boss")
		stage.clear_player_action()
		_check(not stage.cast_magic(), "Magic cannot be reused during cooldown")
	for patrol in patrols:
		var enemy = patrol.actor
		for hit in 5:
			if enemy.hp <= 0:
				break
			stage.hero.position = enemy.body.position + Vector3.BACK * 1.0
			stage.face(stage.hero, enemy.body.position - stage.hero.position)
			stage.clear_player_action()
			stage.begin_action("Heavy_Attack", 1.0)
			stage.strike()
	_check(route.cleared[wing], "All enemies in the chosen wing must be defeated")
	var seal: Vector3 = route.WEST_SEAL if wing == 0 else route.EAST_SEAL
	stage.hero.position = seal + Vector3.BACK * 1.13
	stage.interact()
	await _settle(1.42)
	_check(route.charged[wing], "F activates the cleared wing's seal")


func _chapter_route(stage: Node3D, index: int) -> void:
	var route = stage.approach
	_check(not stage.foe.body.visible and not route.boss_ready and not stage.encounter_started, "Boss waits behind the final gate")
	_check(stage.hero.position == route.ENTRY and not stage.walkable(Vector3(0, 2.93, 15.6), .32), "The chapter starts high and its goal locks the descent")
	_check(is_instance_valid(route.chart) and route.rooms.size() >= 8, "Chapter has its own minimap")
	_go(stage, route.GUIDE_AT, 1.55)
	stage.interact()
	_check(stage.reading and stage.bar.talking(), "Guide explains this chapter's own mechanic")
	stage.interact()
	_check(not stage.reading, "Guide returns movement")
	_go(stage, route.cache.position,1.4)
	stage.interact()
	_check(route.cipher.is_open() and not route.cache.is_active(), "The cache is sealed by the rune cipher (Дешифровка)")
	for i in route.cipher.answer.length():
		route.cipher.selected = i
		route.cipher.place(route.cipher.answer[i])
	await _settle(2.2)
	_check(route.cache.is_active() and game.data.route_loot.has(route.style_name+":chapter"),"The outer route leads to a real supply cache")
	_go(stage,route.GUIDE_AT,1.55)
	if index == 2:
		_touch(stage, 0)
		_check(not route.cart_started, "The loading platform is guarded")
		await _defeat_patrol(stage, 0)
		_touch(stage, 0)
		await _settle(.98)
		_check(route.cart_started and route.cart.position.x < 8.4 and not route.objective_complete, "Cart visibly moves along the tracks before unlocking")
		await _settle(1.48)
		_check(route.cart.position.x < -7.1 and route.objective_complete and route.groups[1].size() == 2, "Cart reaches the west dock through the snaking mine")
	elif index == 3:
		_check(not route.bridge.visible and route.speed_factor(Vector3(0, 3.2, 27)) < .8, "Water slows movement before the bridge is made")
		await _defeat_patrol(stage, 0)
		_touch(stage, 0)
		await _settle(.65)
		_check(route.lit[0] and not route.bridge.visible and not route.objective_complete, "One sluice cannot drain the lake")
		await _defeat_patrol(stage, 1)
		_touch(stage, 1)
		await _settle(1.82)
		_check(route.bridge.visible and route.objective_complete and route.speed_factor(Vector3(0, 3.2, 27)) == 1.0, "Both islands drain the water and reveal a dry crossing")
	elif index == 4:
		_check(not route.groups[0][0].actor.body.visible, "Shades wait unseen on the ring")
		_touch(stage, 0)
		_check(route.echo_count == 1, "First echo lights")
		_touch(stage, 2)
		_check(route.echo_count == 0 and not route.lit.has(true) and route.groups[0].size()==3, "Wrong order resets echoes and the incubator hatches one shade")
		_go(stage,route.nest.position,1.35)
		_swing_from_here(stage,route.nest.position,"Heavy_Attack")
		_check(not route.hatchery_open,"Heavy blow stops the incubator")
		for i in [0, 1, 2]:
			_touch(stage, i)
			route.tick(.025)
		_check(route.echo_count == 3 and not route.objective_complete, "Echo puzzle alone keeps the guardian sealed")
		await _defeat_patrol(stage, 0)
		_check(route.objective_complete and not route.groups[1].is_empty(), "One cleared gallery and all three echoes unlock the guardian")
	elif index == 5:
		_touch(stage, 0)
		_check(not route.lit.has(true), "Cells are guarded")
		await _defeat_patrol(stage, 0)
		_touch(stage, 0)
		await _settle(.9)
		_check(route.sites[0].is_active() and route.lit.count(true) == 1 and not route.objective_complete, "Rescuing the east block alone keeps the exit shut")
		await _defeat_patrol(stage, 1)
		_touch(stage, 1)
		await _settle(1.5)
		_check(route.sites[1].is_active() and route.lit.count(true) == 2 and route.objective_complete, "Both blocks must be cleared and both prisoners freed")
	else:
		for i in [2, 0]:
			_touch(stage, i)
		_check(route.lit.count(true) == 2 and route.groups[0].is_empty(), "Partial beacon activation does not summon a wave")
		_touch(stage, 1)
		_check(route.escorts.size()==3 and route.survivors.size()==3, "The three beacon signals dispatch three escorts")
		_check(route.lit.count(true) == 3 and route.wave_index == 0 and route.groups[0].size() == 2, "Lighting all beacons starts the first wave")
		await _defeat_patrol(stage, 0)
		await _settle(.97)
		_check(route.wave_index == 1 and route.groups[0].size() == 2 and not route.objective_complete, "Second wave is mandatory before the boss")
		await _defeat_patrol(stage, 0)
		await _settle(1.0)
		_check(route.wave_index == 2 and route.objective_complete, "Beacons open the descent after both waves")
		await _settle(2.35)
		_check(not is_instance_valid(route.survivors[0]) and not is_instance_valid(route.escorts[2]), "Evacuees reach safety with their escorts")

	await _settle(.95)
	_check(route.lower_gate.is_active() and not stage.foe.body.visible, "Objective opens the lower gate without spawning the boss")
	_go(stage, route.BOSS_CALL, .65)
	stage.hp = 52
	stage.mana = 35
	stage.heavy_cd = .8
	stage.interact()
	_check(stage.hp == stage.MAX_HP and stage.mana == stage.MAX_MANA and stage.heavy_cd == 0.0,
		"The chapter checkpoint restores health, mana and cooldowns")
	await _settle(1.03)
	_check(route.boss_ready and route.boss_gate.is_active() and not route.checkpoint_label.visible, "F at the lower foyer opens the boss arena and hides its prompt")
	_go(stage, Vector3(0, 0, 2.3), .48)

func _touch(stage: Node3D, i: int) -> void:
	var route = stage.approach
	var at: Vector3 = route._point(route.data.controls[i])
	_go(stage, at, 1.52)
	stage.interact()

func _defeat_patrol(stage: Node3D, group: int) -> void:
	var members: Array = stage.approach.groups[group].duplicate()
	for member in members:
		var enemy = member.actor
		for _j in 5:
			if enemy.hp <= 0:
				break
			_go(stage, enemy.body.position, 1.58)  # hits knock ordinary enemies back, so step in again
			stage.face(stage.hero, enemy.body.position - stage.hero.position)
			stage.clear_player_action()
			stage.begin_action("Heavy_Attack", 1.0)
			stage.strike()
		_check(enemy.hp == 0, "Regular enemy can be reached and defeated with the player's attacks")
	await _settle(.15)

func _go(stage: Node3D, wanted: Vector3, reach: float) -> void:
	var current: Vector3 = stage.hero.position
	var start := Vector2i(roundi(current.x * 2), roundi(current.z * 2))
	var goal := Vector2(wanted.x, wanted.z)
	var queue: Array[Vector2i] = [start]
	var parents: Dictionary = {start: start}
	var cursor := 0
	var finish := start
	var hit := false
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor += 1
		if (Vector2(cell) * .5).distance_to(goal) <= reach:
			finish = cell
			hit = true
			break
		for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = cell + step
			if parents.has(next) or abs(next.x) > 42 or next.y < -8 or next.y > 109:
				continue
			var z := next.y * .5
			if not stage.walkable(Vector3(next.x * .5, stage.ground_height(Vector3(0, 0, z)), z), .383):
				continue
			parents[next] = cell
			queue.append(next)
	if not hit:
		_check(false, "No route from %s to %s" % [current, wanted])
		return
	var result: Array[Vector2i] = []
	while finish != start:
		result.push_front(finish)
		finish = parents[finish]
	for cell in result:
		var position: Vector3 = stage.hero.position
		var offset := Vector3(cell.x * .5 - position.x, 0, cell.y * .5 - position.z)
		stage.move_body(stage.hero, offset, .32)
	var at: Vector3 = stage.hero.position
	_check(Vector2(at.x, at.z).distance_to(goal) <= reach + .13, "Walked across the chapter to %s" % wanted)

func _defeat_guardian(stage: Node3D, index: int) -> void:
	var rules = stage.boss_rules
	_check(rules != null and rules.panel.visible, "The guardian has its own combat rules and HUD")
	if not rules:
		return
	var previous: int = stage.rotation_index
	var attacks: Array = rules.ROTATIONS[stage.enemy_id]
	for i in attacks.size():
		stage.rotation_index = i
		_check(rules.clip(i) == attacks[i] and stage.foe.player.has_animation(attacks[i]),
			"Chapter %d plays its own %s clip" % [index + 1, attacks[i]])
	stage.rotation_index = previous
	var on_entry: int = stage.foe.hp
	_check(on_entry == rules.health_total(), "The campaign guardian starts with its tuned HP total")
	if index in [1, 2, 3, 5]:
		_check(rules.filter_damage(20) < 20, "Armor reduces damage before the chapter mechanic")
	match index:
		1:
			stage.foe.body.position = stage.spikes.position + Vector3.LEFT * .55
			stage.spikes.reset_state(true)
			stage.step_fight(.02)
			_check(rules.opened > 4.0 and rules.filter_damage(20) == 20,
				"Raised spikes stun Konayak and strip armor")
			rules.opened = 0
			_check(rules.filter_damage(20) == 20, "The first successful spike trap removes armor for the rest of the fight")
		2:
			var cart: Vector3 = rules.sites[1]
			stage.foe.body.position = cart + Vector3.LEFT * 3.12
			stage.hero.position = cart + Vector3.LEFT * .4
			stage.rotation_index = 0
			stage.start_enemy_strike(stage.foe)
			_check(stage.foe.player.current_animation == "Charge" and is_equal_approx(stage.enemy_rate, .86),
				"Kok Buka starts a real charge clip with a longer telegraph")
			for _frame in 85:
				stage.step_fight(.02)
				if rules.opened > 0:
					break
			_check(rules.opened > 3.0 and rules.filter_damage(20) == 20,
				"A charge follows its animation cue and crashes into the mine cart")
		3:
			_check(rules.water.visible and rules.movement_factor(Vector3(4, 0, 2.8)) < 1.0,
				"Flooding is visible and slows the player")
			await _open_sluices(stage)
		4:
			stage.rotation_index = 0
			stage.start_enemy_strike(stage.foe)
			_check(stage.foe.player.current_animation == "Fade" and rules.decoys.size() == 2 and rules.filter_damage(20) == 0,
				"The Fade clip spawns two illusions and blocks attacks")
			_go(stage, rules.sites[1], 1.30)
			stage.interact()
			_check(rules.decoys.is_empty() and rules.opened > 2.9,
				"Using a resonance stone dispels both illusions and exposes Kuldirgish")
		5:
			var anchor: Vector3 = rules.sites[0]
			_guardian_hit(stage, anchor, "Attack_1")
			_check(rules.used.count(true) == 0 and rules.filter_damage(20) == 0, "Sword swings leave both chains intact")
			_go(stage, anchor, 1.35)
			_swing_from_here(stage, anchor, "Heavy_Attack")
			_check(rules.used.count(true) == 1 and not rules.cables[0].visible and rules.filter_damage(20) < 20,
				"Heavy blow breaks one visible chain and weakens the armor")
			_go(stage, rules.sites[1], 1.35)
			_swing_from_here(stage, rules.sites[1], "Heavy_Attack")
			_check(not rules.used.has(false) and rules.filter_damage(20) == 20,
				"Second anchor exposes Albasty")
	_check(stage.foe.hp == on_entry, "Arena interactions make progress independently of attacks on boss HP")
	var ward_played := false
	for _attack in 18:
		if stage.foe.hp <= 0:
			break
		_guardian_hit(stage, stage.foe.body.position)
		if index == 3 and stage.foe.hp > 0 and not rules.tide_returned and stage.foe.hp <= rules.half_health():
			stage.step_fight(.02)
			_check(rules.tide_returned and rules.used.count(true) == 0 and rules.filter_damage(20) < 20,
				"At half HP the tide returns and closes both sluices")
			await _open_sluices(stage)
		if index == 6 and stage.foe.hp > 0 and not stage.phase_two:
			stage.step_fight(.01)
			if stage.phase_two:
				_play_final_ward(stage)
				ward_played = true
	_check(not stage.foes.has(stage.foe) and stage.foe.hp == 0 and not rules.panel.visible, "Hero combat defeats the guardian and removes its HUD")
	if index == 6:
		_check(ward_played, "Finale was played through the ward")
	await _settle(.95)

func _guardian_hit(stage: Node3D, target: Vector3, clip: String = "Heavy_Attack") -> void:
	stage.hero.position = target + Vector3.BACK * 1.10
	_swing_from_here(stage, target, clip)

func _swing_from_here(stage: Node3D, target: Vector3, clip: String) -> void:
	stage.face(stage.hero, target - stage.hero.position)
	stage.clear_player_action()
	stage.begin_action(clip, 1.0)
	stage.strike()

func _open_sluices(stage: Node3D) -> void:
	var rules = stage.boss_rules
	for i in rules.sites.size():
		_go(stage, rules.sites[i], 1.30)
		stage.interact()
		await _settle(.55)
		_check(rules.nodes[i].is_active() and rules.used[i], "The arena sluice is opened through F and its animation")
		if i == 0:
			_check(rules.filter_damage(20) < 20, "One sluice alone does not uncover Su Perisi")
			_check(not rules.water_channels[0].visible and rules.water_channels[1].visible and rules.movement_factor(Vector3(-4, 0, 2.8)) == 1.0,
				"Each sluice drains its own channel and restores normal movement there")
	stage.step_fight(.02)
	_check(not rules.water.visible and rules.filter_damage(20) == 20, "Both sluices drain the arena and strip the water shield")

func _play_final_ward(stage: Node3D) -> void:
	var rules = stage.boss_rules
	_check(rules.ward and rules.filter_damage(20) < 20, "Phase two raises a damage ward")
	stage.action = "Dodge_Roll"
	stage.action_time = .4
	for _pass in 2:
		stage.contact_checks.append({"origin": Transform3D(Basis.IDENTITY, stage.hero.position),
			"shape": "disk", "radius": 1.0, "duration": .5, "elapsed": 0.0, "hit": false})
		stage.tick_contacts(.02)
	_check(rules.reflected == 2 and not rules.ward and rules.opened > 0 and rules.filter_damage(20) == 20,
		"Rolling through two contacts reflects them and shatters the ward")
	stage.clear_player_action()
	rules.start_final_ward()
	for i in rules.sites.size():
		_go(stage, rules.sites[i], 1.30)
		stage.interact()
		_check(rules.used[i] and (rules.ward == (i < 2)), "F at each beacon advances the alternate path")
	_check(not rules.ward and rules.filter_damage(20) == 20, "Three lit beacons also shatter the ward")

func _dark_exit(stage: Node3D) -> void:
	_check(stage.gate_open, "Konayak opens the stone doors")
	stage.hero.position = stage.captive_site() + Vector3.RIGHT * 1.22 + Vector3.BACK * .52
	stage.interact()
	await _settle(.85)
	_check(stage.rescued, "Prisoner in Chapter 2 was released in a separate wing")
	stage.hero.position = stage.winch_site() + Vector3.BACK
	stage.interact()
	await _settle(2.0)
	_check(stage.grille.is_active() and stage.portal.is_active(), "The lever across the hall activates the portal")
	stage.hero.position = Vector3(0, 0, -3)
	_walk(stage, Vector3(0, 0, -10.8))
	_check(stage.walkable(Vector3(3.4, 0, -12.3), .32), "The exit portal sits inside a real grotto")
	_walk(stage, stage.portal_site())
	await _settle(.12)
	stage.interact()

func _rescue(stage: Node3D, index: int) -> void:
	if index == 4:
		_check(not stage.puzzle_active and stage.approach.echo_count == 3, "The echo puzzle is solved once, before the boss")
	_check(stage.gate_open, "Animated gate opened before rescue")
	stage.hero.position = stage.RESCUE_MARK
	stage.interact()
	await _settle(.95)
	_check(stage.rescued and stage.cage_prop.is_active() and game.data.freed.has(stage.ally()), "Named batyr was freed by the animated cage")
	if index == 2:
		_check(is_equal_approx(stage.speed_bonus(), 1.2), "Zhelayak grants the speed bonus")
	if index == 5:
		_check(stage.talk_index == 0, "Tolagay tells his story after rescue")
		for j in stage.TALK_LINES:
			stage.interact()
	stage.interact()

func _auction() -> void:
	var room: Node3D = campaign.stage
	_check(campaign.selection == 4 and not game.data.items.has("auction"), "Auction inserted between Chapters 4 and 5")
	room.hero.position = room.BAI + Vector3(.2, 0, 1.10)
	room.interact()
	_check(room.shopping(), "Bai opens the real auction UI")
	if room.shopping():
		var previous: int = game.data.gold
		room.shop._buy("boots")
		_check(game.data.items.has("boots") and game.data.gold < previous, "Relic purchase is saved")
		room.shop.close()
	room.hero.position = room.EXIT_MARK
	room.interact()
	await _settle(.12)
	_check(game.data.items.has("auction"), "Leaving the bazaar saves the visit")
	await _await_next(room)

func _walk(stage: Node3D, target: Vector3) -> void:
	for i in 420:
		var offset: Vector3 = target - stage.hero.position
		offset.y = 0
		if offset.length() < .085:
			return
		stage.move_body(stage.hero, offset.normalized() * .085, .32)
	_check(false, "Could not walk %s to %s" % [stage.hero.position, target])

func _settle(seconds: float) -> void:
	await create_timer(seconds).timeout

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr(message)


## chapters fade out (and show the travel screen) before the next one opens
func _await_next(old: Node) -> void:
	for _i in 80:
		if not is_instance_valid(old) or campaign.stage != old or (campaign.menu and campaign.menu.visible):
			if campaign.stage != null or (campaign.menu and campaign.menu.visible):
				break
		await _settle(.1)
	await _settle(.1)
