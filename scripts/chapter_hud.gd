extends RefCounted
## Chapter HUD additions from the UI team (art/ui):
## - top-right bar: gold (marmot coin) + four ally ability icons with locked / ready / cooldown states;
## - bottom dialogue box: parchment panel, original portrait (art/ui/portraits), speaker name, line.
## Built once by tutorial_cave.build_chapter_hud(); every chapter inherits it.

const Style = preload("res://ui/auction_style.gd")
const DIALOGUE_SKIN := "res://art/ui/dialogue/dialogue_frame.tres"
const ALLIES := [
	{"id": "zhelayak", "icon": "res://art/ui/icon_ability_zhelayak.png", "key": ""},
	{"id": "koltausar", "icon": "res://art/ui/icon_ability_koltausar.png", "key": ""},
	{"id": "sakkulak", "icon": "res://art/ui/icon_ability_saqqulaq.png", "key": ""},
	{"id": "tolagay", "icon": "res://art/ui/icon_ability_tolagai.png", "key": "Q"},
]
## Dialogue speaker names (as written in the lines) → portrait ids from the dialogue pack.
const SPEAKERS := {
	"Куә": "marmot", "Kua": "marmot", "Суыр": "marmot", "Сурок": "marmot", "Marmot": "marmot", "Саршұнақ": "marmot", "Ground squirrel": "marmot", "Толағай": "tolagai", "Tolagay": "tolagai",
	"Желаяқ": "zhelayak", "Көлтаусар": "koltausar", "Саққұлақ": "saqqulaq",
	"Ер Төстік": "tostik", "Алдар Көсе": "aldar", "Бай": "bai", "Дүлей жын": "duley",
}

signal ally_requested(id: String)
var gold_label: Label
var slots: Dictionary = {}
var box: PanelContainer
var portrait: TextureRect
var speaker: Label
var line: Label
var hint_label: Label
var combat_status: Control


func build(canvas: CanvasLayer, hint: Label, status: Control = null) -> void:
	hint_label = hint
	combat_status = status
	var bar := HBoxContainer.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_constant_override("separation", 8)
	canvas.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -22
	bar.offset_top = 22
	for ally: Dictionary in ALLIES:
		var item := slot(bar, ally.icon, str(ALLIES.find(ally)+1) if canvas.get_parent().expanded_story else str(ally.key))
		slots[ally.id] = item
		if canvas.get_parent().expanded_story and canvas.get_parent().has_method("summon_ally"):
			var trigger := Button.new()
			trigger.flat = true
			trigger.focus_mode = Control.FOCUS_NONE
			trigger.tooltip_text = Game.T("summon_" + str(ally.id))
			item.frame.add_child(trigger)
			trigger.pressed.connect(ally_requested.emit.bind(ally.id))
			item["trigger"] = trigger
	var gold := PanelContainer.new()
	gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gold.add_theme_stylebox_override("panel", Style.flat(Color("#151c29ec"), Color("#805B35"), 10, 1))
	bar.add_child(gold)
	var row := HBoxContainer.new()
	gold.add_child(row)
	row.add_child(Style.image("res://art/ui/icon_gold.png", Vector2(36, 36)))
	gold_label = Style.label("0", 22, Style.GOLD)
	gold_label.custom_minimum_size.x = 44
	row.add_child(gold_label)
	build_box(canvas)


func slot(parent: Control, icon: String, key: String) -> Dictionary:
	var frame := PanelContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.custom_minimum_size = Vector2(52, 52)
	frame.add_theme_stylebox_override("panel", Style.flat(Color("#151c29ec"), Color("#805B35"), 10, 1))
	parent.add_child(frame)
	var image := Style.image(icon, Vector2(40, 40))
	frame.add_child(image)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, .55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(shade)
	var lock := Style.image("res://art/ui/icon_lock.png", Vector2(26, 26))
	frame.add_child(lock)
	var label := Style.label(key, 15, Style.TEXT, true)
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	frame.add_child(label)
	return {"frame": frame, "image": image, "shade": shade, "lock": lock, "label": label, "key": key}


