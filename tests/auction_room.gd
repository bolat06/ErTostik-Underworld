extends SceneTree
## Auction between chapters 4 and 5: the 3D bazaar opens the UI team's auction screen
## (haggling, purchases, «Арик-марик-шарик»), gold and relics are saved once, the Golden Key
## opens the chest, and the relics work in Chapter 5 (amulet, boots, boss gold, HUD).
## Run: godot --path . --max-fps 120 --script res://tests/auction_room.gd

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


func walk(room: Node3D, point: Vector3) -> void:
	for frame in 420:
		var offset: Vector3 = point - room.hero.position
		if offset.length() <= .1:
			room.update_camera(1.0)
			return
		room.step_player(1.0 / 100, offset.normalized(), true)
	expect(false, "Auction route blocked at %s toward %s" % [room.hero.position, point])


func screenshot(name: String) -> void:
	await process_frame
	await process_frame
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://test_shots"))
	var result := root.get_texture().get_image().save_png("res://test_shots/auction_" + name + ".png")
	expect(result == OK, "Screenshot failed: " + name)


func run() -> void:
	var game := root.get_node("Game")
	game.save_path = "user://save_test_auction.json"
	var legacy: Dictionary = game.defaults()
	legacy.freed = ["zhelayak", "koltausar"]
	legacy.chapter = 4
	legacy.gold = 160
	legacy.lang = 0
	legacy.sound = false
	var save_file := FileAccess.open(game.save_path, FileAccess.WRITE)
	save_file.store_string(JSON.stringify(legacy))
	save_file.close()
	game.load_save()
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.nick_edit.text = "Auction Test"
	main.start_solo()
	var room: Node3D = main.auction_room
	expect(is_instance_valid(room), "Chapter-4 save did not open the auction")
	if not is_instance_valid(room):
		quit(1)
		return
	room.set_physics_process(false)
	room.effects.child_entered_tree.connect(func(node: Node):
		if node.has_meta("vfx_id"):
			vfx.append(str(node.get_meta("vfx_id"))))
	expect(not game.data.items.has("auction"), "Bare entry prematurely marked the auction as completed")
	expect(room.aldar_player and room.aldar_player.has_animation("Trick"), "Aldar Kose model/animation missing")
	expect(room.bai_player and room.bai_player.has_animation("CountCoins"), "Bai model/animation missing")
	expect("аукцион" in room.hint.text.to_lower(), "Secret word Аукцион not on screen")
	expect(room.bar and room.bar.gold_label.text == "160", "HUD gold counter missing")
	expect(room.bar.slots.zhelayak.lock.visible == false and room.bar.slots.sakkulak.lock.visible,
		"Ally icons do not show locked / ready")
	expect(not room.walkable(room.TABLES[0], .32) and not room.walkable(room.BAI, .32), "Table/trader walkable")
	await create_timer(1.5).timeout
	await screenshot("entry")
	# Locked chest before the key.
	walk(room, Vector3(0, 0, 2.4))
	walk(room, Vector3(-1.7, 0, 2.4))
	key(KEY_F)
	expect(not game.data.items.has("chest_opened") and game.data.gold == 160, "Chest opened without the key")
	# The auction screen.
	walk(room, Vector3(0, 0, 0))
	walk(room, Vector3(-1.0, 0, -1.2))
	key(KEY_F)
	var shop: Control = room.shop
	expect(room.shopping() and shop.gold == 160, "F at the Bai did not open the auction screen")
	key(KEY_W)
	shop._bargain()
	for line in 6:
		shop._next_line()
	expect(shop.discount, "Haggling did not give the discount")
	shop._buy("key")
	shop._buy("horn")
	expect(game.data.gold == 160 - 63 - 42 and game.data.items.has("key") and game.data.items.has("horn"),
		"Purchases were not saved once: gold %d, items %s" % [game.data.gold, game.data.items])
	shop._buy("horn")
	expect(game.data.gold == 55, "A relic was sold twice")
	await screenshot("shop")
	shop._show_minigame()
	shop._start_round()
	expect(game.data.gold == 5, "Арик-марик-шарик entry was not charged once")
	await create_timer(2.2).timeout
	expect(shop.mini.phase == "choose", "Bags did not stop shuffling")
	shop.mini._choose(0)
	expect(shop.mini.phase == "result", "Choosing a bag did not resolve the round")
	await create_timer(.3).timeout
	expect(game.data.gold == shop.gold, "Gold out of sync after the mini-game: %d vs %d" % [game.data.gold, shop.gold])
	await screenshot("minigame")
	key(KEY_ESCAPE)
	await process_frame
	key(KEY_ESCAPE)
	await process_frame
	expect(not room.shopping() and main.auction_room == room, "Esc did not close the auction screen (or left the room)")
	# The Golden Key opens the chest once.
	var gold: int = game.data.gold
	walk(room, Vector3(0, 0, 0))
	walk(room, Vector3(0, 0, 2.4))
	walk(room, Vector3(-1.7, 0, 2.4))
	key(KEY_F)
	expect(game.data.items.has("chest_opened") and not game.data.items.has("key")
		and game.data.gold == gold + room.CHEST_GOLD, "Golden Key did not open the chest")
	key(KEY_F)
	expect(game.data.gold == gold + room.CHEST_GOLD, "Chest paid twice")
	walk(room, Vector3(0, 0, 0))
	walk(room, room.EXIT_MARK)
	key(KEY_F)
	await process_frame
	var ch: Node3D = main.sakkulak_secret
	expect(main.auction_room == null and is_instance_valid(ch), "Auction exit did not open Chapter 5")
	if is_instance_valid(ch):
		ch.set_physics_process(false)
		game.data.items.append_array(["amulet", "boots"])
		ch.hp = ch.MAX_HP
		ch.take_arena_damage(15)
		expect(ch.hp == ch.MAX_HP - 12, "Киелі тұмар did not soften the blow")
		expect(is_equal_approx(ch.speed_bonus(), 1.2 * 1.15), "Жел етік did not speed up Er Tostik")
		gold = game.data.gold
		ch.reward_gold()
		ch.reward_gold()
		expect(game.data.gold >= gold + ch.BOSS_GOLD and game.data.gold <= gold + ch.BOSS_GOLD + 5,
			"Boss gold was not paid exactly once")
		ch.refresh_bar()
		expect(ch.bar.gold_label.text == str(game.data.gold), "HUD gold did not update")
	key(KEY_ESCAPE)
	await process_frame
	print("AUCTION: %d failures; effects = %s" % [failures, vfx])
	quit(0 if failures == 0 else 1)
