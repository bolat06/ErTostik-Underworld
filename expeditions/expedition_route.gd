extends Node3D
## The upper expedition is separate from the inherited guardian encounter.
## Ported from the team's Expeditions V4 build. Here it is the first part of each chapter:
## finish the expedition puzzle, open the descent gate, then the chapter's own route continues below.
## Peaceful NPCs and the wayfinding arrows are owned by the chapter (one guide for the whole chapter).
## Route data and the packed environment use the same rectangles and marker names.

const PATH := "res://expeditions/"
const VFX := preload("res://art/vfx/pack.gd")
const CHART := preload("res://expeditions/expedition_chart.gd")
const VILLAGERS := preload("res://scripts/peaceful_npcs.gd")
const WAYFINDING := preload("res://scripts/wayfinding.gd")
const GUIDE_PLAN := preload("res://expeditions/wayfinding_plan.gd")
const SEAM := 54.0
const FLOOR_EDGE_MARGIN := .035
const ECHO_WORD := ["Moon", "Horn", "Wind", "Sun"]
const CLUES := {
	"ClueA": ["Ай → Мүйіз", "Луна → Рог", "Moon → Horn"],
	"ClueB": ["Мүйіз → Жел", "Рог → Ветер", "Horn → Wind"],
	"ClueC": ["Жел → Күн", "Ветер → Солнце", "Wind → Sun"],
}
const TITLES := {
	"cave": ["Үш шамның екеуін жақ", "Зажги любые два маяка", "Light any two beacons"],
	"mine": ["Екі жүкті көтергішке жібер", "Доставь два груза к подъёмнику", "Deliver both loads to the hoist"],
	"lake": ["Екі ысырманы аш та қысымды теңестір", "Открой два затвора и выровняй давление", "Open both sluices and balance the pressure"],
	"shadow": ["Үш тақтадан таңбалардың ретін тап", "Собери порядок знаков по трём плитам", "Recover the order from three tablets"],
	"prison": ["Екі тұтқынды босат", "Выведи двух пленников", "Free both prisoners"],
	"surface": ["Порывтар арасында үш отты жақ", "Зажги три огня между порывами", "Light three braziers between gusts"],
}
const GUIDANCE := {
	"cave": ["Алдымен ошақтан от ал. Жанған шам отты жаңартады.", "Возьми огонь у алтаря. Зажжённый маяк пополняет заряд.", "Take flame from the altar. A lit beacon refreshes it."],
	"mine": ["Бағытты таңда, вагонетканы жібер, руда тие.", "Выбери путь стрелкой, отправь вагонетку и загрузи её на месте.", "Set the switch, send the cart, then load it at the stop."],
	"lake": ["Жағаларға айналып жет. Әр ысырма бір көпірді көтереді.", "Обойди озеро по берегам. Каждый затвор поднимает свой мост.", "Go around the shores. Each sluice raises one bridge."],
	"shadow": ["Тақташалар жұптарды көрсетеді. Таңбалардың аттарын оқы.", "Плиты дают пары. Соедини их по именам знаков.", "Tablets show pairs. Link the named symbols."],
	"prison": ["Жарық конусынан шық. Қоңырау күзетті алаңдатады.", "Обходи конусы света. Колокол отвлекает дозор.", "Avoid the light cones. Ring the bell to distract the watch."],
	"surface": ["Ақ жолақ — ескерту. Тастардың жанында тығыл.", "Белые полосы предупреждают о порыве. Пережди его в укрытии или сделай рывок.", "White streaks warn of a gust. Use shelter or dash through."],
}

class Guard:
	var actor: RefCounted
	var group: String

