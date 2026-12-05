extends Node

const TITLES := ["cave_title", "dark_cave_title", "zhelayak_title", "koltausar_title",
	"sakkulak_title", "tolagay_title", "duley_title"]
const LEVELS := [
	preload("res://scenes/chapters/tutorial_cave.tscn"),
	preload("res://scenes/chapters/dark_cave.tscn"),
	preload("res://scenes/chapters/zhelayak_prison.tscn"),
	preload("res://scenes/chapters/koltausar_lake.tscn"),
	preload("res://scenes/chapters/sakkulak_secret.tscn"),
	preload("res://scenes/chapters/tolagay_prison.tscn"),
	preload("res://scenes/chapters/duley_finale.tscn"),
]
const AUCTION = preload("res://scenes/chapters/auction_room.tscn")
const TRAVEL = preload("res://scripts/portal_travel.gd")
const PORTRAIT = preload("res://art/ui/portraits/portrait_tostik.png")

var stage: Node3D
var selection := 0
var auction_active := false
var auction_replay := false
var menu: Control
var choose_chapters := false
var closing := false

func _ready() -> void:
	show_menu()

func show_menu() -> void:
	if is_instance_valid(menu):
		remove_child(menu)
		menu.queue_free()
	Sfx.play_music("menu")
	menu = Control.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("#10191b")
	menu.add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.material = _menu_backdrop()
	_menu_embers(menu)
	# CC BY 4.0 asks for visible attribution; full list in CREDITS.md
	var music_credit := Label.new()
	music_credit.text = "Music: \"Exotic Battle\", \"Drums of the Deep\" Kevin MacLeod (incompetech.com), CC BY 4.0 · Paul Wortmann, cynicmusic (CC0) · vjgalaxy, Basker_Score (Pixabay)"
	music_credit.add_theme_font_size_override("font_size", 11)
	music_credit.add_theme_color_override("font_color", Color("#7f948c"))
	music_credit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(music_credit)
	music_credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	music_credit.offset_left = 16
	music_credit.offset_top = -22
	music_credit.offset_bottom = -6
	var margin := MarginContainer.new()
	menu.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 64)
	for edge in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 44)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 38)
	margin.add_child(row)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.custom_minimum_size.x = 540
	column.add_theme_constant_override("separation", 12)
	row.add_child(column)
	var completed := int(Game.data.chapter) >= LEVELS.size()
	var jam := _label(column, "DUNGEON GAMEJAM SU 2026", 13, Color("#c9a35e"))
	jam.add_theme_constant_override("outline_size", 0)
	var title := _label(column, "Ер Төстік", 84, Color("#f6dfa4"))
	title.add_theme_font_override("font", Game.font)
	title.add_theme_color_override("font_shadow_color", Color(1, .62, .2, .45))
	title.add_theme_constant_override("shadow_outline_size", 22)
	title.add_theme_constant_override("shadow_offset_y", 0)
	title.add_theme_color_override("font_outline_color", Color("#3a2410"))
	title.add_theme_constant_override("outline_size", 6)
	title.pivot_offset = Vector2(220, 50)
	var breathe := title.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	breathe.tween_property(title, "modulate", Color(1.12, 1.06, .95), 2.2)
	breathe.tween_property(title, "modulate", Color.WHITE, 2.2)
	_label(column, Game.T("campaign_subtitle"), 33, Color("#a9e0cf"))
	var rule := HSeparator.new()
	column.add_child(rule)
	if completed:
		_label(column, Game.T("campaign_victory"), 25, Color("#efdcaa"))
		_label(column, Game.T("campaign_completed"), 17, Color("#afd1bd"))
	else:
		_button(column, Game.T("campaign_start" if Game.data.chapter == 0 else "campaign_continue"), _continue, true)
		var next := clampi(Game.data.chapter, 0, TITLES.size() - 1)
		_label(column, Game.T(TITLES[next]), 16, Color("#9db1a9"))

	if Game.data.chapter > 0:
		_button(column, Game.T("campaign_chapters"), func():
			choose_chapters = not choose_chapters
			show_menu())
		if choose_chapters:
			var list := OptionButton.new()
			list.custom_minimum_size.y = 38
			for i in mini(Game.data.chapter + 1, LEVELS.size()):
				list.add_item(Game.T(TITLES[i]), i)
			if Game.data.chapter >= 4:
				list.add_item(Game.T("auction_title"), LEVELS.size())
			list.select(-1)
			list.item_selected.connect(func(i: int):
				var id := list.get_item_id(i)
				if id == LEVELS.size():
					_open_auction_replay()
				else:
					open_chapter(id, false))
			column.add_child(list)

	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 7)
	column.add_child(options)
	for i in Game.LANGS.size():
		_button(options, Game.LANGS[i].to_upper(), func():
			Game.data.lang = i
			Game.save()
			show_menu(), i == Game.data.lang)
	_button(options, Game.T("sound_on" if Game.data.sound else "sound_off").replace(" [M]", ""), func():
		Game.data.sound = not Game.data.sound
		Game.save()
		show_menu())
	_button(options, Game.T("campaign_exit"), func(): get_tree().quit())
	_settings_row(column)
	var secrets := 0
	for style in ["mine", "lake", "shadow", "prison", "surface"]:
		if Game.data.route_loot.has(style + ":chapter"):
			secrets += 1
	var story := roundi(100.0 * clampi(int(Game.data.chapter), 0, LEVELS.size()) / LEVELS.size())
	_label(column, Game.T("menu_progress", [story, secrets, 5, Game.data.freed.size()]), 13, Color("#8fa89d"))

	var art := TextureRect.new()
	art.texture = PORTRAIT
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	art.modulate = Color("#e8d7b8")
	art.material = _soft_edges()
	row.add_child(art)
	menu.modulate.a = 0.0
	menu.create_tween().tween_property(menu, "modulate:a", 1.0, .7)

