extends SceneTree

var failures: Array[String] = []
var main: Node
var arena: Node3D
var rendered := DisplayServer.get_name() != "headless"
var effects: Array[String] = []


func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr(message)


func run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://save_test_combat_arena.json"
	game.data = game.defaults()
	game.data.lang = 1
	game.data.sound = false
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var before := JSON.stringify(game.data)
	main.open_combat_arena()
	arena = main.combat_arena
	check(is_instance_valid(arena), "Arena failed to open from the real main menu")
	if not is_instance_valid(arena):
		quit(1)
		return
	arena.set_physics_process(false)
	arena.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			effects.append(str(node.get_meta("vfx_id"))))
	check(arena.loaded_npcs.size() == 7, "Missing NPC")
	check(arena.enemy_picker.item_count == 10, "Missing opponent")
	check(arena.hero_player.has_animation("Heavy_Attack"), "Combat Er Tostik is missing")
	var enemy_clips := 0
	for index in arena.ENEMY_IDS.size():
		arena.select_enemy(index)
		var id: String = arena.ENEMY_IDS[index]
		check(arena.foe.player != null, id + " failed to load as an animated model")
		if not arena.foe.player:
			continue
		for clip_index in arena.attack_choices.size():
			arena.selected_attack = clip_index + 1
			arena.retry_fight()
			await process_frame
			var clip: String = arena.attack_choices[clip_index]
			effects.clear()
			arena.start_enemy_strike(arena.foe)
			check(arena.foe.player.current_animation == clip, id + "/" + clip + " not playing")
			var expected: Dictionary = {}
			for cue: Dictionary in arena.active_track.cues:
				expected[cue.effect] = int(expected.get(cue.effect, 0)) + 1
			# This position checks the fixed timeline without the player's death interrupting it.
			arena.inv = 100.0
			for frame in range(ceili(float(arena.active_track.duration_seconds) * 120.0) + 2):
				arena.step_fight(1.0 / 120)
			for effect: String in expected:
				check(effects.count(effect) == expected[effect],
					id + "/" + clip + " missed or duplicated " + effect)
			enemy_clips += 1
	var npc_clips := 0
	for index in arena.NPCS.size():
		arena.select_npc(index)
		var id: String = arena.NPCS.keys()[index]
		var player: AnimationPlayer = arena.loaded_npcs[id].player
		check(is_instance_valid(player), id + " has no AnimationPlayer")
		if not player:
			continue
		check(arena.npc_animation_picker.item_count == player.get_animation_list().size(), id + " clip selector incomplete")
		arena.play_npc()
		check(player.current_animation == arena.NPCS[id], id + " has the wrong preview animation")
		for clip_index in arena.npc_animation_picker.item_count:
			arena.npc_animation_picker.select(clip_index)
			arena.play_npc()
			var npc_clip: String = arena.npc_animation_picker.get_item_text(clip_index)
			check(player.current_animation == npc_clip, id + "/" + npc_clip + " not playing")
			npc_clips += 1
	arena.select_npc(arena.NPCS.keys().find("koltausar"))
	effects.clear()
	arena.play_npc()
	arena.npc_cues.sample(1.2)
	check("npc_wave" in effects, "Koltausar's water VFX did not play")
	for id: String in ["zhelayak", "sakkulak", "tolagay"]:
		arena.select_npc(arena.NPCS.keys().find(id))
		effects.clear()
		arena.play_npc()
		arena.npc_cues.sample(.8)
		check("npc_rescue" in effects, id + " did not play rescue VFX")
	await test_combat()
	var npc_count: int = arena.loaded_npcs.size()
	arena.exit(false)
	await process_frame
	check(main.current == "menu" and main.combat_arena == null, "Escape did not restore the menu")
	check(JSON.stringify(game.data) == before, "Arena modified persistent campaign progress")
	print("COMBAT ARENA: %d enemy clips, %d NPC models, %d NPC clips, %d failures" %
		[enemy_clips, npc_count, npc_clips, failures.size()])
	quit(0 if failures.is_empty() else 1)


