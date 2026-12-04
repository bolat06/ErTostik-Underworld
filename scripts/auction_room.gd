extends "res://scripts/story_encounter.gd"
## Between chapters 4 and 5: Байдың аукционы (secret word «Аукцион»).
## The 3D bazaar (auction_market module) with Bai and Aldar Kose; F next to either opens the
## UI team's auction screen (ui/auction.tscn: 6 relics, haggling, «Арик-марик-шарик»).
## Gold lives in Game.data.gold (bosses pay 40 each); bought/won relics go to Game.data.items.
## The Golden Key (consumable) opens the bazaar's locked chest. No enemies here.

const MARKET := "res://art/environment/ertostik/corridors/08_special_rooms/auction_market.glb"
const AuctionScene := preload("res://ui/auction.tscn")
## The market module is turned 180° so the traders face the south entrance.
const ALDAR := Vector3(1.75, 0, -2.05)
const BAI := Vector3(-1.75, 0, -2.05)
const TABLES := [Vector3(2.02, 0, -.7), Vector3(-2.02, 0, -.7)]
const LOCKED_CHEST := Vector3(-2.53, 0, 2.62)
const PROPS := [LOCKED_CHEST, Vector3(2.53, 0, 2.62), Vector3(2.95, 0, .8), Vector3(-2.95, 0, .8)]
const TALK_RANGE := 1.6
const CHEST_GOLD := 60
## The auction screen is laid out for 1920×1080; the game runs at 1280×720.
const DESIGN_SIZE := Vector2(1920, 1080)

var aldar: Node3D
var aldar_player: AnimationPlayer
var bai: Node3D
var bai_player: AnimationPlayer
var shop_layer: CanvasLayer
var shop: Control
var notice := ""


func has_approach() -> bool:
	return false


func _ready() -> void:
	setup_combat()
	build_ui()
	gate_open = true
	gate.reset_state(true)
	exit_marker.show()
	retry_fight()


func retry_fight() -> void:
	hp = MAX_HP
	inv = 0.0
	action = ""
	hero.position = starting_position()
	face(hero, Vector3.FORWARD)
	play(hero_player, "Idle")
	update_camera(1.0)
	update_hud()


func step_fight(_delta: float) -> void:
	pass


func strike() -> void:
	Sfx.play("slash")


func shopping() -> bool:
	return is_instance_valid(shop) and shop.visible


func _physics_process(delta: float) -> void:
	if shopping():
		return
	super._physics_process(delta)


func _unhandled_input(event: InputEvent) -> void:
	if shopping():
		return
	super._unhandled_input(event)


func interact() -> void:
	if shopping():
		return
	if near(BAI, TALK_RANGE):
		open_shop(bai, bai_player, "Greedy")
	elif near(ALDAR, TALK_RANGE):
		open_shop(aldar, aldar_player, "Trick")
	elif near(LOCKED_CHEST, 1.5):
		open_chest()
	elif near(EXIT_MARK, 1.45):
		if not Game.data.items.has("auction"):
			Game.data.items.append("auction")
			Game.save()
		exit(true)


func open_shop(trader_body: Node3D, trader_player: AnimationPlayer, clip: String) -> void:
	face(hero, trader_body.position - hero.position)
	face(trader_body, hero.position - trader_body.position)
	if trader_player:
		play(trader_player, clip)
		trader_player.queue("Idle")
	play(hero_player, "Idle")
	Sfx.play("coin")
	if not is_instance_valid(shop_layer):
		shop_layer = CanvasLayer.new()
		shop_layer.layer = 20
		add_child(shop_layer)
		shop = AuctionScene.instantiate()
		shop_layer.add_child(shop)
		shop.gold_changed.connect(on_gold_changed)
		shop.item_bought.connect(func(id: String, _price: int): add_item(id))
		shop.item_won.connect(add_item)
		shop.auction_closed.connect(on_shop_closed)
	fit_shop()
	shop.open(Game.data.gold, Game.data.items)


