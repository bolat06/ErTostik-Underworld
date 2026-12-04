extends Node
## Menus, lobby, HUD and networking (host / join / solo).

const PORT := 7777
const World = preload("res://scripts/world.gd")
const TutorialCave = preload("res://scenes/chapters/tutorial_cave.tscn")
const CombatArena = preload("res://scenes/chapters/combat_arena.tscn")
const DarkCave = preload("res://scenes/chapters/dark_cave.tscn")
const ZhelayakPrison = preload("res://scenes/chapters/zhelayak_prison.tscn")
const KoltausarLake = preload("res://scenes/chapters/koltausar_lake.tscn")
const SakkulakSecret = preload("res://scenes/chapters/sakkulak_secret.tscn")
const TolagayPrison = preload("res://scenes/chapters/tolagay_prison.tscn")
const DuleyFinale = preload("res://scenes/chapters/duley_finale.tscn")
const AuctionRoom = preload("res://scenes/chapters/auction_room.tscn")
const Heroes = preload("res://scripts/heroes.gd")
const Enemies = preload("res://scripts/enemies.gd")

static var _ports := {}
static func portrait(id: String) -> Texture2D:
	if not _ports.has(id):
		var p := "res://art/portraits/%s.png" % id
		_ports[id] = load(p) if ResourceLoader.exists(p) else null
	return _ports[id]

func port_rect(parent: Control, size: float) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(size, size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)
	return tr

var world: World
var tutorial_cave: Node3D
var dark_cave: Node3D
var zhelayak_prison: Node3D
var koltausar_lake: Node3D
var sakkulak_secret: Node3D
var tolagay_prison: Node3D
var duley_finale: Node3D
var auction_room: Node3D
var combat_arena: Node3D
var replay_cave_button: Button
var layer: CanvasLayer
var ui: Control
var players := {}          # peer_id -> {"nick": String, "lvl": int}
var screens := {}
var current := ""
var sys_box: VBoxContainer
var hud: Control
var status_lbl: Label
var nick_edit: LineEdit
var ip_edit: LineEdit
var lobby_players: Label
var lobby_info: Label
var gate_btns: Array = []
var shop_gold: Label
var shop_msg: Label
var shop_pot: Button
var shop_chests: Array = []
var shop_from := "menu"
var lobby_wait: Label
var stats_rows := {}
var stats_head: Label
var stats_der: Label
var end_title: Label
var end_sub: Label
var h_lvl: Label
var h_rank: Label
var h_hp: ProgressBar
var h_mp: ProgressBar
var h_xp: ProgressBar
var h_info: Label
var h_skills: Label
var vignette: ColorRect
var slots: Array = []
var minimap: Control
var h_right: Label
var h_party: Label
var h_prompt: Label
var boss_box: VBoxContainer
var boss_lbl: Label
var boss_bar: ProgressBar
var mode := ""             # solo / host / client
var stats_from := ""
var heroes_from := "menu"
var chest_from := "menu"
var hero_btns := {}
var hero_view := "kael"
var hd_name: Label
var hd_port: TextureRect
var ch_port: TextureRect
var h_port: TextureRect
var boss_port: TextureRect
var hd_cls: Label
var hd_desc: Label
var hd_abil: Label
var hd_mult: Label
var hd_select: Button
var chest_lbl: Label
var chest_btn: Button
var pity_lbl: Label
var ch_title: Label
var ch_panel: PanelContainer
var ch_name: Label
var ch_info: Label
var ch_again: Button
var end_chest: Button

func _ready() -> void:
	world = World.new()
	world.name = "World"
	world.main = self
	add_child(world)
	var vl := CanvasLayer.new()
	vl.layer = 0
	add_child(vl)
	vignette = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = preload("res://scripts/fx.gd").shader(preload("res://scripts/fx.gd").VIGNETTE)
	vignette.material = vm
	vl.add_child(vignette)
	layer = CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_conn_failed)
	multiplayer.server_disconnected.connect(_on_server_gone)
	build_ui()
	show_screen("menu")
	world.show_menu_scene(true)
	var fade := ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl := CanvasLayer.new()
	fl.layer = 50
	add_child(fl)
	fl.add_child(fade)
	var ft := fade.create_tween()
	ft.tween_property(fade, "color:a", 0.0, 1.4).set_delay(.2)
	ft.tween_callback(fl.queue_free)
	if Game.test_role != "": run_test()

# ============================================================ UI construction
func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = Game.font
	t.default_font_size = 18
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.02, .06, .14, .94)
	sb.border_color = Color(.25, .66, 1)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(.1, .45, 1, .45)
	sb.shadow_size = 14
	sb.set_content_margin_all(22)
	t.set_stylebox("panel", "PanelContainer", sb)
	var bn := StyleBoxFlat.new()
	bn.bg_color = Color(.07, .19, .34)
	bn.border_color = Color(.25, .66, 1, .8)
	bn.set_border_width_all(1)
	bn.set_corner_radius_all(3)
	bn.set_content_margin_all(10)
	var bh: StyleBoxFlat = bn.duplicate()
	bh.bg_color = Color(.12, .32, .58)
	var bp: StyleBoxFlat = bn.duplicate()
	bp.bg_color = Color(.2, .45, .8)
	var bd: StyleBoxFlat = bn.duplicate()
	bd.bg_color = Color(.05, .07, .1)
	bd.border_color = Color(.2, .25, .3)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, bn)
		t.set_stylebox("hover", type, bh)
		t.set_stylebox("pressed", type, bp)
		t.set_stylebox("disabled", type, bd)
		t.set_stylebox("focus", type, StyleBoxEmpty.new())
		t.set_color("font_color", type, Color(.85, .93, 1))
		t.set_color("font_disabled_color", type, Color(.4, .45, .5))
	var le: StyleBoxFlat = bn.duplicate()
	le.bg_color = Color(.01, .03, .08)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", bh)
	t.set_color("font_color", "Label", Color(.82, .91, 1))
	return t

func build_ui() -> void:
	if ui: ui.queue_free()
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = make_theme()
	layer.add_child(ui)
	screens.clear()
	build_hud()
	build_menu()
	build_lobby()
	build_stats()
	build_pause()
	build_end()
	build_heroes()
	build_chest()
	build_bestiary()
	build_boon()
	build_shop()
	sys_box = VBoxContainer.new()
	sys_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(sys_box)
	place(sys_box, Vector4(.5, 0, .5, 0), Vector4(-600, 84, 600, 400))

func place(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w

## glass panel docked on the left, leaving the 3D village visible on the right
func screen_left(sname: String, w: float) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	ui.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	place(shade, Vector4(0, 0, 0, 1), Vector4(0, 0, w + 120, 0))
	var grad := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(.0, .02, .06, .85))
	g.set_color(1, Color(.0, .02, .06, 0))
	grad.gradient = g
	grad.fill_to = Vector2(1, 0)
	var tr := TextureRect.new()
	tr.texture = grad
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tr)
	place(tr, Vector4(0, 0, 0, 1), Vector4(0, 0, w + 260, 0))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(vb)
	place(vb, Vector4(0, 0, 0, 1), Vector4(48, 20, 48 + w, -20))
	screens[sname] = root
	return vb

func logo(parent: Control) -> void:
	var t := lab(parent, Game.T("title"), 66, Color(.75, .92, 1))
	t.add_theme_color_override("font_outline_color", Color(.08, .2, .55))
	t.add_theme_constant_override("outline_size", 14)
	t.add_theme_color_override("font_shadow_color", Color(.25, .55, 1, .55))
	t.add_theme_constant_override("shadow_outline_size", 26)
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 0)
	var orn := lab(parent, "◆━━━━━━━━━━  ✦  ━━━━━━━━━━◆", 16, Color(1, .8, .35))
	orn.add_theme_color_override("font_shadow_color", Color(1, .6, .2, .5))
	orn.add_theme_constant_override("shadow_outline_size", 10)
	var st := lab(parent, Game.T("subtitle"), 24, Color(.6, .78, 1))
	st.add_theme_color_override("font_outline_color", Color(0, 0, 0, .8))
	st.add_theme_constant_override("outline_size", 6)

func screen(sname: String, min_w: float) -> VBoxContainer:
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.visible = false
	ui.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size.x = min_w
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	screens[sname] = cc
	return vb

