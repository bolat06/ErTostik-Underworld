extends CanvasLayer
## Game menus in one style.
##   mode "pause" (Esc): Continue · Stop (to the main menu) · Restart chapter · Quit game,
##                       with volume / camera-shake settings and the key list underneath.
##   mode "death":       Restart (from the last checkpoint) · Exit (to the main menu).
## Arrow keys / W S move between buttons, Enter or Space presses, Esc = Continue (pause only).

# Qara Qaqpa palette (visual only; actions below are unchanged)
const GOLD := Color("#b7ff37")
const INK := Color("#f4e8c8")
const DEEP := Color("#041a1b")
const PANEL := Color("#073532")
const LINE := Color("#28635b")
const RED := Color("#e5484d")
const UiStyle = preload("res://ui/integration/palette.gd")

var chapter: Node
var mode := "pause"
var panel: PanelContainer
var buttons: Array[Button] = []
var dim: ColorRect


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	dim = ColorRect.new()
	dim.color = Color(.25, 0, 0, .0) if mode == "death" else Color(0, 0, 0, .0)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(DEEP, .97)
	style.border_color = Color(RED, .8) if mode == "death" else Color(GOLD, .6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	style.anti_aliasing = true
	style.shadow_color = Color(0, 0, 0, .6)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0, 8)
	style.content_margin_left = 40
	style.content_margin_right = 40
	style.content_margin_top = 26
	style.content_margin_bottom = 30
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 11)
	column.custom_minimum_size.x = 400
	panel.add_child(column)
	var kicker := Label.new()
	kicker.text = "QARA QAQPA · ЕР ТӨСТІК"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 12)
	kicker.add_theme_color_override("font_color", Color(RED, .9) if mode == "death" else Color("#8fcf3a"))
	column.add_child(kicker)

	var title := Label.new()
	title.text = Game.T("death_title" if mode == "death" else "pause_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("#ff8a78") if mode == "death" else INK)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .65))
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_font_override("font", UiStyle.SERIF)
	column.add_child(title)
	if mode == "death":
		var sub := Label.new()
		sub.text = Game.T("death_hint")
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 14)
		sub.add_theme_color_override("font_color", Color("#c8d6cf"))
		column.add_child(sub)
	_ornament(column)

	if mode == "death":
		_button(column, "1", Game.T("menu_restart"), _restart_checkpoint, true)
		_button(column, "2", Game.T("menu_exit"), _to_main_menu)
	else:
		_button(column, "1", Game.T("pause_resume"), close, true)
		_button(column, "2", Game.T("menu_stop"), _to_main_menu)
		_button(column, "3", Game.T("menu_restart"), _restart_chapter)
		_button(column, "4", Game.T("menu_quit"), _quit_game)
		_ornament(column)
		_settings(column)

	# fade + pop in
	panel.pivot_offset = panel.size * .5
	panel.scale = Vector2.ONE * .92
	panel.modulate.a = 0.0
	var intro := create_tween().set_parallel()
	intro.tween_property(dim, "color:a", .62 if mode == "death" else .55, .25)
	intro.tween_property(panel, "modulate:a", 1.0, .2)
	intro.tween_property(panel, "scale", Vector2.ONE, .22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	panel.resized.connect(func(): panel.pivot_offset = panel.size * .5)
	if mode == "pause":
		get_tree().paused = true
	Sfx.play("click")


func _settings(column: VBoxContainer) -> void:
	for entry in [["set_music", "music_vol"], ["set_sfx", "sfx_vol"]]:
		var row := HBoxContainer.new()
		column.add_child(row)
		var caption := Label.new()
		caption.text = Game.T(entry[0])
		caption.custom_minimum_size.x = 110
		caption.add_theme_font_size_override("font_size", 14)
		caption.add_theme_color_override("font_color", Color("#a3bfb2"))
		row.add_child(caption)
		var slider := HSlider.new()
		_style_slider(slider)
		slider.focus_mode = Control.FOCUS_NONE
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = .05
		slider.value = float(Game.data.get(entry[1], .8))
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var field: String = entry[1]
		slider.value_changed.connect(func(v: float):
			Game.data[field] = v
			Sfx.apply_volumes())
		row.add_child(slider)
	var shake := CheckButton.new()
	shake.focus_mode = Control.FOCUS_NONE
	shake.text = Game.T("set_shake")
	shake.button_pressed = bool(Game.data.get("shake", true))
	shake.add_theme_font_size_override("font_size", 14)
	shake.add_theme_color_override("font_color", Color("#a3bfb2"))
	shake.add_theme_color_override("font_hover_color", INK)
	shake.add_theme_color_override("font_pressed_color", INK)
	shake.toggled.connect(func(on: bool): Game.data.shake = on)
	column.add_child(shake)
	var keys := Label.new()
	keys.text = Game.T("pause_keys")
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.add_theme_font_size_override("font_size", 12)
	keys.add_theme_color_override("font_color", Color("#7f9a8e"))
	column.add_child(keys)


func _ornament(column: VBoxContainer) -> void:
	column.add_child(UiStyle.ornament(300, Color(RED, .85) if mode == "death" else GOLD))


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#0b3f3a")
	track.set_corner_radius_all(4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)


# ------------------------------------------------------------------ actions

func close() -> void:
	if is_queued_for_deletion():
		return
	get_tree().paused = false
	Game.save()
	queue_free()


func _restart_checkpoint() -> void:
	close()
	if is_instance_valid(chapter):
		chapter.retry_fight()


func _restart_chapter() -> void:
	close()
	var app := _campaign()
	if app and app.has_method("restart_chapter"):
		app.restart_chapter()
	elif is_instance_valid(chapter):
		chapter.retry_fight()


func _to_main_menu() -> void:
	close()
	if is_instance_valid(chapter):
		chapter.exit(false)


func _quit_game() -> void:
	Game.save()
	get_tree().quit()


func _campaign() -> Node:
	var node: Node = chapter
	while node and not node.has_method("open_chapter"):
		node = node.get_parent()
	return node


# ------------------------------------------------------------------ input

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	var handled := true
	match key:
		KEY_ESCAPE:
			if mode == "pause":
				close()
		KEY_UP, KEY_W:
			_move_focus(-1)
		KEY_DOWN, KEY_S:
			_move_focus(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
			var focused := get_viewport().gui_get_focus_owner()
			if focused is Button and buttons.has(focused):
				focused.pressed.emit()
		KEY_1, KEY_2, KEY_3, KEY_4:
			var index := key - KEY_1
			if index < buttons.size():
				buttons[index].pressed.emit()
		_:
			handled = mode == "pause"  # the pause menu swallows game keys
	if handled:
		get_viewport().set_input_as_handled()


func _move_focus(step: int) -> void:
	var focused := get_viewport().gui_get_focus_owner()
	var index := buttons.find(focused)
	index = posmod(index + step, buttons.size()) if index >= 0 else 0
	buttons[index].grab_focus()
	Sfx.play("blip", -6.0)


func _button(parent: Control, number: String, caption: String, action: Callable, accent := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size.y = 50
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_font_override("font", UiStyle.SERIF)
	var light := accent and mode != "death"
	var text := DEEP if light else INK
	button.add_theme_color_override("font_color", text)
	button.add_theme_color_override("font_hover_color", text if light else GOLD)
	button.add_theme_color_override("font_focus_color", text if light else Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", text)
	var base := Color("#5a1f22") if mode == "death" and accent else (GOLD if accent else PANEL)
	var edge := RED if mode == "death" and accent else (GOLD if accent else LINE)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = base if state == "normal" else (base.lightened(.12) if state != "pressed" else base.darkened(.15))
		style.border_color = edge if state == "normal" else (INK if state == "focus" else GOLD)
		style.set_border_width_all(2 if state == "focus" else 1)
		style.set_corner_radius_all(25)
		style.anti_aliasing = true
		style.content_margin_left = 18
		style.content_margin_right = 18
		if accent and state in ["normal", "hover", "focus"]:
			style.shadow_color = Color(edge, .25)
			style.shadow_size = 10
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(func():
		Sfx.play("click")
		action.call())
	button.mouse_entered.connect(button.grab_focus)
	parent.add_child(button)
	buttons.append(button)
	if accent:
		button.grab_focus.call_deferred()
	return button
