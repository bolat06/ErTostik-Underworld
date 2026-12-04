extends RefCounted
## Picks guidance from real chapter state. It never creates quest flags.

const SIGN_KEYS := {
	"cave": ["Lens", "Amber", "Ice", "Deep", "Exit"],
	"mine": ["Cart", "Switch", "LoadA", "LoadB", "Engine", "Exit"],
	"lake": ["WestSluice", "EastSluice", "Pressure", "Exit"],
	"shadow": ["ClueA", "ClueB", "ClueC", "Exit"],
	"prison": ["Bell", "FreeA", "FreeB", "Exit"],
	"surface": ["FireA", "FireB", "FireC", "Exit"],
}
const CAVE_BEACONS := {"Deep": "deep", "Amber": "west", "Ice": "arch"}
const SURFACE_FIRES := {"FireA": "beacon_a", "FireB": "beacon_b", "FireC": "beacon_c"}

static func target(id: String, at: Vector3, label: String, key := "", reach := 1.28, use := 1.72) -> Dictionary:
	return {"id": id, "at": at, "label": label, "key": key, "reach": reach, "use": use}

static func control(route: Node3D, id: String, label := "", usable := true, reach := .99) -> Dictionary:
	var text: String = label if not label.is_empty() else route.localized(route.actions[id])
	return target(id, route.action_position(id), text, "F" if usable else "", reach)

static func guarded(route: Node3D, action: String, room: String, label := "", usable := true) -> Dictionary:
	if not route.has_flag("guard_" + room):
		var note: String = route.localized(["Күзет", "Дозор", "Patrol"])
		var action_name: String = route.localized(route.actions[action])
		return target("patrol_" + room, route.center(room), note + " · " + action_name, "", 1.4)
	return control(route, action, label, usable)

static func upper(route: Node3D, at: Vector3) -> Dictionary:
	if route.finished:
		return target("descent", Vector3(0, 6.4, 53.5), route.localized(["Төменгі залға түсу", "Спуск в нижний зал", "Descent to the lower hall"]), "", .72)
	if route.goal_ready():
		return control(route, "Exit", route.localized(["Төменгі өткелді ашу", "Открыть нижний проход", "Open the lower passage"]))
	match route.style:
		"cave":
			if route.flame_left <= 0:
				var point := "Lens"
				var nearest: float = at.distance_squared_to(route.action_position(point))
				for id in CAVE_BEACONS:
					if route.has_flag(id) and at.distance_squared_to(route.action_position(id)) < nearest:
						point = id
						nearest = at.distance_squared_to(route.action_position(id))
				return control(route, point, route.localized(["Отты алу", "Взять огонь", "Take the flame"]))
			for id in CAVE_BEACONS:
				if not route.has_flag(id):
					return guarded(route, id, CAVE_BEACONS[id])
		"mine":
			return mine(route)
		"lake":
			if not route.has_flag("WestSluice"):
				return guarded(route, "WestSluice", "reef")
			if not route.has_flag("EastSluice"):
				return guarded(route, "EastSluice", "grotto")
			return control(route, "Pressure")
		"shadow":
			for id in ["ClueA", "ClueB", "ClueC"]:
				if not route.has_flag(id):
					return control(route, id)
			# The plaques give the order. At the riddle, show the area without ranking the runes.
			var closest := "Moon"
			for id in ["Sun", "Horn", "Wind", "Spiral"]:
				if at.distance_squared_to(route.action_position(id)) < at.distance_squared_to(route.action_position(closest)):
					closest = id
			if at.distance_squared_to(route.action_position(closest)) < 52.0:
				var clue := target("runes_here", at, route.localized(["Белгілер ретін тап", "Сложи порядок знаков", "Work out the rune order"]))
				clue["marker"] = false
				return clue
			return target("rune_area_" + closest, route.action_position(closest), route.localized(["Таңбаларға жол", "Путь к знакам", "Route to the runes"]), "", 3.0)
		"prison":
			if not route.bell_rung and not route.has_flag("FreeA") and not route.has_flag("FreeB"):
				return control(route, "Bell")
			for id in ["FreeA", "FreeB"]:
				if not route.has_flag(id):
					var threatened: bool = at.distance_squared_to(route.action_position(id)) < 17.6 and route.guards.any(
						func(guard): return guard.actor.body.position.distance_squared_to(at) < 9.0)
					var text: String = route.localized(["Күзетті тордан алыстат", "Уведи дозор от клетки", "Lure the guard away"]) if threatened else ""
					return control(route, id, text, not threatened)
		"surface":
			for id in SURFACE_FIRES:
				if route.has_flag(id):
					continue
				var blocked: bool = route.wind_left > 0 and not route.sheltered(at)
				var close: bool = at.distance_squared_to(route.action_position(id)) < 8.0
				var caption: String = route.localized(["Желдің басылуын күт", "Дождись затишья", "Wait for the gust to pass"]) if blocked and close else ""
				return guarded(route, id, SURFACE_FIRES[id], caption, not blocked)
	return {}