func lab(parent: Control, text: String, size := 18, col := Color(.82, .91, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func btn(parent: Control, text: String, cb: Callable, min_w := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(min_w, 44)
	b.pressed.connect(cb)
	b.pressed.connect(func(): Sfx.play("click"))
	parent.add_child(b)
	return b

func bar(parent: Control, col: Color, h: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, h)
	b.max_value = 1.0
	b.step = 0.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, .65)
	bg.border_color = Color(.25, .66, 1, .5)
	bg.set_border_width_all(1)
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	b.add_child(l)
	return b

func bar_set(b: ProgressBar, v: float, text := "") -> void:
	b.value = clampf(v, 0, 1)
	var l: Label = b.get_child(0)
	if l.text != text: l.text = text

func build_menu() -> void:
	var vb := screen_left("menu", 520)
	vb.add_theme_constant_override("separation", 7)
	logo(vb)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var nl := lab(hb, Game.T("nick") + ":")
	nl.custom_minimum_size.x = 140
	nick_edit = LineEdit.new()
	nick_edit.placeholder_text = Game.T("nick_ph")
	nick_edit.text = Game.data.nick
	nick_edit.max_length = 16
	nick_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(nick_edit)
	var hb2 := HBoxContainer.new()
	vb.add_child(hb2)
	var ll := lab(hb2, Game.T("lang") + ":")
	ll.custom_minimum_size.x = 140
	var ob := OptionButton.new()
	ob.focus_mode = Control.FOCUS_NONE
	for n in ["Қазақша", "Русский", "English"]: ob.add_item(n)
	ob.selected = Game.data.lang
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ob.item_selected.connect(func(i):
		Game.data.nick = nick_edit.text.strip_edges()
		Game.data.lang = i
		Game.save()
		build_ui()
		show_screen("menu"))
	hb2.add_child(ob)
	lab(vb, Game.T("profile", [Game.data.lvl, Game.data.kills, Game.data.pot]) + "  ·  " + Game.T("gold", [Game.data.gold]), 15, Color(.6, .76, .9))
	btn(vb, "%s   (%s)" % [Game.T("heroes_btn"), Game.T("chests", [Game.data.chests.size()])], func(): open_heroes("menu"))
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	vb.add_child(mrow)
	var sbtn := btn(mrow, "%s   (%s)" % [Game.T("shop_btn"), Game.T("gold", [Game.data.gold])], func(): open_shop("menu"))
	sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bbtn := btn(mrow, Game.T("bestiary_btn"), func(): show_screen("bestiary"))
	bbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var solo_row := HBoxContainer.new()
	solo_row.add_theme_constant_override("separation", 8)
	vb.add_child(solo_row)
	btn(solo_row, Game.T("solo"), start_solo).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn(solo_row, Game.T("arena_title"), open_combat_arena).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn(vb, Game.T("host"), start_host)
	var hb3 := HBoxContainer.new()
	vb.add_child(hb3)
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = Game.T("ip_ph")
	ip_edit.text = "127.0.0.1"
	ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb3.add_child(ip_edit)
	btn(hb3, Game.T("join"), start_join, 160)
	status_lbl = lab(vb, "", 16, Color(1, .55, .6))
	var hb4 := HBoxContainer.new()
	hb4.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb4)
	btn(hb4, Game.T("stats_btn"), func(): open_stats(), 240)
	btn(hb4, Game.T("sound_on") if Game.data.get("sound", true) else Game.T("sound_off"), func():
		Sfx.set_enabled(not Game.data.get("sound", true))
		build_ui()
		show_screen("menu"), 240)
	btn(hb4, Game.T("quit"), func(): get_tree().quit(), 160)
	var help := lab(vb, Game.T("controls"), 13, Color(.48, .6, .75))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 600
	lab(vb, "3D: KayKit — Kay Lousberg (kaylousberg.com, CC0)", 11, Color(.4, .5, .6))

func build_lobby() -> void:
	var vb := screen("lobby", 860)
	lab(vb, Game.T("lobby"), 34, Color(.55, .85, 1))
	lobby_players = lab(vb, "", 18)
	lobby_info = lab(vb, "", 15, Color(.6, .76, .9))
	lobby_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab(vb, Game.T("map_title"), 18, Color(1, .85, .45))
	vb.add_child(build_map_view())
	lobby_wait = lab(vb, "", 16, Color(1, .85, .45))
	var lh := HBoxContainer.new()
	lh.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(lh)
	btn(lh, Game.T("change_hero"), func(): open_heroes("lobby"), 260)
	btn(lh, Game.T("shop_btn"), func(): open_shop("lobby"), 200)
	btn(lh, Game.T("main_menu"), leave, 260)
	replay_cave_button = btn(vb, Game.T("cave_replay"), open_tutorial_cave)

func build_stats() -> void:
	var vb := screen("stats", 560)
	lab(vb, Game.T("st_title"), 26, Color(.55, .85, 1))
	stats_head = lab(vb, "", 17)
	stats_rows.clear()
	for k in ["str", "agi", "vit", "int"]:
		var hb := HBoxContainer.new()
		vb.add_child(hb)
		var l := lab(hb, "", 18)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b1 := btn(hb, "+1", func(): add_stat(k, 1), 60)
		var b5 := btn(hb, "+5", func(): add_stat(k, 5), 60)
		stats_rows[k] = [l, b1, b5]
	stats_der = lab(vb, "", 14, Color(.6, .76, .9))
	btn(vb, Game.T("close"), close_stats)

func build_pause() -> void:
	var vb := screen("pause", 380)
	lab(vb, Game.T("menu_title"), 30, Color(.55, .85, 1))
	btn(vb, Game.T("resume"), func(): hide_screens())
	btn(vb, Game.T("stats_btn"), func(): open_stats())
	btn(vb, Game.T("exit_menu"), leave)

func build_end() -> void:
	var vb := screen("end", 520)
	end_title = lab(vb, "", 34)
	end_grade = lab(vb, "", 110, Color(1, .85, .35))
	end_grade.add_theme_color_override("font_outline_color", Color(0, 0, 0, .9))
	end_grade.add_theme_constant_override("outline_size", 14)
	end_grade.add_theme_constant_override("shadow_outline_size", 34)
	end_grade.add_theme_constant_override("shadow_offset_x", 0)
	end_grade.add_theme_constant_override("shadow_offset_y", 0)
	end_stats = lab(vb, "", 16, Color(.75, .86, 1))
	end_sub = lab(vb, "", 17)
	end_chest = btn(vb, Game.T("open_chest"), func():
		back_to_lobby()
		open_chest_flow(current))
	btn(vb, Game.T("back_lobby"), func(): back_to_lobby())

const MAP_POS := [Vector2(70, 230), Vector2(190, 110), Vector2(320, 225), Vector2(440, 95), Vector2(560, 215), Vector2(680, 90), Vector2(760, 225)]

func build_map_view() -> Control:
	var m := Control.new()
	m.custom_minimum_size = Vector2(830, 300)
	var bg := Panel.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.05, .07, .05, .9)
	sb.border_color = Color(.4, .35, .2)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	bg.add_theme_stylebox_override("panel", sb)
	m.add_child(bg)
	# terrain decoration
	for k in 40:
		var d := ColorRect.new()
		d.color = Color(.15, .18, .1, .5)
		d.size = Vector2(randf_range(6, 20), 2)
		d.position = Vector2(randf_range(10, 810), randf_range(10, 290))
		m.add_child(d)
	var line := Line2D.new()
	line.width = 5
	line.default_color = Color(.75, .6, .3, .7)
	for p in MAP_POS: line.add_point(p)
	m.add_child(line)
	gate_btns.clear()
	for i in MAP_POS.size():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size = Vector2(140, 84)
		b.position = MAP_POS[i] - b.size / 2
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(func(): choose_gate(i))
		m.add_child(b)
		gate_btns.append(b)
	return m

