extends Node
## Cinematic moments for every chapter (node in tutorial_cave.tscn, so all chapters inherit it):
## fade-in + chapter title card, boss entrance card, victory slow-mo, ally rescue card,
## and «Құпия сөз» (secret word) plaques the first time a jam word shows up on screen.
## It only watches the chapter's public state; it never changes gameplay.

const GOLD := Color("#f3cd7a")
const PALE := Color("#f6ead2")
const BLOOD := Color("#ff6a4a")

const TEXT := {
	"boss": ["ҚОРҒАУШЫ", "СТРАЖ", "GUARDIAN"],
	"victory": ["ЖЕҢІС", "ПОБЕДА", "VICTORY"],
	"freed": ["БОСАТЫЛДЫ", "ОСВОБОЖДЁН", "IS FREE"],
	"unity": ["Батырлар бірлігі күшейді", "Единство батыров крепнет", "The Unity of Batyrs grows"],
	"secret": ["ҚҰПИЯ СӨЗ АШЫЛДЫ", "ТАЙНОЕ СЛОВО НАЙДЕНО", "SECRET WORD FOUND"],
}
const EPITHETS := {
	"konayak": ["Үңгірдің құйрықты күзетшісі", "Хвостатый страж пещеры", "Tailed warden of the cave"],
	"kok_buka": ["Мыс кенішінің көк бұқасы", "Синий бык медного рудника", "Blue bull of the copper mine"],
	"su_perisi": ["Жерасты көлінің иесі", "Хозяйка подземного озера", "Mistress of the hidden lake"],
	"kuldirgish": ["Жаңғырық галереясының күлкісі", "Смех галерей эха", "Laughter of the echo halls"],
	"albasty": ["Түрменің қарғысы", "Проклятие темницы", "Curse of the prison"],
	"duley_zhyn": ["Жерасты әлемінің әміршісі", "Владыка подземного мира", "Lord of the underworld"],
}
const ALLY_NAMES := {
	"zhelayak": ["ЖЕЛАЯҚ", "ЖЕЛАЯҚ", "ZHELAYAK"],
	"koltausar": ["КӨЛТАУСАР", "КӨЛТАУСАР", "KOLTAUSAR"],
	"sakkulak": ["САҚҚҰЛАҚ", "САҚҚҰЛАҚ", "SAKKULAK"],
	"tolagay": ["ТОЛАҒАЙ", "ТОЛАҒАЙ", "TOLAGAY"],
}
const ALLY_GIFTS := {
	"zhelayak": ["Желдей жүйрік: жылдамдық артты", "Быстрый как ветер: скорость выросла", "Swift as wind: speed up"],
	"koltausar": ["Көлдей толқын: айналаға соққы", "Волна озера бьёт врагов вокруг", "A lake's wave strikes all around"],
	"sakkulak": ["Сақ құлақ: шабуылды алдын ала естиді", "Чуткое ухо слышит атаку заранее", "Keen ears hear every attack coming"],
	"tolagay": ["Тау көтерген күш: алып соққы", "Сила, поднявшая гору: удар великана", "The strength that lifted a mountain"],
}
## Jam secret words: [kk, ru (official), en] + lowercase fragments to spot them in any language.
const SHOW_WORD_PLAQUES := false
const WORDS := {
	"sacrifice": [["ҚҰРБАНДЫҚ", "ЖЕРТВА", "SACRIFICE"], ["жертв", "құрбанд", "sacrific"]],
	"heir": [["МҰРАГЕР", "НАСЛЕДНИК", "HEIR"], ["наследник", "мұрагер", " heir"]],
	"alibi": [["АЛИБИ", "АЛИБИ", "ALIBI"], ["алиби", "alibi"]],
	"ricochet": [["РИКОШЕТ", "РИКОШЕТ", "RICOCHET"], ["рикошет", "ricochet"]],
	"witness": [["КУӘ", "СВИДЕТЕЛЬ", "WITNESS"], ["свидетел", "куәмін", "куә болдым", "witness"]],
	"incubator": [["ИНКУБАТОР", "ИНКУБАТОР", "INCUBATOR"], ["инкубатор", "incubator"]],
	"decode": [["ШИФР ШЕШУ", "ДЕШИФРОВКА", "DECODING"], ["дешифр", "шифр", "decod"]],
	"auction": [["АУКЦИОН", "АУКЦИОН", "AUCTION"], ["аукцион", "auction"]],
	"vane": [["ФЛЮГЕР", "ФЛЮГЕР", "WEATHER VANE"], ["флюгер", "vane"]],
	"algorithm": [["АЛГОРИТМ", "АЛГОРИТМ", "ALGORITHM"], ["алгоритм", "algorithm"]],
}