var villagers: Node3D
var host: Node3D
var style: String
var data: Dictionary
var actions: Dictionary
var art: Node3D
var chart: Control
var chart_layer: CanvasLayer
var finish_gate: Node3D
var floor_rects: Array[Rect2] = []
var room_rects: Dictionary = {}
var flags: Dictionary = {}
var finished := false
var checkpoint := ""
var opened_rooms: Dictionary = {}
var guards: Array[Guard] = []
var alert_rooms: Array[String] = []
var arrow_time := 0.0
var note := ""
var note_time := 0.0
var flame_left := 0.0
var echo_index := 0
var track := 0
var cart_stop := "depot"
var cart_tween: Tween
var bell_left := 0.0
var bell_rung := false
var guide: Node3D
var guide_delay := 0.0
var clock := 0.0
var wind_left := 0.0
var wind_warn := 0.0
var wind_dir := 1.0
var hazard_delay := 0.0
var alert_delay := 0.0
var lenses: Dictionary = {}
var rescued_visuals: Dictionary = {}
var custom_cages: Dictionary = {}
var gust_mesh: MeshInstance3D
var in_control_range := ""
var in_camp_range := ""

func _init(chapter: Node3D, kind: String) -> void:
	host = chapter
	style = kind
	data = JSON.parse_string(FileAccess.get_file_as_string(PATH + "routes.json"))[style]
	actions = JSON.parse_string(FileAccess.get_file_as_string(PATH + "actions.json"))
	for value in data.rects:
		floor_rects.append(rect(value))
	for key in data.rooms:
		var p: Array = data.rooms[key]
		room_rects[key] = Rect2(p[0] - p[2] * .5, p[1] - p[3] * .5, p[2], p[3])
	var all_saves: Dictionary = Game.data.get("expeditions", {})
	var save: Dictionary = all_saves.get(style, {})
	flags = save.get("flags", {}).duplicate()
	checkpoint = str(save.get("camp", data.start))
	if checkpoint not in data.camps:
		checkpoint = data.start
	finished = bool(save.get("done", false))
	track = clampi(int(save.get("track", 0)), 0, 1)
	cart_stop = str(save.get("cart", "depot"))
	alert_rooms.assign(save.get("alerts", []))
	if flags.has("lens"):
		flame_left = 65.0

func _ready() -> void:
	art = (load(PATH + "scenes/" + style + ".tscn") as PackedScene).instantiate()
	add_child(art)
	var details := preload("res://expeditions/dungeon_details.gd").new()
	details.name = "DungeonDetails"
	add_child(details)
	details.dress_route(self)
	var atmosphere := preload("res://expeditions/room_atmosphere.gd").new()
	atmosphere.name = "RoomAtmosphere"
	add_child(atmosphere)
	atmosphere.build(self)
	finish_gate = (load("res://art/environment/ertostik/interactives/portcullis.tscn") as PackedScene).instantiate() as Node3D
	art.add_child(finish_gate)
	finish_gate.global_position = Vector3(0, 6.4, 56.8)
	finish_gate.scale = Vector3.ONE * .88
	finish_gate.reset_state(finished)
	chart_layer = CanvasLayer.new()
	chart_layer.layer = 9
	add_child(chart_layer)
	chart = CHART.new()
	chart.route = self
	chart_layer.add_child(chart)
	chart.hide()
	guide = host.ensure_wayfinder()
	for key in GUIDE_PLAN.SIGN_KEYS[style]:
		var caption := localized(actions[key]) if key != "Exit" else localized(["Төменгі қақпа", "Ворота спуска", "Descent gate"])
		guide.add_sign(action_position(key), "◇  " + caption, key)
	if style == "mine":
		art.get_node("Decor/Prop_Cart").position = cart_location(cart_stop)
	if style == "prison":
		for key in ["yard", "eastgate", "southyard"]:
			var light := MeshInstance3D.new()
			light.material_override = signal_material(Color("#f8cc79"), .25)
			light.mesh = cone_mesh()
			light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(light)
			lenses[key] = light
		for key in ["FreeA", "FreeB"]:
			var at := action_position(key)
			art.get_node("Decor/Prop_" + key).hide()
			var cage := (load("res://art/environment/ertostik/interactives/prisoner_cage.tscn") as PackedScene).instantiate() as Node3D
			art.add_child(cage)
			cage.global_position = at
			cage.scale = Vector3.ONE * .86
			custom_cages[key] = cage
			var character := (load("res://art/characters/npc/zhelayak_animated.glb") as PackedScene).instantiate() as Node3D
			art.add_child(character)
			character.global_position = at
			character.scale = Vector3.ONE * .67
			character.rotation_degrees.y = 163 if key == "FreeA" else 198
			rescued_visuals[key] = character
			host.play(host.animation_player(character), "Idle")
			if has_flag(key):
				character.hide()
				cage.reset_state(true)
	if style == "shadow":
		for key in ECHO_WORD + ["Spiral"]:
			var label := Label3D.new()
			label.text = localized(actions[key])
			label.pixel_size = .008
			label.font_size = 40
			label.outline_size = 11
			label.modulate = Color("#efe1ff")
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			add_child(label)
			label.global_position = action_position(key) + Vector3.UP * 1.95
	if style == "surface":
		gust_mesh = MeshInstance3D.new()
		var sheet := QuadMesh.new()
		sheet.size = Vector2(8.8, 4.9)
		gust_mesh.mesh = sheet
		var mist := ShaderMaterial.new()
		mist.shader = preload("res://expeditions/meshes/gust.gdshader")
		gust_mesh.material_override = mist
		gust_mesh.rotation_degrees.x = -90.0
		gust_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(gust_mesh)
		gust_mesh.hide()
	if style == "lake":
		for label in ["WestSluice", "EastSluice"]:
			art.get_node("Connections/" + label).visible = has_flag(label)
	refresh_art()
	if finished:
		host.approach.unlock_from_expedition()