func test_combat() -> void:
	var index: int = arena.ENEMY_IDS.find("zheztyrnak")
	arena.select_enemy(index)
	arena.hero.position = Vector3(0, 0, .65)
	var opponent = arena.foe
	arena.start_enemy_strike(opponent)
	for frame in 180:
		arena._physics_process(1.0 / 120)
	check(arena.hp == 61, "TripleSlash should hit exactly three times")
	arena.select_enemy(index)
	arena.hero.position = Vector3(0, 0, .65)
	arena.start_enemy_strike(arena.foe)
	for frame in 23:
		arena._physics_process(1.0 / 120)
	check(arena.hp == 100, "A warning dealt damage before the first hit window")
	arena.start_dash(Vector3.RIGHT)
	for frame in 85:
		arena._physics_process(1.0 / 120)
	check(arena.hp == 100 and "dodge_dust" in effects, "Dodge did not evade the marked area")

	arena.select_enemy(arena.ENEMY_IDS.find("su_perisi"))
	arena.hero.position = Vector3(0, 0, 2.6)
	arena.start_enemy_strike(arena.foe)
	for frame in 71:
		arena._physics_process(1.0 / 120)
	check(arena.hp == 100, "WaterBolt damaged the player before the projectile arrived")
	for frame in 75:
		arena._physics_process(1.0 / 120)
	check(arena.hp == 87, "The traveling WaterBolt did not hit once")
	arena.select_enemy(index)
	arena.hero.position = Vector3.ZERO
	arena.foe.body.position = Vector3.LEFT * 1.5
	arena.update_camera(1.0)
	var motion := InputEventMouseMotion.new()
	motion.position = arena.camera.unproject_position(arena.foe.body.position)
	root.push_input(motion, true)
	var before: Vector3 = arena.hero.position
	arena.step_player(.08, Vector3.BACK, false, arena.cursor_aim())
	check(arena.hero.position.z > before.z and (-arena.hero.basis.z).dot(Vector3.LEFT) > .95,
		"WASD direction overrode the projected cursor aim")
	arena.hero.position = Vector3.ZERO
	arena.start_attack(Vector3.RIGHT)
	check(arena.swing_zone.visible and arena.foe.hp == arena.OPPONENT_HP,
		"The attack area should appear before damage")
	effects.clear()
	run_player_action(Vector3.RIGHT)
	check(arena.foe.hp == arena.OPPONENT_HP and arena.crit_charge == 0,
		"Enemy outside the sword sector took damage")
	check("hero_sword" in effects, "The sword animation lost its VFX cue")
	for swing in 4:
		arena.start_attack(Vector3.RIGHT)
		run_player_action(Vector3.LEFT)
		check(arena.foe.hp == arena.OPPONENT_HP - (swing + 1) * 10 and arena.crit_charge == (swing + 1) * 25,
			"Steering or single-hit damage failed on swing %d" % swing)
	check(arena.crit_bar.value == 100 and arena.foe_hp_bar.value == 60,
		"Critical meter or opponent HP bar did not reflect the hit results")
	arena.start_attack(Vector3.RIGHT)
	run_player_action(Vector3.RIGHT)
	check(arena.crit_charge == 100 and arena.foe.hp == 60,
		"Missing a critical swing spent the charge")
	if rendered:
		await create_timer(.95).timeout
	arena.start_attack(Vector3.LEFT)
	while arena.action_time < arena.damage_from:
		arena.step_player(1.0 / 120, Vector3.ZERO, false, Vector3.LEFT)
	check(arena.foe.hp == 40 and arena.crit_charge == 0 and arena.crit_bar.value == 0,
		"Critical hit did not deal double damage or spend its charge")
	check(arena.within_swing(arena.foe.body.position) and not arena.within_swing(Vector3.RIGHT),
		"Sword sector does not match the locked attack direction")
	arena.step_player(.16, Vector3.ZERO, false, Vector3.RIGHT)
	check(arena.swing_zone.visible and arena.foe.hp == 40,
		"The attack area must linger without further damage")
	if rendered:
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
		var shot := root.get_texture().get_image().save_png("res://test_shots/combat_critical.png")
		check(shot == OK, "Critical hit screenshot failed")
	run_player_action()
	motion.position = arena.camera.unproject_position(Vector3.RIGHT * 1.5)
	root.push_input(motion, true)
	effects.clear()
	var heavy := InputEventKey.new()
	heavy.physical_keycode = KEY_C
	heavy.pressed = true
	root.push_input(heavy, true)
	check(arena.action == "Heavy_Attack" and arena.swing_zone == arena.heavy_zone,
		"C did not start the heavy attack with its circular zone")
	run_player_action()
	check(arena.foe.hp == 20 and "hit_sparks" in effects and "heavy_shock" in effects,
		"Heavy attack did not hit behind the hero with synchronized VFX")
	arena.begin_action("Heavy_Attack", 1.3)
	run_player_action()
	check(arena.foes.is_empty() and arena.foe.hp == 0, "Opponent did not enter its death state")
	arena.retry_fight()
	check(arena.foe.hp == arena.OPPONENT_HP and arena.hp == 100 and arena.crit_charge == 0,
		"Restart did not restore the combatants and their meters")
	arena.take_arena_damage(100)
	check(arena.hp == 0 and arena.hero_player.current_animation == "Death", "Player defeat did not play Death")
	var restart := InputEventKey.new()
	restart.keycode = KEY_R
	restart.pressed = true
	arena._unhandled_input(restart)
	check(arena.hp == 100, "R did not restore the player's health")

	if rendered:
		await create_timer(1.65).timeout
		arena.hero.position = Vector3(0, 0, .95)
		arena.start_enemy_strike(arena.foe)
		arena.step_fight(.31)
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
		var output := root.get_texture().get_image().save_png("res://test_shots/combat_arena.png")
		check(output == OK, "Arena screenshot failed")


func run_player_action(aim := Vector3.ZERO) -> void:
	for frame in 240:
		if arena.action.is_empty():
			return
		arena.step_player(1.0 / 120, Vector3.ZERO, false, aim)
	check(false, "Player action did not finish")