func build_shop() -> void:
	var vb := screen("shop", 520)
	lab(vb, Game.T("shop_title"), 30, Color(1, .85, .45))
	shop_gold = lab(vb, "", 22, Color(1, .85, .3))
	shop_pot = btn(vb, "", func():
		if Game.buy(Game.POT_PRICE):
			Game.data.pot += 1
			Game.save()
			shop_msg.text = Game.T("bought")
		else: shop_msg.text = Game.T("no_gold")
		refresh_shop())
	shop_chests.clear()
	for r in Game.RANKS.size():
		var b := btn(vb, "", func():
			if Game.buy(Game.chest_price(r)):
				Game.data.chests.append(r)
				Game.save()
				shop_msg.text = Game.T("bought")
			else: shop_msg.text = Game.T("no_gold")
			refresh_shop())
		shop_chests.append(b)
	shop_msg = lab(vb, "", 16, Color(1, .6, .6))
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	btn(hb, Game.T("open_chest"), func(): open_chest_flow("shop"), 230)
	btn(hb, Game.T("back"), func(): close_shop(), 230)

func open_shop(from: String) -> void:
	shop_from = from
	shop_msg.text = ""
	show_screen("shop")

func close_shop() -> void:
	if shop_from == "menu":
		build_ui()
		show_screen("menu")
	else: show_screen(shop_from)

func refresh_shop() -> void:
	shop_gold.text = Game.T("gold", [Game.data.gold])
	shop_pot.text = Game.T("buy_pot", [Game.POT_PRICE, Game.data.pot])
	for r in shop_chests.size():
		var b: Button = shop_chests[r]
		b.visible = r <= Game.data.unl
		b.text = Game.T("buy_chest", [Game.T("chest_name", [Game.RANKS[r]]), Game.chest_price(r)])
		b.add_theme_color_override("font_color", Game.RANK_COL[r])

func build_heroes() -> void:
	var vb := screen("heroes", 980)
	lab(vb, Game.T("heroes_title"), 30, Color(.55, .85, 1))
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 16)
	vb.add_child(top)
	chest_lbl = lab(top, "", 18, Color(1, .85, .45))
	chest_btn = btn(top, Game.T("open_chest"), func(): open_chest_flow("heroes"), 220)
	pity_lbl = lab(top, "", 13, Color(.6, .76, .9))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	vb.add_child(hb)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	hb.add_child(grid)
	hero_btns.clear()
	for id in Heroes.ORDER:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(118, 128)
		b.add_theme_font_size_override("font_size", 13)
		b.icon = portrait(id)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.pressed.connect(func():
			hero_view = id
			refresh_heroes())
		grid.add_child(b)
		hero_btns[id] = b
	var det := VBoxContainer.new()
	det.custom_minimum_size.x = 400
	det.add_theme_constant_override("separation", 8)
	hb.add_child(det)
	hd_port = port_rect(det, 150)
	hd_name = lab(det, "", 28)
	hd_cls = lab(det, "", 16)
	hd_desc = lab(det, "", 15, Color(.7, .82, .95))
	hd_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hd_desc.custom_minimum_size.x = 380
	hd_abil = lab(det, "", 15)
	hd_abil.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hd_mult = lab(det, "", 13, Color(.6, .76, .9))
	hd_select = btn(det, Game.T("select"), func(): select_hero(hero_view))
	btn(vb, Game.T("back"), func(): show_screen(heroes_from))

func build_bestiary() -> void:
	var vb := screen("bestiary", 900)
	lab(vb, Game.T("bestiary_title"), 28, Color(.55, .85, 1))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(880, 500)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	sc.add_child(rows)
	var L: int = Game.data.lang
	for r in Enemies.RANK_POOL.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		rows.add_child(row)
		var rl := lab(row, "%s\n%s" % [Game.RANKS[r], Game.REGIONS[r][L]], 15, Game.RANK_COL[r])
		rl.custom_minimum_size = Vector2(130, 0)
		var kinds: Array = []
		for k in Enemies.RANK_POOL[r]:
			if not kinds.has(k): kinds.append(k)
		kinds.append(Enemies.RANK_BOSS[r])
		for k in kinds:
			var cell := VBoxContainer.new()
			cell.custom_minimum_size = Vector2(150, 0)
			row.add_child(cell)
			var pr := port_rect(cell, 96)
			pr.texture = portrait(k)
			pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var boss: bool = k == Enemies.RANK_BOSS[r]
			lab(cell, Enemies.ET[k].n + ("\n★ " + Game.T("boss_tag") if boss else ""), 14, Color(1, .6, .65) if boss else Color(.82, .91, 1))
	btn(vb, Game.T("back"), func():
		build_ui()
		show_screen("menu"))

func build_chest() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.visible = false
	ui.add_child(root)
	screens["chest"] = root
	ch_title = lab(root, "", 34, Color(1, .85, .45))
	place(ch_title, Vector4(.5, 0, .5, 0), Vector4(-400, 30, 400, 80))
	ch_panel = PanelContainer.new()
	root.add_child(ch_panel)
	place(ch_panel, Vector4(.5, 1, .5, 1), Vector4(-320, -250, 320, -24))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	ch_panel.add_child(vb)
	var chb := HBoxContainer.new()
	chb.alignment = BoxContainer.ALIGNMENT_CENTER
	chb.add_theme_constant_override("separation", 16)
	vb.add_child(chb)
	ch_port = port_rect(chb, 120)
	var chv := VBoxContainer.new()
	chv.alignment = BoxContainer.ALIGNMENT_CENTER
	chb.add_child(chv)
	ch_name = lab(chv, "", 32)
	ch_info = lab(chv, "", 17)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)
	ch_again = btn(hb, "", func(): open_chest_flow(chest_from), 230)
	btn(hb, Game.T("close"), close_chest, 230)

func build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	ui.add_child(hud)
	h_port = port_rect(hud, 96)
	h_port.position = Vector2(14, 14)
	h_port.size = Vector2(96, 96)
	var pc := PanelContainer.new()
	pc.position = Vector2(116, 14)
	pc.custom_minimum_size = Vector2(320, 0)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.02, .06, .14, .82)
	sb.border_color = Color(.25, .66, 1)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(10)
	pc.add_theme_stylebox_override("panel", sb)
	hud.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	pc.add_child(vb)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	h_lvl = lab(hb, "", 20, Color.WHITE)
	h_rank = lab(hb, "", 16)
	h_rank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h_hp = bar(vb, Color(.88, .2, .29), 20)
	h_mp = bar(vb, Color(.18, .55, .88), 16)
	h_xp = bar(vb, Color(1, .82, .25), 8)
	h_info = lab(vb, "", 13, Color(.6, .76, .9))
	h_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h_party = lab(hud, "", 15, Color(.55, .85, 1))
	h_party.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h_party.position = Vector2(18, 170)
	h_skills = lab(hud, "", 16, Color(.85, .93, 1))
	h_skills.visible = false
	var bar_box := HBoxContainer.new()
	bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_box.add_theme_constant_override("separation", 10)
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bar_box)
	place(bar_box, Vector4(.5, 1, .5, 1), Vector4(-360, -112, 360, -10))
	slots.clear()
	for k in 6: slots.append(make_slot(bar_box))
	h_boons = lab(hud, "", 19, Color(1, .88, .5))
	h_boons.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	h_boons.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	h_boons.add_theme_color_override("font_outline_color", Color.BLACK)
	h_boons.add_theme_constant_override("outline_size", 5)
	place(h_boons, Vector4(0, 1, 0, 1), Vector4(18, -150, 330, -16))
	minimap = preload("res://scripts/minimap.gd").new()
	minimap.world = world
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(minimap)
	place(minimap, Vector4(1, 0, 1, 0), Vector4(-176, 68, -16, 190))
	h_right = lab(hud, "", 16)
	place(h_right, Vector4(1, 0, 1, 0), Vector4(-420, 16, -20, 60))
	h_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h_prompt = lab(hud, "", 20, Color(1, .5, .55))
	place(h_prompt, Vector4(.5, .5, .5, .5), Vector4(-500, 110, 500, 150))
	boss_box = VBoxContainer.new()
	place(boss_box, Vector4(.5, 0, .5, 0), Vector4(-300, 12, 300, 70))
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(boss_box)
	boss_port = port_rect(hud, 64)
	place(boss_port, Vector4(.5, 0, .5, 0), Vector4(308, 8, 372, 72))
	boss_lbl = lab(boss_box, "", 20, Color(.85, .6, 1))
	boss_bar = bar(boss_box, Color(.8, .12, .3), 16)

