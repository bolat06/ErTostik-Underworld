extends Node
## Global state: save data, player stats, language strings.

const RANKS := ["E", "D", "C", "B", "A", "S", "S+"]
const RANK_COL := [Color(.66, .7, .75), Color(.37, .83, .42), Color(.25, .66, 1), Color(.69, .42, 1), Color(1, .65, .25), Color(1, .3, .36), Color(1, .85, .3)]
const RANK_MULT := [1.0, 2.2, 4.2, 7.5, 13.0, 22.0, 36.0]
const REC_LVL := [1, 7, 14, 22, 31, 42, 55]
const RANK_BOSS := ["Zhalmora", "Tepekron", "Zhezaria", "Morvessa", "Azhdrak", "Kharvos", "Erlikor"]
const PLAYABLE_RANKS := 7
const LANGS := ["kk", "ru", "en"]
const Heroes = preload("res://scripts/heroes.gd")

var save_path := "user://save.json"
var data := {}
var font: Font
var test_role := ""
## the upper expedition zones (ported from Expeditions V4); older tests switch them off
var expeditions_enabled := true

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--test-"):
			test_role = a.substr(7)
			save_path = "user://save_test_%s.json" % test_role
	# Godot's bundled Open Sans (OFL), emboldened. Arial was removed: it may not be redistributed.
	var bold := FontVariation.new()
	# Bold HUD font like the team's V4 build (PT Sans Bold, OFL; Arial may not be redistributed).
	bold.base_font = load("res://ui/fonts/PT_Sans-Web-Bold.ttf")
	bold.variation_embolden = 0.0
	font = bold
	migrate_story_save()
	load_save()

func migrate_story_save() -> void:
	if test_role != "" or FileAccess.file_exists(save_path):
		return
	var current := ProjectSettings.globalize_path("user://")
	var old_path := current.path_join("../Godot/app_userdata/Qara Qaqpa/save.json").simplify_path()
	if not FileAccess.file_exists(old_path):
		return
	var legacy = JSON.parse_string(FileAccess.get_file_as_string(old_path))
	if not legacy is Dictionary:
		return
	data = defaults()
	for key in ["lang", "sound", "chapter", "freed", "items"]:
		if legacy.has(key):
			data[key] = legacy[key]
	save()


# ------------------------------------------------------------ save
func defaults() -> Dictionary:
	return {"nick": "", "lang": 0, "lvl": 1, "xp": 0, "pts": 0, "str": 5, "agi": 5, "vit": 5, "int": 5,
		"unl": 0, "chapter": 0, "freed": [], "items": [], "route_loot": [], "pot": 3, "kills": 0, "hero": "kael", "owned": {"kael": 1}, "chests": [1], "pity": 0, "gold": 0, "sound": true, "music_vol": .8, "sfx_vol": .8, "shake": true, "hitstop": true, "qdate": "", "qkills": 0, "qdone": false}

func load_save() -> void:
	data = defaults()
	if FileAccess.file_exists(save_path):
		var f := FileAccess.open(save_path, FileAccess.READ)
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			for k in parsed:
				data[k] = parsed[k]
	for k in ["lang", "lvl", "xp", "pts", "str", "agi", "vit", "int", "unl", "chapter", "pot", "kills", "pity", "gold"]:
		data[k] = int(data[k])
	var freed: Array = []
	if data.freed is Array:
		for id in data.freed: freed.append(str(id))
	data.freed = freed
	var items: Array = []
	if data.items is Array:
		for id in data.items: items.append(str(id))
	data.items = items
	if not data.route_loot is Array:
		data.route_loot = []
	var owned := {}
	for k in data.owned: owned[k] = int(data.owned[k])
	data.owned = owned
	var ch: Array = []
	for c in data.chests: ch.append(int(c))
	data.chests = ch
	if not Heroes.H.has(data.hero) or not owned.has(data.hero): data.hero = "kael"
	data.qkills = int(data.qkills)
	var today := Time.get_date_string_from_system()
	if data.qdate != today:
		data.qdate = today
		data.qkills = 0
		data.qdone = false

func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))

# ------------------------------------------------------------ stats
func xp_need(l: int) -> int: return int(40.0 * pow(l, 1.55))
func hdef(id: String = "") -> Dictionary: return Heroes.H[data.hero if id == "" else id]
func stars(id: String = "") -> int: return data.owned.get(data.hero if id == "" else id, 1)
func hmult() -> float: return Heroes.RARITY_MULT[hdef().rar] * (1.0 + .1 * (stars() - 1))
func max_hp() -> float: return (100.0 + data.vit * 18) * hdef().hp * hmult()
func power(s: String) -> float:
	var b := 0.0
	match s:
		"str": b = 10.0 + data.str * 3
		"agi": b = 10.0 + data.agi * 3
		"int": b = 18.0 + data.int * 5
		_: b = 14.0 + data.str * 2 + data.int * 2.5
	return b * hdef().dmg * hmult()

## opens the first stored chest -> {"hero", "rank", "new", "stars"}
func open_chest() -> Dictionary:
	if data.chests.is_empty(): return {}
	var rank: int = data.chests.pop_front()
	var odds: Array = Heroes.CHEST_ODDS[rank]
	var roll := randi() % 100
	var acc := 0
	var rar := 0
	for i in 5:
		acc += odds[i]
		if roll < acc:
			rar = i
			break
	data.pity += 1
	if data.pity >= Heroes.PITY and rar < 2: rar = 2
	if rar >= 2: data.pity = 0
	var pool: Array = []
	for id in Heroes.ORDER:
		if Heroes.H[id].rar == rar: pool.append(id)
	var hid: String = pool[randi() % pool.size()]
	var is_new: bool = not data.owned.has(hid)
	if is_new: data.owned[hid] = 1
	else: data.owned[hid] = mini(5, data.owned[hid] + 1)
	save()
	return {"hero": hid, "rank": rank, "new": is_new, "stars": data.owned[hid]}

func hname(key_arr: Array) -> String: return key_arr[data.lang]

const DAILY_GOAL := 60
func daily_kill(main) -> void:
	if data.qdone: return
	data.qkills += 1
	if data.qkills >= DAILY_GOAL:
		data.qdone = true
		data.pts += 10
		data.gold += 300
		main.sys(T("daily_done"), "gold")
		Sfx.play("levelup")

const POT_PRICE := 40
func chest_price(r: int) -> int: return int(300 * pow(r + 1, 1.6))
func buy(price: int) -> bool:
	if data.gold < price: return false
	data.gold -= price
	save()
	return true

const REGIONS := [["Тұманды қорым", "Туманное кладбище", "Misty Graveyard"], ["Тас шатқал", "Каменное ущелье", "Stone Canyon"],
	["Улы батпақ", "Ядовитое болото", "Poison Swamp"], ["Қараорман", "Тёмный лес", "Dark Forest"], ["Отты тау", "Огненная гора", "Fire Mountain"],
	["Мұзды шың", "Ледяной пик", "Frozen Peak"], ["Жер асты әлемі", "Подземный мир", "Underworld"]]
func max_mp() -> float: return 50.0 + data.int * 8
func melee_d() -> float: return 10.0 + data.str * 3
func spear_d() -> float: return 18.0 + data.int * 5
func whirl_d() -> float: return 14.0 + data.str * 2 + data.int * 2.5
func speed() -> float: return minf(11.5, (6.2 + data.agi * 0.09) * hdef().spd)
func atk_cd() -> float: return maxf(0.18, 0.45 - data.agi * 0.006)
func crit_c() -> float: return minf(0.5, 0.05 + data.agi * 0.008)
func mp_reg() -> float: return 2.5 + data.int * 0.35

## returns number of levels gained
func add_xp(v: float) -> int:
	data.xp += int(round(v))
	var ups := 0
	while data.xp >= xp_need(data.lvl):
		data.xp -= xp_need(data.lvl)
		data.lvl += 1
		data.pts += 5
		ups += 1
	save()
	return ups

func add_stat(k: String, n: int) -> void:
	n = mini(n, data.pts)
	if n <= 0: return
	data[k] += n
	data.pts -= n
	save()

# ------------------------------------------------------------ language
func T(key: String, args := []) -> String:
	if not STR.has(key): return key
	var s: String = STR[key][data.lang]
	if args.size() > 0: s = s % args
	return s

