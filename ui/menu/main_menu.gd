extends Control

signal new_game_requested
signal continue_requested
signal exit_requested
signal language_changed(locale: String)
signal settings_requested
signal progress_requested
## Emitted each time the main menu (with its buttons) is shown.
signal menu_shown

const MENU = preload("res://ui/menu/assets/main_menu.png")
const LocPatch = preload("res://ui/integration/loc_patch.gd")
const EXIT = preload("res://ui/menu/assets/exit_confirm.png")
const TITLE = preload("res://ui/menu/assets/title_language.png")
const STUDIO_LOGO = preload("res://ui/startup/art/baursak_overflow_splash.png")
const SKIP_TEX = preload("res://ui/startup/art/button_skip_kk.png")
const SKIP_TEX_HOVER = preload("res://ui/startup/art/button_skip_kk_hover.png")
const SKIP_APPEAR := 2.0
const INTRO_VIDEO := "res://ui/intro/er_tostik_intro.ogv"
## The story intro plays once per launch; later visits to the title skip it.
static var intro_played := false
## Hover / focus / pressed / disabled look drawn in the exact shape of the button in the
## artwork (pointed "chevron" ends on the menu, rounded pills on chips and the exit dialog),
## instead of a rectangle that does not match the art.
class HitShape extends Control:
	var button: Button
	var chevron := true
	## Focus ring only after the player navigates with the keyboard, so the menu opens
	## exactly like the artwork.
	var keyboard_only_focus := true

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			queue_redraw()

	func _outline(grow: float) -> PackedVector2Array:
		var w := size.x
		var h := size.y
		if chevron:
			var k := h * .36
			return PackedVector2Array([Vector2(-grow, h * .5), Vector2(k - grow * .4, -grow), Vector2(w - k + grow * .4, -grow),
				Vector2(w + grow, h * .5), Vector2(w - k + grow * .4, h + grow), Vector2(k - grow * .4, h + grow)])
		var points := PackedVector2Array()
		var r := h * .5 + grow
		for i in range(0, 181, 12):
			var a := deg_to_rad(90.0 + i)
			points.append(Vector2(h * .5, h * .5) + Vector2(cos(a), sin(a)) * r)
		for i in range(0, 181, 12):
			var a := deg_to_rad(-90.0 + i)
			points.append(Vector2(w - h * .5, h * .5) + Vector2(cos(a), sin(a)) * r)
		return points

	func _line(points: PackedVector2Array, color: Color, width: float) -> void:
		var closed := points.duplicate()
		closed.append(points[0])
		draw_polyline(closed, color, width, true)

	func _draw() -> void:
		if not is_instance_valid(button) or size.x < 4.0:
			return
		var body := _outline(0.0)
		if button.disabled:
			draw_colored_polygon(body, Color(0, 0, 0, .55))
			return
		var lime := Color("b7ff37")
		if button.button_pressed or (button.is_hovered() and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			draw_colored_polygon(body, Color(0, 0, 0, .2))
		var focused := button.has_focus() and (not keyboard_only_focus or bool(button.get_meta("keyboard", false)))
		if button.is_hovered() or focused:
			for i in range(4, 0, -1):
				_line(_outline(2.0 + i * 3.0), Color(lime, .07 * (5 - i)), 4.0)
			draw_colored_polygon(body, Color(lime, .07))
			_line(_outline(3.0), Color("fff3c9") if focused else lime, 3.0)

var _page: Control
var _buttons: Array[Button] = []
var _continue: Button
var _progress_label: Label
var _has_save := false
var _percent := 0
var _locale := "kk"
var _screen := ""
var _fade: ColorRect
var _language_hits: Dictionary = {}
var _language_button_title: Button
var _chips_cover: ColorRect
var _chips_strip: TextureRect
var _languages_open := false
## Where the three language chips sit in the title artwork (normalised).
const CHIPS_RECT := Rect2(0.09, 0.806, 0.80, 0.13)
var _language_button: Button

func _ready() -> void:
	# A host may open a specific screen right after adding this view; only start the
	# launch sequence (studio logo -> title) when nothing else was requested.
	_auto_start.call_deferred()

func _auto_start() -> void:
	if _screen.is_empty():
		play_splash()

func set_locale(locale: String) -> void:
	_locale = locale if locale in ["kk", "ru", "en"] else "kk"
	if is_instance_valid(_language_button):
		_language_button.text = "Тіл · " + {"kk":"Қазақша", "ru":"Русский", "en":"English"}[_locale]

func set_save_state(has_save: bool, percent: int) -> void:
	_has_save = has_save
	_percent = clampi(percent, 0, 100) if has_save else 0
	# The artwork shows every button active; the host decides what Continue does
	# without progress, so the button is never greyed out.
	if is_instance_valid(_progress_label):
		_progress_label.text = ("100% · Аяқталды" if _percent >= 100 else "%d%%" % _percent) if _has_save else "Сақтау жоқ"
	if _screen == "menu":
		_update_focus_chain()
		if is_instance_valid(_continue) and _continue.disabled and _continue.has_focus() and not _buttons.is_empty():
			_focus_if_present.call_deferred(_buttons[0].get_instance_id())

func _surface(texture: Texture2D, ratio: float, screen: String) -> void:
	_screen = screen
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_buttons.clear()
	_continue = null
	_progress_label = null
	_language_button = null
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var aspect := AspectRatioContainer.new()
	aspect.ratio = ratio
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(aspect)
	_page = Control.new()
	aspect.add_child(_page)
	_fade = null
	if texture == null:
		return
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _place(c: Control, rect: Rect2) -> void:
	_page.add_child(c)
	c.anchor_left = rect.position.x
	c.anchor_top = rect.position.y
	c.anchor_right = rect.end.x
	c.anchor_bottom = rect.end.y
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0

func _outline(color: Color, fill: Color = Color(0,0,0,0), radius: int = 46, glow: float = 0.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = color
	s.set_border_width_all(3)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if glow > 0.0:
		s.shadow_color = Color(color, glow)
		s.shadow_size = 16
	return s

func _hit(label: String, rect: Rect2, action: Callable, shape := "chevron") -> Button:
	var b := Button.new()
	b.name = "Hit%d" % _buttons.size()
	# The artwork already shows the caption; keep it for accessibility, without a tooltip.
	b.accessibility_name = label
	b.set_meta("caption", label)
	b.text = ""
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_place(b, rect)
	var look := HitShape.new()
	look.button = b
	look.chevron = shape == "chevron"
	b.add_child(look)
	b.pressed.connect(action)
	_buttons.append(b)
	return b

func _focus(first: Button, horizontal: bool = false) -> void:
	_update_focus_chain(horizontal)
	_focus_if_present.call_deferred(first.get_instance_id())

func _update_focus_chain(horizontal: bool = false) -> void:
	var enabled: Array[Button] = []
	for b in _buttons:
		if not b.disabled and b.visible:
			enabled.append(b)
	for i in range(enabled.size()):
		var b := enabled[i]
		var prev := enabled[(i + enabled.size() - 1) % enabled.size()]
		var next := enabled[(i + 1) % enabled.size()]
		b.focus_previous = b.get_path_to(prev)
		b.focus_next = b.get_path_to(next)
		b.focus_neighbor_top = b.get_path_to(prev)
		b.focus_neighbor_bottom = b.get_path_to(next)
		if horizontal:
			b.focus_neighbor_left = b.get_path_to(prev)
			b.focus_neighbor_right = b.get_path_to(next)

func _focus_if_present(button_id: int) -> void:
	# A manager may replace the whole page before this deferred call executes.
	# Pass an instance ID, so a freed Button is never converted as a typed argument.
	var button := instance_from_id(button_id)
	if is_instance_valid(button) and button is Button and button.is_inside_tree() and button.is_visible_in_tree():
		button.grab_focus()

## Full-screen black layer on top of everything; fades out to reveal the screen.
func _fade_in(duration := 0.5) -> void:
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fade := _fade
	create_tween().tween_property(fade, "modulate:a", 0.0, duration)

## Studio logo (Baursak Overflow) on black, then the Qara Qaqpa title artwork.
func play_splash() -> void:
	_surface(null, 16.0 / 9.0, "splash")
	var logo := TextureRect.new()
	logo.texture = STUDIO_LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(logo, Rect2(0.1875, 0.31, 0.625, 0.38))
	logo.modulate.a = 0.0
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(logo, "modulate:a", 1.0, 0.5)
	tween.tween_interval(1.7)
	tween.tween_property(logo, "modulate:a", 0.0, 0.5)
	tween.tween_interval(0.15)
	tween.tween_callback(_leave_splash)

func _leave_splash() -> void:
	if _screen == "splash":
		show_title()
		_fade_in(0.5)

## True while the studio logo is still on screen.
func is_splash_visible() -> bool:
	return _screen == "splash"

func show_title() -> void:
	_surface(TITLE, float(TITLE.get_width()) / float(TITLE.get_height()), "title")
	_languages_open = false
	# The chips are part of the artwork: hide them under the black background and show
	# them as a drop-down of the "Тіл" button.
	_chips_cover = ColorRect.new()
	_chips_cover.color = Color.BLACK
	_chips_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_chips_cover, CHIPS_RECT)
	var region := AtlasTexture.new()
	region.atlas = TITLE
	region.region = Rect2(CHIPS_RECT.position * Vector2(TITLE.get_size()), CHIPS_RECT.size * Vector2(TITLE.get_size()))
	_chips_strip = TextureRect.new()
	_chips_strip.texture = region
	_chips_strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chips_strip.stretch_mode = TextureRect.STRETCH_SCALE
	_chips_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chips_strip.visible = false
	_place(_chips_strip, CHIPS_RECT)
	var start := _hit("Бастау", Rect2(0.200,0.466,0.556,0.134), play_intro)
	_language_button_title = _hit("Тіл", Rect2(0.279,0.657,0.393,0.101), _toggle_languages)
	_language_hits = {
		"kk": _hit("Қазақша", Rect2(0.121,0.826,0.244,0.088), _select_language.bind("kk"), "pill"),
		"ru": _hit("Русский", Rect2(0.377,0.826,0.236,0.088), _select_language.bind("ru"), "pill"),
		"en": _hit("English", Rect2(0.626,0.826,0.229,0.088), _select_language.bind("en"), "pill"),
	}
	for code in _language_hits:
		_language_hits[code].visible = false
	_mark_language()
	_focus(start, true)

func _toggle_languages() -> void:
	if _languages_open:
		_close_languages()
	else:
		_open_languages()

func _open_languages() -> void:
	if _screen != "title" or _languages_open:
		return
	_languages_open = true
	_chips_strip.visible = true
	_chips_strip.modulate.a = 0.0
	_chips_strip.pivot_offset = Vector2(_chips_strip.size.x * .5, 0)
	_chips_strip.scale = Vector2(1, .6)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_chips_strip, "modulate:a", 1.0, .18)
	tween.tween_property(_chips_strip, "scale", Vector2.ONE, .24)
	for code in _language_hits:
		_language_hits[code].visible = true
	_update_focus_chain(true)
	_language_hits[_locale].grab_focus.call_deferred()

