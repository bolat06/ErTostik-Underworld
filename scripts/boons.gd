extends RefCounted
## Tengri's blessings: run-only upgrades picked from 3 random cards. Each stacks up to level III.
## n = name [kk, ru, en], d = description per level [kk, ru, en], g = glyph, c = colour.

const MAX_LV := 3
const ROMAN := ["I", "II", "III"]

const LIST := [
	{"id": "power", "g": "⚔", "c": Color(1, .45, .35),
		"n": ["Алып күші", "Сила исполина", "Giant's Might"],
		"d": ["Барлық зиян +20% (әр деңгейге)", "Весь урон +20% (за уровень)", "All damage +20% (per level)"]},
	{"id": "crit", "g": "✦", "c": Color(1, .85, .3),
		"n": ["Қыран көзі", "Глаз беркута", "Eagle Eye"],
		"d": ["Крит мүмкіндігі +12% (әр деңгейге)", "Шанс крита +12% (за уровень)", "Crit chance +12% (per level)"]},
	{"id": "vamp", "g": "♥", "c": Color(1, .3, .45),
		"n": ["Қан шөлі", "Жажда крови", "Bloodthirst"],
		"d": ["Келтірген зиянның 4%-ы өмірге айналады (әр деңгейге)", "4% урона восстанавливает здоровье (за уровень)", "Heal for 4% of damage dealt (per level)"]},
	{"id": "swift", "g": "»", "c": Color(.5, .9, 1),
		"n": ["Жел аяқ", "Ветроногий", "Windfoot"],
		"d": ["Жылдамдық +12%, серпу 20% жиірек (әр деңгейге)", "Скорость +12%, рывок на 20% чаще (за уровень)", "Speed +12%, dash recharges 20% faster (per level)"]},
	{"id": "iron", "g": "⛨", "c": Color(.7, .75, .85),
		"n": ["Темір тері", "Железная кожа", "Iron Skin"],
		"d": ["Алынатын зиян −15% (әр деңгейге)", "Получаемый урон −15% (за уровень)", "Damage taken −15% (per level)"]},
	{"id": "haste", "g": "↻", "c": Color(.6, .7, 1),
		"n": ["Шапшаң ой", "Быстрый ум", "Quick Mind"],
		"d": ["Скилдердің қайта жүктелуі −15% (әр деңгейге)", "Перезарядка умений −15% (за уровень)", "Skill cooldowns −15% (per level)"]},
	{"id": "mana", "g": "✧", "c": Color(.35, .6, 1),
		"n": ["Мана бұлағы", "Источник маны", "Mana Spring"],
		"d": ["Мана қалпына келуі +60% (әр деңгейге)", "Восстановление маны +60% (за уровень)", "Mana regeneration +60% (per level)"]},
	{"id": "burn", "g": "♨", "c": Color(1, .55, .15),
		"n": ["Отты жүз", "Пылающий клинок", "Burning Edge"],
		"d": ["Соққылар жауды 3 секунд өртейді (әр деңгейде күшейеді)", "Удары поджигают врага на 3 с (сильнее с уровнем)", "Hits set enemies on fire for 3s (stronger per level)"]},
	{"id": "storm", "g": "ϟ", "c": Color(.65, .8, 1),
		"n": ["Көк найзағай", "Небесная молния", "Sky Lightning"],
		"d": ["Әр 4-соққы найзағай болып көрші жауларға секіреді (+1 нысана әр деңгейге)", "Каждый 4-й удар бьёт молнией по соседям (+1 цель за уровень)", "Every 4th hit chains lightning to nearby foes (+1 target per level)"]},
	{"id": "blast", "g": "✺", "c": Color(1, .65, .25),
		"n": ["Жарылыс", "Взрыв", "Detonation"],
		"d": ["Крит соққылар жарылып, айналадағы жауларға зиян келтіреді (әр деңгейде күшейеді)", "Криты взрываются и ранят врагов вокруг (сильнее с уровнем)", "Crits explode and damage nearby enemies (stronger per level)"]},
	{"id": "guard", "g": "◈", "c": Color(.45, .85, 1),
		"n": ["Тәңір қалқаны", "Щит Тенгри", "Tengri's Shield"],
		"d": ["Әр 14/11/8 секунд сайын бір соққыны толық тойтарады", "Раз в 14/11/8 с полностью блокирует один удар", "Fully blocks one hit every 14/11/8 seconds"]},
	{"id": "reach", "g": "↔", "c": Color(.8, .6, 1),
		"n": ["Кең құлаш", "Широкий размах", "Wide Reach"],
		"d": ["Шабуылдар мен скилдердің ауқымы +15% (әр деңгейге)", "Радиус атак и умений +15% (за уровень)", "Attack and skill range +15% (per level)"]},
	{"id": "spirit", "g": "☽", "c": Color(.7, .4, 1),
		"n": ["Рух әміршісі", "Повелитель духов", "Spirit Lord"],
		"d": ["Байланған рухтарыңның зияны +40% (әр деңгейге)", "Урон подчинённых духов +40% (за уровень)", "Your bound spirits deal +40% damage (per level)"]},
	{"id": "second", "g": "✚", "c": Color(.5, 1, .6),
		"n": ["Екінші тыныс", "Второе дыхание", "Second Wind"],
		"d": ["Әр қабатта бір рет өлімнен қайтарады: 40/70/100% өмірмен", "Раз за этаж спасает от смерти: 40/70/100% здоровья", "Once per floor, survive death with 40/70/100% health"]},
]

