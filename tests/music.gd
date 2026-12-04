extends SceneTree
## Music: recorded tracks load, the director moves explore → battle → boss, stingers duck the loop.

var fails := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)
	else:
		print("ok: ", what)

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	await process_frame
	await process_frame
	var sfx = root.get_node("Sfx")
	await create_timer(.3).timeout
	for key in ["menu", "dungeon", "battle", "boss"]:
		check(sfx.tracks.has(key) and not (sfx.tracks[key] is AudioStreamWAV and key != "x"), "recorded track " + key)
	check(sfx.stingers.has("rescue") and sfx.stingers.has("fanfare"), "stingers loaded")
	check(sfx.tracks.dungeon.loop, "ambient loops")
	var game := root.get_node("Game")
	game.save_path = "user://music_test.json"
	game.data = game.defaults()
	game.data.sound = true
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	current_scene = app
	await create_timer(.5).timeout
	check(sfx.cur_track == "menu", "menu music (got %s)" % sfx.cur_track)
	app.open_chapter(2, false)
	await create_timer(2.6).timeout
	var chapter = app.stage
	await create_timer(.5).timeout
	check(sfx.cur_track == "dungeon", "explore → ambient (got %s)" % sfx.cur_track)
	# walk the hero next to a beast
	var route = chapter.approach
	var body: Node3D = null
	for group in route.groups:
		for patrol in group:
			if patrol.actor.hp > 0 and is_instance_valid(patrol.actor.body):
				body = patrol.actor.body
				break
		if body: break
	check(body != null, "found a patrol")
	if body:
		chapter.hero.global_position = body.global_position + Vector3(2, 0, 0)
		await create_timer(.8).timeout
		check(sfx.cur_track == "battle", "enemy near → battle (got %s)" % sfx.cur_track)
		chapter.hero.global_position = body.global_position + Vector3(40, 0, 0)
		await create_timer(5.0).timeout
		check(sfx.cur_track == "dungeon", "enemy gone → ambient again (got %s)" % sfx.cur_track)
	chapter.encounter_started = true
	chapter.foe.body.visible = true
	await create_timer(.8).timeout
	check(sfx.cur_track == "boss", "boss hall → boss (got %s)" % sfx.cur_track)
	sfx.play_stinger("rescue")
	await create_timer(1.5).timeout
	check(sfx.stinger.playing and sfx.music.volume_db < float(sfx.gains.boss) - 8.0, "stinger ducks the loop (%.1f dB)" % sfx.music.volume_db)
	print("music test: %d failures" % fails)
	quit(fails)
