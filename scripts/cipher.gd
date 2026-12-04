extends Node
## «Дешифровка» — the rune cipher that seals each route chapter's hidden chest (chapters 3–7).
## - The answer word is written in old steppe runes (procedural glyphs: same letter = same rune everywhere).
## - Three glowing rune tablets hover on the middle floor; walking up to one reveals part of the key.
## - At the chest a decode panel opens: runes, riddle, the key found so far, a letter palette.
## - Solving it opens the chest with a bigger reward.

const FEEDBACK = preload("res://scripts/combat_feedback.gd")
const Vfx = preload("res://art/vfx/pack.gd")
const GOLD := Color("#e7b44c")
const RUNE := Color("#8ff3e4")
const INK := Color("#2a1d12")
const PARCH := Color("#e6d3a8")
## answer per chapter: [kk, ru, en]
const WORDS := {
	"mine": ["ҚАЗЫНА", "КЛАД", "TREASURE"],
	"lake": ["ТОЛҚЫН", "ВОЛНА", "WAVE"],
	"shadow": ["ҚҰПИЯ", "ТАЙНА", "SECRET"],
	"prison": ["ЕРКІН", "ВОЛЯ", "FREE"],
	"surface": ["ЖЕҢІС", "ПОБЕДА", "VICTORY"],
}
const ALPHABETS := ["АӘБВГҒДЕЁЖЗИЙКҚЛМНҢОӨПРСТУҰҮФХҺЦЧШЩЪЫІЬЭЮЯ", "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЫЬЭЮЯ", "ABCDEFGHIJKLMNOPQRSTUVWXYZ"]

static var _glyphs := {}

var route: RefCounted
var host: Node3D
var answer := ""
var letters: Array[String] = []
var known: Array[String] = []
var stones: Array[Dictionary] = []
var solved := false
var chosen: Array[String] = []
var selected := 0
var on_solved: Callable

var layer: CanvasLayer
var panel: PanelContainer
var slot_buttons: Array[Button] = []
var key_box: GridContainer
var key_title: Label
var palette: HFlowContainer
var status: Label
var glyph_rects: Array[TextureRect] = []


func setup(owner: RefCounted, chapter: Node3D) -> void:
	route = owner
	host = chapter
	var lang: int = clampi(int(Game.data.get("lang", 0)), 0, 2)
	answer = WORDS.get(route.style_name, WORDS.mine)[lang]
	for ch in answer:
		if not letters.has(ch):
			letters.append(ch)
	solved = Game.data.route_loot.has(route.style_name + ":chapter")
	chosen.resize(answer.length())
	chosen.fill("")
	_place_stones()
	_build_panel()


# ------------------------------------------------------------------ rune glyphs

## A procedural rune for a letter, drawn once into a texture (white strokes, tint with modulate).
static func glyph(letter: String) -> ImageTexture:
	if _glyphs.is_empty():
		_make_all()
	if not _glyphs.has(letter):
		_glyphs[letter] = _draw_rune(_design(letter.unicode_at(0), {}))
	return _glyphs[letter]


## Every letter of the three alphabets gets its own rune, generated in a fixed order so no two look alike.
static func _make_all() -> void:
	var taken := {}
	for alphabet: String in ALPHABETS:
		for letter in alphabet:
			if _glyphs.has(letter):
				continue
			_glyphs[letter] = _draw_rune(_design(letter.unicode_at(0), taken))


static func _design(code: int, taken: Dictionary) -> Array:
	var col := [12.0, 32.0, 52.0]
	var row := [8.0, 22.0, 42.0, 56.0]
	for attempt in 200:
		var rng := RandomNumberGenerator.new()
		rng.seed = code * 7919 + attempt * 104729 + 17
		var segments: Array = []
		var stem := rng.randi_range(0, 2)
		segments.append([Vector2(col[stem], row[0]), Vector2(col[stem], row[3])])
		var branches := rng.randi_range(2, 3)
		for k in branches:
			var from := Vector2(col[stem], row[rng.randi_range(0, 3)])
			var to := Vector2(col[(stem + rng.randi_range(1, 2)) % 3], row[rng.randi_range(0, 3)])
			if from.distance_to(to) > 4.0:
				segments.append([from, to])
		if rng.randf() < .3:
			var other := (stem + rng.randi_range(1, 2)) % 3
			segments.append([Vector2(col[other], row[1]), Vector2(col[other], row[2])])
		var dot := rng.randi_range(0, 4)
		var key_parts: Array[String] = []
		for seg: Array in segments:
			var a: Vector2 = seg[0]
			var b: Vector2 = seg[1]
			key_parts.append("%d,%d-%d,%d" % ([a.x, a.y, b.x, b.y] if a < b else [b.x, b.y, a.x, a.y]))
		key_parts.sort()
		var signature := "|".join(key_parts) + "#" + str(dot)
		if taken.has(signature):
			continue
		taken[signature] = true
		var dots: Array = []
		if dot == 1:
			dots.append(Vector2(col[(stem + 1) % 3], row[1] + 6))
		elif dot == 2:
			dots.append(Vector2(col[(stem + 2) % 3], row[2] + 4))
		return [segments, dots]
	return [[[Vector2(32, 8), Vector2(32, 56)]], []]