func _close_languages() -> void:
	if not _languages_open:
		return
	_languages_open = false
	for code in _language_hits:
		_language_hits[code].visible = false
	_update_focus_chain(true)
	var strip := _chips_strip
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(strip, "modulate:a", 0.0, .14)
	tween.tween_callback(func():
		if is_instance_valid(strip) and not _languages_open:
			strip.visible = false)
	if is_instance_valid(_language_button_title):
		_language_button_title.grab_focus()

## The artwork shows three neutral language chips; light up the chosen one.
func _mark_language() -> void:
	for code in _language_hits:
		var hit: Button = _language_hits[code]
		if code == _locale:
			var chosen := _outline(Color("b7ff37"), Color(0.72, 1.0, 0.22, 0.16), 46, 0.45)
			chosen.set_border_width_all(4)
			hit.add_theme_stylebox_override("normal", chosen)
		else:
			hit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())

func play_intro() -> void:
	var stream: VideoStream = load(INTRO_VIDEO) as VideoStream if ResourceLoader.exists(INTRO_VIDEO) else null
	if stream == null or intro_played:
		show_menu()
		return
	intro_played = true
	_surface(null, 16.0 / 9.0, "intro")
	var player := VideoStreamPlayer.new()
	player.name = "IntroVideo"
	player.stream = stream
	player.expand = true
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(player)
	player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player.finished.connect(_finish_intro)
	player.play()
	var skip := TextureButton.new()
	skip.name = "SkipIntro"
	skip.texture_normal = SKIP_TEX
	skip.texture_hover = SKIP_TEX_HOVER
	skip.texture_focused = SKIP_TEX_HOVER
	skip.ignore_texture_size = true
	skip.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	skip.tooltip_text = "Өткізу"
	skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	skip.focus_mode = Control.FOCUS_NONE
	_place(skip, Rect2(0.80, 0.885, 0.17, 0.06))
	skip.pressed.connect(_finish_intro)
	# As in the supplied intro: the skip button fades in after two seconds.
	skip.modulate.a = 0.0
	skip.visible = false
	var reveal := create_tween()
	reveal.tween_interval(SKIP_APPEAR)
	reveal.tween_callback(func():
		if is_instance_valid(skip):
			skip.visible = true)
	reveal.tween_property(skip, "modulate:a", 1.0, 0.25)
	_fade_in(0.6)