func make_slot(parent: Control) -> Dictionary:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	parent.add_child(col)
	var p := Panel.new()
	p.custom_minimum_size = Vector2(70, 70)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.03, .07, .16, .9)
	sb.border_color = Color(.3, .6, 1, .9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.shadow_color = Color(.1, .4, 1, .35)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	col.add_child(p)
	var icon := Label.new()
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 32)
	p.add_child(icon)
	var cdr := ColorRect.new()
	cdr.color = Color(0, 0, 0, .65)
	cdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(cdr)
	var cdl := Label.new()
	cdl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cdl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cdl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cdl.add_theme_font_size_override("font_size", 20)
	cdl.add_theme_color_override("font_outline_color", Color.BLACK)
	cdl.add_theme_constant_override("outline_size", 6)
	p.add_child(cdl)
	var key := Label.new()
	key.position = Vector2(5, 2)
	key.add_theme_font_size_override("font_size", 11)
	key.add_theme_color_override("font_color", Color(1, .85, .45))
	p.add_child(key)
	var name_l := lab(col, "", 11, Color(.75, .85, 1))
	name_l.custom_minimum_size.x = 70
	name_l.clip_text = true
	return {"panel": p, "sb": sb, "icon": icon, "cd": cdr, "cdl": cdl, "key": key, "name": name_l}

const GLYPH := {"melee": "⚔", "shot": "➶", "proj": "➹", "nova": "✺", "heal": "✚", "taunt": "⛨", "buff": "✦", "blink": "➤",
	"leap": "⤒", "chain": "ϟ", "field": "◎", "target": "☄"}

func slot_set(sl: Dictionary, key: String, glyph: String, nm: String, c: Color, cd: float, cd_max: float) -> void:
	sl.key.text = key
	sl.icon.text = glyph
	sl.icon.add_theme_color_override("font_color", c)
	sl.name.text = nm
	var f := clampf(cd / maxf(cd_max, .01), 0, 1)
	sl.cd.position = Vector2(0, 70 * (1 - f))
	sl.cd.size = Vector2(70, 70 * f)
	sl.cdl.text = ("%.1f" % cd) if cd > .05 and cd_max > .6 else ""
	sl.sb.border_color = Color(c, .95) if f <= 0 else Color(.25, .3, .4, .9)

func hurt_flash(v: float) -> void:
	var m: ShaderMaterial = vignette.material
	var tw := create_tween()
	tw.tween_method(func(x: float): m.set_shader_parameter("hurt", x), v, 0.0, .45)

# ============================================================ screens
func show_screen(sname: String) -> void:
	for k in screens: screens[k].visible = k == sname
	current = sname
	match sname:
		"lobby":
			replay_cave_button.visible = mode == "solo"
			refresh_lobby()
		"stats": refresh_stats()
		"heroes": refresh_heroes()
		"shop": refresh_shop()

func hide_screens() -> void:
	for k in screens: screens[k].visible = false
	current = ""

func ui_blocking() -> bool:
	return current != ""

func sys(text: String, kind := "blue") -> void:
	var cols := {"blue": Color(.25, .66, 1), "gold": Color(1, .82, .25), "red": Color(1, .3, .36)}
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(.02, .06, .14, .94)
	sb.border_color = cols.get(kind, cols.blue)
	sb.set_border_width_all(2)
	sb.shadow_color = Color(sb.border_color, .5)
	sb.shadow_size = 10
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	if kind != "blue": Sfx.play("ping", -6.0, .8 if kind == "red" else 1.2)
	var l := lab(pc, text, 17, Color(1, .95, .8) if kind == "gold" else (Color(1, .85, .87) if kind == "red" else Color(.85, .93, 1)))
	sys_box.add_child(pc)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.modulate.a = 0.0
	pc.scale = Vector2(1, .15)
	var tp := pc.create_tween()
	tp.set_parallel(true)
	tp.tween_property(pc, "modulate:a", 1.0, .16)
	tp.tween_property(pc, "scale", Vector2.ONE, .2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	while sys_box.get_child_count() > 4: sys_box.get_child(0).free()
	var tw := pc.create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(pc, "modulate:a", 0.0, .6)
	tw.tween_callback(pc.queue_free)

# ============================================================ networking
func valid_nick() -> bool:
	var n := nick_edit.text.strip_edges()
	if n.length() < 3:
		status_lbl.text = Game.T("need_nick")
		return false
	Game.data.nick = n
	Game.save()
	return true

func start_solo(first_chapter := true) -> void:
	if not valid_nick(): return
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = "solo"
	players = {1: my_info()}
	if not first_chapter or Game.data.chapter >= 7:
		show_screen("lobby")
	elif Game.data.chapter == 6:
		open_duley_finale()
	elif Game.data.chapter == 5:
		open_tolagay_prison()
	elif Game.data.chapter == 4 and not Game.data.items.has("auction"):
		open_auction_room()
	elif Game.data.chapter == 4:
		open_sakkulak_secret()
	elif Game.data.chapter == 3:
		open_koltausar_lake()
	elif Game.data.chapter == 2:
		open_zhelayak_prison()
	elif Game.data.chapter == 1:
		open_dark_cave()
	else:
		open_tutorial_cave()


func chapter_open() -> bool:
	return is_instance_valid(tutorial_cave) or is_instance_valid(dark_cave) or is_instance_valid(zhelayak_prison) \
		or is_instance_valid(koltausar_lake) or is_instance_valid(sakkulak_secret) or is_instance_valid(tolagay_prison) or is_instance_valid(duley_finale) or is_instance_valid(auction_room)


func open_tutorial_cave() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	tutorial_cave = TutorialCave.instantiate()
	tutorial_cave.closed.connect(close_tutorial_cave)
	add_child(tutorial_cave)


func close_tutorial_cave(completed: bool) -> void:
	tutorial_cave.hide()
	tutorial_cave.queue_free()
	tutorial_cave = null
	if completed:
		Game.data.chapter = maxi(Game.data.chapter, 1)
		Game.save()
		open_dark_cave()
	else:
		restore_chapter_menu(false)


func open_dark_cave() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	dark_cave = DarkCave.instantiate()
	dark_cave.closed.connect(close_dark_cave)
	add_child(dark_cave)


func close_dark_cave(completed: bool) -> void:
	dark_cave.hide()
	dark_cave.queue_free()
	dark_cave = null
	if completed:
		Game.data.chapter = maxi(Game.data.chapter, 2)
		Game.save()
		open_zhelayak_prison()
	else:
		restore_chapter_menu(false)


func open_zhelayak_prison() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	zhelayak_prison = ZhelayakPrison.instantiate()
	zhelayak_prison.closed.connect(close_zhelayak_prison)
	add_child(zhelayak_prison)


func close_zhelayak_prison(completed: bool) -> void:
	zhelayak_prison.hide()
	zhelayak_prison.queue_free()
	zhelayak_prison = null
	if completed:
		Game.data.chapter = maxi(Game.data.chapter, 3)
		Game.save()
		open_koltausar_lake()
	else:
		restore_chapter_menu(false)


func open_koltausar_lake() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	koltausar_lake = KoltausarLake.instantiate()
	koltausar_lake.closed.connect(close_koltausar_lake)
	add_child(koltausar_lake)


func close_koltausar_lake(completed: bool) -> void:
	koltausar_lake.hide()
	koltausar_lake.queue_free()
	koltausar_lake = null
	if completed:
		Game.data.chapter = maxi(Game.data.chapter, 4)
		Game.save()
		open_auction_room()
	else:
		restore_chapter_menu(false)


func open_auction_room() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	auction_room = AuctionRoom.instantiate()
	auction_room.closed.connect(close_auction_room)
	add_child(auction_room)


func close_auction_room(completed: bool) -> void:
	auction_room.hide()
	auction_room.queue_free()
	auction_room = null
	if completed:
		open_sakkulak_secret()
	else:
		restore_chapter_menu(false)


func open_sakkulak_secret() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	sakkulak_secret = SakkulakSecret.instantiate()
	sakkulak_secret.closed.connect(close_sakkulak_secret)
	add_child(sakkulak_secret)


func close_sakkulak_secret(completed: bool) -> void:
	sakkulak_secret.hide()
	sakkulak_secret.queue_free()
	sakkulak_secret = null
	if completed:
		Game.data.chapter = maxi(Game.data.chapter, 5)
		Game.save()
		open_tolagay_prison()
	else:
		restore_chapter_menu(false)


func open_tolagay_prison() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	tolagay_prison = TolagayPrison.instantiate()
	tolagay_prison.closed.connect(close_tolagay_prison)
	add_child(tolagay_prison)


func close_tolagay_prison(completed: bool) -> void:
	tolagay_prison.hide()
	tolagay_prison.queue_free()
	tolagay_prison = null
	if completed:
		Game.data.chapter = maxi(Game.data.chapter, 6)
		Game.save()
		open_duley_finale()
	else:
		restore_chapter_menu(false)


func open_duley_finale() -> void:
	if chapter_open() or mode != "solo":
		return
	hide_screens()
	hud.hide()
	world.hide()
	duley_finale = DuleyFinale.instantiate()
	duley_finale.closed.connect(close_duley_finale)
	add_child(duley_finale)


func close_duley_finale(completed: bool) -> void:
	duley_finale.hide()
	duley_finale.queue_free()
	duley_finale = null
	if completed:
		Game.data.chapter = maxi(Game.data.chapter, 7)
		Game.save()
	restore_chapter_menu(completed)


func restore_chapter_menu(completed: bool) -> void:
	world.show()
	world.cam.make_current()
	world.show_menu_scene(true)
	if completed:
		show_screen("lobby")
	else:
		leave()


func open_combat_arena() -> void:
	if is_instance_valid(combat_arena) or chapter_open():
		return
	hide_screens()
	hud.hide()
	world.hide()
	combat_arena = CombatArena.instantiate()
	combat_arena.closed.connect(close_combat_arena)
	add_child(combat_arena)


func close_combat_arena(_completed: bool) -> void:
	combat_arena.hide()
	combat_arena.queue_free()
	combat_arena = null
	world.show()
	world.cam.make_current()
	world.show_menu_scene(true)
	show_screen("menu")


func start_host() -> void:
	if not valid_nick(): return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 3) != OK:
		status_lbl.text = Game.T("host_fail")
		return
	multiplayer.multiplayer_peer = peer
	mode = "host"
	players = {1: my_info()}
	show_screen("lobby")