static func rect(row: Array) -> Rect2:
	return Rect2(row[0], row[1], row[2], row[3])

func center(key: String) -> Vector3:
	var p: Array = data.rooms[key]
	return Vector3(p[0], 6.4, p[1])

func cart_location(key: String) -> Vector3:
	return center(key) + (Vector3(2.2, 0, 0) if key == "depot" else Vector3.ZERO)

func action_position(key: String) -> Vector3:
	return art.get_node("Actions/" + key).global_position

func camp_position(key: String) -> Vector3:
	return art.get_node("Camps/" + key).global_position

func starting_position(original_spawn: Vector3) -> Vector3:
	return original_spawn if finished else center(checkpoint) + Vector3(1.75, 0, 1.4)

func contains(point: Vector3, radius: float) -> bool:
	for x in [-radius, radius]:
		for z in [-radius, radius]:
			var at := Vector2(point.x + x, point.z + z)
			if at.y < 57.1 and not finished:
				return false
			if not _on_floor(at):
				return false
	return true

func _on_floor(at: Vector2) -> bool:
	for r in floor_rects:
		if r.grow(FLOOR_EDGE_MARGIN).has_point(at):
			return true
	if style == "lake":
		for path in data.detours:
			if not has_flag(path.key):
				continue
			for r in path.rects:
				if rect(r).grow(FLOOR_EDGE_MARGIN).has_point(at):
					return true
	return false

func active() -> bool:
	return is_instance_valid(host.hero) and host.hero.position.z > SEAM

func localized(lines: Array) -> String:
	return str(lines[clampi(int(Game.data.lang), 0, 2)])

func has_flag(key: String) -> bool:
	return bool(flags.get(key, false))

func save() -> void:
	var all: Dictionary = Game.data.get("expeditions", {})
	all[style] = {"flags": flags.duplicate(), "camp": checkpoint, "done": finished,
		"track": track, "cart": cart_stop, "alerts": alert_rooms.duplicate()}
	Game.data.expeditions = all
	Game.save()

func recovered() -> void:
	for guard in guards:
		guard.actor.common.dispose()
	guards.clear()
	opened_rooms.clear()
	if cart_tween and cart_tween.is_running():
		cart_tween.kill()
	if style == "mine":
		art.get_node("Decor/Prop_Cart").position = cart_location(cart_stop)
	if style == "prison":
		bell_left = 8.0
		alert_delay = 0.8
	wind_left = 0.0
	wind_warn = 0.0
	hazard_delay = 0.0
	clock = 0.0
	echo_index = 0
	if has_flag("lens"):
		flame_left = 65.0

## the chapter's wayfinding asks this while the hero is in the expedition
func upper_goal() -> Dictionary:
	var at: Vector3 = host.hero.global_position
	var upper: bool = active()
	if not upper:
		return {}
	var target := GUIDE_PLAN.upper(self, at)
	if upper and not target.is_empty() and data.actions.has(target.id) and target.key == "F":
		var action := nearby_action(at)
		var camp := nearby_camp(at)
		if action != target.id or camp_first(at, action, camp):
			target.key = ""
	if not target.is_empty() and target.key == "F":
		target.key = "E"
	return target

