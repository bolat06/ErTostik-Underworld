extends RefCounted
## Russian / English for the Qara Qaqpa menu pages, whose code was written in Kazakh.
## Labels and buttons are translated when they enter the tree (campaign_ui.gd).

const WORDS := {
	"%d / %d ашылды": ["%d / %d открыто", "%d / %d unlocked"],
	"Алдымен алдыңғы тарауды аяқтаңыз.": ["Сначала пройдите предыдущую главу.", "Finish the previous chapter first."],
	"Алтын": ["Золото", "Gold"],
	"Алғашқы сапар": ["Первый поход", "First journey"],
	"Артқа": ["Назад", "Back"],
	"Ағымдағы": ["Текущая", "Current"],
	"Базардан өтті": ["Базар пройден", "Bazaar visited"],
	"Базардан өту": ["Пройти базар", "Get through the bazaar"],
	"Байдың аукционына қатысу": ["Участвовать в аукционе Бая", "Join the Bai's auction"],
	"Баптаулар сақталды.": ["Настройки сохранены.", "Settings saved."],
	"Баптауларды сақтау мүмкін болмады.": ["Не удалось сохранить настройки.", "Could not save the settings."],
	"Барлық батырларды босату": ["Освободить всех батыров", "Free every batyr"],
	"Бастау": ["Начать", "Start"],
	"Басқару": ["Управление", "Controls"],
	"Бес құпия сандықты табу (%d / 5)": ["Найти пять тайных сундуков (%d / 5)", "Find the five secret chests (%d / 5)"],
	"Босатылды": ["Освобождён", "Freed"],
	"Бұл тарауды қайта ойнайсыз. Жиналған прогресс сақталады.": ["Вы переиграете эту главу. Собранный прогресс сохранится.", "You will replay this chapter. Your progress is kept."],
	"Дүлей жынды жеңу": ["Победить Дүлей жына", "Defeat Duley Zhyn"],
	"Жабық": ["Закрыто", "Locked"],
	"Жалпы дыбыс": ["Общая громкость", "Master volume"],
	"Жалпы": ["Общие", "General"],
	"Жаңа сапар": ["Новый поход", "New journey"],
	"Желаяқ": ["Желаяқ", "Zhelayak"],
	"Жер асты қақпасынан өту": ["Пройти подземные врата", "Pass the underground gate"],
	"Жер бетіне жол ашу": ["Открыть путь на поверхность", "Open the way to the surface"],
	"Жетістіктер": ["Достижения", "Achievements"],
	"Заттар": ["Предметы", "Items"],
	"Картаға оралу": ["Вернуться к карте", "Back to the map"],
	"Квест": ["Квесты", "Quests"],
	"Кілт": ["Ключ", "Key"],
	"Көлтаусар": ["Көлтаусар", "Koltausar"],
	"Музыка": ["Музыка", "Music"],
	"Одақтастар мен заттар": ["Союзники и предметы", "Allies and items"],
	"Ойнау": ["Играть", "Play"],
	"Ойын тілі": ["Язык игры", "Game language"],
	"Ойын": ["Игра", "Game"],
	"Ойындағы пернелер": ["Клавиши в игре", "In-game keys"],
	"Ойынды бірінші тараудан бастайсыз. Қазіргі сақтаудың резервтік көшірмесі жасалады.": ["Игра начнётся с первой главы. Текущее сохранение будет скопировано.", "The game starts from chapter one. A backup of the current save is made."],
	"Сандық ашылды": ["Сундук открыт", "Chest opened"],
	"Сапар аяқталды. Тарауларды «Прогресс» картасынан қайта ойнай аласыз.": ["Поход завершён. Главы можно переиграть на карте «Прогресс».", "The journey is complete. Replay chapters from the Progress map."],
	"Сапарда заттар әлі алынған жоқ.": ["В походе ещё не найдено предметов.", "No items found on the journey yet."],
	"Сапарда орындалған нақты мақсаттар": ["Цели, выполненные в походе", "Goals completed on the journey"],
	"Сапарда құтқарылған батырлар": ["Батыры, спасённые в походе", "Batyrs rescued on the journey"],
	"Сақтаудың көшірмесі жасалмады. Жаңа сапар басталған жоқ.": ["Не удалось скопировать сохранение. Новый поход не начат.", "Could not back up the save. No new journey was started."],
	"Саққұлақ": ["Саққұлақ", "Sakkulak"],
	"Сюжет, диалогтар және ойын ішіндегі жазулар таңдалған тілде көрсетіледі. Суреттерге салынған мәзір жазулары қазақша.": ["Сюжет, диалоги, меню и надписи в игре показываются на выбранном языке.", "Story, dialogue, menus and in-game text use the chosen language."],
	"Сізде %d алтын бар. Алтынды сапарда тауып, Байдың базарында жұмсай аласыз.": ["У вас %d золота. Золото находится в походе и тратится на базаре Бая.", "You have %d gold. Find gold on the journey and spend it at the Bai's bazaar."],
	"Терезе редактор ішінде": ["Окно внутри редактора", "Window inside the editor"],
	"Толағай": ["Толағай", "Tolagay"],
	"Толағайды құтқару": ["Спасти Толағая", "Rescue Tolagay"],
	"Тумар": ["Тумар", "Tumar"],
	"Тінтуір: курсор соққы бағытын көрсетеді · сол батырма — қылыш · оң батырма — сиқыр. Esc — кідіріс.": ["Мышь: курсор задаёт направление удара · левая кнопка — меч · правая — магия. Esc — пауза.", "Mouse: the cursor aims · left button — sword · right button — magic. Esc — pause."],
	"Түрмеден алып батырды шығару": ["Вывести великана-батыра из темницы", "Lead the giant batyr out of the prison"],
	"Түсінікті": ["Понятно", "Got it"],
	"Төрт одақтас": ["Четыре союзника", "Four allies"],
	"Қалқан": ["Щит", "Shield"],
	"Құпия сандықтар": ["Тайные сундуки", "Secret chests"],
	"Әлі табылмады": ["Ещё не найдено", "Not found yet"],
	"✓ Өтілді": ["✓ Пройдено", "✓ Completed"],
	"Прогресс": ["Прогресс", "Progress"],
	"Баптаулар": ["Настройки", "Settings"],
	"Жалғастыру": ["Продолжить", "Continue"],
	"Сақтау": ["Сохранить", "Save"],
	"Иә": ["Да", "Yes"],
	"%d / 7 тарау": ["Глава %d / 7", "Chapter %d / 7"],
	"%d / 7 өтілді": ["%d / 7 пройдено", "%d / 7 completed"],
	"%d алтын": ["%d золота", "%d gold"],
	"%d-деңгей": ["Уровень %d", "Level %d"],
	"1 / 7 тарау": ["Глава 1 / 7", "Chapter 1 / 7"],
	"Кампания аяқталды · 7 / 7 тарау": ["Кампания пройдена · 7 / 7 глав", "Campaign complete · 7 / 7 chapters"],
	"Кейіпкерлер": ["Персонажи", "Characters"],
	"Одақтастар · %d/4": ["Союзники · %d/4", "Allies · %d/4"],
	"Толағайды құтқарып,
дәуді жеңіп,
ауылға оралу.": ["Спасти Толағая,
победить великана
и вернуться в аул.", "Rescue Tolagay,
defeat the giant
and return home."],
	"Өтілді: %d / 7 · Ашық тарауды таңдаңыз": ["Пройдено: %d / 7 · Выберите открытую главу", "Completed: %d / 7 · Pick an open chapter"],
	"← Артқа": ["← Назад", "← Back"],
	"Коллекция": ["Коллекция", "Collection"],
	"Жоқ": ["Нет", "No"],
}


static func t(text: String) -> String:
	var index := clampi(int(Game.data.lang), 0, 2)
	if index == 0 or not WORDS.has(text):
		return text
	return WORDS[text][index - 1]


static func translate_node(node: Node) -> void:
	if int(Game.data.lang) == 0:
		return
	if node is Label or node is Button:
		var text: String = node.text
		if WORDS.has(text):
			node.text = t(text)
		elif text.begins_with("◆  ") and WORDS.has(text.substr(3)):
			node.text = "◆  " + t(text.substr(3))