func start_join() -> void:
	if not valid_nick(): return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip_edit.text.strip_edges(), PORT) != OK:
		status_lbl.text = Game.T("conn_fail")
		return
	multiplayer.multiplayer_peer = peer
	mode = "client"
	status_lbl.text = Game.T("connecting")

func my_info() -> Dictionary:
	return {"nick": Game.data.nick, "lvl": Game.data.lvl, "hero": Game.data.hero, "stars": Game.stars()}

func _on_connected() -> void:
	register.rpc_id(1, my_info())
	show_screen("lobby")

func _on_conn_failed() -> void:
	reset_net()
	status_lbl.text = Game.T("conn_fail")

func _on_server_gone() -> void:
	leave()
	status_lbl.text = Game.T("disconnected")

func _on_peer_connected(_id: int) -> void:
	pass

func _on_peer_disconnected(id: int) -> void:
	if not multiplayer.is_server(): return
	if players.has(id):
		var nick: String = players[id]["nick"]
		players.erase(id)
		lobby_update.rpc(players)
		remove_hero.rpc(id)
		world.sys_msg.rpc("sys_left", "red", [nick])

@rpc("any_peer", "reliable")
func register(info: Dictionary) -> void:
	if not multiplayer.is_server(): return
	var id := multiplayer.get_remote_sender_id()
	players[id] = info
	lobby_update.rpc(players)
	world.sys_msg.rpc("sys_joined", "blue", [info.get("nick", "?")])
	if world.running: lobby_running.rpc_id(id)

@rpc("any_peer", "call_local", "reliable")
func update_info(info: Dictionary) -> void:
	if not multiplayer.is_server(): return
	var id := multiplayer.get_remote_sender_id()
	if id == 0: id = 1
	players[id] = info
	lobby_update.rpc(players)

@rpc("authority", "call_local", "reliable")
func lobby_update(p: Dictionary) -> void:
	players = p
	if current == "lobby": refresh_lobby()

@rpc("authority", "reliable")
func lobby_running() -> void:
	lobby_wait.text = Game.T("in_progress")

@rpc("authority", "call_local", "reliable")
func remove_hero(id: int) -> void:
	var h = world.heroes.get(id)
	if h:
		h.node.queue_free()
		world.heroes.erase(id)

func reset_net() -> void:
	if multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	mode = ""

func leave() -> void:
	world.running = false
	world.clear_level()
	world.show_menu_scene(true)
	reset_net()
	hud.visible = false
	build_ui()
	show_screen("menu")

# ============================================================ lobby
func refresh_lobby() -> void:
	var names: Array = []
	for id in players:
		var pi: Dictionary = players[id]
		var hd: Dictionary = Heroes.H.get(pi.get("hero", "kael"), Heroes.H.kael)
		names.append("• %s  (%s) — %s %s" % [pi.nick, Game.T("lvl", [pi.lvl]), hd.name, "★".repeat(int(pi.get("stars", 1)))])
	lobby_players.text = (Game.T("players", [players.size()]) + "\n" + "\n".join(names)) if mode != "solo" else Game.T("solo_mode") + ":\n" + "\n".join(names)
	if mode == "host":
		var ips: Array = []
		for a in IP.get_local_addresses():
			if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"): ips.append(a)
		lobby_info.text = Game.T("your_ip", ["  /  ".join(ips)]) + "\n" + Game.T("net_hint")
	else:
		lobby_info.text = ""
	var is_host := multiplayer.is_server()
	var L: int = Game.data.lang
	for i in gate_btns.size():
		var b: Button = gate_btns[i]
		var unlocked: bool = i <= Game.data.unl
		var boss_txt: String = Game.RANK_BOSS[i] if unlocked else Game.T("locked")
		b.text = Game.T("region_btn", [Game.RANKS[i], Game.REGIONS[i][L], boss_txt, "⚔", Game.REC_LVL[i]])
		b.disabled = not (is_host and unlocked)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(Game.RANK_COL[i].darkened(.75), .95) if unlocked else Color(.04, .05, .07, .95)
		sb.border_color = Game.RANK_COL[i] if unlocked else Color(.2, .22, .26)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("disabled", sb)
		var sh: StyleBoxFlat = sb.duplicate()
		sh.bg_color = Game.RANK_COL[i].darkened(.5)
		b.add_theme_stylebox_override("hover", sh)
		b.add_theme_color_override("font_color", Game.RANK_COL[i])
		b.add_theme_color_override("font_disabled_color", Game.RANK_COL[i].darkened(.2) if unlocked else Color(.35, .38, .42))
	lobby_wait.text = "" if is_host else Game.T("wait_host")

func choose_gate(i: int) -> void:
	if not multiplayer.is_server(): return
	for id in players: players[id]["lvl"] = players[id]["lvl"]
	world.host_start_gate(i)

func back_to_lobby() -> void:
	world.clear_level()
	world.running = false
	world.show_menu_scene(true)
	hud.visible = false
	if mode == "":
		show_screen("menu")
	else:
		sync_my_info()
		show_screen("lobby")

# ============================================================ world callbacks
func on_floor_started() -> void:
	hide_screens()
	hud.visible = true