## Scale the 1920×1080 layout into the current window, centred.
func fit_shop() -> void:
	var view := get_viewport().get_visible_rect().size
	var factor := minf(view.x / DESIGN_SIZE.x, view.y / DESIGN_SIZE.y)
	shop.set_anchors_preset(Control.PRESET_TOP_LEFT)
	shop.size = DESIGN_SIZE
	shop.scale = Vector2.ONE * factor
	shop.position = (view - DESIGN_SIZE * factor) * .5


## The auction screen reports the absolute balance; it is the only place that spends gold.
func on_gold_changed(balance: int) -> void:
	Game.data.gold = maxi(0, balance)
	Game.save()
	refresh_bar()


func add_item(id: String) -> void:
	if not Game.data.items.has(id):
		Game.data.items.append(id)
		Game.save()
		Vfx.spawn(effects, "healing", Transform3D(Basis.IDENTITY, hero.position), {"radius": 1.0})
		Sfx.play("pickup")


func on_shop_closed() -> void:
	update_hud()
	refresh_bar()


## «Алтын кілт»: one use, opens the locked chest of the bazaar.
func open_chest() -> void:
	face(hero, LOCKED_CHEST - hero.position)
	if Game.data.items.has("chest_opened"):
		return
	if not Game.data.items.has("key"):
		notice = Game.T("auction_chest_locked")
		Sfx.play("click")
		update_hud()
		return
	Game.data.items.erase("key")
	Game.data.items.append("chest_opened")
	Game.data.gold += CHEST_GOLD
	Game.save()
	Vfx.spawn(effects, "npc_rescue", Transform3D(Basis.IDENTITY, LOCKED_CHEST), {"radius": .9})
	Sfx.play("chest")
	Sfx.play("coin")
	notice = Game.T("auction_key", [CHEST_GOLD])
	update_hud()
	refresh_bar()


func place_module(file: String, point: Vector3, floor_size: Vector3) -> void:
	if file.ends_with("combat_room.glb"):
		var market := load_model(geometry, MARKET, point)
		if market:
			market.rotation.y = PI
			return
	super.place_module(file, point, floor_size)


func build_floor() -> void:
	super.build_floor()
	exit_marker.position = EXIT_MARK + Vector3.UP * .075
	var model := trader(ALDAR, "aldar_kose")
	aldar = model.get_parent() if model else null
	aldar_player = animation_player(model)
	model = trader(BAI, "bai")
	bai = model.get_parent() if model else null
	bai_player = animation_player(model)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.4, -2.3)
	lamp.light_color = Color("#ffc46b")
	lamp.light_energy = 2.0
	lamp.omni_range = 5.5
	geometry.add_child(lamp)


func trader(at: Vector3, id: String) -> Node3D:
	var body := actor_at(at)
	face(body, Vector3.BACK)
	var model := load_model(body, "res://art/characters/npc/%s_animated.glb" % id, Vector3.ZERO)
	if not model:
		Models.box(body, Vector3.UP * .9, Vector3(.45, 1.8, .4), Color("#c99a4e"))
		return body.get_child(0)
	return model


func walkable(at: Vector3, radius: float) -> bool:
	for table: Vector3 in TABLES:
		if absf(at.x - table.x) < .55 + radius and absf(at.z - table.z) < .82 + radius:
			return false
	for point: Vector3 in PROPS + [ALDAR, BAI]:
		if Vector2(at.x, at.z).distance_to(Vector2(point.x, point.z)) < radius + .38:
			return false
	return super.walkable(at, radius)


func build_ui() -> void:
	build_chapter_hud("auction_title")


func update_hud() -> void:
	hint.text = Game.T("auction_entry")
	if not notice.is_empty():
		hint.text = notice + "\n" + hint.text
	hp_text.text = Game.T("cave_hp", [hp, MAX_HP])
	hp_bar.value = hp
