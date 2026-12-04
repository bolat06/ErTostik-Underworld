extends RefCounted

const JUICE = preload("res://scripts/juice.gd")

const LAYOUTS = preload("res://scripts/chapter_layouts.gd")
const SPACE = preload("res://scripts/dungeon_space.gd")
const MODELS = preload("res://scripts/models.gd")
const Vfx = preload("res://art/vfx/pack.gd")
const CHART = preload("res://scripts/chapter_chart.gd")
const MONSTERS = preload("res://scripts/route_monsters.gd")
const CIPHER = preload("res://scripts/cipher.gd")
const ART := "res://art/environment/ertostik/common/"
const PROPS := "res://art/environment/ertostik/interactives/"
const GRILLE = preload(PROPS + "portcullis.tscn")
const LEVER = preload(PROPS + "lever.tscn")
const CAGE = preload(PROPS + "prisoner_cage.tscn")
const CHEST = preload(PROPS + "sandyk.tscn")
const ENTRY := Vector3(0, 6.4, 52)
const GUIDE_AT := Vector3(-2.8, 6.4, 48)
const LOWER_GATE := Vector3(0, 3.2, 16.12)
const BOSS_GATE := Vector3(0, 0, 8.65)
const BOSS_CALL := Vector3(0, 0, 9.4)
const RUNE_COLORS := [Color("#e6ad50"), Color("#70d1fc"), Color("#f17375")]
const THEMES := {
	"mine": ["marmot", "guide_kua", "03_copper_mines/mine_cart.glb", "03_copper_mines/copper_ore.glb", "#e9a466",
		[["zheztyrnak", "TripleSlash", "copper_combo"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"], ["mystan_kempir", "PoisonCloud", "mystan_poison"]]],
	"lake": ["zhelayak", "guide_zhelayak", "04_underground_lake/wave_totem.glb", "04_underground_lake/water_basin.glb", "#7bd0ed",
		[["ubbe", "WaterWave", "ubbe_wave"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"], ["mystan_kempir", "PoisonCloud", "mystan_poison"]]],
	"shadow": ["koltausar", "guide_koltausar", "05_shadow_realm/echo_stone.glb", "05_shadow_realm/shadow_obelisk.glb", "#b287ea",
		[["zheztyrnak", "TripleSlash", "copper_combo"], ["mystan_kempir", "PoisonCloud", "mystan_poison"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"]]],
	"prison": ["sakkulak", "guide_sakkulak", "06_ancient_prison/chain_anchor.glb", "06_ancient_prison/broken_pillar.glb", "#df815f",
		[["zhalmauyz_kempir", "DoubleClaw", "double_claw"], ["zheztyrnak", "TripleSlash", "copper_combo"], ["mystan_kempir", "StaffSlam", "mystan_staff"]]],
	"surface": ["tolagay", "guide_tolagay", "07_steppe_arena/steppe_menhir.glb", "07_steppe_arena/fire_brazier.glb", "#edbd74",
		[["zheztyrnak", "TripleSlash", "copper_combo"], ["kok_buka", "HornSweep", "bull_horn"], ["zhalmauyz_kempir", "DoubleClaw", "double_claw"]]],
}

class Patrol:
	var actor: RefCounted
	var home: Vector3
	var clip: String
	var effect: String
	var elapsed := -1.0
	var cooldown := .35
	var mark := Vector3.ZERO

var host: Node3D
var style_name: String
var data: Dictionary
var theme: Array
var rooms: Array[Rect2] = []
var sites: Array[Node3D] = []
var lamps: Array[OmniLight3D] = []
var flames: Array[Node3D] = []
var groups: Array = []
var cleared: Array[bool] = []
var lit: Array[bool] = []
var rescued: Array[Node3D] = []
var water: Node3D
var bridge: Node3D
var nest: Node3D
var hatchery_open := true
var cart: Node3D
var guide: Node3D
var lower_gate: Node3D
var boss_gate: Node3D
var cache: Node3D
var chart: Control
var objective_complete := false
var boss_ready := false
var reached_checkpoint := false
var checkpoint_label: Label3D
var speaking := false
var guide_seen := false
var cart_started := false
var camp_shift: Tween
var camp_trader: Node3D
var escorts: Array[Node3D] = []
var escort_shifts: Array[Tween] = []
var survivors: Array[Node3D] = []
var patrol_clock := 0.0
var echo_count := 0
var echo_error_time := 0.0
var wave_index := -1
var wave_pending := false
var pack: RefCounted
var cipher: Node

func _init(chapter: Node3D, style: String) -> void:
	host = chapter
	style_name = style
	data = LAYOUTS.BY_CHAPTER[style_name]
	theme = THEMES[style_name]
	rooms.append(_rect(data.plaza))
	rooms.append(Rect2(-1.25, 34, 2.5, 6))
	for r in data.rooms:
		rooms.append(_rect(r))
	rooms.append(Rect2(-1.16, 10, 2.32, 6))
	for _group in data.groups:
		groups.append([])
		cleared.append(false)
	if style == "surface":
		groups.append([])
		cleared.append(false)
	for _control in data.controls:
		lit.append(false)
	_build_space()
	_build_landmarks()
	pack = MONSTERS.new(chapter, self, style)
	cipher = CIPHER.new()
	cipher.name = "Cipher"
	host.add_child(cipher)
	cipher.setup(self, host)
	cipher.on_solved = func():
		if not cache.is_active() and not cache.is_moving():
			cache.interact(host.hero_contact)

static func height(z: float) -> float:
	return clampf((z - 10.0) / 6.0, 0.0, 1.0) * 3.2 + clampf((z - 34.0) / 6.0, 0.0, 1.0) * 3.2

static func _rect(row: Array) -> Rect2:
	return Rect2(row[0], row[1], row[2], row[3])

static func _point(row: Array) -> Vector3:
	return Vector3(row[0], 3.2, row[1])

func _build_space() -> void:
	var outlines := rooms.duplicate()
	if style_name == "lake":
		outlines.append(_rect(data.bridge))
	preload("res://scripts/chapter_arenas.gd").gallery_edges(host,outlines,style_name)
	SPACE.slabs(host.geometry, Vector3(0, -.78, 34), Vector2(35, 47), style_name, 0.0, true)
	for index in rooms.size():
		var r := rooms[index]
		var mid := r.get_center()
		var grade := (height(r.end.y) - height(r.position.y)) / r.size.y
		SPACE.slabs(host.geometry, Vector3(mid.x, height(mid.y) - .016 - index * .00075, mid.y), r.size, style_name, grade)
		var plinth := MODELS.box(host.geometry, Vector3(mid.x, height(mid.y) - .57, mid.y),
			Vector3(r.size.x, .90, r.size.y * sqrt(1 + grade * grade)), Color("#333c40"))
		plinth.rotation.x = -atan(grade)
	for end in [-1.0, 1.0]:
		_set_piece(Vector3(end * 4.85, 6.4, 48.6), theme[2], .8)
		_light(Vector3(end * 4.8, 8.5, 49.25), Color(theme[4]), 7.8)
	for i in data.controls.size():
		var pos := _point(data.controls[i])
		_light(pos + Vector3.UP * 2.65, Color(theme[4]), 7.3)
		var nearby := pos + Vector3((1 if pos.x > 0 else -1) * 1.3, -.7, -2.2)
		_set_piece(nearby, theme[3], .69)
	var rock_path := "res://art/environment/ertostik/tutorial/natural/rock_boulder.glb"
	for p: Vector3 in [Vector3(-4.25, .25, 36), Vector3(4.47, .05, 35),
			Vector3(2.8, .12, 13.3), Vector3(-4.2, .14, 12.8), Vector3(-6.4, -.36, 28.7),
			Vector3(6.3, -.4, 22), Vector3(4.8, -.25, 28.4)]:
		var rock: Node3D = host.load_model(host.geometry, rock_path, p)
		if rock:
			rock.rotation.y = p.x
			rock.scale = Vector3(1.55, 2.25, 1.3)

func _build_landmarks() -> void:
	lower_gate = host.place_prop(GRILLE, LOWER_GATE, .84)
	boss_gate = host.place_prop(GRILLE, BOSS_GATE, .86)
	checkpoint_label = _label(BOSS_CALL + Vector3.UP * 1.55, Game.T("fork_boss_call"))
	_light(BOSS_CALL + Vector3.UP * 2.25, Color("#f6ba81"), 6)
	guide = host.actor_at(GUIDE_AT)
	var visual: Node3D = host.load_model(guide, "res://art/characters/npc/%s_animated.glb" % theme[0], Vector3.ZERO)
	host.face(guide, Vector3.BACK)
	host.play(host.animation_player(visual), "Idle")
	_label(GUIDE_AT + Vector3.UP * (2.5 if theme[0] == "tolagay" else 1.58), Game.T(theme[1]) + " · E")
	_build_camp()
	cache = host.place_prop(CHEST, _point(data.cache), .79)
	_label(cache.position + Vector3.UP * 1.1, Game.T("route_chest_cipher"))
	if Game.data.route_loot.has(style_name + ":chapter"):
		cache.reset_state(true)
	cache.first_opened.connect(_reward)
	match style_name:
		"mine": _make_mine()
		"lake": _make_lake()
		"shadow": _make_echoes()
		"prison": _make_prison()
		"surface": _make_beacons()

func _build_camp() -> void:
	camp_trader = host.actor_at(Vector3(3.9,6.4,45.2))
	var model: Node3D = host.load_model(camp_trader,"res://art/characters/npc/aldar_kose_animated.glb",Vector3.ZERO)
	var player: AnimationPlayer = host.animation_player(model)
	var east := Vector3(4.0,6.4,48.2)
	var west := camp_trader.position
	camp_shift = camp_trader.create_tween().set_loops()
	for point in [east,west]:
		camp_shift.tween_callback(func():
			host.face(camp_trader,point-camp_trader.position)
			host.play(player,"Walk"))
		camp_shift.tween_property(camp_trader,"position",point,2.65)
		camp_shift.tween_callback(func(): host.play(player,"Talk"))
		camp_shift.tween_interval(3.3)
	_set_piece(Vector3(4.85,6.4,45.2),"08_auction/auction_table.glb",.68)
	_set_piece(Vector3(4.88,6.93,45.2),"08_auction/auction_relics.glb",.60)
	_label(Vector3(4.8,8.3,45.2),Game.T("camp_title")+" · E")
	if style_name == "surface":
		for i in 3:
			var escort: Node3D = host.actor_at(Vector3(-4.6+i*1.6,6.4,43))
			var ally: String = ["zhelayak","koltausar","sakkulak"][i]
			var figure: Node3D = host.load_model(escort,"res://art/characters/npc/%s_animated.glb"%ally,Vector3.ZERO)
			var anim: AnimationPlayer = host.animation_player(figure)
			var traveller := Node3D.new()
			host.actors.add_child(traveller)
			traveller.position = Vector3(escort.position.x+.36,6.4,50.5)
			var cloak: Color = [Color("#987452"),Color("#657e89"),Color("#976958")][i]
			MODELS.ball(traveller,Vector3.UP*.52,Vector3(.54,.78,.39),cloak)
			MODELS.ball(traveller,Vector3(0,1.04,0),Vector3(.34,.38,.32),Color("#af8965"))
			MODELS.ball(traveller,Vector3(.015,1.16,-.015),Vector3(.38,.22,.35),cloak.darkened(.28))
			for side in [-1.0,1.0]:
				MODELS.box(traveller,Vector3(side*.13,.14,0),Vector3(.16,.27,.23),Color("#373337"))
			survivors.append(traveller)
			escorts.append(escort)
			var origin := escort.position
			var patrol := escort.create_tween().set_loops()
			escort_shifts.append(patrol)
			for point in [origin+Vector3.BACK*3.2,origin]:
				patrol.tween_callback(func():
					host.face(escort,point-escort.position)
					host.play(anim,"Walk"))
				patrol.tween_property(escort,"position",point,3.0+i*.33)
				patrol.tween_callback(func(): host.play(anim,"Idle"))
				patrol.tween_interval(1+i*.42)

func _escort_survivor(i: int) -> void:
	if i >= escorts.size() or not is_instance_valid(escorts[i]):
		return
	var escort := escorts[i]
	var traveller := survivors[i]
	var anim: AnimationPlayer = host.animation_player(escort)
	escort_shifts[i].kill()
	var rescue := escort.create_tween()
	host.face(escort,traveller.position-escort.position)
	host.play(anim,"Run" if anim and anim.has_animation("Run") else "Walk")
	rescue.tween_property(escort,"position",traveller.position+Vector3.LEFT*.62,1.6)
	rescue.tween_callback(func():
		host.face(escort,Vector3.BACK)
		host.face(traveller,Vector3.BACK)
		host.play(anim,"Walk"))
	rescue.tween_property(traveller,"position:z",54.1,2.4)
	rescue.parallel().tween_property(escort,"position:z",54.1,2.4)
	rescue.tween_callback(traveller.queue_free)
	rescue.tween_callback(escort.queue_free)

func _set_piece(at: Vector3, name: String, scale: float) -> Node3D:
	var piece: Node3D = host.load_model(host.geometry, ART + name, at)
	if piece:
		piece.scale *= scale
	return piece

func _make_mine() -> void:
	var vane := _set_piece(Vector3(-2.1,6.4,45.0),"01_caves/wind_vane.glb",.9)
	var wind := vane.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	wind.tween_property(vane,"rotation:y",1.87,1.65)
	wind.tween_property(vane,"rotation:y",1.30,2.15)
	_set_piece(Vector3(-18.6,3.2,26.0),"01_caves/wind_vane.glb",.87).rotation.y = -PI*.5
	_label(Vector3(-18.6,5.05,26.0),Game.T("draft_sign"))
	for x in [-18.7,-16.6]:
		_set_piece(Vector3(x,3.16,26.3),"03_copper_mines/copper_ore.glb",.82)
	for x in range(-8, 10, 2):
		var rails := _set_piece(Vector3(x, 3.22, data.cart[1]), "03_copper_mines/mine_track_2m.glb", .93)
		if rails:
			rails.rotation.y = PI * .5
	cart = _set_piece(_point(data.cart), "03_copper_mines/mine_cart.glb", .93)
	if not cart:
		cart = MODELS.box(host.geometry, _point(data.cart) + Vector3.UP * .35, Vector3(1.25, .7, .7), Color("#8c694a"))
	cart.rotation.y = PI * .5
	sites.append(cart)
	_label(_point(data.cart) + Vector3.UP * 1.38, Game.T("chapter_cart"))
	_light(_point(data.cart_end) + Vector3.UP * 1.7, Color("#df8c52"), 3.8)

func _make_lake() -> void:
	for z in [22.0,24.0,26.0]:
		_set_piece(Vector3(-16.95,3.21,z),"04_underground_lake/water_bridge_2m.glb",.75)
	water = Node3D.new()
	host.geometry.add_child(water)
	for z in [22.0, 24.0, 26.0, 28.0]:
		for x in [-4.0, -2.0, 0.0, 2.0, 4.0]:
			host.load_model(water, ART + "04_underground_lake/water_tile_2m.glb", Vector3(x, 3.14, z))
	var r := _rect(data.bridge)
	var center := r.get_center()
	bridge = SPACE.slabs(host.geometry, Vector3(center.x, 3.19, center.y), r.size, "lake")
	bridge.hide()
	for i in data.controls.size():
		var pos := _point(data.controls[i])
		var crank: Node3D = host.place_prop(LEVER, pos, .84)
		sites.append(crank)
		_label(pos + Vector3.UP * 1.3, Game.T("chapter_sluice", [i + 1]))
		crank.activated.connect(_sluice.bind(i))

func _make_echoes() -> void:
	nest = _set_piece(Vector3(-13.05,3.2,21.5),"05_shadow_realm/monster_incubator.glb",.9)
	_label(nest.position + Vector3.UP*1.91,Game.T("shade_nest"))
	_set_piece(Vector3(1.8,3.2,18.2),"05_shadow_realm/rune_decoder.glb",.7)
	for i in data.controls.size():
		var pos := _point(data.controls[i])
		var pedestal := MODELS.box(host.geometry, pos + Vector3.UP * .39, Vector3(.64, .78, .64), Color("#51465d"))
		var lamp := _light(pos + Vector3.UP * 1.1, RUNE_COLORS[i], 3.9)
		lamps.append(lamp)
		lamp.light_energy = 1.25
		MODELS.ball(host.geometry, pos + Vector3.UP * .89, Vector3(.36, .36, .36), RUNE_COLORS[i], 1.18)
		var caption := _label(pos + Vector3.UP * 1.49, Game.T("chapter_echo_" + str(i)))
		caption.modulate = RUNE_COLORS[i]
		sites.append(pedestal)

func _make_prison() -> void:
	for i in data.controls.size():
		var pos := _point(data.controls[i])
		var cell: Node3D = host.place_prop(CAGE, pos, .78)
		sites.append(cell)
		cell.activated.connect(_free_captive.bind(i))
		var prisoner := Node3D.new()
		prisoner.position = pos + Vector3.UP * .20
		host.actors.add_child(prisoner)
		var coat := Color("#3f776b") if i == 0 else Color("#826657")
		MODELS.box(prisoner, Vector3.UP * .68, Vector3(.5, .58, .31), coat)
		MODELS.ball(prisoner, Vector3.UP * 1.12, Vector3(.35, .39, .32), Color("#b18a67"))
		for side in [-1.0, 1.0]:
			MODELS.box(prisoner, Vector3(side * .13, .18, .025), Vector3(.19, .37, .23), Color("#302c31"))
		rescued.append(prisoner)
		_label(pos + Vector3.UP * 2.24, Game.T("chapter_cell", [i + 1]))
		_set_piece(pos + Vector3(1.4, -.08, -.94), "06_ancient_prison/chain_anchor.glb", .68)

func _make_beacons() -> void:
	for i in data.controls.size():
		var pos := _point(data.controls[i])
		var stand := _set_piece(pos, "07_steppe_arena/steppe_menhir.glb", .73)
		if not stand:
			stand = MODELS.box(host.geometry, pos + Vector3.UP * .45, Vector3(.55, .9, .55), Color("#74614a"))
		var lamp := _light(pos + Vector3.UP * 1.38, Color("#ffc880"), 5.1)
		lamp.light_energy = .12
		lamps.append(lamp)
		sites.append(stand)
		var flame := MODELS.ball(host.geometry, pos + Vector3.UP * 1.25, Vector3(.25, .38, .25), Color("#ffbc63"), 2.7)
		flame.hide()
		flames.append(flame)
		_label(pos + Vector3.UP * 1.59, Game.T("chapter_beacon", [i + 1]))

func _label(at: Vector3, caption: String) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.text = caption
	label.font_size = 30
	label.outline_size = 10
	label.pixel_size = .0085
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate = Color("#ffdfaa")
	host.geometry.add_child(label)
	return label

func _light(at: Vector3, color: Color, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = 2.0
	lamp.omni_range = reach
	host.geometry.add_child(lamp)
	return lamp

func _is_floor(point: Vector2) -> bool:
	for room in rooms:
		if room.grow(.015).has_point(point):
			return true
	if is_instance_valid(bridge) and bridge.visible and _rect(data.bridge).grow(.015).has_point(point):
		return true
	return point.y >= 8.0 and point.y <= 10.0 and absf(point.x) <= 1.05

func walkable(at: Vector3, radius: float) -> bool:
	if at.z < 16.43 and not objective_complete:
		return false
	for dx in [-radius, radius]:
		for dz in [-radius, radius]:
			if not _is_floor(Vector2(at.x + dx, at.z + dz)):
				return false
	return not host.blocked_by_prop(at, radius)

func speed_factor(at: Vector3) -> float:
	var factor: float = pack.speed_factor(at) if pack else 1.0
	if style_name == "lake" and not objective_complete and _rect(data.water).has_point(Vector2(at.x, at.z)):
		return .63 * factor
	return factor

func interact(actor: Node3D) -> bool:
	if speaking:
		if not camp_shift.is_running():
			camp_shift.play()
		speaking = false
		host.reading = false
		host.bar.quiet()
		update_prompt()
		return true
	if actor.global_position.distance_to(GUIDE_AT) < 2.0:
		speaking = true
		guide_seen = true
		host.reading = true
		host.motion_velocity = Vector3.ZERO
		host.face(guide, actor.global_position - GUIDE_AT)
		host.bar.say(Game.T("chapter_guide_" + style_name), Game.T(theme[1]))
		return true
	if actor.global_position.distance_to(camp_trader.position) < 2.05:
		camp_shift.pause()
		host.face(camp_trader,actor.global_position-camp_trader.position)
		host.play(host.animation_player(camp_trader),"Talk")
		speaking = true
		host.reading = true
		host.motion_velocity = Vector3.ZERO
		var msg := Game.T("camp_"+style_name)
		msg += " " + Game.T("camp_offer")
		host.bar.say(msg, Game.T("aldar_name"))
		return true
	for i in sites.size():
		if actor.global_position.distance_to(_point(data.controls[i])) < 1.98:
			_use_site(i, actor)
			return true
	if cache.can_interact(actor) and absf(cache.position.y - actor.global_position.y) < .9:
		if cipher and not cipher.solved and not cache.is_active():
			cipher.open()
			return true
		if not cache.is_active() and not cache.is_moving():
			cache.interact(actor)
		return true
	if actor.global_position.distance_to(BOSS_CALL) < 1.61 and objective_complete and lower_gate.is_active():
		if not boss_ready:
			boss_ready = true
			reached_checkpoint = true
			checkpoint_label.hide()
			boss_gate.request_state(true, actor)
			host.rest_for_arena()
			Sfx.play("portal")
		return true
	return false

func buy_dressing() -> bool:
	if host.hero.position.distance_to(camp_trader.position) >= 2.05 or host.hp <= 0 or host.finished:
		return false
	camp_shift.pause()
	var msg := Game.T("camp_full") if host.dressings >= 2 else Game.T("camp_poor")
	if host.dressings < 2 and Game.data.gold >= 12:
		Game.data.gold -= 12
		host.dressings += 1
		Game.save()
		host.update_hud()
		host.refresh_bar()
		Sfx.play("coin")
		msg = Game.T("camp_sale")
	host.reading = true
	speaking = true
	host.motion_velocity = Vector3.ZERO
	host.bar.say(msg, Game.T("aldar_name"))
	return true

func _use_site(i: int, actor: Node3D) -> void:
	if lit[i]:
		if style_name != "shadow" or objective_complete:
			return
	match style_name:
		"mine":
			if cleared[0] and not cart_started:
				cart_started = true
				lit[0] = true
				var ride: Tween = host.create_tween()
				ride.tween_property(cart, "position", _point(data.cart_end), 2.35).set_trans(Tween.TRANS_SINE)
				ride.tween_callback(_unlock)
				Sfx.play("click")
		"lake", "prison":
			var handle := sites[i]
			if cleared[i] and not handle.is_moving():
				handle.request_state(true, actor)
			else:
				Sfx.play("down")
		"shadow": _echo(i)
		"surface":
			_escort_survivor(i)
			lit[i] = true
			lamps[i].light_energy = 3.4
			flames[i].show()
			Vfx.spawn(host.effects, "npc_rescue", Transform3D(Basis.IDENTITY, _point(data.controls[i])), {"radius": .85})
			Sfx.play("ping")
			if not lit.has(false):
				wave_index = 0
				_spawn_wave()
	update_prompt()

func _sluice(_actor: Node3D, i: int) -> void:
	lit[i] = true
	Sfx.play("click")
	if not lit.has(false):
		var drain: Tween = host.create_tween()
		drain.tween_property(water, "position:y", -.85, 1.02).set_trans(Tween.TRANS_SINE)
		drain.tween_callback(func():
			bridge.show()
			_unlock())

func _echo(i: int) -> void:
	if objective_complete or echo_count == lamps.size():
		return
	if i != echo_count:
		echo_count = 0
		echo_error_time = 1.6
		if hatchery_open and not cleared[0] and groups[0].size() < 3:
			_spawn_patrol(0,[[-12.6,21.65]],1)
			Vfx.spawn(host.effects,"ghost_illusion",nest.global_transform,{"radius":1.4})
		for n in lamps.size():
			lit[n] = false
			lamps[n].light_energy = 1.25
		Sfx.play("down")
		return
	lit[i] = true
	lamps[i].light_energy = 4.4
	echo_error_time = 0.0
	echo_count += 1
	Sfx.play("ping")
	if echo_count == lamps.size() and cleared.has(true):
		_unlock()

func hit_hatchery() -> void:
	if style_name=="shadow" and hatchery_open and host.action=="Heavy_Attack" and host.within_swing(nest.position):
		hatchery_open=false
		nest.scale.y *= .38
		nest.rotation.z = .24
		Vfx.spawn(host.effects,"heavy_shock",nest.global_transform,{"radius":1.65})
		Sfx.play("quake")

func _free_captive(_actor: Node3D, i: int) -> void:
	lit[i] = true
	var prisoner := rescued[i]
	var walk: Tween = host.create_tween()
	walk.tween_property(prisoner, "position:z", prisoner.position.z + 1.45, .85)
	Vfx.spawn(host.effects, "npc_rescue", prisoner.global_transform, {"radius": 1.24})
	Sfx.play("reveal")
	if not lit.has(false):
		_unlock()

func _reward(_actor: Node3D) -> void:
	var id := style_name + ":chapter"
	if Game.data.route_loot.has(id):
		return
	Game.data.route_loot.append(id)
	# the decoded chest: gold, a fresh bandage and full strength
	Game.data.gold += 35
	Game.save()
	host.dressings = mini(3, host.dressings + 1)
	host.hp = host.MAX_HP
	Vfx.spawn(host.effects, "healing", host.hero.global_transform, {"radius": 1.15})
	host.update_hud()
	host.refresh_bar()
	Sfx.play("coin")

func _unlock() -> void:
	if objective_complete:
		return
	objective_complete = true
	lower_gate.request_state(true, host.hero_contact)
	Sfx.play("portal")
	update_prompt()

func reset_guard() -> void:
	if not is_instance_valid(chart):
		chart = CHART.new()
		chart.route = self
		host.bar.box.get_parent().add_child(chart)
	for g in groups.size():
		groups[g].clear()
	for g in data.groups.size():
		if not cleared[g]:
			_spawn_patrol(g, data.groups[g].points, 0)
	if style_name == "surface" and wave_index >= 0 and not objective_complete:
		_spawn_wave()
	if pack:
		pack.reset()

func _spawn_patrol(group: int, coords: Array, round_number: int) -> void:
	for i in coords.size():
		var profile: Array = theme[5][(group + i + round_number) % 3]
		var patrol := Patrol.new()
		patrol.home = _point(coords[i])
		patrol.actor = host.spawn_side_guard(profile[0], patrol.home)
		patrol.actor.hp = 28 + i * 6 + round_number * 4
		patrol.actor.body.scale *= .88
		patrol.clip = profile[1]
		patrol.effect = profile[2]
		patrol.cooldown = .32 + i * .32
		if style_name == "shadow":
			patrol.actor.body.hide()
		groups[group].append(patrol)

func _spawn_wave() -> void:
	if objective_complete or wave_index < 0 or wave_index >= data.waves.size() or not groups[0].is_empty():
		return
	wave_pending = false
	_spawn_patrol(0, data.waves[wave_index], wave_index)
	for patrol: Patrol in groups[0]:
		Vfx.spawn(host.effects, "ghost_illusion", patrol.actor.body.global_transform, {"radius": 1.1})
	Sfx.play("roar")

func defeat_guard(target: RefCounted) -> bool:
	if pack and pack.defeat(target):
		return true
	for group in groups.size():
		for patrol: Patrol in groups[group]:
			if patrol.actor != target:
				continue
			groups[group].erase(patrol)
			host.foes.erase(target)
			host.play(target.player, "Death")
			JUICE.death(host.effects, target.body)
			var timer: Tween = target.body.create_tween()
			timer.tween_interval(1.05)
			timer.tween_callback(target.body.queue_free)
			if groups[group].is_empty():
				if style_name == "surface":
					_next_wave()
				else:
					cleared[group] = true
					if style_name == "shadow" and echo_count == lamps.size():
						_unlock()
					Sfx.play("ping")
			update_prompt()
			return true
	return false

func _next_wave() -> void:
	wave_index += 1
	if wave_index == data.waves.size():
		_unlock()
	else:
		wave_pending = true
		var delay: Tween = host.create_tween()
		delay.tween_interval(.85)
		delay.tween_callback(func():
			if host.hp > 0 and not host.finished and wave_pending:
				_spawn_wave())

func tick(delta: float) -> void:
	if pack:
		pack.tick(delta)
	if cipher:
		cipher.tick(delta)
	if host.hp <= 0 or host.finished:
		return
	patrol_clock += delta
	if style_name == "mine" and Rect2(-19.5,24.5,6,6).has_point(Vector2(host.hero.position.x,host.hero.position.z)) and not host.reading:
		host.move_body(host.hero,Vector3.LEFT*delta*(.36+.25*sin(patrol_clock*2.0)),.32)
	echo_error_time = maxf(0, echo_error_time - delta)
	var at: Vector3 = host.hero.position
	if absf(at.y - 3.2) < .65:
		for group in groups.size():
			var area := Rect2(-10, 16, 20, 12) if style_name == "surface" else _rect(data.groups[group].area)
			for patrol: Patrol in groups[group]:
				if area.grow(.85).has_point(Vector2(at.x, at.z)):
					if not patrol.actor.body.visible:
						patrol.actor.body.show()
						Vfx.spawn(host.effects, "ghost_illusion", patrol.actor.body.global_transform, {"radius": .85})
					_tick_patrol(patrol, delta)
				elif patrol.elapsed >= 0.0:
					patrol.elapsed = -1.0
					patrol.cooldown = .48
				elif patrol.actor.body.visible:
					preload("res://scripts/chapter_arenas.gd").patrol_step(host,patrol.actor,patrol.home,patrol_clock,delta)
	update_prompt()
	if is_instance_valid(chart):
		chart.visible = (chart.large or at.z > 8.6) and not speaking
		chart.queue_redraw()

func _tick_patrol(patrol: Patrol, delta: float) -> void:
	var guard = patrol.actor
	var toward: Vector3 = host.hero.position - guard.body.position
	toward.y = 0
	if patrol.elapsed >= 0.0:
		var last := patrol.elapsed
		patrol.elapsed += delta
		if last < .60 and patrol.elapsed >= .60:
			Vfx.spawn(host.effects, patrol.effect, Transform3D(Basis.IDENTITY, patrol.mark), {"radius": 1.52})
			if host.hero.position.distance_to(patrol.mark) <= 1.53 and not host.evading() and host.inv <= 0:
				host.take_arena_damage(9+["mine","lake","shadow","prison","surface"].find(style_name))
		if patrol.elapsed >= 1.13:
			patrol.elapsed = -1.0
			patrol.cooldown = .86
		return
	patrol.cooldown = maxf(0, patrol.cooldown - delta)
	host.face(guard.body, toward)
	if toward.length() > 2.18 and toward.length_squared() < 120.0:
		# keep spacing from the rest of the patrol so they come from different sides
		var step := toward.normalized()
		for group in groups:
			for other: Patrol in group:
				if other != patrol and is_instance_valid(other.actor.body):
					var gap: Vector3 = guard.body.position - other.actor.body.position
					gap.y = 0
					if gap.length() < 1.5 and gap.length() > .01:
						step += gap.normalized() * (1.5 - gap.length())
		host.move_body(guard.body, step.normalized() * 2.38 * delta, .31)
		host.play(guard.player, "Walk")
	elif toward.length() <= 2.18 and patrol.cooldown <= 0.0:
		# aim slightly ahead of a moving hero
		var ahead: Vector3 = host.hero.position + (pack.lead(.28) if pack else Vector3.ZERO)
		patrol.mark = guard.body.position + (ahead - guard.body.position).limit_length(2.4)
		patrol.mark.y = host.hero.position.y
		patrol.elapsed = 0.0
		host.play(guard.player, patrol.clip)
		Vfx.spawn(host.effects, "warn_disk", Transform3D(Basis.IDENTITY, patrol.mark), {"radius": 1.52, "duration": .6})
	else:
		host.play(guard.player, "Idle")

func next_goal() -> Dictionary:
	if speaking:
		return {}
	var at: Vector3 = host.hero.position
	if not guide_seen and at.z > 40.0:
		return {"id": "guide", "at": GUIDE_AT, "label": Game.T("way_talk"), "key": "E"}
	if objective_complete:
		return {"id": "boss", "at": BOSS_CALL, "label": Game.T("way_boss"), "key": "E"}
	var label: String = {"mine": "way_cart", "lake": "way_sluice", "shadow": "way_echo", "prison": "way_cage", "surface": "way_fire"}[style_name]
	var goals: Array = []
	match style_name:
		"mine":
			if not cleared[0]:
				return _foe_goal(0)
			if cart_started:
				return {}
			return {"id": "site0", "at": _point(data.controls[0]), "label": Game.T(label), "key": "E"}
		"surface":
			if wave_index >= 0:
				return _foe_goal(0)
		"shadow":
			if echo_count == lamps.size():
				for g in groups.size():
					goals.append(_foe_goal(g))
				return _closest(at, goals)
	for i in data.controls.size():
		if lit[i]:
			continue
		if style_name in ["lake", "prison"] and i < cleared.size() and not cleared[i]:
			goals.append(_foe_goal(i))
		else:
			goals.append({"id": "site%d" % i, "at": _point(data.controls[i]), "label": Game.T(label), "key": "E"})
	return _closest(at, goals)


## nearest living guard of a group, as a wayfinding goal
func _foe_goal(group: int) -> Dictionary:
	var at: Vector3 = host.hero.position
	var best := Vector3.INF
	for patrol in groups[group]:
		var body: Node3D = patrol.actor.body
		if is_instance_valid(body) and body.visible and body.position.distance_squared_to(at) < best.distance_squared_to(at):
			best = body.position
	if best == Vector3.INF:
		return {}
	return {"id": "foes%d" % group, "at": best, "label": Game.T("way_foes"), "reach": 2.4, "marker": false}

static func _closest(at: Vector3, goals: Array) -> Dictionary:
	var pick: Dictionary = {}
	for goal: Dictionary in goals:
		if goal.is_empty():
			continue
		if pick.is_empty() or Vector3(goal.at).distance_squared_to(at) < Vector3(pick.at).distance_squared_to(at):
			pick = goal
	return pick


## Expeditions V4 calls this when its descent gate opens. Here the lower route keeps its own puzzle.
func unlock_from_expedition() -> void:
	pass


func update_prompt() -> void:
	if speaking or host.hp <= 0 or host.finished:
		return
	var at: Vector3 = host.hero.position
	if at.z < 8.6 and boss_ready:
		return
	var key := "chapter_goal_" + style_name
	var args: Array = []
	if at.z > 44.3 and not guide_seen:
		key = "fork_guide"
	elif at.z < 12 and objective_complete:
		key = "fork_enter" if boss_ready else "fork_boss_ready"
	elif objective_complete:
		key = "chapter_descend"
	elif style_name == "mine" and cart_started:
		key = "chapter_cart_moving"
	elif style_name == "mine" and cleared[0]:
		key = "chapter_cart_ready"
	elif style_name == "shadow" and echo_count == lamps.size():
		key = "shadow_guard"
	elif style_name == "shadow" and echo_error_time > 0:
		key = "chapter_echo_wrong"
	elif style_name == "surface" and wave_index >= 0:
		key = "chapter_wave"
		args = [wave_index + 1, groups[0].size()]
	elif style_name in ["lake", "shadow", "prison", "surface"]:
		args = [lit.count(true), lit.size()]
	var floor_number := 1 if at.z >= 38.0 else (2 if at.z >= 16.0 else 3)
	var text := Game.T("floor_progress", [floor_number]) + "\n" + Game.T(key, args)
	if host.hint.text != text:
		host.hint.text = text
