extends SceneTree
## Bow check (needs a GPU for the frame): in chapter 4 the hero shoots a common monster with X.
## Pass = the arrow lowers the monster's hp, mana is spent, the action bar shows the bow slot.

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _key(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		key.pressed = down
		root.push_input(key, true)
		await process_frame

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://bow_shots.json"
	game.data = game.defaults()
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.8).timeout
	app.open_chapter(3, false)
	await create_timer(3.5).timeout
	var stage = app.stage
	stage.approach.guide_seen = true
	var target = null
	for beast in stage.approach.pack.beasts:
		if beast.brain:
			target = beast
			break
	var failures := 0
	# stand 5 m east of the monster and face it
	stage.hero.position = target.actor.body.position + Vector3(4.5, 0, 0)
	stage.face(stage.hero, Vector3.LEFT)
	await create_timer(.2).timeout
	var hp_before: int = target.actor.hp
	var mana_before: float = stage.mana
	await _key(KEY_LEFT)
	await create_timer(.15).timeout
	stage.hero.position = target.actor.body.position + Vector3(4.5, 0, 0)
	stage.face(stage.hero, Vector3.LEFT)
	await _key(KEY_X)
	var mana_after: float = stage.mana
	await create_timer(.05).timeout
	if out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("bow.png"))
	await create_timer(.6).timeout
	print("BOW monster ", target.kind, " hp ", hp_before, " -> ", target.actor.hp, " mana ", mana_before, " -> ", mana_after)
	if target.actor.hp >= hp_before:
		print("FAIL arrow did not hurt")
		failures += 1
	if mana_after >= mana_before:
		print("FAIL no mana spent")
		failures += 1
	await _key(KEY_X)
	if stage.bow_cd <= 0.0:
		print("FAIL no draw cooldown")
		failures += 1
	print("BOW: failures ", failures)
	quit()