func topology() -> String:
	return str([finished, has_flag("WestSluice"), has_flag("EastSluice")])

func tick(delta: float) -> void:
	var is_active: bool = active() and host.hp > 0 and not host.finished
	chart.visible = is_active
	if not is_active:
		if not guards.is_empty():
			for guard in guards:
				guard.actor.common.dispose()
		return
	var at: Vector3 = host.hero.position
	var area := Vector2(at.x, at.z)
	clock += delta
	note_time = maxf(0, note_time - delta)
	flame_left = maxf(0, flame_left - delta)
	bell_left = maxf(0, bell_left - delta)
	alert_delay = maxf(0, alert_delay - delta)
	hazard_delay = maxf(0, hazard_delay - delta)
	in_control_range = nearby_action(at)
	in_camp_range = nearby_camp(at)
	if camp_first(at, in_control_range, in_camp_range):
		in_control_range = ""
	for key in data.fights:
		var room: Rect2 = room_rects[key]
		if room.grow(.35).has_point(area) and not opened_rooms.has(key) and not has_flag("guard_" + key):
			spawn_group(str(key), center(str(key)), 3 + int(data.fights.find(key) >= 3))
	for guard in guards:
		guard.actor.common.tick(delta)
	if style == "prison":
		update_watch(area)
	if style == "surface":
		update_wind(delta, at)
	host.hint.text = prompt()
	chart.queue_redraw()

func nearby_action(at: Vector3) -> String:
	for key in data.actions:
		var point := action_position(key)
		if at.distance_to(point) < (2.25 if key == "Cart" else 1.89):
			return key
	return ""

func nearby_camp(at: Vector3) -> String:
	for key in data.camps:
		if at.distance_to(camp_position(key)) < 1.82:
			return key
	return ""

func camp_first(at: Vector3, key: String, camp: String) -> bool:
	return not camp.is_empty() and (key.is_empty()
		or at.distance_squared_to(camp_position(camp)) < at.distance_squared_to(action_position(key)))


func tell(lines: Array, duration := 4.2) -> void:
	note = localized(lines)
	note_time = duration


func can_talk(at: Vector3) -> bool:
	return not host.reading and host.action.is_empty() and not guards.any(
		func(guard: Guard) -> bool: return guard.actor.body.position.distance_squared_to(at) < 25.0)

func interact() -> bool:
	if not active() or host.hp <= 0:
		return false
	var at: Vector3 = host.hero.position
	var key := nearby_action(at)
	var camp := nearby_camp(at)
	if camp_first(at, key, camp):
		checkpoint = camp
		host.hp = host.MAX_HP
		if has_flag("lens"):
			flame_left = 65.0
		save()
		Sfx.play("levelup")
		tell(["Демалыс. Жол сақталды.", "Отдых. Контрольная точка сохранена.", "Rested. Checkpoint saved."])
		return true
	if key.is_empty():
		return true
	if key == "Cache":
		if not has_flag(key):
			flags[key] = true
			Game.data.gold += 24
			host.hp = mini(host.MAX_HP, host.hp + 38)
			refresh_art()
			save()
			Sfx.play("levelup")
			tell(["Сандық: +24 алтын", "Тайник: +24 золота и здоровье", "Cache: +24 gold and health"])
		return true
	if key == "Exit":
		if finished:
			tell(["Төмен түс", "Спускайся к основному залу", "Descend toward the lower hall"])
		elif goal_ready():
			finished = true
			finish_gate.request_state(true, host.hero_contact)
			host.approach.unlock_from_expedition()
			Game.data.gold += 12
			if style == "prison" and alert_rooms.is_empty():
				Game.data.gold += 20
				tell(["Дабылсыз: +20 алтын", "Без тревоги: ещё +20 золота", "Unseen: +20 bonus gold"])
			else:
				tell(["Өткел ашылды", "Путь вниз открыт", "The lower route is open"])
			refresh_art()
			save()
			Sfx.play("portal")
		else:
			tell(TITLES[style])
		return true
	match style:
		"cave": cave_action(key)
		"mine": mine_action(key)
		"lake": lake_action(key)
		"shadow": shadow_action(key)
		"prison": prison_action(key)
		"surface": surface_action(key)
	refresh_art()
	return true