## state: "locked", "ready" or "cooldown"; seconds shown while cooling down (0 = spent for this fight).
func set_slot(id: String, state: String, seconds := 0.0) -> void:
	var s: Dictionary = slots[id]
	if s.has("trigger"):
		s.trigger.disabled = state != "ready"
	s.lock.visible = state == "locked"
	s.shade.visible = state != "ready"
	s.image.modulate = Color(.45, .45, .45) if state == "locked" else Color.WHITE
	if state == "cooldown":
		s.label.text = str(ceili(seconds)) if seconds > 0.0 else "✓"
	else:
		s.label.text = s.key if state == "ready" else ""


## gold frame around the ally that Q will call
func set_selected(id: String) -> void:
	for key in slots:
		var frame: PanelContainer = slots[key].frame
		var chosen: bool = key == id
		frame.add_theme_stylebox_override("panel", Style.flat(Color("#151c29ec"), Color("#f2c46a") if chosen else Color("#805B35"), 10, 3 if chosen else 1))
		frame.scale = Vector2.ONE * (1.12 if chosen else 1.0)
		frame.pivot_offset = frame.size * .5


func set_gold(amount: int) -> void:
	gold_label.text = str(amount)


func build_box(canvas: CanvasLayer) -> void:
	box = PanelContainer.new()
	box.name = "DialogueFrame"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := ResourceLoader.load(DIALOGUE_SKIN) as StyleBox if ResourceLoader.exists(DIALOGUE_SKIN) else null
	box.add_theme_stylebox_override("panel", skin if skin else Style.flat(Color("#181e25f3"), Color("#b2925b"), 10, 1))
	canvas.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = -445
	box.offset_right = 445
	box.offset_bottom = -20
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	box.add_child(row)
	portrait = TextureRect.new()
	portrait.name = "SpeakerPortrait"
	portrait.custom_minimum_size = Vector2(128, 105)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	speaker = Style.label("", 21, Color("#efd2a1"))
	col.add_child(speaker)
	line = Style.label("", 18, Color("#e0e5e1"))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 560
	line.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	col.add_child(line)
	var next := Style.label(Game.T("cave_dialogue_next"), 14, Color("#b3c5be"))
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(next)
	box.hide()


## Shows "Name: text" (or a separate name) in the dialogue box; the chapter hint card hides meanwhile.
func say(text: String, name := "") -> void:
	if name.is_empty() and ": " in text:
		name = text.get_slice(": ", 0)
		text = text.substr(name.length() + 2)
	speaker.text = name
	var fresh := line.text != text or not box.visible
	line.text = text
	if fresh:
		# Typewriter reveal; purely visual (the full text is set at once).
		line.visible_ratio = 0.0
		var reveal := line.create_tween()
		reveal.tween_property(line, "visible_ratio", 1.0, clampf(text.length() * .018, .25, 1.4))
		# typing voice: soft blips while letters appear, pitched per speaker
		var voice := 0.8 + float(abs(hash(name)) % 9) * .07
		var blips := mini(12, int(text.length() / 4.0))
		var talk := line.create_tween()
		for b in blips:
			talk.tween_callback(Sfx.play.bind("blip", -14.0, voice))
			talk.tween_interval(clampf(text.length() * .018, .25, 1.4) / maxf(1.0, blips))
		if portrait.texture and not box.visible:
			portrait.pivot_offset = portrait.size * .5
			portrait.scale = Vector2(.82, .82)
			portrait.create_tween().tween_property(portrait, "scale", Vector2.ONE, .28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var path := "res://art/ui/portraits/portrait_%s.png" % SPEAKERS.get(name, "tostik")
	portrait.texture = load(path) if ResourceLoader.exists(path) else null
	box.show()
	if combat_status:
		combat_status.hide()
	if hint_label:
		hint_label.get_parent().get_parent().hide()


func quiet() -> void:
	if box and box.visible:
		box.hide()
		if combat_status:
			combat_status.show()
		if hint_label:
			hint_label.get_parent().get_parent().show()


func talking() -> bool:
	return box != null and box.visible