## Animated backdrop: deep cave gradient, slow fog and the swirling black gate (Қара қақпа) behind the hero.
func _menu_backdrop() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
void fragment() {
	vec2 uv = UV;
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec3 col = mix(vec3(0.035, 0.05, 0.06), vec3(0.08, 0.04, 0.09), uv.y);
	float fog = fbm(uv * 3.0 + vec2(TIME * 0.02, -TIME * 0.015));
	col += vec3(0.05, 0.11, 0.10) * fog * 0.9;
	vec2 c = (uv - vec2(0.73, 0.5)) * aspect;
	float r = length(c);
	float a = atan(c.y, c.x);
	float swirl = fbm(vec2(a * 2.0 + r * 6.0 - TIME * 0.35, r * 4.0 - TIME * 0.2));
	float ring = smoothstep(0.42, 0.30, r) * smoothstep(0.12, 0.30, r);
	vec3 gate = mix(vec3(0.45, 0.12, 0.65), vec3(0.15, 0.75, 0.7), swirl);
	col += gate * ring * (0.35 + swirl * 0.55);
	col += vec3(1.0, 0.55, 0.2) * smoothstep(0.45, 0.33, r) * smoothstep(0.30, 0.34, r) * 0.35;
	col *= 1.0 - smoothstep(0.12, 0.0, r) * 0.85;
	float vig = smoothstep(1.1, 0.35, length((uv - 0.5) * vec2(1.25, 1.0)));
	COLOR = vec4(col * vig, 1.0);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


## The portrait melts into the backdrop instead of ending in a hard rectangle.
func _soft_edges() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec2 d = abs(UV - 0.5) * 2.0;
	float edge = (1.0 - smoothstep(0.62, 1.0, d.x)) * (1.0 - smoothstep(0.62, 1.0, d.y));
	COLOR = vec4(t.rgb * COLOR.rgb, t.a * edge);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _menu_embers(parent: Control) -> void:
	var embers := CPUParticles2D.new()
	embers.amount = 70
	embers.lifetime = 7.0
	embers.preprocess = 7.0
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(700, 20)
	embers.position = Vector2(640, 760)
	embers.direction = Vector2.UP
	embers.spread = 18.0
	embers.gravity = Vector2.ZERO
	embers.initial_velocity_min = 30.0
	embers.initial_velocity_max = 90.0
	embers.scale_amount_min = 1.5
	embers.scale_amount_max = 4.0
	embers.color = Color("#ffb45a")
	var fade := Gradient.new()
	fade.set_color(0, Color(1, .8, .5, 0))
	fade.set_color(1, Color(1, .4, .2, 0))
	fade.add_point(.2, Color(1, .75, .4, .9))
	embers.color_ramp = fade
	parent.add_child(embers)


func _label(parent: Control, caption: String, pts: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", pts)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

## music / sound sliders and the camera-shake switch, saved straight away
func _settings_row(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	for entry in [["set_music", "music_vol"], ["set_sfx", "sfx_vol"]]:
		var caption := Label.new()
		caption.text = Game.T(entry[0])
		caption.add_theme_font_size_override("font_size", 14)
		caption.add_theme_color_override("font_color", Color("#b9cdc3"))
		row.add_child(caption)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = .05
		slider.value = float(Game.data.get(entry[1], .8))
		slider.custom_minimum_size = Vector2(110, 26)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var field: String = entry[1]
		slider.value_changed.connect(func(v: float):
			Game.data[field] = v
			Sfx.apply_volumes())
		slider.drag_ended.connect(func(_changed: bool): Game.save())
		row.add_child(slider)
	var shake: bool = Game.data.get("shake", true)
	_button(row, Game.T("set_shake") + ": " + Game.T("set_on" if shake else "set_off"), func():
		Game.data.shake = not bool(Game.data.get("shake", true))
		Game.save()
		show_menu())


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
		style.content_margin_left = 12
		style.content_margin_right = 12
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color("#f3e1bd"))
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _continue() -> void:
	open_chapter(clampi(Game.data.chapter, 0, LEVELS.size() - 1), true)

func open_chapter(index: int, follow_story := true) -> void:
	if is_instance_valid(stage) or index < 0 or index >= LEVELS.size():
		return
	selection = index
	auction_replay = false
	auction_active = follow_story and index == 4 and not Game.data.items.has("auction")
	if is_instance_valid(menu):
		menu.hide()
	stage = (AUCTION if auction_active else LEVELS[index]).instantiate()
	stage.expanded_story = true
	stage.closed.connect(_stage_closed)
	add_child(stage)

## Pause menu "Restart": the current chapter opens again from its start.
func restart_chapter() -> void:
	if not is_instance_valid(stage) or closing:
		return
	var index := selection
	var old := stage
	stage = null
	old.hide()
	old.queue_free()
	open_chapter.call_deferred(index, false)


func _open_auction_replay() -> void:
	if is_instance_valid(stage):
		return
	auction_active = true
	auction_replay = true
	menu.hide()
	stage = AUCTION.instantiate()
	stage.closed.connect(_stage_closed)
	add_child(stage)

func _stage_closed(completed: bool) -> void:
	if not is_instance_valid(stage) or stage.is_queued_for_deletion() or closing:
		return
	if completed and not auction_replay:
		closing = true  # a second exit signal during the travel screen is ignored
		var next := _next_title()
		# Er Tostik is drawn into the light before the screen turns
		var hero = stage.get("hero")
		if hero is Node3D and not next.is_empty():
			var pull := create_tween()
			pull.tween_property(hero, "scale", (hero as Node3D).scale * .05, .5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			pull.parallel().tween_property(hero, "position:y", (hero as Node3D).position.y + .8, .5)
			Sfx.play("portal", -3.0, 1.3)
			await pull.finished
			if not is_instance_valid(stage):
				closing = false
				return
		if next.is_empty():
			await _fade_out()
		else:
			var screen := TRAVEL.new()
			screen.title = next
			add_child(screen)
			await screen.done
		closing = false
		if not is_instance_valid(stage):
			return
	stage.hide()
	stage.queue_free()
	stage = null
	if not completed or auction_replay:
		show_menu()
		return
	if auction_active:
		open_chapter.call_deferred(selection, true)
		return
	Game.data.chapter = maxi(Game.data.chapter, selection + 1)
	Game.save()
	if selection + 1 < LEVELS.size():
		open_chapter.call_deferred(selection + 1, true)
	else:
		show_menu()


## short fade to black between chapters (the next chapter fades itself in with its title card)
func _fade_out() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(black)
	var t := create_tween()
	t.tween_property(black, "color:a", 1.0, .55)
	await t.finished
	var gone := create_tween()
	gone.tween_interval(.35)
	gone.tween_property(black, "color:a", 0.0, .6)
	gone.tween_callback(layer.queue_free)


## name of the world the portal leads to ("" after the finale)
func _next_title() -> String:
	if auction_active:
		return Game.T(TITLES[selection])
	var next := selection + 1
	if next >= LEVELS.size():
		return ""
	if next == 4 and not Game.data.items.has("auction"):
		return Game.T("auction_title")
	return Game.T(TITLES[next])
