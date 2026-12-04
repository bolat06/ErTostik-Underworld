extends Control

signal start_requested
signal choice_made(slot: Dictionary)
signal back_requested

const S = preload("res://ui/auction_style.gd")
var data: Dictionary = {}
var cfg: Dictionary = {}
var phase: String = "idle"
var slots: Array = []
var bags: Array[Button] = []
var sprites: Array[TextureRect] = []
var result_labels: Array[Label] = []
var balance_label: Label
var speech: Label
var status_label: Label
var start_button: Button
var back_button: Button
var selected: int = -1
var shuffle_tween: Tween

func _ready() -> void:
	theme = S.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()

func _build() -> void:
	var bg = ColorRect.new()
	bg.color = S.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var outer = S.margin(self, 36)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	outer.add_child(col)
	var top = HBoxContainer.new()
	col.add_child(top)
	top.add_child(S.label("◆", 42, S.GOLD))
	var title = S.heading("Арик-марик-шарик", 52)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(S.image("res://art/ui/auction/icon_coin.png", Vector2(48,48)))
	balance_label = S.label("0 алтын", 32, S.GOLD)
	balance_label.custom_minimum_size.x = 190
	top.add_child(balance_label)
	var paper = PanelContainer.new()
	paper.custom_minimum_size.y = 205
	paper.add_theme_stylebox_override("panel", S.parchment())
	col.add_child(paper)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	paper.add_child(row)
	row.add_child(S.image("res://art/ui/avatars/avatar_bai.png", Vector2(165,165)))
	var talk = VBoxContainer.new()
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(talk)
	talk.add_child(S.label("Бай · Алдар Көсе", 34, S.INK))
	speech = S.label("", 30, S.INK)
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speech.size_flags_vertical = Control.SIZE_EXPAND_FILL
	talk.add_child(speech)
	var hint = S.label("Қызыл шарик: 100 алтын     •     Сиқырлы шарик: кездейсоқ жәдігер     •     Бос қоржын: жүлде жоқ", 24, S.MUTED, true)
	col.add_child(hint)
	var tabletop = PanelContainer.new()
	tabletop.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabletop.add_theme_stylebox_override("panel", S.flat(Color("3C2419"), S.BORDER, 14, 3))
	col.add_child(tabletop)
	var pouch_row = HBoxContainer.new()
	pouch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pouch_row.add_theme_constant_override("separation", 32)
	tabletop.add_child(pouch_row)
	for i in range(3):
		var item = VBoxContainer.new()
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.add_theme_constant_override("separation", 6)
		pouch_row.add_child(item)
		var b = S.button("", Vector2(350, 320))
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("normal", S.flat(Color("42291D"), Color("74502F"), 10))
		b.add_theme_stylebox_override("hover", S.flat(Color("4B3021"), S.GOLD, 10, 3))
		b.add_theme_stylebox_override("disabled", S.flat(Color("42291D"), Color("74502F"), 10))
		item.add_child(b)
		b.pressed.connect(_choose.bind(i))
		bags.append(b)
		var sprite = S.image("res://art/ui/auction/korzhyn.png", Vector2.ZERO)
		b.add_child(sprite)
		sprite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sprite.offset_left = 24
		sprite.offset_right = -24
		sprite.offset_top = 12
		sprite.offset_bottom = -12
		sprites.append(sprite)
		var label = S.label("%d-қоржын" % (i+1), 29, S.GOLD, true)
		label.custom_minimum_size.y = 48
		item.add_child(label)
		result_labels.append(label)
	status_label = S.label("Сәттілігіңді сынап көр, батыр!", 30, S.TEAL, true)
	status_label.custom_minimum_size.y = 42
	col.add_child(status_label)
	var bottom = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	col.add_child(bottom)
	back_button = S.button("‹  Аукционға қайту", Vector2(340,68))
	back_button.pressed.connect(_back)
	bottom.add_child(back_button)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	start_button = S.button("Ойнау – 50 алтын", Vector2(440,68), true)
	start_button.pressed.connect(_request_start)
	bottom.add_child(start_button)

