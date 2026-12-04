extends SceneTree
## Дешифровка: rune stones teach the key, the panel takes letters, a wrong word keeps right letters, the right word opens the chest.
## Usage: godot --headless --path . --script res://tests/cipher.gd   (GPU run with `-- <out_dir>` also saves a screenshot)
var failures := 0

func expect(ok: bool, title: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", title)

func _initialize() -> void:
	root.get_node("Game").expeditions_enabled = false  # these checks cover the lower routes
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1280, 720)
	var game := root.get_node("Game")
	game.save_path = "user://cipher_test.json"
	game.data = game.defaults()
	game.data.lang = 0
	game.data.sound = false
	game.data.chapter = 7
	var app: Node = (load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene).instantiate()
	root.add_child(app)
	await create_timer(.5).timeout
	for index in [2, 3, 4, 5, 6]:
		app.open_chapter(index, false)
		await create_timer(2.6).timeout
		var stage = app.stage
		var route = stage.approach
		var cipher = route.cipher
		expect(cipher != null and cipher.stones.size() == 3, "chapter %d has three rune stones" % index)
		expect(not cipher.solved, "chapter %d cipher starts sealed" % index)
		# walking up to every stone reveals the whole key
		for stone in cipher.stones:
			stage.hero.position = Vector3(stone.node.position.x, 3.2, stone.node.position.z + 1.2)
			await create_timer(.15).timeout
		expect(cipher.known.size() == cipher.letters.size(), "chapter %d stones taught the whole key (%d/%d)" % [index, cipher.known.size(), cipher.letters.size()])
		# the chest opens the panel instead of the lid
		var at: Vector3 = route._point(route.data.cache)
		stage.hero.position = Vector3(at.x, 3.2, at.z + 1.0)
		await create_timer(.2).timeout
		stage.interact()
		await create_timer(.2).timeout
		expect(cipher.is_open() and stage.reading, "chapter %d F at the chest opens the decode panel" % index)
		if index == 2 and args.size() > 0:
			cipher.place(cipher.answer[0])
			await create_timer(.6).timeout
			root.get_texture().get_image().save_png(args[0].path_join("cipher-panel.png"))
			cipher.chosen.fill("")
			cipher.selected = 0
		# a wrong word: every letter shifted keeps nothing / keeps right ones
		var wrong: String = cipher.answer.reverse()
		for ch in wrong:
			cipher.place(ch)
		expect(not cipher.solved, "chapter %d wrong word does not open" % index)
		for i in cipher.answer.length():
			if cipher.chosen[i] != "":
				expect(cipher.chosen[i] == cipher.answer[i], "chapter %d only right letters stay" % index)
		var gold_before: int = game.data.gold
		for i in cipher.answer.length():
			if cipher.chosen[i] == "":
				cipher.selected = i
				cipher.place(cipher.answer[i])
		expect(cipher.solved, "chapter %d right word solves the cipher" % index)
		await create_timer(2.2).timeout
		expect(not cipher.is_open() and not stage.reading, "chapter %d panel closes after solving" % index)
		expect(route.cache.is_active() and game.data.gold >= gold_before + 35, "chapter %d chest opened with the reward" % index)
		stage.closed.emit(false)
		await create_timer(.4).timeout
	print("CIPHER: %d failures" % failures)
	quit(1 if failures else 0)
