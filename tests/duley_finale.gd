extends SceneTree
## Chapter 7: Duley Zhyn finale — allies in the hall, 30 HP boss, «Рикошет» roll-reflect,
## phase two with Tolagay's help, victory scene and exit to the lobby.
## Run: godot --path . --max-fps 120 --script res://tests/duley_finale.gd

var failures := 0
var main: Node
var vfx: Array[String] = []


func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	run.call_deferred()


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func walk(ch: Node3D, point: Vector3) -> void:
	for frame in 420:
		var offset: Vector3 = point - ch.hero.position
		if offset.length() <= .1:
			ch.update_camera(1.0)
			return
		ch.step_player(1.0 / 100, offset.normalized(), true)
	expect(false, "Chapter 7 route blocked at %s toward %s" % [ch.hero.position, point])


func screenshot(name: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
	var result := root.get_texture().get_image().save_png("res://test_shots/chapter7_" + name + ".png")
	expect(result == OK, "Screenshot failed: " + name)


func run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://save_test_chapter7.json"
	var legacy: Dictionary = game.defaults()
	legacy.freed = ["zhelayak", "koltausar", "sakkulak", "tolagay"]
	legacy.chapter = 6
	legacy.lang = 0
	legacy.sound = false
	var save_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	save_file.store_string(JSON.stringify(legacy))
	save_file.close()
	game.load_save()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.nick_edit.text = "Final Boss"
	main.start_solo()
	var ch: Node3D = main.duley_finale
	expect(is_instance_valid(ch), "Chapter-6 save did not open Chapter 7")
	if not is_instance_valid(ch):
		quit(1)
		return
	ch.set_physics_process(false)
	ch.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			vfx.append(str(node.get_meta("vfx_id"))))
	expect(ch.enemy_id == "duley_zhyn" and ch.foe.player and ch.foe.player.has_animation("FireWave"),
		"Chapter 7 did not load Duley Zhyn")
	expect(ch.foe.hp == ch.BOSS_HP, "Boss did not start with %d HP" % ch.BOSS_HP)
	expect(ch.allies.size() == 4, "Freed batyrs missing from the hall: %s" % [ch.allies.keys()])
	for id: String in ch.allies:
		expect(ch.allies[id].player and ch.allies[id].player.has_animation("Thank"), "No Thank clip: " + id)
	expect(not ch.walkable(ch.BRAZIERS[0], .32), "Brazier was walkable")
	await create_timer(2.0).timeout
	await screenshot("entry")
	walk(ch, Vector3(0, 0, 1.0))
	ch.step_fight(.02)
	expect(ch.encounter_started, "Entering the hall did not start the fight")
	ch.start_enemy_strike(ch.foe)
	for frame in 40:
		ch._physics_process(1.0 / 120)
	await screenshot("fight")
	# Рикошет: a contact rolled through bounces back for 1 damage and never hurts the hero.
	ch.retry_fight()
	walk(ch, Vector3(0, 0, 1.0))
	ch.step_fight(.02)
	ch.foe.recover = 9.0
	ch.hp = ch.MAX_HP
	ch.action = "Dodge_Roll"
	ch.action_time = .4
	ch.contact_checks.append({"origin": Transform3D(Basis.IDENTITY, ch.hero.position), "shape": "disk",
		"radius": 1.0, "angle": 360.0, "width": .8, "duration": .5, "elapsed": 0.0, "travel": 0.0, "hit": false})
	var before: int = ch.foe.hp
	ch.tick_contacts(.02)
	expect(ch.foe.hp == before - ch.RICOCHET_DAMAGE and ch.hp == ch.MAX_HP and ch.ricochets == 1
		and "block_spark" in vfx and "Рикошет" in ch.hint.text, "Roll did not ricochet the attack")
	ch.action = ""
	# Phase two at 15 HP: rage, Tolagay's scripted strike, faster attacks.
	ch.foe.hp = ch.PHASE_HP
	ch.step_fight(.02)
	expect(ch.phase_two and "dulei_rage" in vfx and "heavy_shock" in vfx
		and ch.foe.hp == ch.PHASE_HP - ch.TOLAGAY_DAMAGE, "Phase two did not start with Tolagay's help")
	expect(ch.tolagay_ready, "Scripted Tolagay strike used up the player's E")
	expect(ch.foe.recover <= ch.PHASE_RECOVER, "Phase two did not speed up the boss")
	await screenshot("phase2")
	for attempt in 30:
		if ch.foe.hp <= 0:
			break
		ch.hp = ch.MAX_HP
		ch.foe.attack_time = -1.0
		ch.foe.recover = 9.0
		walk(ch, ch.foe.body.position + (ch.hero.position - ch.foe.body.position).normalized() * .9)
		ch.face(ch.hero, ch.foe.body.position - ch.hero.position)
		ch.begin_action("Heavy_Attack", 1.12)
		for frame in 165:
			ch.step_player(1.0 / 120, Vector3.ZERO, false)
			ch.foe.recover = 9.0
	await create_timer(.92).timeout
	expect(ch.foe.hp <= 0 and ch.victory and ch.gate_open, "Duley Zhyn was not defeated")
	expect(ch.action == "Victory", "Er Tostik did not play the victory pose")
	await create_timer(1.5).timeout
	await screenshot("victory")
	walk(ch, Vector3(0, 0, -1.0))
	walk(ch, ch.EXIT_MARK)
	key(KEY_F)
	await process_frame
	expect(main.duley_finale == null and main.current == "lobby" and game.data.chapter == 7,
		"Chapter 7 exit did not save completion and return to the lobby")
	print("CHAPTER SEVEN: %d failures; effects = %s" % [failures, vfx])
	quit(0 if failures == 0 else 1)