static func _draw_rune(design: Array) -> ImageTexture:
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for seg: Array in design[0]:
		_stroke(image, seg[0], seg[1])
	for d: Vector2 in design[1]:
		_dot(image, d, 5.0)
	return ImageTexture.create_from_image(image)


static func _stroke(image: Image, a: Vector2, b: Vector2) -> void:
	var steps := int(a.distance_to(b)) + 1
	for i in steps + 1:
		_dot(image, a.lerp(b, float(i) / steps), 3.2)


static func _dot(image: Image, at: Vector2, r: float) -> void:
	for x in range(int(at.x - r), int(at.x + r) + 1):
		for y in range(int(at.y - r), int(at.y + r) + 1):
			if x >= 0 and y >= 0 and x < 64 and y < 64 and Vector2(x, y).distance_to(at) <= r:
				image.set_pixel(x, y, Color.WHITE)


# ------------------------------------------------------------------ key stones in the world

func _place_stones() -> void:
	var points := _stone_points()
	if points.is_empty():
		return
	# deal the distinct letters over the stones
	var share: Array = []
	for i in points.size():
		share.append([])
	for i in letters.size():
		share[i % points.size()].append(letters[i])
	for i in points.size():
		var holder := Node3D.new()
		holder.position = points[i] + Vector3.UP * 1.55
		host.geometry.add_child(holder)
		var slab := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.25, .82 + .3 * (share[i].size() - 1), .08)
		slab.mesh = box
		var stone := StandardMaterial3D.new()
		stone.albedo_color = Color("#1c2a33")
		stone.emission_enabled = true
		stone.emission = Color("#1d6e66")
		stone.emission_energy_multiplier = .6
		stone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		stone.albedo_color.a = .85
		slab.material_override = stone
		holder.add_child(slab)
		var rows: Array = share[i]
		for r in rows.size():
			var y := (rows.size() - 1) * .17 - r * .34
			var sprite := Sprite3D.new()
			sprite.texture = glyph(rows[r])
			sprite.pixel_size = .0052
			sprite.modulate = RUNE
			sprite.position = Vector3(-.24, y, .05)
			holder.add_child(sprite)
			var label := Label3D.new()
			label.text = "= " + String(rows[r])
			label.font_size = 64
			label.pixel_size = .0042
			label.outline_size = 12
			label.modulate = Color("#f2e6c6")
			label.position = Vector3(.24, y, .05)
			if Game.font:
				label.font = Game.font
			holder.add_child(label)
		var light := OmniLight3D.new()
		light.light_color = RUNE
		light.light_energy = 1.2
		light.omni_range = 3.2
		holder.add_child(light)
		var title := Label3D.new()
		title.text = Game.T("cipher_stone")
		title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		title.font_size = 40
		title.pixel_size = .005
		title.outline_size = 10
		title.position.y = .75 + .15 * rows.size()
		if Game.font:
			title.font = Game.font
		holder.add_child(title)
		stones.append({"node": holder, "letters": rows, "read": solved, "slab": stone, "base": holder.position.y, "seed": i * 1.7})