func _finish_intro() -> void:
	if _screen != "intro":
		return
	_screen = "intro_out"
	var player := _page.get_node_or_null("IntroVideo") as VideoStreamPlayer
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := create_tween()
	tween.tween_property(cover, "color:a", 1.0, 0.45)
	tween.tween_callback(func():
		if is_instance_valid(player):
			player.stop()
		cover.queue_free()
		if _screen == "intro_out":
			show_menu()
			_fade_in(0.5))

func _select_language(locale: String) -> void:
	set_locale(locale)
	language_changed.emit(_locale)
	if _screen == "title":
		_mark_language()
		# Show the choice for a moment, then fold the list back into "Тіл".
		await get_tree().create_timer(.28).timeout
		if _screen == "title":
			_close_languages()

func show_menu() -> void:
	_surface(MENU, 1672.0 / 941.0, "menu")
	var start := _hit("Бастау", Rect2(0.303,0.390,0.394,0.090), func(): new_game_requested.emit())
	_continue = _hit("Жалғастыру", Rect2(0.307,0.493,0.386,0.083), func(): continue_requested.emit())
	_hit("Баптаулар", Rect2(0.305,0.584,0.39,0.084), func(): settings_requested.emit())
	_hit("Прогресс", Rect2(0.305,0.670,0.39,0.084), func(): progress_requested.emit())
	_hit("Шығу", Rect2(0.305,0.761,0.39,0.089), show_exit)
	var captions := [
		[Rect2(0.303,0.390,0.394,0.090), ["Бастау", "Начать", "Start"]],
		[Rect2(0.307,0.493,0.386,0.083), ["Жалғастыру", "Продолжить", "Continue"]],
		[Rect2(0.305,0.584,0.39,0.084), ["Баптаулар", "Настройки", "Settings"]],
		[Rect2(0.305,0.670,0.39,0.084), ["Прогресс", "Прогресс", "Progress"]],
		[Rect2(0.305,0.761,0.39,0.089), ["Шығу", "Выход", "Quit"]]]
	for c in captions:
		var r: Rect2 = c[0]
		LocPatch.patch(_page, MENU, Rect2(r.position.x + r.size.x * .345, r.position.y + r.size.y * .2, r.size.x * .45, r.size.y * .6), c[1], .7)
	for b in _buttons:
		_page.move_child(b, -1)
	set_locale(_locale)
	set_save_state(_has_save, _percent)
	_focus(start)
	menu_shown.emit()