## ultimate names per hero [kk, ru, en]
const ULT := {
	"kael": ["Мың жүз", "Тысяча клинков", "Thousand Blades"],
	"lyra": ["Жебе дауылы", "Буря стрел", "Arrowstorm"],
	"bront": ["Тау қаһары", "Гнев горы", "Mountain's Wrath"],
	"selene": ["Нұр шапағаты", "Сияние света", "Radiance"],
	"ignis": ["Күн жалыны", "Пламя солнца", "Solar Flare"],
	"vex": ["Мың көлеңке", "Тысяча теней", "Thousand Shadows"],
	"zarek": ["Көк тәңірі найзасы", "Копьё небес", "Heaven's Lance"],
	"vael": ["Рухтар шеруі", "Шествие духов", "Spirit Parade"],
	"torvald": ["Қанды дауыл", "Кровавый шторм", "Bloodstorm"],
	"noctara": ["Мәңгі түн", "Вечная ночь", "Eternal Night"],
	"vargan": ["Көкбөрі ұлуы", "Вой небесного волка", "Skywolf Howl"],
	"astra": ["Жұлдыздар күйреуі", "Крушение звёзд", "Starfall Cataclysm"],
}

## boss subtitles [kk, ru, en]
const BOSS_TITLE := {
	"zhalmora": ["Тұманды қорымның кемпірі", "Ведьма Туманного кладбища", "Hag of the Misty Graveyard"],
	"tepekron": ["Тас шатқалдың жалғыз көзі", "Одноглазый страж ущелья", "One-Eyed Warden of the Canyon"],
	"zhezaria": ["Улы батпақтың ханшайымы", "Королева Ядовитого болота", "Queen of the Poison Swamp"],
	"morvessa": ["Қараорманның бақсысы", "Шаманка Тёмного леса", "Witch of the Dark Forest"],
	"azhdrak": ["Отты таудың айдаһары", "Дракон Огненной горы", "Dragon of the Fire Mountain"],
	"kharvos": ["Мұзды шыңның Қара Ханы", "Чёрный Хан Ледяного пика", "Black Khan of the Frozen Peak"],
	"erlikor": ["Жер асты әлемінің әміршісі", "Владыка Подземного мира", "Lord of the Underworld"],
}