func _stone_points() -> Array[Vector3]:
	var picks: Array[Vector3] = []
	var avoid: Array[Vector2] = []
	for c: Array in route.data.controls:
		avoid.append(Vector2(c[0], c[1]))
	if route.data.has("cache"):
		avoid.append(Vector2(route.data.cache[0], route.data.cache[1]))
	var pack = route.get("pack")
	if pack:
		for home: Vector3 in pack._lair_points():
			avoid.append(Vector2(home.x, home.z))
	var rooms: Array = route.data.rooms.duplicate()
	rooms.sort_custom(func(a: Array, b: Array): return a[0] < b[0])
	for row: Array in rooms:
		var rect := Rect2(row[0], row[1], row[2], row[3])
		if minf(rect.size.x, rect.size.y) < 2.5:
			continue
		var c := rect.get_center()
		if c.y > 33.0 or c.y < 17.0 or absf(c.x) < 2.0:
			continue
		var bad := false
		for a in avoid:
			if a.distance_to(c) < 2.4:
				bad = true
		for p in picks:
			if Vector2(p.x, p.z).distance_to(c) < 6.0:
				bad = true
		if bad or not route.walkable(Vector3(c.x, 3.2, c.y), .4):
			continue
		picks.append(Vector3(c.x, 3.2, c.y))
		if picks.size() == 3:
			break
	return picks


func tick(delta: float) -> void:
	if not is_instance_valid(host.hero):
		return
	var hero: Vector3 = host.hero.position
	for stone in stones:
		var node: Node3D = stone.node
		node.position.y = stone.base + sin(Time.get_ticks_msec() * .002 + stone.seed) * .07
		node.rotation.y = atan2(hero.x - node.position.x, hero.z - node.position.z) * .35
		if not stone.read and absf(hero.y - (stone.base - 1.55)) < 1.0 and Vector2(hero.x - node.position.x, hero.z - node.position.z).length() < 2.3:
			read_stone(stone)
	if is_instance_valid(panel) and panel.visible:
		status.modulate.a = minf(1.0, status.modulate.a + delta * 2.0)


func read_stone(stone: Dictionary) -> void:
	stone.read = true
	(stone.slab as StandardMaterial3D).emission = Color("#3fd6c2")
	(stone.slab as StandardMaterial3D).emission_energy_multiplier = 1.6
	for l in stone.letters:
		if not known.has(l):
			known.append(l)
	Sfx.play("ping")
	FEEDBACK.show_damage(host.effects, (stone.node as Node3D).position + Vector3.UP * .4, Game.T("cipher_read", [stones_read(), stones.size()]), RUNE, true)
	_refresh()


func stones_read() -> int:
	var count := 0
	for stone in stones:
		if stone.read:
			count += 1
	return count


# ------------------------------------------------------------------ decode panel

func _build_panel() -> void:
	layer = CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	panel = PanelContainer.new()
	panel.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = PARCH
	style.border_color = Color("#7a5a32")
	style.set_border_width_all(4)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, .6)
	style.shadow_size = 24
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", style)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, .55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(dim)
	panel.visibility_changed.connect(func(): dim.visible = panel.visible)
	dim.visible = false
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 0)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -250
	panel.offset_bottom = 250
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	col.add_child(_label(Game.T("cipher_title"), 26, Color("#5a2a10"), true))
	col.add_child(_label(Game.T("cipher_riddle_" + route.style_name), 17, INK, true))
	var runes := HBoxContainer.new()
	runes.alignment = BoxContainer.ALIGNMENT_CENTER
	runes.add_theme_constant_override("separation", 10)
	col.add_child(runes)
	for i in answer.length():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 4)
		runes.add_child(cell)
		var back := PanelContainer.new()
		var tile := StyleBoxFlat.new()
		tile.bg_color = Color("#1c2a33")
		tile.set_corner_radius_all(6)
		back.add_theme_stylebox_override("panel", tile)
		cell.add_child(back)
		var rect := TextureRect.new()
		rect.texture = glyph(answer[i])
		rect.custom_minimum_size = Vector2(58, 58)
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.modulate = RUNE
		back.add_child(rect)
		glyph_rects.append(rect)
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(58, 48)
		slot.add_theme_font_size_override("font_size", 26)
		if Game.font:
			slot.add_theme_font_override("font", Game.font)
		slot.focus_mode = Control.FOCUS_NONE
		var index := i
		slot.pressed.connect(func():
			selected = index
			if not chosen[index].is_empty():
				chosen[index] = ""
			Sfx.play("click")
			_refresh())
		cell.add_child(slot)
		slot_buttons.append(slot)
	key_title = _label("", 15, Color("#5a3d1e"), true)
	col.add_child(key_title)
	key_box = GridContainer.new()
	key_box.columns = mini(letters.size(), 7)
	key_box.add_theme_constant_override("h_separation", 14)
	var key_center := CenterContainer.new()
	key_center.add_child(key_box)
	col.add_child(key_center)
	palette = HFlowContainer.new()
	palette.alignment = FlowContainer.ALIGNMENT_CENTER
	palette.add_theme_constant_override("h_separation", 8)
	col.add_child(palette)
	var pool: Array[String] = letters.duplicate()
	var alphabet: String = ALPHABETS[clampi(int(Game.data.get("lang", 0)), 0, 2)]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(answer)
	while pool.size() < letters.size() + 4:
		var extra := alphabet[rng.randi_range(0, alphabet.length() - 1)]
		if not pool.has(extra):
			pool.append(extra)
	for i in pool.size():
		var j := rng.randi_range(0, pool.size() - 1)
		var t := pool[i]
		pool[i] = pool[j]
		pool[j] = t
	for letter in pool:
		var key := Button.new()
		key.text = letter
		key.custom_minimum_size = Vector2(52, 46)
		key.add_theme_font_size_override("font_size", 24)
		if Game.font:
			key.add_theme_font_override("font", Game.font)
		key.focus_mode = Control.FOCUS_NONE
		key.pressed.connect(func(): place(letter))
		palette.add_child(key)
	status = _label(Game.T("cipher_help"), 14, Color("#5a3d1e"), true)
	col.add_child(status)
	col.add_child(_label(Game.T("cipher_close"), 12, Color("#7a5e3a"), true))


