extends Control

signal item_bought(item_id: String, price: int)
signal item_won(item_id: String)
signal gold_changed(balance: int)
signal auction_closed

const S = preload("res://ui/auction_style.gd")
const MINIGAME = preload("res://ui/arik_marik_sharik.tscn")
const DATA_PATH = "res://narrative/auction.json"

var data: Dictionary = {}
var gold: int = 0
var owned: Array = []
var sold: Dictionary = {}
var discount: bool = false
var round_used: bool = false
var pending_bargain: bool = false
var shop: Control
var mini
var balance_label: Label
var dialogue_label: Label
var speaker_label: Label
var avatar: TextureRect
var next_button: Button
var bargain_button: Button
var mini_button: Button
var cards: Dictionary = {}
var lines: Array = []
var line_index: int = 0

func _ready() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not parsed is Dictionary:
		push_error("Invalid auction JSON: " + DATA_PATH)
		add_child(S.label("Аукцион деректері жүктелмеді."))
		return
	data = parsed
	theme = S.theme()
	_build()
	hide()

func _build() -> void:
	var bg = ColorRect.new()
	bg.color = S.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop = Control.new()
	add_child(shop)
	shop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer = S.margin(shop, 32)
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	outer.add_child(col)
	var top = HBoxContainer.new()
	col.add_child(top)
	top.add_child(S.label("◆", 40, S.GOLD))
	var title = S.heading(str(data.get("title", "Байдың аукционы")), 48)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(S.image("res://art/ui/auction/icon_coin.png", Vector2(48,48)))
	balance_label = S.label("0 алтын", 32, S.GOLD)
	balance_label.custom_minimum_size.x = 180
	top.add_child(balance_label)
	var paper = PanelContainer.new()
	paper.add_theme_stylebox_override("panel", S.parchment())
	paper.custom_minimum_size.y = 158
	col.add_child(paper)
	var dialogue_row = HBoxContainer.new()
	dialogue_row.add_theme_constant_override("separation", 20)
	paper.add_child(dialogue_row)
	avatar = S.image("res://art/ui/avatars/avatar_bai.png", Vector2(126,126))
	dialogue_row.add_child(avatar)
	var talk = VBoxContainer.new()
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_row.add_child(talk)
	speaker_label = S.label("Бай", 32, S.INK)
	talk.add_child(speaker_label)
	dialogue_label = S.label("", 28, S.INK)
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	talk.add_child(dialogue_label)
	next_button = S.button("Әрі қарай ›", Vector2(180,60), true)
	next_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	next_button.pressed.connect(_next_line)
	dialogue_row.add_child(next_button)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(grid)
	for item in data.get("items", []):
		_make_card(grid, item)
	var bottom = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	col.add_child(bottom)
	var close_button = S.button("‹  Шығу  ·  Esc", Vector2(260,68))
	close_button.pressed.connect(close)
	bottom.add_child(close_button)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(spacer)
	mini_button = S.button("Арик-марик-шарик", Vector2(380,68))
	mini_button.pressed.connect(_show_minigame)
	bottom.add_child(mini_button)
	bargain_button = S.button("Саудаласу", Vector2(300,68), true)
	bargain_button.pressed.connect(_bargain)
	bottom.add_child(bargain_button)
	mini = MINIGAME.instantiate()
	add_child(mini)
	mini.start_requested.connect(_start_round)
	mini.choice_made.connect(_resolve_choice)
	mini.back_requested.connect(_return_to_shop)
	mini.hide()

func _make_card(grid: GridContainer, item: Dictionary) -> void:
	var id = str(item["id"])
	var card = PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 290)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", S.flat(S.STONE, S.BORDER, 10, 2))
	grid.add_child(card)
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	card.add_child(v)
	v.add_child(S.label(str(item["name"]), 31, S.GOLD, true))
	var row = HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	row.add_child(S.image(str(item["image"]), Vector2(122,122)))
	var text_col = VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text_col)
	var desc = S.label(str(item["description"]), 24)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_col.add_child(desc)
	var effect = S.label(str(item["effect_text"]), 23, S.TEAL)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_col.add_child(effect)
	var footer = HBoxContainer.new()
	v.add_child(footer)
	var price = RichTextLabel.new()
	price.bbcode_enabled = true
	price.fit_content = true
	price.scroll_active = false
	price.add_theme_font_size_override("normal_font_size", 26)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(price)
	var buy = S.button("Сатып алу", Vector2(200,54))
	buy.pressed.connect(_buy.bind(id))
	footer.add_child(buy)
	cards[id] = {"price": price, "button": buy, "item": item}

# Call only once when entering a new visit. Pass inventory IDs if available.
func open(initial_gold: int, owned_ids: Array = []) -> void:
	if data.is_empty() or visible:
		return
	gold = maxi(0, initial_gold)
	owned = owned_ids.duplicate()
	sold.clear()
	discount = false
	round_used = false
	pending_bargain = false
	mini.hide()
	shop.show()
	show()
	_show_dialogue("welcome")
	_refresh()
	bargain_button.grab_focus()