func cave_action(key: String) -> void:
	if key == "Lens" or has_flag(key):
		flags["lens"] = true
		flame_left = 65
		save()
		tell(["Шам жанды", "Огонь горит 65 секунд", "Flame lasts 65 seconds"])
	elif flame_left > 0:
		if not cleared_for({"Amber": "west", "Ice": "arch", "Deep": "deep"}.get(key, "")):
			return
		mark(key)
		flame_left = 65
		tell(["Белгі жағылды", "Маяк зажжён, огонь пополнен", "Beacon lit, flame refreshed"])
	else:
		tell(["Алтарьға қайтып, от ал", "Возьми огонь у алтаря или у зажжённого маяка", "Take flame from the altar or a lit beacon"])

func mine_action(key: String) -> void:
	var moving := cart_tween != null and cart_tween.is_running()
	if key == "Switch":
		track = 1 - track
		save()
		tell(["Бағыт: мыс" if track == 0 else "Бағыт: көмір",
			"Стрелка выставлена на медь" if track == 0 else "Стрелка выставлена на уголь",
			"Switch set for copper" if track == 0 else "Switch set for coal"])
	elif key == "Cart":
		var delivered := "LoadA" if track == 0 else "LoadB"
		if moving:
			tell(["Вагонетка жолда", "Вагонетка ещё в пути", "The cart is still moving"])
		elif cart_stop != "depot":
			move_cart("depot")
			tell(["Вагонетка кері қайтады", "Вагонетка возвращается в депо", "The cart is returning to the depot"])
		elif has_flag(delivered):
			tell(["Бұл жүк жеткізілді. Рельсті ауыстыр.", "Этот груз уже в депо. Переведи стрелку.", "That load is delivered. Set the other track."])
		else:
			var destination := "ore_a" if track == 0 else "ore_b"
			move_cart(destination)
			tell(["Вагонетка жолда", "Вагонетка отправлена. Иди к погрузке", "Cart dispatched. Meet it at the loader."])
	elif key in ["LoadA", "LoadB"]:
		if has_flag(key):
			return
		var expected := "ore_a" if key == "LoadA" else "ore_b"
		if moving or cart_stop != expected:
			tell(["Вагонетка керек", "Сначала направь вагонетку сюда из депо", "Send the cart here from the depot first"])
			return
		if not cleared_for("works" if key == "LoadA" else "timber"):
			return
		mark(key)
		move_cart("depot")
		tell(["Жүк жіберілді", "Груз отправлен обратно в депо", "Load sent back to the depot"])
	elif key == "Engine":
		if has_flag("LoadA") and has_flag("LoadB") and not moving and cart_stop == "depot":
			mark(key)
			tell(["Көтергіш дайын", "Подъёмник запущен", "Hoist powered"])
		else:
			tell(TITLES[style])

func move_cart(to: String) -> void:
	var from := cart_stop
	cart_stop = to
	save()
	var cart: Node3D = art.get_node("Decor/Prop_Cart")
	var yard_route := "ore_a" if (to == "ore_a" or from == "ore_a") else "ore_b"
	var trip: Array = ["depot", "switch", "ore_a"] if yard_route == "ore_a" else ["depot", "ore_b"]
	if to == "depot":
		trip.reverse()
	var points: Array[Vector3] = [cart.position]
	for i in range(1, trip.size()):
		for link in data.links:
			if not (link[0] == trip[i-1] and link[1] == trip[i] or link[1] == trip[i-1] and link[0] == trip[i]):
				continue
			var section: Array = link[2].duplicate()
			if link[1] == trip[i-1]:
				section.reverse()
			for row in section.slice(1):
				points.append(Vector3(row[0], 6.4, row[1]))
	points.append(cart_location(to))
	cart_tween = create_tween()
	for i in range(1, points.size()):
		var distance := points[i-1].distance_to(points[i])
		if distance < .03:
			continue
		var bearing := atan2(points[i].x - points[i-1].x, points[i].z - points[i-1].z)
		cart_tween.tween_property(cart, "rotation:y", bearing, .05)
		cart_tween.tween_property(cart, "position", points[i], maxf(.08, distance / 14.0))
	Sfx.play("portal")