const STR := {
	"bandages": ["V · Таңғыш ×%d","V · Перевязка ×%d","V · Bandage ×%d"],
	"atlas_legend": ["Көгілдір — сен    •    Қызыл — тетік    •    Қоңыр — шайқас алаңы","Бирюза — герой    •    Охра — механизм    •    Медь — зал босса","Teal · Hero      Ochre · Mechanism      Copper · Boss hall"],
	"summon_zhelayak": ["1 · Желаяқ: төрт секунд желмен жүгір","1 · Желаяқ ускоряет бег на 4 секунды","1 · Zhelayak grants four seconds of speed"],
	"summon_koltausar": ["2 · Көлтаусар: айналаға толқын жібер","2 · Көлтаусар бьёт волной по врагам рядом","2 · Koltausar sends a wave through nearby enemies"],
	"summon_sakkulak": ["3 · Саққұлақ: келесі соққыны сез","3 · Саққұлақ предупреждает героя и отражает следующий удар","3 · Sakkulak wards the next hit"],
	"summon_tolagay": ["4 · Толағай: жауды соқ","4 · Толағай обрушивает удар на ближайшего врага","4 · Tolagay smashes the nearest foe"],
	"shadow_guard": ["Бір дәлізді көлеңкелерден тазарт.","Очисти от теней любой из двух боковых коридоров.","Clear the shades from either side gallery."],
	"aldar_name": ["Алдар Көсе","Алдар Көсе","Aldar Kose"],
	"camp_offer": ["Таңғыш — 12 алтын. B — сатып алу.","Перевязь стоит 12 монет. Купить — B.","A bandage costs 12 gold. Press B to buy."],
	"camp_full": ["Сөмкең толы.","В сумке уже две перевязи.","Your pouch already holds two bandages."],
	"camp_poor": ["Алтын жетпейді.","На перевязь нужно 12 монет.","You need 12 gold for a bandage."],
	"shade_nest": ["Инкубатор · C","Инкубатор · C","Incubator · C"],
	"draft_sign": ["Флюгер","Флюгер","Wind vane"],
	"camp_title": ["Алдар · таңғыш 12 алтын","Алдар · перевязь за 12 монет","Aldar · bandage for 12 gold"],
	"camp_sale": ["Таңғыш сөмкеңде.","Держи перевязь, положи в сумку.","A fresh bandage for your pouch."],
	"camp_mine": ["Вагон мысқа толды. Рельстің батыс шетінде ескі қойма бар.","Мы загрузили последнюю вагонетку. Бригадир прятал припасы за западной штольней.","The last cart is loaded. Our foreman kept supplies beyond the west drift."],
	"camp_lake": ["Сол жақ арнаның арғы жағында дәрі бар.","Слышишь плеск за левой стеной? Там старая пристань. Я оставил перевязку под навесом.","Hear the water beyond the left bank? I left a dressing on the old landing."],
	"camp_shadow": ["Инкубатор әлі жылы. Батыс қабырғаны солтүстіктен айналып өтсең, қорымды табасың.","Инкубатор всё ещё тёплый. Кто-то выводит здесь теней. Обойди западную кладку с севера — я спрятал там припасы.","The incubator is still warm. Someone is hatching shades here. I hid supplies beyond the north end of the west wall."],
	"camp_prison": ["Тұтқындарға шығыста азық жасырдық.","Я носил еду пленным через восточную галерею. Под лестницей ещё есть перевязка.","I brought food to the prisoners through the east gallery. There is a dressing under the stairs."],
	"camp_surface": ["Жаралыларды жоғарғы қақпаға алып барамыз.","Мы уводим раненых к перевалу. Зажги огни, и мы увидим дорогу. Зови нас в бою.","We are taking the wounded to the pass. Light the beacons to guide us. Call us when you need us."],
	"boss_name_konayak": ["Көнаяқ","Көнаяқ","Konayak"],
	"boss_enraged": ["ҚАҺАРЛАНДЫ!","В ЯРОСТИ!","ENRAGED!"],
	"map_north": ["С","С","N"],
	"route_chest_cipher": ["Жасырын сандық · Дешифровка · E","Тайник · Дешифровка · E","Cache · Decryption · E"],
	"cipher_title": ["ДЕШИФРОВКА · Көне руналар","ДЕШИФРОВКА · Древние руны","DECRYPTION · Ancient runes"],
	"cipher_help": ["Сандықты руна жазуы бекітіп тұр. Қабаттағы руна тастарын тауып, кілтті жина. Ұяшықты таңдап, төмендегі әріпті бас.","Тайник запечатан рунами. Найди рунные камни на этаже и собери ключ. Выбери ячейку и нажми букву внизу.","The cache is sealed with runes. Find the rune stones on this floor to gather the key. Pick a slot, then a letter below."],
	"cipher_key": ["Кілт · оқылған тас: %d / %d","Ключ · прочитано камней: %d / %d","Key · stones read: %d / %d"],
	"cipher_wrong": ["Руналар үнсіз... Дұрыс әріптер қалды, қалғанын қайта байқап көр.","Руны молчат... Верные буквы остались, остальные попробуй снова.","The runes stay silent... the right letters stay, try the rest again."],
	"cipher_done": ["Шифр шешілді! Сандық ашылды.","Шифр разгадан! Тайник открыт.","Cipher broken! The cache opens."],
	"cipher_close": ["Esc — жабу  ·  Backspace — өшіру","Esc — закрыть  ·  Backspace — стереть","Esc — close  ·  Backspace — erase"],
	"cipher_stone": ["Руна тасы","Рунный камень","Rune stone"],
	"cipher_read": ["Руна оқылды · %d/%d","Руна прочитана · %d/%d","Rune read · %d/%d"],
	"cipher_riddle_mine": ["Жұмбақ: жер астында жасырылған байлық.","Загадка: богатство, спрятанное под землёй.","Riddle: riches hidden under the earth."],
	"cipher_riddle_lake": ["Жұмбақ: көлдің бетімен жүгіреді, бірақ аяғы жоқ.","Загадка: бежит по озеру, а ног не имеет.","Riddle: it runs across the lake but has no legs."],
	"cipher_riddle_shadow": ["Жұмбақ: Саққұлақ оны естиді, бірақ ешкімге айтпайды.","Загадка: Саққұлақ слышит её, но никому не расскажет.","Riddle: Sakkulak hears it but tells no one."],
	"cipher_riddle_prison": ["Жұмбақ: тұтқын кім болуды армандайды?","Загадка: о чём мечтает каждый пленник?","Riddle: what does every prisoner long to be?"],
	"cipher_riddle_surface": ["Жұмбақ: батыр шайқастан не алып қайтады?","Загадка: что батыр приносит из битвы?","Riddle: what does a batyr bring back from battle?"],
	"portal_exit": ["Шығу · E","Выход · E","Exit · E"],
	"mind_title": ["ДҮЛЕЙ ЖЫННЫҢ АҚЫЛЫ · ЖИ","РАЗУМ ДУЛЕЙ-ДЖИНА · ИИ","DULEY ZHYN'S MIND · AI"],
	"mind_sub": ["Сенің шайқас стиліңді үйреніп жатыр","Изучает твой стиль боя","Learning your fighting style"],
	"mind_sword": ["Қылыш","Меч","Sword"],
	"mind_heavy": ["Ауыр соққы","Тяжёлый удар","Heavy blow"],
	"mind_magic": ["Сиқыр","Магия","Magic"],
	"mind_bow": ["Садақ","Лук","Bow"],
	"mind_roll": ["Жалтару","Перекат","Roll"],
	"mind_range": ["Қашықтық","Дистанция","Range"],
	"mind_left": ["солға","влево","left"],
	"mind_right": ["оңға","вправо","right"],
	"mind_near": ["жақын","близко","close"],
	"mind_far": ["алыс","далеко","far"],
	"mind_none": ["әлі анық емес","пока неясно","not clear yet"],
	"mind_watching": ["Жауабы: әзірге бақылап тұр…","Ответ: пока наблюдает…","Answer: still watching…"],
	"mind_answer_sword": ["Жауабы: тас тері — қылыш 40% әлсіз","Ответ: каменная кожа — меч на 40% слабее","Answer: stone skin — sword 40% weaker"],
	"mind_answer_heavy": ["Жауабы: тұрақты тұрыс — ауыр соққы 40% әлсіз","Ответ: стойкость — тяжёлый удар на 40% слабее","Answer: steady stance — heavy blows 40% weaker"],
	"mind_answer_magic": ["Жауабы: сиқыр жұтқыш — сиқыр 40% әлсіз","Ответ: поглощение магии — магия на 40% слабее","Answer: spell eater — magic 40% weaker"],
	"mind_answer_bow": ["Жауабы: рух қалқаны — жебе 40% әлсіз","Ответ: щит духа — стрелы на 40% слабее","Answer: spirit shield — arrows 40% weaker"],
	"mind_lead": ["Отты сен жалтаратын жаққа (%s) атады","Бьёт огнём туда, куда ты катишься (%s)","Aims fire where you roll (%s)"],
	"mind_chase": ["Алыстан соғасың — саған ұмтылады","Ты бьёшь издалека — он рвётся к тебе","You keep away — he rushes in"],
	"mind_burst": ["Жақын тұрасың — өртпен итереді","Ты держишься рядом — отталкивает огнём","You stay close — he bursts fire"],
	"mind_learned": ["Жын сенің стиліңді үйренді: %s %d%%","Джин изучил твой стиль: %s %d%%","The demon learned your style: %s %d%%"],
	"mind_switch": ["Стиліңді өзгерт — жын соған қайта бейімделеді","Смени стиль — джин перестроится","Change your style — the demon will adapt again"],
	"mind_shield": ["Қалқан","Щит","Shield"],
	"bar_bow": ["Садақ","Лук","Bow"],
	"way_talk": ["Сөйлес","Поговори","Talk"],
	"way_train": ["Жаттығу","Тренировка","Training"],
	"way_chest": ["Сандық","Сундук","Chest"],
	"way_exit": ["Шығу","Выход","Exit"],
	"way_foes": ["Күзетшілерді жең","Победи стражу","Defeat the guards"],
	"way_lever": ["Тетік","Рычаг","Lever"],
	"way_seal": ["Мөр-тетік","Печать-рычаг","Seal lever"],
	"way_cart": ["Вагонетка","Вагонетка","Mine cart"],
	"way_sluice": ["Ысырма","Затвор","Sluice"],
	"way_echo": ["Жаңғырық тасы","Камень эха","Echo stone"],
	"way_cage": ["Тұтқынды босат","Освободи пленника","Free the captive"],
	"way_fire": ["Алау","Костёр","Brazier"],
	"way_boss": ["Босс залына түс","Спуск к боссу","Down to the boss"],
	"way_portal": ["Портал","Портал","Portal"],
	"portal_lever": ["Жабық · тетікті бұрап торды көтер","Закрыто · поверни рычаг и подними решётку","Shut · pull the lever to lift the grille"],
	"portal_locked": ["Жабық · алдымен батырды босат","Закрыто · сначала освободи батыра","Shut · free the batyr first"],
	"bar_attack": ["Шабуыл","Атака","Attack"],
	"bar_strike": ["Соққы","Удар","Strike"],
	"bar_magic": ["Сиқыр","Магия","Magic"],
	"bar_roll": ["Жалтару","Перекат","Roll"],
	"bar_bandage": ["Таңғыш","Перевязка","Bandage"],
	"bar_use": ["Әрекет","Действие","Use"],
	"set_music": ["Музыка","Музыка","Music"],
	"set_sfx": ["Дыбыс","Звуки","Sounds"],
	"set_shake": ["Экран сілкінісі","Тряска камеры","Camera shake"],
	"set_on": ["қосулы","вкл","on"],
	"set_off": ["өшірулі","выкл","off"],
	"menu_progress": ["Негізгі оқиға: %d%%   ·   Құпия сандықтар: %d / %d   ·   Құтқарылған батырлар: %d / 4","Основная история: %d%%   ·   Тайные сундуки: %d / %d   ·   Спасённые батыры: %d / 4","Main story: %d%%   ·   Secret chests: %d / %d   ·   Batyrs freed: %d / 4"],
	"ally_tutorial": ["Жаңа одақтас! 1–4 — одақтасты таңда, T — шақыр. Дайын болса, белгісі жанып тұрады.","Новый союзник! 1–4 — выбрать союзника, T — призвать. Значок горит, когда призыв готов.","New ally! 1–4 picks an ally, T calls them. The icon lights up when the call is ready."],
	"travel_entered": ["Порталға кірдің","Ты вошёл в портал","You stepped into the portal"],
	"travel_next": ["Келесі әлем: %s","Следующий мир: %s","Next world: %s"],
	"travel_eta": ["Әлем %d секундтан кейін ашылады…","Мир откроется через %d с…","The world opens in %d s…"],
	"travel_ready": ["Әлем ашылды · E — кіру","Мир открыт · E — войти","The world is open · E to enter"],
	"travel_fact": ["Білесің бе?","Знаешь ли ты?","Did you know?"],
	"travel_tip": ["Кеңес","Совет","Tip"],
	"fact_0": ["Шаңырақ — киіз үйдің төбесіндегі дөңгелек. Ол Қазақстан елтаңбасының ортасында бейнеленген.","Шаңырақ — круг в куполе юрты. Он изображён в центре герба Казахстана.","The shanyrak is the crown ring of a yurt. It sits at the centre of Kazakhstan's coat of arms."],
	"fact_1": ["Домбыраның екі ішегі бар. Ең атақты күйшілердің бірі — Құрманғазы.","У домбры две струны. Один из самых известных кюйши — Курмангазы.","The dombra has two strings. One of the most famous kui composers is Kurmangazy."],
	"fact_2": ["Қобыз — ежелгі ысқышты аспап. Аңыз бойынша оны алғаш Қорқыт ата жасаған.","Кобыз — древний смычковый инструмент. По легенде, первым его создал Коркыт-ата.","The kobyz is an ancient bowed instrument. Legend says Korkyt Ata made the first one."],
	"fact_3": ["Ер Төстіктің тұлпары — Шалқұйрық. Ертегіде ол адамша сөйлеп, батырға ақыл береді.","Конь Ер Тостика — Шалкуйрык. В сказке он говорит человеческим голосом и даёт советы.","Er Tostik's steed is Shalkuiryk. In the tale it speaks like a person and gives the hero advice."],
	"fact_4": ["Киіз үй кереге, уық және шаңырақтан құралады, сондықтан оны тез жығып, қайта тігуге болады.","Юрта собирается из кереге, уыков и шанырака — её быстро разбирают и ставят снова.","A yurt is built from lattice walls, roof poles and the shanyrak, so it can be taken down and set up quickly."],
	"fact_5": ["Мыстан кемпір — қазақ ертегілеріндегі зұлым сиқыршы кемпірдің бейнесі.","Мыстан кемпир — образ злой колдуньи-старухи в казахских сказках.","Mystan Kempir is the wicked old sorceress of Kazakh folk tales."],
	"fact_6": ["Алдар Көсе — қазақ фольклорының айлакер кейіпкері, ол сараң байларды ақылымен алдайды.","Алдар Косе — хитрец казахского фольклора, который перехитряет жадных баев.","Aldar Kose is the trickster of Kazakh folklore who outwits greedy rich men."],
	"tip_0": ["Бағыттауыш пернені басып тұрсаң, Ер Төстік тоқтамай соға береді.","Держи стрелку — и Ер Тостик будет бить без остановки.","Hold an arrow key and Er Tostik keeps swinging."],
	"tip_1": ["Жалтарудың басында бір сәт ешбір соққы өтпейді — дәл уақытында Space бас.","В начале переката удары не проходят — жми Space вовремя.","No hit lands at the start of a roll — time your Space."],
	"tip_2": ["1–4 одақтасты таңдайды, T оны шақырады. Белгісі жанып тұрса — дайын.","1–4 выбирают союзника, T призывает. Горящий значок — призыв готов.","1–4 picks an ally, T calls them. A lit icon means ready."],
	"tip_3": ["Руна тастарын оқы: сандықтың шифры солардың ішінде.","Читай рунные камни: в них ключ к шифру сундука.","Read the rune stones: they hold the key to the chest cipher."],
	"tip_4": ["Бос денсаулығы азайғанда ашуланып, жылдамырақ соғады. Сақ бол!","Когда у босса мало здоровья, он впадает в ярость и бьёт быстрее.","Low on health, a boss flies into a rage and strikes faster."],
	"tip_5": ["Q — ауыр соққы: зақымы көп, бірақ мана жұмсайды.","Q — тяжёлый удар: больше урона, но тратит ману.","Q is the heavy strike: more damage, but it costs mana."],
	"pause_title": ["Кідіріс","Пауза","Paused"],
	"pause_resume": ["Жалғастыру","Продолжить","Continue"],
	"menu_stop": ["Тоқтату (басты мәзір)","Остановить (главное меню)","Stop (main menu)"],
	"menu_restart": ["Қайтадан бастау","Начать заново","Restart"],
	"menu_quit": ["Ойыннан шығу","Выйти из игры","Quit game"],
	"menu_exit": ["Шығу","Выйти","Exit"],
	"death_title": ["Сен жеңілдің","Ты пал","You fell"],
	"death_hint": ["Ер Төстік соңғы белгіден қайта тұра алады.","Ер Тостик может подняться у последней отметки.","Er Tostik can rise again at the last checkpoint."],
	"pause_exit": ["Мәзірге шығу","Выйти в меню","Exit to menu"],
	"pause_keys": ["WASD — жүру · ↑←↓→ — соққы · Q — ауыр соққы · R — сиқыр · X — садақ · Space — жалтару · E — әрекет · 1–4 + T — одақтас · V — таңғыш · Tab — карта","WASD — ходьба · ↑←↓→ — удар · Q — тяжёлый · R — магия · X — лук · Space — перекат · E — действие · 1–4 + T — союзник · V — перевязка · Tab — карта","WASD walk · ↑←↓→ swing · Q heavy · R magic · X bow · Space roll · E use · 1–4 + T ally · V bandage · Tab map"],
	"bar_ally": ["Одақтас","Союзник","Ally"],
	"ally_short_zhelayak": ["Желаяқ","Желаяқ","Zhelayak"],
	"ally_short_koltausar": ["Көлтаусар","Көлтаусар","Koltausar"],
	"ally_short_sakkulak": ["Саққұлақ","Саққұлақ","Sakkulak"],
	"ally_short_tolagay": ["Толағай","Толағай","Tolagay"],
	"map_dirs": ["С Ш О Б","С В Ю З","N E S W"],
	"map_goal": ["Мақсат","Цель","Goal"],
	"map_chest": ["Сандық","Тайник","Cache"],
	"map_trader": ["Алдар","Алдар","Trader"],
	"map_enemy": ["Жау","Враг","Enemy"],
	"map_boss": ["Бас жау","Босс","Boss"],
	"map_you": ["Сен","Ты","You"],
	"map_hint": ["Сызықпен белгіленген бөлмелер әлі ашылмаған · Tab — жабу","Пунктир — ещё не открытые залы · Tab — закрыть","Dashed rooms are still unexplored · Tab — close"],
	"boss_name_kok_buka": ["Көк бұқа","Көк бұқа","Kok Buka"],
	"boss_name_su_perisi": ["Су перісі","Су перісі","Su Perisi"],
	"boss_name_kuldirgish": ["Күлдіргіш","Күлдіргіш","Kuldirgish"],
	"boss_name_albasty": ["Албасты","Албасты","Albasty"],
	"boss_name_duley_zhyn": ["Дүлей жын","Дүлей жын","Duley Zhyn"],
	"boss_hint_konayak": ["Көнаяқты тікенге азғыр. Құйрық соққысынан кейін шабуылда.","Заведи Көнаяқа на выдвинутые шипы. Атакуй, пока он оглушён.","Lure Konayak onto the raised spikes. Attack while it is staggered."],
	"boss_hint_kok_buka": ["Вагонетканың артына жасырын. Көк бұқа екпінмен соғылып, әлсірейді.","Заманивай Көк бұқаны на вагонетку. После столкновения бей.","Bait Kok Buka into a mine cart. Strike after the collision."],
	"boss_hint_su_perisi": ["Қалқанды түсіру үшін су тетіктерін аш (E) · %d/2","Открой оба затвора (E), чтобы снять водяной щит · %d/2","Open both sluices (E) to drain the water shield · %d/2"],
	"boss_tide_again": ["Су қайта көтерілді. Екі тетікті аш (E) · %d/2","Вода вернулась. Снова открой оба затвора (E) · %d/2","The tide is back. Open both sluices again (E) · %d/2"],
	"boss_hint_kuldirgish": ["Көлеңке көшірмелері туған кезде тастың жанында E бас.","Когда появятся двойники, подойди к камню эха и нажми E.","When echoes appear, press E at a resonance stone."],
	"boss_hint_albasty": ["Шынжыр бекітпелерін ауыр соққымен бұз (Q) · %d/2","Разбей оба крепления цепей тяжёлым ударом (Q) · %d/2","Break both chain anchors with heavy attacks (Q) · %d/2"],
	"boss_hint_duley_zhyn": ["От толқынынан домалап өт. Рикошет отты иесіне қайтарады.","Перекатись навстречу огненной волне. Рикошет вернёт пламя Дүлей жыну.","Roll into a fire wave. The ricochet sends the flames back at Duley Zhyn."],
	"boss_echo_now": ["Көшірмелер қорғап тұр. Жаңғырық тасы · E.","Двойники прикрывают босса. Камень эха · E.","Echoes protect the boss. Resonance stone · E."],
	"boss_open": ["Осал · %.1f с","Уязвим · %.1f с","Exposed · %.1f s"],
	"boss_breakthrough": ["Қалқан бұзылды. Шабуылда.","Защита снята. Атакуй.","Defences down. Attack."],
	"boss_final_ward": ["Қалқан · алау %d/3 немесе рикошет %d/2","Щит · огни %d/3 или рикошеты %d/2","Ward · Beacons %d/3 or ricochets %d/2"],
	"boss_spikes": ["Тікендер","Шипы","Spikes"],
	"boss_final_rage": ["Екінші кезең. Дүлей жынның шабуылы жиіледі.","Вторая фаза. Дүлей жын атакует чаще.","Phase two. Duley Zhyn attacks faster."],
	"boss_buffer": ["Таранға арналған вагонетка","Вагонетка","Charge stop"],
	"boss_sluice": ["Су тетігі · E","Затвор · E","Sluice · E"],
	"boss_resonator": ["Жаңғырық · E","Камень эха · E","Resonance stone · E"],
	"boss_anchor": ["Шынжыр бекітпесі · C","Крепление цепи · C","Chain anchor · C"],
	"boss_beacon": ["Алау · E","Огонь · E","Beacon · E"],
	"chapter_guide_mine": ["Флюгер батысқа бұрылды. Ауа жүк түсіретін жақтан келеді. Күзетті жеңіп, вагонетканы жібер.","Глянь на флюгер. Из западной штольни тянет воздухом — там ещё есть выход. Отбей у стражи вагонетку и пусти её по рельсам.","Look at the vane. That draft means the west shaft still has an exit. Take the cart back from the guards and send it down the track."],
	"chapter_guide_lake": ["Көлдің екі жағында су қақпасының тетіктері тұр. Екеуін де ашсаң, су қайтып, ортадағы көпір ашылады.","На двух островках стоят затворы. Освободи обе площадки и открой оба затвора: вода уйдёт, и появится мост.","There are sluices on both islands. Clear both platforms and open both sluices to drain the water and reveal a bridge."],
	"chapter_guide_shadow": ["Шифр шешу үшін үш қоңыраудың таңбасын оқыдым. Қоңыраушының алгоритмі — алтын, көк, қызыл. Бір бүйір дәлізді де тазарт.","Дешифровка почти закончена. Тут три знака звонаря. Его алгоритм прост: ударь в золото, потом в синий камень, последним — в красный. Расчисти хотя бы одну галерею, и откроется спуск.","It took all night to decode the bell keeper’s marks. His algorithm goes gold, blue, then red. Clear either side gallery to open the descent."],
	"chapter_guide_prison": ["Екі қапаста тұтқындар бар. Әр блоктың күзетін жеңіп, E бас. Төменгі қақпа екеуі де босағанда ашылады.","В двух блоках есть пленники. Победи охрану каждого блока и нажми E у клетки. Спуск откроется, когда оба будут свободны.","Two prisoners are held in separate blocks. Clear each guard post and press E at the cage. Free both to open the way down."],
	"chapter_guide_surface": ["Үш от жақ. Соңғы от жанғанда, құрбандық орнында екі лектегі жау шығады.","Зажги три огня. После последнего у солнечного алтаря появятся две волны врагов.","Light three beacons. After the last one, two waves appear at the Sun altar."],
	"chapter_goal_mine": ["Тиеу орнындағы күзетті жең. Вагонетка сол жерде.","Победи охрану погрузочной площадки. Там стоит вагонетка.","Clear the loading platform to reach the mine cart."],
	"chapter_goal_lake": ["Аралдардағы тетіктер · %d / %d","Открой затворы на двух островках · %d / %d","Open sluices on the two islands · %d / %d"],
	"chapter_goal_shadow": ["Алтын → көк → қызыл · %d / %d","Золотое → синее → красное · %d / %d","Gold → blue → red · %d / %d"],
	"chapter_goal_prison": ["Тұтқындарды босат · %d / %d","Освободи пленников в двух блоках · %d / %d","Free the prisoners in both blocks · %d / %d"],
	"chapter_goal_surface": ["Үш от жақ · %d / %d","Зажги огни в трёх секторах · %d / %d","Light the three beacons · %d / %d"],
	"chapter_descend": ["Төменгі жол ашық.","Спуск открыт. Иди к нижней решётке.","The descent is open. Reach the lower gate."],
	"chapter_cart": ["Вагонетка · E","Вагонетка · E","Mine cart · E"],
	"chapter_cart_ready": ["Вагонетканы жіберу үшін E бас.","Погрузочная очищена. Запусти вагонетку клавишей E.","The platform is clear. Press E at the mine cart."],
	"chapter_cart_moving": ["Вагонетка батысқа бет алды.","Вагонетка едет в западную шахту.","The mine cart is rolling west."],
	"chapter_sluice": ["Су тетігі %d · E","Затвор %d · E","Sluice %d · E"],
	"chapter_echo_0": ["Алтын жаңғырық · E","Золотое эхо · E","Gold echo · E"],
	"chapter_echo_1": ["Көк жаңғырық · E","Синее эхо · E","Blue echo · E"],
	"chapter_echo_2": ["Қызыл жаңғырық · E","Красное эхо · E","Red echo · E"],
	"chapter_echo_wrong": ["Жаңғырық өшті. Реті: алтын, көк, қызыл.","Эхо сбросилось. Порядок: золотое, синее, красное.","The echoes reset. Order: gold, blue, red."],
	"chapter_cell": ["Қапас %d · E","Клетка %d · E","Cell %d · E"],
	"chapter_beacon": ["От %d · E","Огонь %d · E","Beacon %d · E"],
	"chapter_wave": ["Лек %d / 2 · Жау %d","Волна %d / 2 · Врагов %d","Wave %d / 2 · Enemies %d"],
	"chapter_map_path": ["Жол ашық","Спуск открыт","Descent open"],
	"chapter_map_goal": ["● Мақсат","● Цель","● Objective"],
	"fork_note_cave": ["Таста Көнаяқтың ескі белгісі бар. Солтүстікте оның ұясы жатыр.","На камне древний знак Көнаяқа. За нижним спуском его логово.","Konayak’s old mark is cut into the stone. Its lair lies below."],
	"fork_note_mine": ["Кеншілер Көк бұқаның екпінінен қорғану үшін қабырғаға қуыс ойған.","Рудокопы пережидали таран Көк бұқаның в нишах у стен.","Miners cut niches into the walls to shelter from Kok Buka’s charges."],
	"fork_note_lake": ["Су перісінің оғынан ашық жерде жалтару оңайырақ.","От снаряда Су перісі проще уклониться на свободном участке.","Su Perisi’s bolts are easier to dodge on clear ground."],
	"fork_note_shadow": ["Көлеңкеде алтын, көк, қызыл таңбалар көрінеді.","В полумраке проступают знаки: золотой, синий, красный.","Three marks emerge in the gloom: gold, blue, red."],
	"fork_note_prison": ["Тереңдегі тұтқынның кінәсіз екенін жер астындағы куә біледі.","Кто-то в подземелье может подтвердить, что пленник невиновен.","A witness below can prove that the prisoner is innocent."],
	"fork_note_surface": ["Күн қақпасы төрт батыр біріккенде ашылады.","На вратах высечены четыре батыра. На рассвете они встанут рядом.","Four batyrs are carved into the gate. At dawn they will stand together."],
	"fork_shadow_crossing": ["Мөрді жаққанда тор ашылады","Печать откроет переход","A seal opens the crossing"],
	"guide_kua": ["Куә","Куә","Kua"],
	"guide_zhelayak": ["Желаяқ","Желаяқ","Zhelayak"],
	"guide_koltausar": ["Көлтаусар","Көлтаусар","Koltausar"],
	"guide_sakkulak": ["Саққұлақ","Саққұлақ","Sakkulak"],
	"guide_tolagay": ["Толағай","Толағай","Tolagay"],
	"fork_map": ["Дәліздер картасы","Карта переходов","Vault map"],
	"fork_map_seals": ["Мөрлер · %s","Печати · %s","Seals · %s"],
	"fork_guide": ["Кеңес алу үшін жолсерікке жақындап, E бас.","Подойди к проводнику и нажми E, чтобы узнать дорогу.","Approach the guide and press E to ask for directions."],
	"fork_guide_line": ["Екі жол төменгі қақпаға апарады. Сол жақта шипалы алтарь, оң жақта тікен мен сандық бар. Күзетшілерді жеңіп, бір мөрді іске қос. Екі мөр құпия қойманы ашады.","Оба пути ведут к нижним вратам. Слева лечебный алтарь, справа шипы и сундук. Одной печати хватит для спуска. Если зажечь обе, откроется тайник.","Both paths reach the lower gate. Left: a healing altar. Right: spikes and a chest. One seal opens the descent. Lighting both also opens the hidden vault."],
	"fork_left": ["Батыс · Алтарь","Запад · Алтарь","West · Altar"],
	"fork_right": ["Шығыс · Қақпан","Восток · Ловушки","East · Traps"],
	"fork_vault": ["Қойма · екі мөр","Тайник · две печати","Vault · Two seals"],
	"fork_seal": ["Мөр · E","Печать · E","Seal · E"],
	"fork_trap_switch": ["Қақпанды өшіру · E","Выключить шипы · E","Disable spikes · E"],
	"fork_shrine": ["Ем алу · E","Лечебный алтарь · E","Healing altar · E"],
	"fork_choice": ["Батыс не шығыс жолын таңда. Төмен түсуге бір мөр жеткілікті.","Выбери западный или восточный путь. Для спуска нужна одна печать.","Choose the west or east path. One seal opens the descent."],
	"fork_patrol": ["Мөрді күзететін жаулар · %d","Враги у печати · %d","Enemies guarding the seal · %d"],
	"fork_activate": ["Күзет жеңілді. Мөрге жақындап, E бас.","Стража повержена. Подойди к печати и нажми E.","Patrol defeated. Approach the seal and press E."],
	"fork_return": ["Төменгі қақпа ашылды. Осы жерден басқа жолға да өте аласың.","Нижние врата открыты. Можно спуститься или перейти на соседнюю ветку.","The lower gate is open. Descend or cross over to the other wing."],
	"fork_vault_open": ["Екі мөр жанды. Шығыстағы құпия қойма ашылды.","Обе печати зажжены. Открылась сокровищница на востоке.","Both seals are lit. The eastern vault is open."],
	"fork_boss_call": ["Демалып, залды аш · E","Восстановиться и открыть зал · E","Restore and open the hall · E"],
	"fork_boss_ready": ["Тордың жанында E бас. Шайқас алдында денсаулық пен мана толады.","Нажми E у решётки. Здоровье и мана восстановятся перед боем.","Press E at the portcullis to restore health and mana before the boss."],
	"fork_enter": ["Қақпа ашылып жатыр. Залға кір.","Решётка поднялась. Войди в зал.","The portcullis is rising. Enter the hall."],
	"intro_falling": ["Ер Төстік! Төменде тас бар. Қонатын жерге қара!","Ер Төстік! Внизу камни. Смотри, куда приземляешься!","Er Tostik! Rocks below. Watch where you land!"],
	"intro_marmot": ["Саршұнақ","Саршұнақ","Ground squirrel"],
	"mana_stat": ["Қуат · %d / %d","Мана · %d / %d","Mana · %d / %d"],
	"hud_roll": ["Space · Жалтару %s","Space · Перекат %s","Space · Roll %s"],
	"hud_heavy": ["Q · Соққы %s","Q · Удар %s","Q · Strike %s"],
	"hud_magic": ["R · Сиқыр %s","R · Магия %s","R · Magic %s"],
	"hud_ready": ["дайын","готово","ready"],
	"hud_low_mana": ["қуат аз","мало маны","low mana"],
	"floor_progress": ["%d / 3 қабат","Этаж %d / 3","Floor %d / 3"],
	"route_guard": ["Күзетші · %d / %d. Төменгі қақпаны босат.","Страж · %d / %d. Победи его, чтобы открыть спуск.","Guardian · %d / %d. Defeat it to open the descent."],
	"route_locked": ["Алдағы торды ашу үшін оң жақтағы тетіктің жанында E пернесін бас.","Решётка впереди закрыта. Нажми E у рычага справа.","The portcullis ahead is closed. Press E at the lever on the right."],
	"route_open": ["Тор көтерілді. Келесі залға қарай жүр.","Решётка поднята. Иди в следующий зал.","The portcullis is raised. Follow the passage to the next hall."],
	"combat_critical_damage": ["СЫН %d", "КРИТ %d", "CRIT %d"],
	"combat_crit_ready": ["Сын соққысы дайын · ×2", "Крит готов · ×2", "Crit ready · ×2"],
	"combat_crit_meter": ["Сын соққысы · %s", "Крит · %s", "Crit · %s"],
	"campaign_subtitle": ["Жер асты әлемі","Подземный мир","The Underworld"],
	"campaign_start": ["Сапарды бастау","Начать путешествие","Begin the journey"],
	"campaign_continue": ["Сапарды жалғастыру","Продолжить путешествие","Continue the journey"],
	"campaign_chapters": ["Ашылған тараулар","Открытые главы","Unlocked chapters"],
	"campaign_exit": ["Шығу","Выйти","Quit"],
	"campaign_victory": ["Жер бетіне оралдың","Ты вернулся на поверхность","You returned to the surface"],
	"campaign_completed": ["Батырлар азат. Дүлей жын жеңілді.","Батыры освобождены. Дүлей жын повержен.","The batyrs are free. Duley Zhyn has fallen."],
	"route_lever": ["Тетік · E","Рычаг · E","Lever · E"],
	"route_chest": ["Жасырын сандық · E","Тайник · E","Cache · E"],
	"dark_cave_title": ["2-тарау · Қараңғы үңгір", "Глава 2 · Тёмная пещера", "Chapter 2 · Dark Cave"],
	"dark_cave_entry": ["Дәлізбен алға жүр. Көнаяқ залды күзетіп тұр.", "Иди по коридору. Зал охраняет Көнаяқ.", "Follow the corridor. Konayak guards the hall."],
	"dark_cave_combat": ["Көнаяқ · %d / %d\nБағыттауыш пернелер — соққы, Q — ауыр соққы, бос орын — жалтару.", "Көнаяқ · %d / %d\nСтрелки — удар, Q — тяжёлый удар, пробел — перекат.", "Konayak · %d / %d\nArrow keys to swing, Q for a heavy attack, Space to dodge."],

	"dark_cave_exit": ["Шаңыраққа кіріп, E пернесін бас.", "Войди в портал шаңырақ и нажми E.", "Step into the Shanyrak portal and press E."],
	"dark_cave_cage": ["Залдың сол жағындағы торға жақындап, тұтқынды E пернесімен босат.", "Подойди к клетке в левой части зала и освободи пленника клавишей E.", "Approach the cage on the left and press E to free the prisoner."],
	"dark_cave_lever": ["Торды көтеру үшін залдың оң жағындағы тетіктің қасында E пернесін бас.", "Нажми E у рычага в правой части зала, чтобы поднять решётку.", "Press E at the lever on the right to lift the portcullis."],
	"dark_cave_opening": ["Көнаяқ жеңілді. Тас есік ашылып жатыр.", "Көнаяқ повержен. Каменные двери открываются.", "Konayak is defeated. The stone doors are opening."],
	"zhelayak_title": ["3-тарау · Желаяқтың тұтқыны", "Глава 3 · Пленник Желаяқ", "Chapter 3 · Zhelayak's Prison"],
	"zhelayak_entry": ["Флюгер солтүстікті көрсетеді — Желаяқ сол жақта қамалған. Залға кір.", "Флюгер указывает на север — там в клетке Желаяқ. Войди в зал.", "The wind vane points north — Zhelayak is caged there. Enter the hall."],
	"zhelayak_combat": ["Көк бұқа · %d / %d\nОл екпінмен шабады — шеттен жалтар, сосын соқ.", "Көк бұқа · %d / %d\nОн бросается в рывок — уходи в сторону, потом бей.", "Kok Buka · %d / %d\nIt charges — roll aside, then strike."],
	"zhelayak_cage": ["Қақпа ашылды. Торға жетіп, Желаяқты босату үшін E пернесін бас.", "Ворота открыты. Подойди к клетке и нажми E, чтобы освободить Желаяқа.", "The gate is open. Reach the cage and press E to free Zhelayak."],
	"zhelayak_freed": ["Желаяқ босатылды! Батырлар бірлігі: жылдамдық +20%.\nE — жолды жалғастыру.", "Желаяқ свободен! Единство батыров: скорость +20%.\nE — продолжить путь.", "Zhelayak is free! Unity of Batyrs: speed +20%.\nE to continue."],
	"koltausar_title": ["4-тарау · Көлтаусар мекені", "Глава 4 · Обитель Көлтаусара", "Chapter 4 · Koltausar's Lake"],
	"koltausar_entry": ["Терең су аяқты байлайды — бос орынмен секіріп өт. Залда Су перісі күтіп тұр.", "Глубокая вода замедляет — проскочи её перекатом. В зале ждёт Су перісі.", "Deep water slows you — roll through it. Su Perisi waits in the hall."],
	"koltausar_combat": ["Су перісі · %d / %d\nСу оғынан жалтар, жақындап соқ.", "Су перісі · %d / %d\nУворачивайся от водяных снарядов, сближайся и бей.", "Su Perisi · %d / %d\nDodge the water bolts, close in and strike."],
	"koltausar_cage": ["Қақпа ашылды. Торға жетіп, Көлтаусарды босату үшін E пернесін бас.", "Ворота открыты. Подойди к клетке и нажми E, чтобы освободить Көлтаусара.", "The gate is open. Reach the cage and press E to free Koltausar."],
	"koltausar_freed": ["Көлтаусар босатылды! Батырлар бірлігі: әр 6 секунд сайын айналаға су толқыны соғады.\nE — жолды жалғастыру.", "Көлтаусар свободен! Единство батыров: каждые 6 секунд вокруг тебя бьёт водяная волна.\nE — продолжить путь.", "Koltausar is free! Unity of Batyrs: a water wave strikes around you every 6 seconds.\nE to continue."],
	"sakkulak_title": ["5-тарау · Саққұлақ құпиясы", "Глава 5 · Тайна Саққұлақа", "Chapter 5 · Sakkulak's Secret"],
	"sakkulak_entry": ["Дәлізде тікенді тұзақтар бар — олар көтерілгенде перекатпен өт. Залдағы Инкубатордан көлеңке өсіп шығады.", "В коридоре шипы-ловушки — когда поднимаются, проходи перекатом. Из Инкубатора в зале выползает тень.", "Spike traps guard the corridor — roll through when they rise. A shadow grows in the hall's Incubator."],
	"sakkulak_combat": ["Күлдіргіш · %d / %d\nАрбауына алданба: ол жоғалып, кенет шабады.", "Күлдіргіш · %d / %d\nНе поддавайся обману: он исчезает и бьёт внезапно.", "Kuldirgish · %d / %d\nDon't be fooled: it fades and strikes without warning."],
	"sakkulak_runes": ["Дешифровка: қақпаны руна тастары құлыптап тұр. Саққұлақ сыбырлайды: «Алгоритм — алтын, көк, қызыл». Тасқа барып E бас. (%d / %d)", "Дешифровка: ворота запечатаны рунными камнями. Саққұлақ шепчет: «Алгоритм — золотой, синий, красный». Подойди к камню и нажми E. (%d / %d)", "Decoding: rune stones seal the gate. Sakkulak whispers: \"The algorithm — gold, blue, red.\" Walk to a stone and press E. (%d / %d)"],
	"sakkulak_wrong": ["Руналар сөнді — рет қате. Алгоритм: алтын, көк, қызыл.", "Руны погасли — неверный порядок. Алгоритм: золотой, синий, красный.", "The runes went dark — wrong order. Algorithm: gold, blue, red."],
	"sakkulak_cage": ["Руналар шешілді, қақпа ашылды. Торға жетіп, Саққұлақты босату үшін E пернесін бас.", "Руны расшифрованы, ворота открыты. Подойди к клетке и нажми E, чтобы освободить Саққұлақа.", "The runes are decoded and the gate is open. Reach the cage and press E to free Sakkulak."],
	"sakkulak_freed": ["Саққұлақ босатылды! Батырлар бірлігі: ол әр шабуылды алдын ала естіп, ескертеді.\nE — жолды жалғастыру.", "Саққұлақ свободен! Единство батыров: он слышит каждую атаку заранее и предупреждает.\nE — продолжить путь.", "Sakkulak is free! Unity of Batyrs: he hears every attack coming and warns you.\nE to continue."],
	"tolagay_title": ["6-тарау · Толағайдың түрмесі", "Глава 6 · Темница Толағая", "Chapter 6 · Tolagay's Prison"],
	"tolagay_entry": ["Ежелгі түрме. Мөрлі тордың ар жағында Толағай отыр. Залды Албасты күзетеді.", "Древняя темница. За запечатанной клеткой — Толағай. Зал стережёт Албасты.", "An ancient prison. Tolagay sits behind the sealed cage. Albasty guards the hall."],
	"tolagay_combat": ["Албасты · %d / %d\nЖерді соққанда шеңберден шық, қарғысынан жалтар.", "Албасты · %d / %d\nУходи из круга, когда он бьёт по земле, уклоняйся от проклятия.", "Albasty · %d / %d\nLeave the circle when it pounds the ground, dodge the curse."],
	"tolagay_cage": ["Күзетші құлады. Түрме мөріне барып, Толағайды босату үшін E пернесін бас.", "Страж повержен. Подойди к печати темницы и нажми E, чтобы освободить Толағая.", "The guard has fallen. Reach the prison seal and press E to free Tolagay."],
	"tolagay_talk_1": ["Толағай: Тауды көтеріп бара жатып, аяғымның астынан Саршұнақты көрдім. Оны таптамау үшін бұрылдым — сол жертвам үшін жер жарылып, тау мені басып қалды.","Толағай: Я нёс гору, когда увидел под ногами Саршұнақа. Шагнул в сторону, чтобы не раздавить его. Эта жертва стоила мне свободы: земля треснула, и я оказался здесь, под горой.","Tolagay: I was carrying the mountain when I saw Sarshunaq at my feet. I stepped aside to spare him. That sacrifice cost me my freedom: the ground split and the mountain buried me."],
	"tolagay_talk_2": ["Толағай: Дүлей жын мені тауды ауылға әдейі тастады деп айыптады. Саршұнақ — куәм. Оның сөзі менің алибиім.","Толағай: Дүлей жын сказал, будто я нарочно сбросил гору на аул. Но есть свидетель. Саршұнақ видел, куда я шагнул. Его слово — моё алиби.","Tolagay: Duley Zhyn says I dropped the mountain on the village on purpose. But I have a witness. Sarshunaq saw which way I stepped. His word is my alibi."],
	"tolagay_talk_3": ["Толағай: Әкең де тұтқынды тастамаған. Сен соның мұрагерісің. Қиналсаң, шақыр.","Толағай: Твой отец тоже вернулся за мной, хотя ворота уже закрывались. Теперь я знаю, чей ты наследник. Позови — я приду.","Tolagay: Your father stopped to open cages too. Now I see whose heir you are. Call and I will come."],
	"auction_title": ["Аукцион · Байдың базары", "Аукцион · Базар Бая", "Auction · The Bai's Bazaar"],
	"auction_entry": ["Бай мыс мүйізді көтерді — Аукцион басталды! Үстелге жақында (E) немесе солтүстік есікпен шық.","Бай поднял медный рог над прилавком. Аукцион начался. Подойди к столу (E) или пройди к северной двери.","Bai lifts the copper horn. The auction begins. Approach the table (E) or leave through the north door."],
	"auction_key": ["Алтын кілт сандықты ашты! +%d алтын.", "Золотой ключ открыл сундук! +%d золота.", "The Golden Key opened the chest! +%d gold."],
	"auction_chest_locked": ["Сандық құлыптаулы. Оны Алтын кілт ашады — Байдан сұра.", "Сундук заперт. Его открывает Золотой ключ — спроси у Бая.", "The chest is locked. The Golden Key opens it — ask the Bai."],
	"duley_title": ["7-тарау · Жер бетіне жол", "Глава 7 · Путь на поверхность", "Chapter 7 · The Road to the Surface"],
	"duley_entry": ["Күн қақпасының алдында Дүлей жын тұр. Босатқан батырларың қасыңда. Залға кір.", "Перед Солнечными вратами стоит Дүлей жын. Освобождённые батыры рядом. Войди в зал.", "Duley Zhyn blocks the Sun Gate. The batyrs you freed stand with you. Enter the hall."],
	"duley_combat": ["Дүлей жын · %d / %d\nОттан домалап өт (Space) — шабуыл рикошетпен өзіне қайтады.", "Дүлей жын · %d / %d\nПерекатись сквозь огонь (Space) — атака рикошетом вернётся к нему.", "Duley Zhyn · %d / %d\nRoll through the fire (Space) — the attack ricochets back at him."],
	"duley_phase2": ["Дүлей жын құтырды! · %d / %d\nТолағай көмекке келді. Шабуылдар жиіледі — сақ бол!", "Дүлей жын в ярости! · %d / %d\nТолағай пришёл на помощь. Атаки чаще — будь осторожен!", "Duley Zhyn is enraged! · %d / %d\nTolagay comes to help. Attacks come faster — stay sharp!"],
	"duley_ricochet": ["Рикошет!", "Рикошет!", "Ricochet!"],
	"duley_victory": ["Жеңіс! Дүлей жын жеңілді, батырлар саған алғыс айтады.\nКүн қақпасына барып, E — жер бетіне шық.", "Победа! Дүлей жын повержен, батыры благодарят тебя.\nПодойди к Солнечным вратам и нажми E — выход на поверхность.", "Victory! Duley Zhyn has fallen and the batyrs thank you.\nReach the Sun Gate and press E to return to the surface."],
	"tolagay_freed": ["Толағай босатылды! Батырлар бірлігі: T — Толағай соққысы (әр шайқаста бір рет, 4 зақым).\nE — жолды жалғастыру.", "Толағай свободен! Единство батыров: T — удар Толағая (раз за бой, 4 урона).\nE — продолжить путь.", "Tolagay is free! Unity of Batyrs: T — Tolagay's strike (once per fight, 4 damage).\nE to continue."],
	"dark_cave_retry": ["E немесе R — шайқасты қайта бастау.", "E или R — повторить бой.", "E or R to retry the fight."],
	"arena_title": ["Сынақ алаңы", "Боевая арена", "Combat arena"],
	"arena_enemy": ["Қарсылас", "Противник", "Opponent"],
	"arena_attack": ["Қарсылас тәсілі", "Приём противника", "Opponent move"],
	"arena_cycle": ["Тәсілдер кезекпен", "Чередовать приёмы", "Cycle moves"],
	"arena_reset": ["Айқасты қайта бастау (R)", "Начать бой заново (R)", "Restart fight (R)"],
	"arena_play_npc": ["Кейіпкер анимациясын ойнату", "Проиграть анимацию NPC", "Play NPC animation"],
	"arena_npc": ["Көмекші кейіпкер", "NPC", "NPC"],
	"arena_back": ["Мәзірге қайту (Esc)", "В меню (Esc)", "Back to menu (Esc)"],
	"arena_controls": ["WASD / Shift · қозғалу / жүгіру   Тінтуір · көздеу\nБағыттауыш пернелер · соққы   Q · ауыр соққы   Бос орын · жалтару   E · NPC", "WASD / Shift · движение / бег   Мышь · прицел\nСтрелки · удар   Q · тяжёлый удар   Пробел · перекат   E · NPC", "WASD / Shift · move / sprint   Mouse · aim\nArrow keys · swing   Q · heavy attack   Space · dodge   E · NPC"],
	"arena_enemy_hp": ["Қарсылас · %d / %d", "Противник · %d / %d", "Opponent · %d / %d"],
	"arena_won": ["Қарсылас жеңілді", "Противник побеждён", "Opponent defeated"],
	"arena_lost": ["R — қайта бастау", "R — начать заново", "R to restart"],
	"arena_npc_marmot": ["Суыр", "Сурок", "Marmot"],
	"arena_npc_zhelayak": ["Желаяқ", "Желаяқ", "Zhelayak"],
	"arena_npc_koltausar": ["Көлтаусар", "Көлтаусар", "Koltausar"],
	"arena_npc_sakkulak": ["Саққұлақ", "Саққұлақ", "Sakkulak"],
	"arena_npc_tolagay": ["Толағай", "Толағай", "Tolagay"],
	"arena_npc_aldar_kose": ["Алдар Көсе", "Алдар Көсе", "Aldar Kose"],
	"arena_npc_bai": ["Бай", "Бай", "Bai"],
	"cave_title": ["1-тарау · Жер асты қақпасы", "Глава 1 · Врата подземелья", "Chapter 1 · Gate to the Underworld"],
	"cave_replay": ["1-тарауды қайталау", "Повторить первую главу", "Replay chapter one"],
	"cave_talk": ["WASD — қозғалу. Суырға жақындап, E пернесін бас.", "WASD — движение. Подойди к сурку и нажми E.", "WASD to move. Approach the marmot and press E."],
	"cave_dialogue_next": ["E — жалғастыру", "E — продолжить", "E to continue"],
	"cave_marmot_fallback": ["Куә: Жарық таңбалармен жүр. E — жалғастыру.", "Куә: Иди за светящимися метками. E — продолжить.", "Kua: Follow the glowing marks. E to continue."],
	"cave_run": ["Жарық ізбен жүр. Белгіге жету үшін Shift пернесін басып жүгір.", "Иди по светящимся меткам. Пробеги через метку, удерживая Shift.", "Follow the glowing marks. Hold Shift and run through the marker."],
	"cave_dummy": ["Манекенге жақында. Бағыттауыш пернелермен (↑←↓→) соның жағына соқ — WASD тек жүруге.", "Подойди к манекену. Бей стрелками (↑←↓→) в его сторону — WASD только для ходьбы.", "Approach the dummy. Swing at it with the arrow keys (↑←↓→) — WASD is only for walking."],
	"cave_dodge": ["Белгіге кір. Қауіпті шеңбер пайда болғанда, бағыт пен бос орын пернесін бас.", "Встань на метку. Когда появится опасный круг, задай направление и нажми пробел.", "Enter the marker. When the danger circle appears, pick a direction and press Space."],
	"cave_fight": ["Жаулар қалды: %d. Соққыдан шегін немесе жалтар.", "Осталось врагов: %d. Отойди или уклонись от удара.", "Enemies remaining: %d. Step away or dodge their strikes."],
	"cave_guard_story": ["Құйрық соққысынан домалап өт немесе шеңберден шық. Көнаяқ әлсірегенде соқ.", "Перекатись сквозь взмах или уйди из зоны. Бей, когда Көнаяқ уязвим.", "Roll through the sweep or step out of range. Hit Konayak while it is exposed."],
	"cave_guard": ["Көнаяқтың құйрық соққысынан сақтан. Ол кідіргенде шабуылда.", "Берегись хвоста Көнаяқа. Бей в паузах между взмахами.", "Watch Konayak’s tail. Strike between sweeps."],
	"cave_chest": ["Сандыққа жақындап, E пернесін бас. Ол денсаулығыңды қалпына келтіреді.", "Подойди к сундуку и нажми E. Он восстановит здоровье.", "Approach the chest and press E to restore your health."],
	"cave_exit": ["Қақпаға жетіп, тарауды аяқтау үшін E пернесін бас.", "Дойди до ворот и нажми E, чтобы завершить главу.", "Reach the gate and press E to finish the chapter."],
	"cave_retry": ["E — шайқасты қайта бастау. Esc — мәзірге қайту.", "E — повторить бой. Esc — выйти в меню.", "E to retry the fight. Esc to return to the menu."],
	"armor_short": ["Сауыт", "Броня", "Armor"],
	"cave_hp": ["Ер Төстік · %d / %d", "Ер Төстік · %d / %d", "Er Tostik · %d / %d"],
	"title": ["ҚАРА ҚАҚПА", "QARA QAQPA", "QARA QAQPA"],
	"subtitle": ["— Рух Аңшысы —", "— Охотник за духами —", "— Spirit Hunter —"],
	"nick": ["Никнейм", "Никнейм", "Nickname"],
	"nick_ph": ["Атыңды жаз...", "Введите ник...", "Enter nickname..."],
	"lang": ["Тіл", "Язык", "Language"],
	"solo": ["Жалғыз ойнау", "Играть одному", "Play solo"],
	"host": ["Бөлме ашу (хост)", "Создать комнату (хост)", "Host a room"],
	"join": ["Қосылу", "Подключиться", "Join"],
	"ip_ph": ["Хосттың IP мекенжайы", "IP-адрес хоста", "Host IP address"],
	"quit": ["Шығу", "Выход", "Quit"],
	"need_nick": ["Алдымен никнейм енгіз! (3–16 таңба)", "Сначала введите ник! (3–16 символов)", "Enter a nickname first! (3–16 chars)"],
	"connecting": ["Қосылуда...", "Подключение...", "Connecting..."],
	"conn_fail": ["Қосылу сәтсіз аяқталды", "Не удалось подключиться", "Connection failed"],
	"host_fail": ["Бөлме ашылмады (порт бос емес?)", "Не удалось создать комнату (порт занят?)", "Could not host (port in use?)"],
	"disconnected": ["Хостпен байланыс үзілді", "Связь с хостом потеряна", "Lost connection to the host"],
	"lobby": ["ЛОББИ", "ЛОББИ", "LOBBY"],
	"solo_mode": ["Жалғыз режим", "Одиночный режим", "Solo mode"],
	"players": ["Команда (%d/4):", "Команда (%d/4):", "Party (%d/4):"],
	"your_ip": ["Достарыңа осы IP-ді бер:  %s", "Дайте друзьям этот IP:  %s", "Give your friends this IP:  %s"],
	"net_hint": ["Интернет арқылы ойнау үшін бәрің Radmin VPN немесе ZeroTier-ге кіріңдер", "Для игры через интернет используйте Radmin VPN или ZeroTier", "To play over the internet, all join Radmin VPN or ZeroTier"],
	"choose_gate": ["Қақпаны таңда:", "Выберите врата:", "Choose a gate:"],
	"wait_host": ["Хост қақпаны таңдауын күтіңіз...", "Ждите, пока хост выберет врата...", "Waiting for the host to choose a gate..."],
	"in_progress": ["Команда қақпада. Олар шыққанша күтіңіз...", "Команда во вратах. Подождите...", "The party is inside a gate. Please wait..."],
	"gate_btn": ["%s-ранг\n%s\nұсыныс: %d+ дең.", "Ранг %s\n%s\nрек.: %d+ ур.", "Rank %s\n%s\nrec.: lvl %d+"],
	"soon": ["Жақында", "Скоро", "Coming soon"],
	"locked": ["Жабық", "Закрыто", "Locked"],
	"main_menu": ["Басты мәзір", "Главное меню", "Main menu"],
	"stats_btn": ["Статтар [C]", "Характеристики [C]", "Stats [C]"],
	"lvl": ["ДЕҢ. %d", "УР. %d", "LV. %d"],
	"floor": ["%s-ранг · %d/3 қабат", "Ранг %s · этаж %d/3", "Rank %s · floor %d/3"],
	"pts_hint": ["[C] Стат ұпайы: %d", "[C] Очки: %d", "[C] Stat points: %d"],
	"enemies_left": ["Қалған жау: %d", "Осталось врагов: %d", "Enemies left: %d"],
	"skills": ["[ЛКМ] Семсер    [Q] Найза%s    [E] Құйын%s    [Space] Серпу%s    [H] Дәрі ×%d",
		"[ЛКМ] Меч    [Q] Копьё%s    [E] Вихрь%s    [Space] Рывок%s    [H] Зелье ×%d",
		"[LMB] Sword    [Q] Spear%s    [E] Whirl%s    [Space] Dash%s    [H] Potion ×%d"],
	"hero": ["Kael · Семсерші", "Kael · Мечник", "Kael · Swordsman"],
	"sys_enter": ["[ЖҮЙЕ] %s-рангты қақпаға кірдіңіз.", "[СИСТЕМА] Вы вошли во врата ранга %s.", "[SYSTEM] You entered a rank %s gate."],
	"sys_floor": ["[ЖҮЙЕ] %d-қабатқа түстіңіз.", "[СИСТЕМА] Вы спустились на этаж %d.", "[SYSTEM] You descended to floor %d."],
	"sys_boss_near": ["[ЖҮЙЕ] Қақпа бастығының қатысы сезілуде...", "[СИСТЕМА] Ощущается присутствие босса...", "[SYSTEM] You sense the gate boss nearby..."],
	"sys_boss_awake": ["[ЖҮЙЕ] %s оянды!", "[СИСТЕМА] %s пробуждается!", "[SYSTEM] %s awakens!"],
	"sys_boss_dead": ["[ЖҮЙЕ] %s жеңілді!", "[СИСТЕМА] %s повержен(а)!", "[SYSTEM] %s has been defeated!"],
	"sys_summon": ["[ЖҮЙЕ] %s қызметшілерін шақырды!", "[СИСТЕМА] %s призывает слуг!", "[SYSTEM] %s summons minions!"],
	"sys_portal": ["[ЖҮЙЕ] Портал ашылды. Келесі қабатқа өтіңіз.", "[СИСТЕМА] Портал открыт. Идите на следующий этаж.", "[SYSTEM] The portal is open. Proceed to the next floor."],
	"sys_lvlup": ["[ЖҮЙЕ] ДЕҢГЕЙ КӨТЕРІЛДІ! → %d", "[СИСТЕМА] НОВЫЙ УРОВЕНЬ! → %d", "[SYSTEM] LEVEL UP! → %d"],
	"sys_pts": ["[ЖҮЙЕ] +5 стат ұпайы. [C] басыңыз.", "[СИСТЕМА] +5 очков. Нажмите [C].", "[SYSTEM] +5 stat points. Press [C]."],
	"sys_nomana": ["[ЖҮЙЕ] Мана жеткіліксіз", "[СИСТЕМА] Недостаточно маны", "[SYSTEM] Not enough mana"],
	"sys_nopot": ["[ЖҮЙЕ] Дәрі жоқ", "[СИСТЕМА] Нет зелий", "[SYSTEM] No potions"],
	"sys_down": ["[ЖҮЙЕ] %s құлады! Қасына барып тірілт.", "[СИСТЕМА] %s пал(а)! Подойдите, чтобы воскресить.", "[SYSTEM] %s is down! Stand nearby to revive."],
	"sys_revived": ["[ЖҮЙЕ] %s тірілді!", "[СИСТЕМА] %s снова в бою!", "[SYSTEM] %s has been revived!"],
	"sys_joined": ["[ЖҮЙЕ] %s қосылды", "[СИСТЕМА] %s присоединился", "[SYSTEM] %s joined"],
	"sys_left": ["[ЖҮЙЕ] %s шығып кетті", "[СИСТЕМА] %s вышел", "[SYSTEM] %s left"],
	"sys_warn_lvl": ["[ЖҮЙЕ] Ескерту: ұсынылатын деңгей %d+", "[СИСТЕМА] Внимание: рекомендуемый уровень %d+", "[SYSTEM] Warning: recommended level %d+"],
	"downed": ["ҚҰЛАДЫ", "ПАЛ", "DOWN"],
	"you_down": ["Сен құладың! Командаласың қасыңа келсе, тірілесің.", "Вы пали! Союзник рядом воскресит вас.", "You are down! A teammate nearby will revive you."],
	"clear_title": ["ҚАҚПА ЖАБЫЛДЫ", "ВРАТА ЗАКРЫТЫ", "GATE CLEARED"],
	"clear_sub": ["%s-рангты қақпа тазартылды!
Сыйлық: %s, +3 стат ұпайы, +2 дәрі", "Врата ранга %s зачищены!
Награда: %s, +3 очка, +2 зелья", "Rank %s gate cleared!
Reward: %s, +3 stat points, +2 potions"],
	"fail_title": ["КОМАНДА ҚАЗА ТАПТЫ", "КОМАНДА ПОГИБЛА", "THE PARTY HAS FALLEN"],
	"fail_sub": ["Жоғалтылған тәжірибе: −%d XP", "Потеряно опыта: −%d XP", "Experience lost: −%d XP"],
	"back_lobby": ["Лоббиге оралу", "Вернуться в лобби", "Back to lobby"],
	"st_title": ["[ ЖҮЙЕ ]  СТАТУС", "[ СИСТЕМА ]  СТАТУС", "[ SYSTEM ]  STATUS"],
	"st_head": ["Деңгей: %d      Стат ұпайы: %d", "Уровень: %d      Очки: %d", "Level: %d      Points: %d"],
	"str": ["КҮШ", "СИЛА", "STRENGTH"],
	"agi": ["ЕПТІЛІК", "ЛОВКОСТЬ", "AGILITY"],
	"vit": ["ТӨЗІМДІЛІК", "ВЫНОСЛИВОСТЬ", "VITALITY"],
	"int": ["АҚЫЛ", "ИНТЕЛЛЕКТ", "INTELLECT"],
	"st_der": ["Өмір %d · Мана %d · Күш қуаты %d · Ептілік қуаты %d · Ақыл қуаты %d
Жылдамдық %.1f · Крит %d%% · Шабу %.1f/с",
		"Здоровье %d · Мана %d · Сила %d · Ловкость %d · Магия %d
Скорость %.1f · Крит %d%% · Атака %.1f/с",
		"HP %d · Mana %d · STR power %d · AGI power %d · INT power %d
Speed %.1f · Crit %d%% · Attack %.1f/s"],
	"heroes_btn": ["Кейіпкерлер", "Герои", "Heroes"],
	"heroes_title": ["КЕЙІПКЕРЛЕР", "ГЕРОИ", "HEROES"],
	"chests": ["Сандықтар: %d", "Сундуки: %d", "Chests: %d"],
	"open_chest": ["Сандықты ашу", "Открыть сундук", "Open chest"],
	"chest_name": ["%s-сандық", "Сундук ранга %s", "Rank %s chest"],
	"new_hero": ["ЖАҢА КЕЙІПКЕР!", "НОВЫЙ ГЕРОЙ!", "NEW HERO!"],
	"dup_hero": ["Қайталанды → жұлдыз +1  (★%d/5)", "Повтор → звезда +1  (★%d/5)", "Duplicate → star +1  (★%d/5)"],
	"select": ["Таңдау", "Выбрать", "Select"],
	"selected": ["Таңдалған ✓", "Выбран ✓", "Selected ✓"],
	"back": ["Артқа", "Назад", "Back"],
	"change_hero": ["Кейіпкерді ауыстыру", "Сменить героя", "Change hero"],
	"locked_hero": ["Әлі ашылмаған — сандықтан түседі", "Ещё не открыт — выпадает из сундуков", "Not unlocked yet — drops from chests"],
	"hero_mult": ["Өмір ×%.2f · Зиян ×%.2f · Жылдамдық ×%.2f", "Здоровье ×%.2f · Урон ×%.2f · Скорость ×%.2f", "HP ×%.2f · Damage ×%.2f · Speed ×%.2f"],
	"pity": ["Эпикалық кепілдігіне дейін: %d сандық", "До гарантии эпика: %d сундуков", "Epic guaranteed in: %d chests"],
	"again": ["Тағы ашу", "Открыть ещё", "Open another"],
	"ab_lmb": ["ЛКМ", "ЛКМ", "LMB"],
	"sound_on": ["Дыбыс: қосулы [M]", "Звук: вкл [M]", "Sound: on [M]"],
	"sound_off": ["Дыбыс: өшірулі [M]", "Звук: выкл [M]", "Sound: off [M]"],
	"bestiary_btn": ["Жаулар энциклопедиясы", "Бестиарий", "Bestiary"],
	"bestiary_title": ["ЖАУЛАР ЭНЦИКЛОПЕДИЯСЫ", "БЕСТИАРИЙ", "BESTIARY"],
	"boss_tag": ["Бастық", "Босс", "Boss"],
	"bind_label": ["[E] Байла!", "[E] Подчинить!", "[E] Bind!"],
	"sys_spirit": ["[ЖҮЙЕ] %s рухы қалды. Қасына барып [E] бас — Байла!", "[СИСТЕМА] Остался дух: %s. Подойдите и нажмите [E]!", "[SYSTEM] %s left a spirit. Walk up and press [E] to bind it!"],
	"sys_bound": ["[ЖҮЙЕ] %s рухы байланды! Енді ол сенің жағыңда соғысады.", "[СИСТЕМА] Дух %s подчинён и сражается за вас!", "[SYSTEM] %s's spirit is bound and now fights for you!"],
	"sys_full": ["[ЖҮЙЕ] Рух ұяшықтары толы (3/3)", "[СИСТЕМА] Все ячейки духов заняты (3/3)", "[SYSTEM] All spirit slots are full (3/3)"],
	"sys_enrage": ["[ЖҮЙЕ] %s қаһарланды! Абай бол!", "[СИСТЕМА] %s впадает в ярость!", "[SYSTEM] %s is enraged!"],
	"spirits_hud": ["Рухтар: %d/3", "Духи: %d/3", "Spirits: %d/3"],
	"daily": ["Күнделікті: %d/%d жау", "Ежедневно: %d/%d врагов", "Daily: %d/%d enemies"],
	"daily_ok": ["Күнделікті тапсырма ✓", "Ежедневное задание ✓", "Daily quest ✓"],
	"daily_done": ["[ЖҮЙЕ] Күнделікті тапсырма орындалды! +10 стат ұпайы, +300 ◆", "[СИСТЕМА] Ежедневное задание выполнено! +10 очков, +300 ◆", "[SYSTEM] Daily quest complete! +10 stat points, +300 ◆"],
	"sys_boon": ["[ЖҮЙЕ] Тәңір батасы: %s %s", "[СИСТЕМА] Благословение Тенгри: %s %s", "[SYSTEM] Tengri's blessing: %s %s"],
	"sys_second": ["[ЖҮЙЕ] Екінші тыныс! Өлімнен қайттың.", "[СИСТЕМА] Второе дыхание! Вы избежали смерти.", "[SYSTEM] Second Wind! You cheated death."],
	"blocked": ["ТОЙТАРЫЛДЫ", "БЛОК", "BLOCKED"],
	"shrine_label": ["[E] Тәңір батасы", "[E] Благословение Тенгри", "[E] Tengri's blessing"],
	"boon_title": ["ТӘҢІР БАТАСЫ", "БЛАГОСЛОВЕНИЕ ТЕНГРИ", "TENGRI'S BLESSING"],
	"boon_sub": ["Үш батаның бірін таңда. Ол осы қақпаның соңына дейін сақталады.", "Выберите одно из трёх. Оно действует до конца этих врат.", "Choose one of three. It lasts until the end of this gate."],
	"boon_new": ["ЖАҢА", "НОВОЕ", "NEW"],
	"lvl_banner": ["ДЕҢГЕЙ КӨТЕРІЛДІ!", "НОВЫЙ УРОВЕНЬ!", "LEVEL UP!"],
	"grade": ["БАҒА", "ОЦЕНКА", "GRADE"],
	"grade_bonus": ["Баға бонусы: алтын +%d%%", "Бонус за оценку: золото +%d%%", "Grade bonus: gold +%d%%"],
	"run_stats": ["Уақыт %s  ·  Жойылған жау %d\nКелтірілген зиян %d  ·  Алынған зиян %d\nБата саны %d  ·  Құлау саны %d",
		"Время %s  ·  Убито врагов %d\nНанесено урона %d  ·  Получено урона %d\nБлагословений %d  ·  Падений %d",
		"Time %s  ·  Enemies slain %d\nDamage dealt %d  ·  Damage taken %d\nBlessings %d  ·  Times downed %d"],
	"ult": ["Ультимейт", "Ультимейт", "Ultimate"],
	"shop_btn": ["Дүкен", "Магазин", "Shop"],
	"shop_title": ["ДҮКЕН", "МАГАЗИН", "SHOP"],
	"gold": ["Алтын: %d ◆", "Золото: %d ◆", "Gold: %d ◆"],
	"buy_pot": ["Дәрі сатып алу — %d ◆   (қазір: %d)", "Купить зелье — %d ◆   (сейчас: %d)", "Buy potion — %d ◆   (have: %d)"],
	"buy_chest": ["%s — %d ◆", "%s — %d ◆", "%s — %d ◆"],
	"no_gold": ["Алтын жеткіліксіз!", "Недостаточно золота!", "Not enough gold!"],
	"bought": ["Сатып алынды!", "Куплено!", "Purchased!"],
	"map_title": ["ДАЛА КАРТАСЫ — қақпаны таңда", "КАРТА СТЕПИ — выберите врата", "STEPPE MAP — choose a gate"],
	"region_btn": ["%s · %s\n%s\n%s · %d+ дең.", "%s · %s\n%s\n%s · %d+ ур.", "%s · %s\n%s\n%s · lvl %d+"],
	"skills_tail": ["[Space] Серпу%s    [H] Дәрі ×%d", "[Space] Рывок%s    [H] Зелье ×%d", "[Space] Dash%s    [H] Potion ×%d"],
	"chest_got": ["Сыйлық: %s!", "Награда: %s!", "Reward: %s!"],
	"close": ["Жабу [C]", "Закрыть [C]", "Close [C]"],
	"menu_title": ["МӘЗІР", "МЕНЮ", "MENU"],
	"resume": ["Жалғастыру", "Продолжить", "Resume"],
	"exit_menu": ["Басты мәзірге шығу", "Выйти в главное меню", "Exit to main menu"],
	"controls": ["WASD — жүру · Тышқан — бағыт · ЛКМ — семсер · Q/ПКМ — найза · E — құйын · Space — серпу · H — дәрі · Tab — нысанаға бекіну · E — рухты байлау/бата · R — ультимейт · V — камера · C — статтар · Esc — мәзір",
		"WASD — ходьба · Мышь — прицел · ЛКМ — меч · Q/ПКМ — копьё · E — вихрь · Space — рывок · H — зелье · Tab — захват цели · E — дух/благословение · R — ультимейт · V — камера · C — статы · Esc — меню",
		"WASD — move · Mouse — aim · LMB — sword · Q/RMB — spear · E — whirl · Space — dash · H — potion · Tab — lock-on · E — bind/blessing · R — ultimate · V — camera · C — stats · Esc — menu"],
	"profile": ["Деңгей %d · Жойылған жау %d · Дәрі %d", "Уровень %d · Убито врагов %d · Зелий %d", "Level %d · Enemies slain %d · Potions %d"],
}