func on_gate_end(win: bool, lost: int) -> void:
	if win:
		end_title.text = Game.T("clear_title")
		end_title.add_theme_color_override("font_color", Color(1, .88, .45))
		end_sub.text = Game.T("clear_sub", [Game.RANKS[world.rank], Game.T("chest_name", [Game.RANKS[world.rank]])])
	else:
		end_title.text = Game.T("fail_title")
		end_title.add_theme_color_override("font_color", Color(1, .42, .48))
		end_sub.text = Game.T("fail_sub", [lost])
	end_chest.visible = win
	var rs: Dictionary = world.last_run
	var gcol: Color = {"S": Color(1, .82, .25), "A": Color(.7, .45, 1), "B": Color(.3, .7, 1), "C": Color(.7, .75, .8)}.get(rs.get("grade", "-"), Color(.6, .6, .6))
	end_grade.visible = win
	end_grade.text = rs.get("grade", "-")
	end_grade.add_theme_color_override("font_color", gcol)
	end_grade.add_theme_color_override("font_shadow_color", Color(gcol, .6))
	end_stats.text = Game.T("run_stats", [fmt_time(rs.get("time", 0.0)), rs.get("kills", 0), rs.get("dmg", 0.0), rs.get("taken", 0.0), rs.get("boons", 0), rs.get("downs", 0)])
	if win and rs.get("bonus", 0.0) > 0: end_stats.text += "\n" + Game.T("grade_bonus", [int(rs.bonus * 100)])
	vignette.material.set_shader_parameter("low", 0.0)
	for c in sys_box.get_children(): c.queue_free()
	hud.visible = false
	boon_pending = 0
	show_screen("end")
	if win:
		end_grade.pivot_offset = end_grade.size / 2
		end_grade.scale = Vector2(3, 3)
		end_grade.modulate.a = 0.0
		var gt := end_grade.create_tween()
		gt.set_parallel(true)
		gt.tween_property(end_grade, "scale", Vector2.ONE, .45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(.35)
		gt.tween_property(end_grade, "modulate:a", 1.0, .2).set_delay(.35)
		Sfx.play("reveal", 0, 1.1)

# ============================================================ stats
func open_stats() -> void:
	stats_from = current
	show_screen("stats")

func close_stats() -> void:
	if stats_from == "menu" or stats_from == "pause": show_screen(stats_from)
	else: hide_screens()

func add_stat(k: String, n: int) -> void:
	var ohp := Game.max_hp()
	var omp := Game.max_mp()
	Game.add_stat(k, n)
	if world.me:
		world.me.hp += Game.max_hp() - ohp
		world.me.mp += Game.max_mp() - omp
	refresh_stats()

func refresh_stats() -> void:
	stats_head.text = Game.T("st_head", [Game.data.lvl, Game.data.pts])
	for k in stats_rows:
		var row: Array = stats_rows[k]
		row[0].text = "%s   %d" % [Game.T(k), Game.data[k]]
		row[1].disabled = Game.data.pts < 1
		row[2].disabled = Game.data.pts < 5
	stats_der.text = Game.T("st_der", [Game.max_hp(), Game.max_mp(), Game.power("str"), Game.power("agi"), Game.power("int"), Game.speed(), int(Game.crit_c() * 100), 1.0 / Game.atk_cd()])

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo): return
	if ev.keycode == KEY_C and (world.running or current == "menu" or current == "stats"):
		if current == "stats": close_stats()
		elif current == "" or current == "menu" or current == "pause": open_stats()
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_M and not (get_viewport().gui_get_focus_owner() is LineEdit):
		Sfx.set_enabled(not Game.data.get("sound", true))
		if current == "menu":
			build_ui()
			show_screen("menu")
	elif ev.keycode == KEY_ESCAPE and world.running:
		if current == "": show_screen("pause")
		elif current == "pause": hide_screens()
		elif current == "stats": close_stats()
		get_viewport().set_input_as_handled()

# ============================================================ heroes & chests
func sync_my_info() -> void:
	if mode == "solo": players = {1: my_info()}
	elif mode != "" and multiplayer.is_server(): update_info(my_info())
	elif mode != "": update_info.rpc_id(1, my_info())

func open_heroes(from: String) -> void:
	heroes_from = from
	hero_view = Game.data.hero
	show_screen("heroes")

func refresh_heroes() -> void:
	var L: int = Game.data.lang
	chest_lbl.text = Game.T("chests", [Game.data.chests.size()])
	chest_btn.disabled = Game.data.chests.is_empty()
	pity_lbl.text = Game.T("pity", [Heroes.PITY - Game.data.pity])
	for id in hero_btns:
		var b: Button = hero_btns[id]
		var hd: Dictionary = Heroes.H[id]
		var owned: bool = Game.data.owned.has(id)
		b.text = ("%s %s" % [hd.name, "★".repeat(Game.data.owned[id])]) if owned else "???"
		b.add_theme_color_override("icon_normal_color", Color.WHITE if owned else Color(.12, .12, .16))
		b.add_theme_color_override("icon_hover_color", Color.WHITE if owned else Color(.2, .2, .26))
		b.add_theme_color_override("icon_pressed_color", Color.WHITE if owned else Color(.2, .2, .26))
		b.add_theme_color_override("font_color", Heroes.RARITY_COL[hd.rar] if owned else Heroes.RARITY_COL[hd.rar].darkened(.5))
		b.add_theme_color_override("font_hover_color", Heroes.RARITY_COL[hd.rar])
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(.07, .19, .34) if id == hero_view else Color(.03, .07, .14)
		sb.border_color = Heroes.RARITY_COL[hd.rar] if owned else Color(.2, .25, .3)
		sb.set_border_width_all(3 if id == Game.data.hero else 1)
		sb.set_corner_radius_all(3)
		b.add_theme_stylebox_override("normal", sb)
	var hd: Dictionary = Heroes.H[hero_view]
	var owned: bool = Game.data.owned.has(hero_view)
	hd_name.text = hd.name if owned else "???"
	hd_port.texture = portrait(hero_view)
	hd_port.modulate = Color.WHITE if owned else Color(.12, .12, .16)
	hd_name.add_theme_color_override("font_color", Heroes.RARITY_COL[hd.rar])
	hd_cls.text = "%s · %s%s" % [hd.cls[L], Heroes.RARITY_NAME[hd.rar][L], ("  " + "★".repeat(Game.data.owned[hero_view])) if owned else ""]
	hd_desc.text = hd.desc[L] if owned else Game.T("locked_hero")
	hd_abil.text = "[%s] %s\n[Q] %s\n[E] %s" % [Game.T("ab_lmb"), hd.lmb.n[L], hd.q.n[L], hd.e.n[L]]
	var st: float = Heroes.RARITY_MULT[hd.rar] * (1.0 + .1 * (Game.data.owned.get(hero_view, 1) - 1))
	hd_mult.text = Game.T("hero_mult", [hd.hp * st, hd.dmg * st, hd.spd])
	hd_select.disabled = not owned or hero_view == Game.data.hero
	hd_select.text = Game.T("selected") if hero_view == Game.data.hero else Game.T("select")

func select_hero(id: String) -> void:
	if not Game.data.owned.has(id): return
	Game.data.hero = id
	Game.save()
	world.set_menu_hero(id)
	sync_my_info()
	refresh_heroes()

var last_chest := {}
func open_chest_flow(from: String) -> void:
	if from != "chest": chest_from = from
	if Game.data.chests.is_empty():
		show_screen(chest_from)
		return
	last_chest = Game.open_chest()
	show_screen("chest")
	ch_title.text = Game.T("chest_name", [Game.RANKS[last_chest.rank]])
	ch_title.add_theme_color_override("font_color", Game.RANK_COL[last_chest.rank])
	ch_panel.visible = false
	world.show_chest(last_chest.rank, last_chest.hero)

func on_chest_revealed() -> void:
	var L: int = Game.data.lang
	var hd: Dictionary = Heroes.H[last_chest.hero]
	ch_name.text = "%s  %s" % [hd.name, "★".repeat(last_chest.stars)]
	ch_port.texture = portrait(last_chest.hero)
	ch_name.add_theme_color_override("font_color", Heroes.RARITY_COL[hd.rar])
	ch_info.text = "%s · %s\n%s" % [Heroes.RARITY_NAME[hd.rar][L], hd.cls[L], Game.T("new_hero") if last_chest.new else Game.T("dup_hero", [last_chest.stars])]
	ch_again.text = "%s (%d)" % [Game.T("again"), Game.data.chests.size()]
	ch_again.disabled = Game.data.chests.is_empty()
	ch_panel.visible = true
	sync_my_info()

func close_chest() -> void:
	world.hide_chest()
	if chest_from == "heroes": open_heroes(heroes_from)
	elif chest_from == "shop": show_screen("shop")
	elif chest_from == "menu":
		build_ui()
		show_screen("menu")
	else: show_screen(chest_from)