func lake_action(key: String) -> void:
	if key == "Pressure":
		if has_flag("WestSluice") and has_flag("EastSluice"):
			mark(key)
			tell(["Қысым теңесті", "Давление выровнено. Южный выход готов", "Pressure balanced. Southern exit ready."])
		else:
			tell(TITLES[style])
	elif not has_flag(key):
		if not cleared_for("reef" if key == "WestSluice" else "grotto"):
			return
		mark(key)
		tell(["Көпір көтерілді", "Мост поднялся. Второй берег доступен обходом", "Bridge raised. Follow the shore to the other valve."])

func shadow_action(key: String) -> void:
	if CLUES.has(key):
		mark(key)
		tell(CLUES[key], 8)
		return
	if has_flag("echo"):
		return
	if key == ECHO_WORD[echo_index]:
		echo_index += 1
		Sfx.play("ping")
		if echo_index == ECHO_WORD.size():
			mark("echo")
			tell(["Таңбалар үйлесті", "Четыре знака отозвались", "All four signs answered"])
		return
	echo_index = 1 if key == ECHO_WORD[0] else 0
	tell(["Рет бұзылды. Бірінші таңбадан баста.", "Порядок сбился. Начни с первого знака.", "The sequence reset. Start from the first sign."], 3)

func prison_action(key: String) -> void:
	if key == "Bell":
		bell_rung = true
		bell_left = 32.0
		Sfx.play("ping")
		tell(["Күзет алаңдады: 32 секунд", "Дозор отвлечён на 32 секунды", "Watch distracted for 32 seconds"])
		return
	if has_flag(key):
		return
	var at: Vector3 = host.hero.position
	for guard in guards:
		if guard.actor.body.global_position.distance_to(at) < 3.0:
			tell(["Күзет тым жақын", "Дозорный слишком близко. Отвлеки или победи его.", "A guard is too close. Lure them away or defeat them."])
			return
	mark(key)
	var cage: Node3D = custom_cages[key]
	cage.request_state(true, host.hero_contact)
	var captive: Node3D = rescued_visuals[key]
	var leave := create_tween()
	leave.tween_interval(.32)
	leave.tween_callback(func(): host.play(host.animation_player(captive), "Walk"))
	leave.tween_property(captive, "position:z", captive.position.z + 2.12, .58)
	leave.tween_callback(captive.hide)
	tell(["Тұтқын босады", "Пленник освобождён", "Prisoner freed"])

func surface_action(key: String) -> void:
	if has_flag(key):
		return
	if not cleared_for({"FireA": "beacon_a", "FireB": "beacon_b", "FireC": "beacon_c"}.get(key, "")):
		return
	if wind_left > 0 and not sheltered(host.hero.position):
		tell(["Жел басылғанда жақ", "Зажги огонь сразу после порыва", "Light it just after the gust"])
		return
	mark(key)
	tell(["От жағылды", "Огонь зажжён", "Brazier lit"])

func cleared_for(room: String) -> bool:
	if room.is_empty() or has_flag("guard_" + room):
		return true
	var guard_at := center(room)
	var where := Vector2(guard_at.x, guard_at.z)
	chart.focus = where
	tell(["Белгіленген күзетті жең", "Освободи отмеченный на карте подход от дозора", "Clear the marked patrol first"], 5.8)
	return false


func mark(key: String) -> void:
	flags[key] = true
	save()
	Sfx.play("ping")
	if data.actions.has(key):
		VFX.spawn(host.effects, "npc_rescue", Transform3D(Basis.IDENTITY, action_position(key)), {"radius": .72})

func goal_ready() -> bool:
	match style:
		"cave": return count_flags(["Amber", "Ice", "Deep"]) >= 2
		"mine": return has_flag("Engine")
		"lake": return has_flag("Pressure")
		"shadow": return has_flag("echo")
		"prison": return has_flag("FreeA") and has_flag("FreeB")
		"surface": return count_flags(["FireA", "FireB", "FireC"]) == 3
	return false