var chapter: Node3D
var layer: CanvasLayer
var shade: ColorRect
var flash: ColorRect
var bars: Array[ColorRect] = []
var card: VBoxContainer
var plaque: PanelContainer
var plaque_queue: Array[String] = []
var plaque_busy := false
var testing := false

var boss_seen := false
var boss_down := false
var freed_count := 0
var last_text := ""
var scan_clock := 0.0
var label_clock := 0


const ARRIVAL = preload("res://scripts/arrival_portal.gd")


func _ready() -> void:
	chapter = get_parent() as Node3D
	testing = OS.get_cmdline_args().has("--script")
	freed_count = Game.data.get("freed", []).size()
	if not Game.data.has("words"):
		Game.data["words"] = []
	_build()
	await get_tree().process_frame
	if not is_instance_valid(chapter):
		return
	_opening()


func _lang() -> int:
	return clampi(int(Game.data.get("lang", 0)), 0, 2)


func _t(entry: Array) -> String:
	return entry[_lang()]


# ------------------------------------------------------------------ layout
func _build() -> void:
	layer = CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		bar.anchor_top = 0.0 if top else 1.0
		bar.anchor_bottom = 0.0 if top else 1.0
		bar.offset_top = 0.0
		bar.offset_bottom = 0.0
		layer.add_child(bar)
		bars.append(bar)
	flash = _rect(Color(1, 1, 1, 0))
	shade = _rect(Color(0, 0, 0, 1))
	card = VBoxContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_theme_constant_override("separation", 6)
	card.modulate.a = 0
	layer.add_child(card)


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(r)
	return r


func _label(text: String, size: int, colour: Color, spacing := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .85))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, .6))
	l.add_theme_constant_override("outline_size", 4)
	if spacing:
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.spacing_glyph = spacing
		l.add_theme_font_override("font", f)
	return l