func configure(source: Dictionary, balance: int, used: bool = false) -> void:
	data = source
	cfg = data.get("minigame", {})
	phase = "result" if used else "idle"
	selected = -1
	slots.clear()
	balance_label.text = "%d алтын" % balance
	var cost = int(cfg.get("entry_price", 50))
	start_button.text = "Ойнау – %d алтын" % cost
	start_button.disabled = used or balance < cost
	back_button.disabled = false
	for i in range(bags.size()):
		bags[i].disabled = true
		sprites[i].offset_top = 12
		sprites[i].offset_bottom = -12
		sprites[i].offset_left = 24
		sprites[i].offset_right = -24
		sprites[i].rotation = 0
		result_labels[i].text = "%d-қоржын" % (i+1)
		result_labels[i].add_theme_color_override("font_color", S.GOLD)
	_set_speech("minigame_intro")
	status_label.text = "Осы жолғы ойын аяқталды." if used else ("Ойнау үшін %d алтын қажет." % cost if balance < cost else "Сәттілігіңді сынап көр, батыр!")
	if not start_button.disabled:
		start_button.grab_focus.call_deferred()
	else:
		back_button.grab_focus.call_deferred()

func _set_speech(key: String) -> void:
	var lines: Array = data.get("dialogues", {}).get(key, [])
	var parts: PackedStringArray = []
	for i in range(lines.size()):
		var line: Dictionary = lines[i]
		parts.append(str(line.get("text", "")) if i == 0 else "%s: %s" % [line.get("speaker", ""), line.get("text", "")])
	speech.text = "\n".join(parts)

func _request_start() -> void:
	if phase == "idle" and not start_button.disabled:
		start_requested.emit()

# Parent deducts the fee once, then calls this method.
func begin_round(balance: int) -> void:
	if phase != "idle":
		return
	phase = "shuffling"
	balance_label.text = "%d алтын" % balance
	start_button.disabled = true
	back_button.disabled = true
	_set_speech("minigame_shuffle")
	status_label.text = "Араластырып жатыр..."
	slots = cfg.get("reward_slots", []).duplicate(true)
	slots.shuffle()
	# Light, deterministic visual animation; reward placement is randomly shuffled.
	var duration = float(cfg.get("shuffle_duration_seconds", 1.5))
	shuffle_tween = create_tween()
	for stage in range(3):
		for i in range(sprites.size()):
			var delta = 0.0
			if stage != 2:
				delta = 42.0 if i != 1 else -42.0
				if stage == 1:
					delta = -delta
			if i == 0:
				shuffle_tween.tween_property(sprites[i], "offset_left", 24.0 + delta, duration/3.0).set_trans(Tween.TRANS_SINE)
			else:
				shuffle_tween.parallel().tween_property(sprites[i], "offset_left", 24.0 + delta, duration/3.0).set_trans(Tween.TRANS_SINE)
			shuffle_tween.parallel().tween_property(sprites[i], "offset_right", -24.0 + delta, duration/3.0).set_trans(Tween.TRANS_SINE)
	shuffle_tween.finished.connect(_enable_choice, CONNECT_ONE_SHOT)

func _enable_choice() -> void:
	if phase != "shuffling":
		return
	phase = "choose"
	status_label.text = "Бір қоржынды таңда!"
	for b in bags:
		b.disabled = false
	bags[0].grab_focus()

func _choose(i: int) -> void:
	if phase != "choose" or i < 0 or i >= slots.size():
		return
	phase = "resolving"
	selected = i
	for b in bags:
		b.disabled = true
	choice_made.emit(slots[i])

func is_awaiting_reward() -> bool:
	return phase == "resolving"

func finish_round(balance: int, result: String, dialogue_key: String) -> void:
	if phase != "resolving":
		return
	phase = "result"
	balance_label.text = "%d алтын" % balance
	status_label.text = result
	_set_speech(dialogue_key)
	for i in range(slots.size()):
		var slot: Dictionary = slots[i]
		var label: Label = result_labels[i]
		var color = Color(str(slot.get("color", "CDBFA6")))
		label.text = ("● " if str(slot.get("id")) != "empty" else "○ ") + str(slot.get("label", ""))
		label.add_theme_color_override("font_color", color)
		if i == selected:
			label.text = "✓  " + label.text
		var tween = create_tween().set_parallel(true)
		tween.tween_property(sprites[i], "offset_top", -30.0, 0.25).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(sprites[i], "offset_bottom", -54.0, 0.25).set_trans(Tween.TRANS_QUAD)
	back_button.disabled = false
	back_button.grab_focus()

func can_leave() -> bool:
	return phase == "idle" or phase == "result"

func _back() -> void:
	if can_leave():
		back_requested.emit()