# ============================================================ HUD
func _process(_d: float) -> void:
	world.paused = mode == "solo" and (current == "pause" or current == "stats" or current == "boon") and world.running
	if current == "boon" and world.me: world.me.inv = maxf(world.me.inv, .4)
	if not hud.visible or world.me == null: return
	var me = world.me
	h_lvl.text = Game.T("lvl", [Game.data.lvl])
	h_rank.text = Game.T("floor", [Game.RANKS[world.rank], world.floor_n])
	h_rank.add_theme_color_override("font_color", Game.RANK_COL[world.rank])
	bar_set(h_hp, me.hp / Game.max_hp(), "%d / %d" % [ceili(me.hp), ceili(Game.max_hp())])
	bar_set(h_mp, me.mp / Game.max_mp(), "%d / %d" % [me.mp, Game.max_mp()])
	bar_set(h_xp, float(Game.data.xp) / Game.xp_need(Game.data.lvl))
	var info := "XP %d / %d" % [Game.data.xp, Game.xp_need(Game.data.lvl)]
	if Game.data.pts > 0 and sin(world.t * 5) > -.3: info += "      " + Game.T("pts_hint", [Game.data.pts])
	h_info.text = info
	var cd := func(v: float) -> String: return " %.1f" % v if v > 0 else ""
	var L: int = Game.data.lang
	var d: Dictionary = me.def
	slot_set(slots[0], Game.T("ab_lmb"), GLYPH.get(d.lmb.t, "⚔"), d.lmb.n[L], d.look.wcol, me.atk, Game.atk_cd() * float(d.lmb.get("cd", 1.0)))
	slot_set(slots[1], "Q", GLYPH.get(d.q.t, "✦"), d.q.n[L], d.q.get("col", Color.WHITE), me.q, d.q.cd)
	slot_set(slots[2], "E", GLYPH.get(d.e.t, "✦"), d.e.n[L], d.e.get("col", Color.WHITE), me.e, d.e.cd)
	slot_set(slots[3], "SPACE", "»", ["Серпу", "Рывок", "Dash"][L], Color(.6, .85, 1), me.dash_cd, 1.1)
	slot_set(slots[4], "H", "♥", "×%d" % Game.data.pot, Color(1, .35, .45), me.pot_cd, 1.0)
	var ucol: Color = d.look.wcol
	slot_set(slots[5], "R", "✹", Boons.ULT.get(me.hid, ["", "", ""])[L], ucol if world.ult >= 100.0 else Color(.5, .55, .65), 100.0 - world.ult, 100.0)
	slots[5].cdl.text = "" if world.ult >= 100.0 else "%d%%" % world.ult
	if world.ult >= 100.0: slots[5].sb.border_color = ucol.lerp(Color.WHITE, .5 + .5 * sin(world.t * 8))
	if world.ult_t > 0: slots[5].cdl.text = "%.1f" % world.ult_t
	var bt := ""
	for b in Boons.LIST:
		var blv: int = world.boons.get(b.id, 0)
		if blv > 0: bt += "%s %s   " % [b.g, Boons.ROMAN[blv - 1]]
	if h_boons.text != bt: h_boons.text = bt
	(vignette.material as ShaderMaterial).set_shader_parameter("low", (.24 + .12 * sin(world.t * 7)) if me.hp < Game.max_hp() * .25 and not me.downed else 0.0)
	h_skills.text = "[%s] %s    [Q] %s%s    [E] %s%s    %s" % [Game.T("ab_lmb"), me.def.lmb.n[L], me.def.q.n[L], cd.call(me.q), me.def.e.n[L], cd.call(me.e),
		Game.T("skills_tail", [cd.call(me.dash_cd), Game.data.pot])]
	var my_allies := 0
	for a in world.allies.values():
		if a.owner == multiplayer.get_unique_id(): my_allies += 1
	h_right.text = "%s\n%s" % [Game.T("enemies_left", [world.enemies.size()]), Game.T("gold", [Game.data.gold])]
	h_party.text = ("%s\n%s\n" % [Game.T("spirits_hud", [my_allies]), Game.T("daily_ok") if Game.data.qdone else Game.T("daily", [Game.data.qkills, Game.DAILY_GOAL])])
	var party: Array = []
	for h in world.heroes.values():
		if h == me: continue
		party.append("%s   %s" % [h.nick, ("[" + Game.T("downed") + "]") if h.downed else "%d/%d" % [h.hp, h.maxhp]])
	h_party.text += "\n".join(party)
	h_prompt.text = Game.T("you_down") if me.downed else ""
	var b = world.boss()
	boss_box.visible = b != null and b.aggro
	boss_port.visible = boss_box.visible
	if boss_port.visible: boss_port.texture = portrait(b.kind)
	h_port.texture = portrait(me.hid)
	if boss_box.visible:
		boss_lbl.text = "[%s] %s" % [Game.RANKS[world.rank], world.ename(b.kind)]
		bar_set(boss_bar, b.hp / b.maxhp)

# ============================================================ automated tests (-- --test-solo / --test-host / --test-client)
func shot(n: String) -> void:
	var dir := ProjectSettings.globalize_path("res://test_shots")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/%s_%s.png" % [Game.test_role, n])
	print("shot ", n)

func safe_near(x: float, z: float, d: float) -> Vector2:
	for k in 24:
		var a := k * TAU / 24
		var px := x + sin(a + PI) * d
		var pz := z + cos(a + PI) * d
		if not world.dg.hits_wall(px, pz, .5) and world.dg.los(px, pz, x, z): return Vector2(px, pz)
	return Vector2(x, z)

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func run_test() -> void:
	nick_edit.text = {"solo": "Kuanysh", "host": "HostHero", "client": "Friend"}.get(Game.test_role, "Tester")
	await wait(1.9)
	shot("menu")
	if Game.test_role == "solo":
		open_heroes("menu")
		await wait(.4)
		shot("heroes")
		open_chest_flow("heroes")
		await wait(2.8)
		shot("chest")
		close_chest()
		for id in Heroes.ORDER: Game.data.owned[id] = 1 + randi() % 3
		start_solo(false)
		await wait(.3)
		shot("lobby")
		choose_gate(0)
		await wait(1.0)
		for hid in ["kael", "ignis", "zarek", "astra", "vargan", "selene"]:
			select_hero(hid)
			world.host_start_gate(0)
			await wait(.6)
			var en = world.enemies.values()[0]
			var p := safe_near(en.x, en.z, 3.0)
			world.me.x = p.x
			world.me.z = p.y
			Input.warp_mouse(get_viewport().get_visible_rect().size / 2 + Vector2(0, -40))
			await wait(.2)
			world.me.mp = 999
			world.toggle_lock()
			world.do_dash()
			await wait(.06)
			if hid == "kael" or hid == "astra": shot("dash_" + hid)
			world.use_ability("lmb")
			await wait(.4)
			world.use_ability("q")
			await wait(.5)
			world.use_ability("e")
			await wait(.35)
			shot("hero_" + hid)
		world.floor_n = 3
		world.host_new_floor()
		await wait(.5)
		var b = world.boss()
		world.me.hp = 99999
		var p2 := safe_near(b.x, b.z, 6)
		world.me.x = p2.x
		world.me.z = p2.y
		await wait(3.0)
		shot("boss")
		for e in world.enemies.values(): world.req_hit(e.id, 99999, true, 0, 0)
		await wait(.6)
		if not world.spirits.is_empty():
			var sp = world.spirits.values()[0]
			world.me.x = sp.x + .5
			world.me.z = sp.z + .5
			await wait(.2)
			shot("spirit")
			world.try_bind()
			await wait(1.5)
			shot("ally")
		print("allies=", world.allies.size())
		var pt = world.portal
		world.me.x = pt.x
		world.me.z = pt.z
		await wait(.6)
		shot("end")
	elif Game.test_role == "art":
		for id in ["kael", "lyra", "selene", "noctara", "vargan", "torvald", "vex"]: Game.data.owned[id] = 2
		Game.data.vit = 3000
		open_heroes("menu")
		hero_view = "noctara"
		refresh_heroes()
		await wait(.4)
		shot("heroes")
		show_screen("bestiary")
		await wait(.4)
		shot("bestiary")
		open_chest_flow("menu")
		await wait(2.8)
		shot("chest")
		close_chest()
		select_hero("selene")
		nick_edit.text = "Kuanysh"
		start_solo(false)
		await wait(.4)
		world.rank = 4
		world.floor_n = 3
		world.host_new_floor()
		await wait(.5)
		var b = world.boss()
		var p2 := safe_near(b.x, b.z, 6.5)
		world.me.x = p2.x
		world.me.z = p2.y
		await wait(2.0)
		shot("hud")
	elif Game.test_role == "fable":
		Game.data.vit = 60
		Game.data.str = 40
		start_solo(false)
		await wait(.3)
		choose_gate(0)
		await wait(.8)
		shot("boon")
		pick_boon("storm")
		world.add_boon("burn")
		world.add_boon("guard")
		await wait(.4)
		var en = world.enemies.values()[0]
		var p := safe_near(en.x, en.z, 1.6)
		world.me.x = p.x
		world.me.z = p.y
		for e2 in world.enemies.values():
			if Vector2(e2.x - p.x, e2.z - p.y).length() < 9: e2.aggro = true
		await wait(1.25)
		shot("windup")
		world.ult = 100.0
		await wait(.1)
		world.use_ult()
		await wait(.22)
		shot("ult")
		await wait(1.0)
		world.floor_n = 3
		world.host_new_floor()
		await wait(.5)
		var b = world.boss()
		var p2 := safe_near(b.x, b.z, 7.0)
		world.me.x = p2.x
		world.me.z = p2.y
		await wait(1.6)
		shot("bossintro")
		await wait(2.2)
		for e in world.enemies.values(): world.req_hit(e.id, 99999, true, 0, 0)
		await wait(1.6)
		var pt = world.portal
		world.me.x = pt.x
		world.me.z = pt.z
		await wait(1.3)
		shot("results")
	elif Game.test_role == "hub":
		Game.data.gold = 5000
		Game.data.unl = 3
		hide_screens()
		await wait(.5)
		shot("village")
		show_screen("menu")
		start_solo(false)
		await wait(.4)
		shot("map")
		open_shop("lobby")
		await wait(.3)
		shop_chests[2].pressed.emit()
		await wait(.2)
		shot("shop")
		open_chest_flow("shop")
		await wait(2.8)
		shot("chest")
	elif Game.test_role == "ranks":
		Game.data.vit = 3000
		start_solo(false)
		await wait(.3)
		for r in 7:
			world.rank = r
			world.floor_n = 1
			world.host_new_floor()
			await wait(.4)
			var en = world.enemies.values()[0]
			var p := safe_near(en.x, en.z, 4.5)
			world.me.x = p.x
			world.me.z = p.y
			world.me.hp = 99999
			for e2 in world.enemies.values():
				if Vector2(e2.x - p.x, e2.z - p.y).length() < 14: e2.aggro = true
			await wait(1.6)
			shot("r%d_mobs" % r)
			world.floor_n = 3
			world.host_new_floor()
			await wait(.4)
			var b = world.boss()
			var p2 := safe_near(b.x, b.z, 6.5)
			world.me.x = p2.x
			world.me.z = p2.y
			world.me.hp = 99999
			await wait(2.6)
			shot("r%d_boss" % r)
	elif Game.test_role == "host":
		start_host()
		await wait(4.0)
		shot("lobby")
		choose_gate(0)
		await wait(3.0)
		shot("game")
		await wait(4.0)
	elif Game.test_role == "client":
		Game.data.owned["lyra"] = 2
		Game.data.hero = "lyra"
		await wait(1.0)
		start_join()
		await wait(3.0)
		shot("lobby")
		await wait(2.5)
		if world.me:
			world.me.x += 1.5
			world.me.mp = 999
			world.use_ability("q")
		await wait(1.5)
		shot("game")
		print("client heroes=", world.heroes.size(), " enemies=", world.enemies.size())
		await wait(2.0)
	get_tree().quit()