func count_flags(keys: Array) -> int:
	var value := 0
	for key in keys:
		value += int(has_flag(key))
	return value

func refresh_art() -> void:
	if style == "lake":
		for key in ["WestSluice", "EastSluice"]:
			art.get_node("Connections/" + key).visible = has_flag(key)
	for key in data.actions:
		var lamp_name := "Lit_" + str(key)
		if not has_flag(key) and not (key == "Exit" and finished) or art.has_node(lamp_name):
			continue
		var lamp := OmniLight3D.new()
		lamp.name = lamp_name
		lamp.position = action_position(key) + Vector3.UP * 1.1
		lamp.light_color = Color("#8ce6bf") if key not in ["FireA", "FireB", "FireC", "Amber", "Ice", "Deep"] else Color("#ffc57e")
		lamp.light_energy = 2.0
		lamp.omni_range = 5.75
		art.add_child(lamp)

func prompt() -> String:
	if note_time > 0:
		return note
	var heading := localized(TITLES[style])
	if finished:
		heading = localized(["Өткел ашық", "Путь к нижней карте открыт", "Lower route open"])
	elif goal_ready():
		heading = localized(["Қақпаға орал", "Открой проход на южном спуске", "Open the passage at the southern descent"])
	if not in_control_range.is_empty():
		return heading + "\nE · " + localized(actions[in_control_range])
	if not in_camp_range.is_empty():
		return heading + "\nE · " + localized(["Демалу", "Отдохнуть и сохраниться", "Rest and save"])
	var detail := localized(GUIDANCE[style])
	if style == "cave" and flame_left > 0:
		detail = localized(["От", "Огонь", "Flame"]) + " %d s · %d/2" % [ceili(flame_left), mini(2, count_flags(["Amber", "Ice", "Deep"]))]
	elif style == "mine":
		detail = localized(["Қойма: %d/2", "Доставлено: %d/2", "Delivered: %d/2"]) % count_flags(["LoadA", "LoadB"]) + " · " + localized(["мыс" if track == 0 else "көмір", "медь" if track == 0 else "уголь", "copper" if track == 0 else "coal"])
	elif style == "shadow":
		var known: PackedStringArray = []
		for key in ["ClueA", "ClueB", "ClueC"]:
			if has_flag(key):
				known.append(localized(CLUES[key]))
		if not known.is_empty():
			detail = " / ".join(known)
		if echo_index > 0:
			detail += "   ·   %d/4" % echo_index
	elif style == "prison" and bell_left > 0:
		detail = localized(["Күзет алаңдады", "Дозор отвлечён", "Watch distracted"]) + " · %d s" % ceili(bell_left)
	elif style == "surface" and (wind_warn > 0 or wind_left > 0):
		detail = localized(["Жел! Укрытиеге!", "Порыв! В укрытие!", "Gust! Take cover!"])
	return heading + "\n" + detail

func spawn_group(group: String, where: Vector3, count: int) -> void:
	opened_rooms[group] = true
	var points := [Vector3(-1.65, 0, -1.8), Vector3(1.7, 0, 2.12), Vector3(2.2, 0, -.9), Vector3(-2.3, 0, 1.1)]
	var id: String = data.common_monster
	for i in count:
		var item := Guard.new()
		var spot: Vector3 = where + points[i]
		if art.has_node("EncounterMarkers/" + group + "_" + str(i)):
			spot = art.get_node("EncounterMarkers/" + group + "_" + str(i)).global_position
		if not contains(spot, .35):
			spot = where
		item.group = group
		item.actor = host.spawn_common_guard(id, spot, line_clear)
		var brain: Node3D = item.actor.common
		item.actor.hp = int(brain.tuning.hp) + i * 4
		brain.technique = i
		brain.recovery = .55 + float(i) * .41
		guards.append(item)

func line_clear(a: Vector3, b: Vector3) -> bool:
	var steps := maxi(1, ceili(Vector2(a.x - b.x, a.z - b.z).length() / .16))
	for i in range(steps + 1):
		if not contains(a.lerp(b, float(i) / steps), .07):
			return false
	return true