static func mine(route: Node3D) -> Dictionary:
	var moving: bool = is_instance_valid(route.cart_tween) and route.cart_tween.is_running()
	if route.has_flag("LoadA") and route.has_flag("LoadB"):
		return control(route, "Engine", route.localized(["Көтергішке бар", "К подъёмнику", "Go to the hoist"]) if moving else "", not moving)
	var selected := "LoadA" if route.track == 0 else "LoadB"
	if route.cart_stop != "depot":
		var arrived := "LoadA" if route.cart_stop == "ore_a" else "LoadB"
		if not route.has_flag(arrived):
			var room := "works" if arrived == "LoadA" else "timber"
			return guarded(route, arrived, room, "", not moving)
		return control(route, "Cart", route.localized(["Вагонетканы қайтару", "Вернуть вагонетку", "Return the cart"]), not moving)
	if route.has_flag(selected):
		return control(route, "Switch", route.localized(["Рельс бағытын ауыстыру", "Перевести стрелку", "Change the rail switch"]))
	return control(route, "Cart", route.localized(["Вагонетканы жіберу", "Отправить вагонетку", "Dispatch the cart"]), not moving)

static func lower(route: Node3D) -> Dictionary:
	var host: Node3D = route.host
	var approach: RefCounted = host.approach
	if not approach.boss_ready:
		return target("boss_gate", approach.BOSS_CALL, route.localized(["Залдың қақпасы", "Открыть зал хранителя", "Open the guardian hall"]), "F", 1.25, 1.55)
	if not host.encounter_started:
		return target("arena", Vector3(0, 0, 2.40), route.localized(["Залға кіру", "Войти в зал", "Enter the hall"]), "", .55)
	if host.foe.hp > 0:
		return {}
	if route.style == "cave":
		if not host.gate_open:
			return {}
		if not host.rescued:
			return target("captive", host.captive_site(), route.localized(["Тұтқынды босату", "Освободить пленника", "Free the prisoner"]), "F", 1.55, 1.93)
		if not host.exit_ready():
			var moving: bool = host.lever.is_active() or host.lever.is_moving() or host.grille.is_moving()
			var caption: String = route.localized(["Тор ашылып жатыр", "Решётка открывается", "The grille is opening"]) if moving \
				else route.localized(["Шығу иінтірегі", "Рычаг выхода", "Exit lever"])
			return target("winch", host.winch_site(), caption, "" if moving else "F", 1.20, 1.45)
		return target("cave_exit", host.portal_site(), route.localized(["Келесі тарауға өту", "Выход к Медной ветке", "Exit to the Copper Branch"]), "F", .40, .90)
	if route.style == "surface":
		if host.victory:
			return target("sun_gate", host.EXIT_MARK, route.localized(["Күн қақпасы", "Солнечные врата", "Sun gate"]), "F", 1.10, 1.45)
		return {}
	if host.has_method("ally") and host.gate_open:
		var title: String = route.localized(["Батырды босату", "Освободить союзника", "Free the ally"])
		if host.rescued:
			title = route.localized(["Келесі тарауға өту", "Выйти в следующую главу", "Continue to the next chapter"])
		return target("rescue_exit", host.RESCUE_MARK, title, "F", 1.1, 1.45)
	return {}


