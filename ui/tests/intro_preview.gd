extends SceneTree
## Renders the launch sequence (studio logo -> title -> intro video -> menu) for review:
## godot --script res://ui/tests/intro_preview.gd -- --screenshots=/absolute/dir

var out_dir := ""
var checks := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshots="):
			out_dir = arg.substr("--screenshots=".length())
	var headless := DisplayServer.get_name() == "headless"
	var game: Node = root.get_node("Game")
	var original_path: String = game.save_path
	var original_data: Dictionary = game.data.duplicate(true)
	game.save_path = "user://save_intro_preview.json"
	game.data = game.defaults()
	game.data.sound = false
	var campaign: Node = (load("res://ui/integration/campaign_ui.tscn") as PackedScene).instantiate()
	root.add_child(campaign)
	await create_timer(1.2).timeout
	_check(campaign.menu_view.is_splash_visible(), "Launch starts with the Baursak Overflow logo")
	await _shot("30_splash")
	await create_timer(2.8).timeout
	_check(campaign.menu_view._screen == "title" and not campaign.menu_view.is_splash_visible(), "Studio logo leads to the Qara Qaqpa title artwork")
	await _shot("31_title")
	_check(not campaign.menu_view._language_hits["kk"].visible, "Language chips are folded into the Тіл button")
	campaign.menu_view._toggle_languages()
	await create_timer(0.4).timeout
	_check(campaign.menu_view._language_hits["ru"].visible, "Тіл opens the language chips")
	await _shot("31a_title_languages_open")
	campaign.menu_view._select_language("ru")
	await create_timer(0.6).timeout
	_check(not campaign.menu_view._language_hits["ru"].visible, "Choosing a language folds the chips back")
	_check(int(game.data.lang) == 1 and campaign.menu_view._screen == "title", "Title language choice is saved and stays on the title")
	await _shot("31b_title_ru")
	campaign.menu_view._select_language("kk")
	campaign.menu_view._buttons[0].pressed.emit()
	await create_timer(2.6).timeout
	_check(campaign.menu_view._screen == "intro", "Title Start plays the story intro")
	var player: VideoStreamPlayer = campaign.menu_view._page.get_node_or_null("IntroVideo")
	_check(player != null and player.is_playing(), "Intro video is playing")
	await _shot("32_intro_a")
	await create_timer(6.0).timeout
	await _shot("33_intro_b")
	campaign.menu_view._finish_intro()
	await create_timer(1.2).timeout
	_check(campaign.menu_view._screen == "menu" and campaign.screen_id == "menu", "Skipping the intro opens the main menu")
	await _shot("34_menu_after_intro")
	campaign.menu_view.show_title()
	await create_timer(0.2).timeout
	campaign.menu_view._buttons[0].pressed.emit()
	await create_timer(0.3).timeout
	_check(campaign.menu_view._screen == "menu", "Intro plays only once per launch")
	campaign.queue_free()
	await process_frame
	game.save_path = original_path
	game.data = original_data
	print("INTRO_PREVIEW: %d checks, %d failures%s" % [checks, failed, " (headless, no frames)" if headless else ""])
	quit(0 if failed == 0 else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
	print(("PASS " if condition else "FAIL ") + label)

func _shot(name: String) -> void:
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image != null and not image.is_empty():
		image.save_png(out_dir.path_join(name + ".png"))
