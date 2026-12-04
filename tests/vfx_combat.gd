extends SceneTree
## Run against the real main scene and an isolated save.

var failures: Array[String] = []
var world: Node3D


func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	run.call_deferred()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr(message)


func count_effect(id: String) -> int:
	var count := 0
	for child in world.fx_root.get_children():
		if child.get_meta("vfx_id", "") == id and not child.is_queued_for_deletion():
			count += 1
	return count


func screenshot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await create_timer(.08, true, false, true).timeout
	world.main.hide_screens()
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
	var image := root.get_texture().get_image()
	expect(image.save_png("res://test_shots/vfx_" + name + ".png") == OK, "Screenshot failed: " + name)


func aim_at(x: float, z: float) -> void:
	world.cam.position = Vector3(x, 8, z + 8)
	world.torch.position = Vector3(x, 3.2, z)
	world.cam.look_at(Vector3(x, 1, z))


func run() -> void:
	seed(42072)
	var game := root.get_node("Game")
	game.save_path = "user://save_test_vfx_integration.json"
	game.data = game.defaults()
	game.data.sound = false
	var main := (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	world = main.world
	main.nick_edit.text = "VFX Tester"
	main.start_solo(false)
	main.choose_gate(0)
	expect(world.running and world.me != null and not world.enemies.is_empty(), "Solo gate failed to start")
	if not failures.is_empty():
		quit(1)
		return
	main.boon_pending = 0
	main.pick_boon("iron")
	world.set_process(false)
	await create_timer(1.8).timeout
	var hero = world.me
	var foe = world.enemies.values()[0]
	var position: Vector2 = main.safe_near(foe.x, foe.z, 1.12)
	hero.x = position.x
	hero.z = position.y
	hero.node.position = Vector3(hero.x, 0, hero.z)
	hero.ang = atan2(foe.x - hero.x, foe.z - hero.z)
	hero.node.rotation.y = hero.ang
	foe.hp = 250.0
	foe.maxhp = 250.0
	aim_at(hero.x, hero.z)

	world.use_ability("lmb")
	expect(count_effect("hero_sword") == 1, "Solo basic strike did not emit one arc")
	expect(foe.hp < 250.0, "Strike did not hit the nearby enemy")
	expect(count_effect("hit_sparks") > 0, "Confirmed hit lacked sparks")
	await screenshot("sword")
	for combo in range(1, 4):
		hero.atk = 0.0
		world.use_ability("lmb")
		expect(hero.combo == combo, "Incorrect combo step %d" % combo)
	expect(count_effect("hero_reverse") == 1, "Reverse strike missing")
	expect(count_effect("hero_finish") == 2, "Finisher arcs missing")

	world.do_dash()
	expect(hero.dash_t > 0 and count_effect("dodge_dust") == 1, "Dash dust missing")
	world.do_dash()
	expect(count_effect("dodge_dust") == 1, "Dash cooldown spawned extra dust")
	hero.dash_t = 0.0
	hero.inv = 0.0
	world.boons["guard"] = 1
	world.take_damage(10.0)
	expect(count_effect("block_spark") == 1, "Guard did not emit one block spark")

	hero.hp = game.max_hp() * 0.55
	var hp_before: float = hero.hp
	world.drink()
	expect(hero.hp > hp_before and count_effect("healing") == 1, "Potion healing effect missing")
	world.heal_area(hero.x, hero.z, 2.0, 0.2)
	expect(count_effect("healing") == 1, "Full health emitted a duplicate heal")
	hero.hp = game.max_hp() * 0.55
	world.heal_area(hero.x, hero.z, 2.0, 0.2)
	expect(count_effect("healing") == 2, "Area heal did not emit VFX")
	world.set_downed(hero, true)
	world.hero_revived(hero.peer)
	expect(not hero.downed and count_effect("npc_rescue") == 1, "Co-op revive event did not emit rescue VFX")
	world.ult = 100.0
	world.use_ult()
	expect(count_effect("heavy_shock") == 1, "Ultimate shockwave missing")

	world.floor_n = 3
	world.host_new_floor()
	await create_timer(1.5).timeout
	var boss = world.boss()
	expect(boss != null, "Boss floor did not spawn a boss")
	if boss == null:
		quit(1)
		return
	hero = world.me
	position = main.safe_near(boss.x, boss.z, 5.0)
	hero.x = position.x
	hero.z = position.y
	hero.node.position = Vector3(hero.x, 0, hero.z)
	aim_at(boss.x, boss.z)

	world.enemy_windup(boss.id, 0.55)
	expect(count_effect("warn_disk") == 1, "Melee windup circle missing")
	boss.skills = {"charge": 0.0}
	world.boss_ai(boss, 0.01, 5.0, hero)
	expect(boss.mode == "tele" and count_effect("warn_charge") == 1, "Charge telegraph missing")
	var middle := Vector3((boss.x + hero.x) * 0.5, 0.0, (boss.z + hero.z) * 0.5)
	world.cam.position = middle + Vector3(boss.cdz * 9.0, 10.0, -boss.cdx * 9.0)
	world.cam.look_at(middle + Vector3.UP)
	world.torch.position = middle + Vector3.UP * 3.2
	await screenshot("charge")
	world.boss_ai(boss, 0.76, 5.0, hero)
	expect(boss.mode == "charge" and count_effect("bull_charge") == 1, "Charge onset dust missing")
	boss.mode = "chase"
	boss.skills = {"wave": 0.0}
	world.boss_ai(boss, 0.01, 5.0, hero)
	expect(world.waves.size() == 1 and count_effect("heavy_shock") == 1, "Boss wave missing gameplay ring or VFX")
	boss.skills = {"summon": 0.0}
	var previous_enemies: int = world.enemies.size()
	world.boss_ai(boss, 0.01, 5.0, hero)
	expect(world.enemies.size() > previous_enemies and count_effect("albasty_summon") == 1, "Summon VFX or spawned enemies missing")
	boss.hp = boss.maxhp * 0.49
	boss.skills = {}
	world.boss_ai(boss, 0.01, 5.0, hero)
	expect(boss.enraged and count_effect("dulei_rage") == 1, "Boss rage missing")
	await screenshot("boss")
	world.clear_level()
	await process_frame
	await process_frame
	for child in world.fx_root.get_children():
		expect(not child.has_meta("vfx_id"), "Floor transition left pack VFX: " + str(child.get_meta("vfx_id", "")))
	print("QARA VFX INTEGRATION: %d failures" % failures.size())
	quit(0 if failures.is_empty() else 1)