# ============================================================ blessings, banners, flashes
const Boons = preload("res://scripts/boons.gd")
var boon_box: HBoxContainer
var boon_pending := 0
var h_boons: Label
var end_grade: Label
var end_stats: Label

func build_boon() -> void:
	var vb := screen("boon", 800)
	var t := lab(vb, Game.T("boon_title"), 34, Color(1, .85, .4))
	t.add_theme_color_override("font_shadow_color", Color(1, .6, .2, .5))
	t.add_theme_constant_override("shadow_outline_size", 14)
	lab(vb, Game.T("boon_sub"), 15, Color(.7, .82, .95))
	boon_box = HBoxContainer.new()
	boon_box.alignment = BoxContainer.ALIGNMENT_CENTER
	boon_box.add_theme_constant_override("separation", 16)
	vb.add_child(boon_box)

func offer_boon() -> void:
	var pool: Array = []
	for b in Boons.LIST:
		if world.boons.get(b.id, 0) < Boons.MAX_LV: pool.append(b)
	if pool.is_empty(): return
	if Game.test_role != "" and Game.test_role != "fable":
		world.add_boon(pool[randi() % pool.size()].id)
		return
	if current == "boon":
		boon_pending += 1
		return
	pool.shuffle()
	for c in boon_box.get_children(): c.queue_free()
	var L: int = Game.data.lang
	for b in pool.slice(0, 3):
		var lv: int = world.boons.get(b.id, 0)
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(236, 300)
		var bc: Color = b.c
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(bc.darkened(.82), .96)
		sb.border_color = bc
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.shadow_color = Color(bc, .35)
		sb.shadow_size = 10
		var sh: StyleBoxFlat = sb.duplicate()
		sh.bg_color = Color(bc.darkened(.62), .98)
		sh.shadow_size = 22
		sh.set_border_width_all(3)
		card.add_theme_stylebox_override("normal", sb)
		card.add_theme_stylebox_override("hover", sh)
		card.add_theme_stylebox_override("pressed", sh)
		var bid: String = b.id
		card.pressed.connect(func(): pick_boon(bid))
		var cv := VBoxContainer.new()
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		var gl := lab(cv, b.g, 60, bc)
		gl.add_theme_color_override("font_shadow_color", Color(bc, .6))
		gl.add_theme_constant_override("shadow_outline_size", 18)
		lab(cv, b.n[L], 21, Color.WHITE)
		lab(cv, Game.T("boon_new") if lv == 0 else "%s  →  %s" % [Boons.ROMAN[lv - 1], Boons.ROMAN[lv]], 15, Color(1, .85, .4))
		var dl := lab(cv, b.d[L], 14, Color(.8, .88, 1))
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size.x = 200
		boon_box.add_child(card)
	Sfx.play("reveal", -2, 1.2)
	show_screen("boon")

func pick_boon(id: String) -> void:
	hide_screens()
	world.add_boon(id)
	if boon_pending > 0:
		boon_pending -= 1
		offer_boon.call_deferred()

func banner(title: String, sub: String, col: Color, dur: float = 2.0, bars: bool = false) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	if bars:
		for top in [true, false]:
			var r := ColorRect.new()
			r.color = Color.BLACK
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(r)
			place(r, Vector4(0, 0, 1, 0) if top else Vector4(0, 1, 1, 1), Vector4.ZERO)
			var tb := r.create_tween()
			tb.tween_property(r, "offset_bottom" if top else "offset_top", 78.0 if top else -78.0, .3)
			tb.tween_interval(dur)
			tb.tween_property(r, "offset_bottom" if top else "offset_top", 0.0, .35)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(vb)
	place(vb, Vector4(0, .5, 1, .5), Vector4(0, -190, 0, -60) if not bars else Vector4(0, 120, 0, 250))
	var t := lab(vb, title, 64, col)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, .9))
	t.add_theme_constant_override("outline_size", 12)
	t.add_theme_color_override("font_shadow_color", Color(col, .55))
	t.add_theme_constant_override("shadow_outline_size", 30)
	t.add_theme_constant_override("shadow_offset_x", 0)
	t.add_theme_constant_override("shadow_offset_y", 0)
	if sub != "":
		var s := lab(vb, sub, 24, Color(1, 1, 1, .92))
		s.add_theme_color_override("font_outline_color", Color(0, 0, 0, .9))
		s.add_theme_constant_override("outline_size", 7)
	vb.pivot_offset = Vector2(get_viewport().get_visible_rect().size.x / 2, 65)
	vb.scale = Vector2(1.5, 1.5)
	vb.modulate.a = 0.0
	var tw := vb.create_tween()
	tw.set_parallel(true)
	tw.tween_property(vb, "scale", Vector2.ONE, .28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(vb, "modulate:a", 1.0, .18)
	tw.chain().tween_interval(dur)
	tw.chain().tween_property(vb, "modulate:a", 0.0, .45)
	tw.chain().tween_interval(.4)
	tw.chain().tween_callback(root.queue_free)

func flash(col: Color, a: float = .5, dur: float = .5) -> void:
	var r := ColorRect.new()
	r.color = Color(col, a)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, dur)
	tw.tween_callback(r.queue_free)

func fmt_time(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]