func can_player_step(from: Vector3, to: Vector3, radius: float) -> bool:
	for guard in guards:
		var monster: Node3D = guard.actor.common
		var tail: Vector3 = monster.closest_to_attack(to)
		if Vector2(to.x - tail.x, to.z - tail.z).length_squared() >= radius * radius:
			continue
		var origin: Vector3 = monster.body.global_position
		if Vector2(to.x - origin.x, to.z - origin.z).length_squared() < Vector2(from.x - origin.x, from.z - origin.z).length_squared():
			return false
	return true

func defeat(actor: RefCounted) -> bool:
	for guard in guards:
		if guard.actor != actor:
			continue
		var group := guard.group
		guards.erase(guard)
		host.foes.erase(actor)
		actor.common.die()
		var tween: Tween = actor.body.create_tween()
		tween.tween_interval(float(actor.common.spec.clips.Death.duration_s) + .2)
		tween.tween_callback(actor.body.queue_free)
		if not guards.any(func(other: Guard) -> bool: return other.group == group):
			Game.data.gold += 3
			mark("guard_" + group)
		return true
	return false

func sheltered(at: Vector3) -> bool:
	var keys := ["camp", "shelter_a", "shelter_b", "shelter_c", "rim"]
	for k in keys:
		var r: Rect2 = room_rects[k]
		if r.grow(-1.65).has_point(Vector2(at.x, at.z)):
			return true
	return false

func update_wind(delta: float, at: Vector3) -> void:
	var cycle := fmod(clock, 5.65)
	wind_warn = 1.16 - cycle if cycle < 1.16 and clock > 5.65 else 0.0
	wind_left = 2.46 - cycle if cycle >= 1.16 and cycle < 2.46 and clock > 5.65 else 0.0
	wind_dir = -1.0 if int(clock / 5.65) % 2 == 0 else 1.0
	var exposed := not sheltered(at) and at.z >= 70
	gust_mesh.visible = exposed and (wind_warn > 0 or wind_left > 0)
	if gust_mesh.visible:
		gust_mesh.position = at + Vector3.UP * .035 + Vector3(-.9 * wind_dir, 0, 0)
		gust_mesh.material_override.set_shader_parameter("opacity", .41 if wind_warn > 0 else .72)
		gust_mesh.material_override.set_shader_parameter("direction", wind_dir)
	if not exposed or wind_left <= 0 or host.evading():
		return
	var to := at + Vector3(wind_dir * 3.25 * delta, 0, .36 * delta)
	if not contains(to, .30) and hazard_delay <= 0 and host.inv <= 0:
		host.take_arena_damage(7)
		hazard_delay = 1.4
	else:
		host.move_body(host.hero, to - at, .32)

func update_watch(at: Vector2) -> void:
	for i in lenses.size():
		var key: String = lenses.keys()[i]
		var lens: MeshInstance3D = lenses[key]
		var spot := center(key) + Vector3(-3.4, .02, -2.4)
		var dir := Vector2.from_angle(clock * (.60 + .05 * i) + i * 1.8)
		lens.visible = bell_left <= 0.0
		if not lens.visible:
			continue
		lens.position = spot
		lens.rotation.y = -dir.angle()
		var offset := at - Vector2(spot.x, spot.z)
		if offset.length() > 8.2 or offset.normalized().dot(dir) < .87 or alert_delay > 0:
			continue
		alert_delay = 4
		var patrol_key := "watch_" + key
		if not alert_rooms.has(key):
			alert_rooms.append(key)
			save()
		if not opened_rooms.has(patrol_key) and not has_flag("guard_" + patrol_key):
			spawn_group(patrol_key, center(key), 2)
			tell(["Дабыл! Күзет келді.", "Тревога! Дозор вышел из караулки.", "Alarm! The watch is coming."])
			Sfx.play("roar")

func cone_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var a := Vector2.from_angle(-.516 + i * .086)
		var b := Vector2.from_angle(-.516 + (i + 1) * .086)
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(Vector3(a.x, 0, a.y) * 8.22)
		surface.add_vertex(Vector3(b.x, 0, b.y) * 8.22)
	return surface.commit()

func signal_material(color: Color, opacity: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color, opacity)
	return material