func show_exit() -> void:
	_surface(EXIT, 1671.0 / 941.0, "exit")
	_hit("Иә", Rect2(0.211,0.575,0.271,0.103), func(): exit_requested.emit(), "pill")
	var no := _hit("Жоқ", Rect2(0.519,0.575,0.270,0.103), show_menu, "pill")
	LocPatch.patch(_page, EXIT, Rect2(0.225,0.335,0.55,0.105), ["Ойыннан шығасыз ба?", "Выйти из игры?", "Quit the game?"], .72)
	LocPatch.patch(_page, EXIT, Rect2(0.338,0.592,0.085,0.07), ["Иә", "Да", "Yes"], .75)
	LocPatch.patch(_page, EXIT, Rect2(0.640,0.592,0.085,0.07), ["Жоқ", "Нет", "No"], .75)
	for b in _buttons:
		_page.move_child(b, -1)
	_focus(no, true)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and is_visible_in_tree():
		for b in _buttons:
			if is_instance_valid(b):
				b.set_meta("keyboard", true)
	elif event is InputEventMouseMotion:
		for b in _buttons:
			if is_instance_valid(b):
				b.set_meta("keyboard", false)

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if is_splash_visible() and ((event is InputEventKey and event.pressed) or (event is InputEventMouseButton and event.pressed)):
		_leave_splash()
		get_viewport().set_input_as_handled()
		return
	if _screen == "intro" and _page.get_node_or_null("SkipIntro") != null and _page.get_node("SkipIntro").visible \
			and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept")):
		_finish_intro()
		get_viewport().set_input_as_handled()
		return
	if _screen == "title" and _languages_open and event.is_action_pressed("ui_cancel"):
		_close_languages()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if _screen == "exit":
			show_menu()
		elif _screen == "menu":
			show_exit()
		elif _screen == "title":
			show_menu()
		else:
			return
		get_viewport().set_input_as_handled()
