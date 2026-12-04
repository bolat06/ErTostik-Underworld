extends CanvasLayer
## Esc pause: freezes the chapter, offers Continue / volume / camera shake / Exit to menu.
## Esc again (or Continue) resumes. Exit calls the chapter's own exit(false), as Esc used to.

var chapter: Node
var panel: PanelContainer


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, .55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#141c22f2")
	style.border_color = Color("#c9a25a")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size.x = 360
	panel.add_child(column)
	var title := Label.new()
	title.text = Game.T("pause_title")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color("#f6dfa4"))
	if Game.font:
		title.add_theme_font_override("font", Game.font)
	column.add_child(title)
	_button(column, Game.T("pause_resume"), close, true)
	for entry in [["set_music", "music_vol"], ["set_sfx", "sfx_vol"]]:
		var row := HBoxContainer.new()
		column.add_child(row)
		var caption := Label.new()
		caption.text = Game.T(entry[0])
		caption.custom_minimum_size.x = 110
		caption.add_theme_color_override("font_color", Color("#b9cdc3"))
		row.add_child(caption)
		var slider := HSlider.new()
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
	var shake_button := _button(column, "", func(): pass)
	var shake_text := func(): shake_button.text = Game.T("set_shake") + ": " + Game.T("set_on" if Game.data.get("shake", true) else "set_off")
	shake_text.call()
	shake_button.pressed.connect(func():
		Game.data.shake = not bool(Game.data.get("shake", true))
		shake_text.call())
	var keys := Label.new()
	keys.text = Game.T("pause_keys")
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keys.add_theme_font_size_override("font_size", 13)
	keys.add_theme_color_override("font_color", Color("#8fa89d"))
	column.add_child(keys)
	_button(column, Game.T("pause_exit"), func():
		close()
		if is_instance_valid(chapter):
			chapter.exit(false))
	get_tree().paused = true
	Sfx.play("click")


func close() -> void:
	if is_queued_for_deletion():
		return
	get_tree().paused = false
	Game.save()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _button(parent: Control, caption: String, action: Callable, accent := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 42
	button.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#375a4a") if accent else Color("#1d2d2b")
		if state != "normal":
			style.bg_color = style.bg_color.lightened(.16)
		style.set_border_width_all(1)
		style.border_color = Color("#bb9b5c") if accent else Color("#466052")
		style.set_corner_radius_all(5)
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action)
	parent.add_child(button)
	if accent:
		button.grab_focus.call_deferred()
	return button