func _label(text: String, size: int, tint: Color, centre := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if centre:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if Game.font:
		label.add_theme_font_override("font", Game.font)
	return label


func is_open() -> bool:
	return is_instance_valid(panel) and panel.visible


func open() -> void:
	if solved:
		return
	panel.visible = true
	host.reading = true
	host.motion_velocity = Vector3.ZERO
	status.text = Game.T("cipher_help")
	Sfx.play("reveal")
	_refresh()


func close() -> void:
	panel.visible = false
	host.reading = false


func place(letter: String) -> void:
	if solved:
		return
	chosen[selected] = letter
	Sfx.play("click")
	# move on to the next empty slot
	for k in answer.length():
		var next := (selected + 1 + k) % answer.length()
		if chosen[next].is_empty():
			selected = next
			break
	_refresh()
	if not chosen.has(""):
		_check()


func _check() -> void:
	if "".join(chosen) == answer:
		solved = true
		status.text = Game.T("cipher_done")
		Sfx.play("levelup")
		for rect in glyph_rects:
			var glow := rect.create_tween()
			glow.tween_property(rect, "modulate", GOLD * 1.6, .25)
		var wait := panel.create_tween()
		wait.tween_interval(1.2)
		wait.tween_callback(func():
			close()
			if on_solved.is_valid():
				on_solved.call())
	else:
		status.text = Game.T("cipher_wrong")
		Sfx.play("down")
		var shake := panel.create_tween()
		var left := panel.offset_left
		for k in 6:
			shake.tween_property(panel, "offset_left", left + (10.0 if k % 2 == 0 else -10.0), .04)
		shake.tween_property(panel, "offset_left", left, .04)
		# keep the letters that are right, clear the rest
		for i in answer.length():
			if chosen[i] != answer[i]:
				chosen[i] = ""
		for i in answer.length():
			if chosen[i].is_empty():
				selected = i
				break
		_refresh()


func _refresh() -> void:
	if not is_instance_valid(panel):
		return
	for i in slot_buttons.size():
		slot_buttons[i].text = chosen[i] if not chosen[i].is_empty() else "?"
		slot_buttons[i].modulate = Color("#ffe08a") if i == selected and not solved else Color.WHITE
	for child in key_box.get_children():
		child.queue_free()
	key_title.text = Game.T("cipher_key", [stones_read(), stones.size()])
	for letter in letters:
		var pair := HBoxContainer.new()
		var rect := TextureRect.new()
		rect.texture = glyph(letter)
		rect.custom_minimum_size = Vector2(34, 34)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.modulate = Color("#1d6e66")
		pair.add_child(rect)
		var value := _label("= " + (letter if known.has(letter) else "?"), 18, INK)
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		pair.add_child(value)
		key_box.add_child(pair)


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_ESCAPE, KEY_F, KEY_TAB]:
			close()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_BACKSPACE:
			chosen[selected] = ""
			_refresh()
			get_viewport().set_input_as_handled()