func _ornament(colour: Color, width := 360.0) -> Control:
	var holder := CenterContainer.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = colour
	line.custom_minimum_size = Vector2(width, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(line)
	return holder


func _clear_card() -> void:
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()


func _letterbox(on: bool, seconds := .45) -> void:
	var height := 74.0 if on else 0.0
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(bars[0], "offset_bottom", height, seconds)
	t.tween_property(bars[1], "offset_top", -height, seconds)


func _show_card(lines: Array, hold: float, cinematic := true) -> void:
	_clear_card()
	for item in lines:
		card.add_child(item)
	card.pivot_offset = get_viewport().get_visible_rect().size * .5
	card.scale = Vector2(1.06, 1.06)
	if cinematic:
		_letterbox(true)
	var t := create_tween()
	t.tween_property(card, "modulate:a", 1.0, .45)
	t.parallel().tween_property(card, "scale", Vector2.ONE, .9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_interval(hold)
	t.tween_property(card, "modulate:a", 0.0, .6)
	if cinematic:
		t.tween_callback(_letterbox.bind(false))


func _flash(colour: Color, peak := .75) -> void:
	flash.color = Color(colour, peak)
	var t := create_tween()
	t.tween_property(flash, "color:a", 0.0, .55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _slowmo(scale: float, seconds: float) -> void:
	if testing:
		return
	Engine.time_scale = scale
	await get_tree().create_timer(seconds, true, false, true).timeout
	Engine.time_scale = 1.0


# ------------------------------------------------------------------ moments
func _opening() -> void:
	var title := _chapter_title()
	var t := create_tween()
	t.tween_property(shade, "color:a", 0.0, 1.1).set_delay(.15)
	# every chapter after the tutorial (whose heroes fall in from above) begins by stepping out of a portal
	var hero = chapter.get("hero")
	if hero is Node3D and chapter.name != "TutorialCave" and DisplayServer.get_name() != "headless":
		var gate := ARRIVAL.new()
		gate.hero = hero
		gate.position = (hero as Node3D).position
		(hero as Node3D).get_parent().add_child(gate)
	if title.is_empty():
		return
	var eyebrow := ""
	var main := title
	if " · " in title:
		eyebrow = title.get_slice(" · ", 0)
		main = title.substr(eyebrow.length() + 3)
	var lines := []
	if not eyebrow.is_empty():
		lines.append(_label(eyebrow.to_upper(), 20, GOLD, 6))
	lines.append(_ornament(Color(GOLD, .7)))
	lines.append(_label(main, 54, PALE))
	lines.append(_ornament(Color(GOLD, .7), 220))
	_show_card(lines, 1.1)
	_scan_text(title)


func _chapter_title() -> String:
	var keys := {
		"TutorialCave": "cave_title", "DarkCave": "dark_cave_title", "ZhelayakPrison": "zhelayak_title",
		"KoltausarLake": "koltausar_title", "SakkulakSecret": "sakkulak_title", "TolagayPrison": "tolagay_title",
		"DuleyFinale": "duley_title", "AuctionRoom": "auction_title",
	}
	var key: String = keys.get(String(chapter.name), "")
	return Game.T(key) if not key.is_empty() else ""


func _boss_entrance(id: String) -> void:
	var name := Game.T("boss_name_" + id)
	if name == "boss_name_" + id:
		return
	var lines := [_label(_t(TEXT.boss), 18, BLOOD, 8), _label(name.to_upper(), 64, PALE)]
	if EPITHETS.has(id):
		lines.append(_ornament(Color(BLOOD, .8), 300))
		lines.append(_label(_t(EPITHETS[id]), 22, Color("#e8c9a8")))
	_flash(Color("#ff5a2a"), .35)
	_show_card(lines, 1.3)
	Sfx.play("roar")


func _victory() -> void:
	Sfx.play("levelup")
	Sfx.play_stinger("fanfare")
	_flash(Color.WHITE, .85)
	_slowmo(.25, .7)
	_show_card([_label(_t(TEXT.victory), 72, GOLD, 10), _ornament(Color(GOLD, .8), 280)], .9)


func _rescued(id: String) -> void:
	Sfx.play("portal")
	Sfx.play_stinger("rescue")
	_flash(Color("#ffe2a0"), .8)
	_slowmo(.35, .6)
	var name: String = _t(ALLY_NAMES[id]) if ALLY_NAMES.has(id) else id.to_upper()
	var lines := [_label(name, 60, GOLD, 4), _label(_t(TEXT.freed), 22, PALE, 8), _ornament(Color(GOLD, .8))]
	if ALLY_GIFTS.has(id):
		lines.append(_label(_t(ALLY_GIFTS[id]), 22, Color("#bfe6d4")))
	lines.append(_label(_t(TEXT.unity), 16, Color("#a9cfba")))
	if chapter.get("expanded_story") == true and chapter.has_method("summon_ally"):
		lines.append(_label(Game.T("ally_tutorial"), 16, Color("#f2dfb4")))
	_show_card(lines, 3.4 if lines.size() > 4 else 1.8)


# ------------------------------------------------------------------ secret words
func _scan_text(text: String) -> void:
	var low := text.to_lower()
	for id: String in WORDS:
		if Game.data.words.has(id) or plaque_queue.has(id):
			continue
		for fragment: String in WORDS[id][1]:
			if low.contains(fragment):
				plaque_queue.append(id)
				break
	if not plaque_busy and not plaque_queue.is_empty():
		_next_plaque()


func _next_plaque() -> void:
	if plaque_queue.is_empty():
		plaque_busy = false
		return
	plaque_busy = true
	var id: String = plaque_queue.pop_front()
	if not Game.data.words.has(id):
		Game.data.words.append(id)
		Game.save()
	var names: Array = WORDS[id][0]
	var shown: String = names[_lang()]
	if _lang() != 1 and names[1] != shown:
		shown += "  ·  " + names[1]
	plaque = PanelContainer.new()
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1a140cf0")
	style.border_color = GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(1, .75, .3, .35)
	style.shadow_size = 18
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	plaque.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.add_child(column)
	column.add_child(_label("✦ " + _t(TEXT.secret) + "  ·  %d/10 ✦" % Game.data.words.size(), 14, Color("#d8b36a"), 3))
	column.add_child(_label(shown, 34, GOLD, 2))
	layer.add_child(plaque)
	await get_tree().process_frame
	var screen := get_viewport().get_visible_rect().size
	plaque.position = Vector2((screen.x - plaque.size.x) * .5, -plaque.size.y - 10)
	plaque.pivot_offset = plaque.size * .5
	Sfx.play("reveal")
	var t := create_tween()
	t.tween_property(plaque, "position:y", 96.0, .5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(2.3)
	t.tween_property(plaque, "modulate:a", 0.0, .45)
	t.tween_callback(func():
		plaque.queue_free()
		_next_plaque())


# ------------------------------------------------------------------ watching
func _process(delta: float) -> void:
	if not is_instance_valid(chapter):
		return
	# boss entrance: story chapters flag encounter_started when the hero steps into the hall
	var started = chapter.get("encounter_started")
	var id = chapter.get("enemy_id")
	if started == true and not boss_seen and id is String and not String(id).is_empty():
		var route = chapter.get("approach")
		if route == null or route.get("boss_ready") != false:
			boss_seen = true
			_boss_entrance(id)
	elif started == false and boss_seen and not boss_down:
		boss_seen = false  # retried after a defeat: show the card again
	var foe = chapter.get("foe")
	if boss_seen and not boss_down and foe != null and foe.get("hp") != null and int(foe.hp) <= 0:
		boss_down = true
		_victory()
	if boss_down and started == false:
		boss_down = false
	# rescues
	var freed: Array = Game.data.get("freed", [])
	if freed.size() > freed_count:
		for i in range(freed_count, freed.size()):
			_rescued(String(freed[i]))
		freed_count = freed.size()
	# secret words: the pop-up plaques were removed (players found them out of place);
	# the words stay woven into the story itself. Set SHOW_WORD_PLAQUES to bring them back.
	scan_clock -= delta
	if SHOW_WORD_PLAQUES and scan_clock <= 0.0:
		scan_clock = .25
		var text := ""
		var bar = chapter.get("bar")
		if bar and bar.get("box") and bar.box.visible and bar.get("line"):
			text += bar.line.text + "\n"
		var hint = chapter.get("hint")
		if hint is Label and hint.is_visible_in_tree():
			text += hint.text
		label_clock -= 1
		if label_clock <= 0:
			label_clock = 3
			var hero = chapter.get("hero")
			if hero is Node3D:
				for node in chapter.find_children("*", "Label3D", true, false):
					var sign := node as Label3D
					if sign.is_visible_in_tree() and sign.global_position.distance_to(hero.global_position) < 7.0:
						text += "
" + sign.text
		if text != last_text:
			last_text = text
			_scan_text(text)