func close() -> void:
	if not visible:
		return
	if mini.visible:
		_return_to_shop()
		return
	pending_bargain = false
	hide()
	auction_closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _show_dialogue(key: String) -> void:
	lines = data.get("dialogues", {}).get(key, [])
	line_index = 0
	_render_line()

func _render_line() -> void:
	if lines.is_empty():
		return
	var line: Dictionary = lines[line_index]
	speaker_label.text = str(line.get("speaker", "Бай"))
	dialogue_label.text = str(line.get("text", ""))
	var path = "res://art/ui/avatars/avatar_%s.png" % line.get("speaker_id", "bai")
	if ResourceLoader.exists(path):
		avatar.texture = load(path)
	next_button.visible = line_index < lines.size() - 1 or pending_bargain
	next_button.text = "Жеңілдікті алу" if pending_bargain and line_index == lines.size()-1 else "Әрі қарай ›"

func _next_line() -> void:
	if line_index < lines.size() - 1:
		line_index += 1
		_render_line()
	elif pending_bargain:
		pending_bargain = false
		discount = true
		next_button.hide()
		_refresh()

func _bargain() -> void:
	if discount or pending_bargain:
		return
	pending_bargain = true
	_show_dialogue("bargain")
	_refresh()
	next_button.grab_focus()

func _available(id: String) -> bool:
	return cards.has(id) and not sold.has(id) and not owned.has(id)

func _price(item: Dictionary) -> int:
	var rate = int(data.get("bargaining", {}).get("discount_percent", 30))
	return roundi(float(item["price"]) * (1.0 - float(rate)/100.0)) if discount else int(item["price"])

func _refresh() -> void:
	balance_label.text = "%d алтын" % gold
	for id in cards:
		var c: Dictionary = cards[id]
		var item: Dictionary = c["item"]
		var price = _price(item)
		c["price"].text = ("[color=#CDBFA6][s]%d[/s][/color]  [color=#E0B04A]%d алтын[/color]" % [int(item["price"]),price]) if discount else ("[color=#E0B04A]%d алтын[/color]" % price)
		var b: Button = c["button"]
		b.disabled = pending_bargain or not _available(id) or gold < price
		b.text = "Сатылды" if not _available(id) else ("Алтын жетпейді" if gold < price else "Сатып алу")
	bargain_button.disabled = pending_bargain or discount
	bargain_button.text = "30% жеңілдік" if discount else "Саудаласу"
	mini_button.disabled = pending_bargain or round_used

func _buy(id: String) -> void:
	if pending_bargain or not _available(id):
		return
	var item: Dictionary = cards[id]["item"]
	var price = _price(item)
	if gold < price:
		_show_dialogue("insufficient_gold")
		return
	gold -= price
	sold[id] = true
	_refresh()
	gold_changed.emit(gold)
	item_bought.emit(id, price)
	_show_dialogue("purchase_success")

func _show_minigame() -> void:
	if pending_bargain or round_used:
		return
	shop.hide()
	mini.configure(data, gold, round_used)
	mini.show()

func _return_to_shop() -> void:
	if not mini.can_leave():
		return
	mini.hide()
	shop.show()
	_refresh()

func _start_round() -> void:
	var cost = int(data["minigame"]["entry_price"])
	if round_used or gold < cost or not mini.visible:
		return
	round_used = true
	gold -= cost
	gold_changed.emit(gold)
	mini.begin_round(gold)

func _resolve_choice(slot: Dictionary) -> void:
	if not round_used or not mini.visible or not mini.is_awaiting_reward():
		return
	var reward: Dictionary = slot.get("reward", {})
	var kind = str(reward.get("type", "none"))
	var result = "Бұл жолы жүлде жоқ."
	var dialogue = "minigame_empty"
	var item_id = ""
	if kind == "gold":
		var amount = int(reward.get("amount", 0))
		gold += amount
		result = "%d алтын ұтып алдың!" % amount
		dialogue = "minigame_gold_win"
	elif kind == "random_item":
		var available: Array = []
		for id in reward.get("item_ids", []):
			if _available(str(id)):
				available.append(str(id))
		if not available.is_empty():
			item_id = str(available.pick_random())
			sold[item_id] = true
			result = "%s ұтып алдың!" % cards[item_id]["item"]["name"]
			dialogue = "minigame_item_win"
		else:
			var refund = int(reward.get("fallback", {}).get("amount", 50))
			gold += refund
			result = "%d алтын қайтарылды." % refund
			dialogue = "minigame_refund"
	# Consume the pending state before external signal callbacks.
	mini.finish_round(gold, result, dialogue)
	gold_changed.emit(gold)
	if not item_id.is_empty():
		item_won.emit(item_id)
	_refresh()
