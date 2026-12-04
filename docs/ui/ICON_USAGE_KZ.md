# Godot 4 — иконкаларды қолдану

## 1. Стандарт
- Түпнұсқа ассет: 128×128 PNG, RGBA, мөлдір фон.
- HUD: 64×64 px; шағын санақта 32–48 px; аукцион карточкасында 96–128 px.
- Viewport жобада 1920×1080 деп жоспарланған. Нақты масштаб пен input map-ты негізгі жобадан тексер.
- Ортақ жақтау: #2B1D14, жиек #4A3527 немесе #E0B04A; мәтін #F2E6CF. Қабілеттердің жеке пішіндері сақталады. Тек алтын монетаның өзінің дөңгелек жақтауы бар. Өзге жүйелік белгілер — дөңгелек жақтаусыз алтын контурлар.
- Қаріп: жобадағы PT Sans, заголовок Philosopher-Bold. Қаріп файлдары бұл архивке кірмейді.

## 2. Файлдар және мағынасы

| Файл (res://art/ui/) | Атауы | Орналасуы / қолданылуы |
|---|---|---|
| icon_health.png | Денсаулық | HP жолының сол жағында, негізгі HUD |
| icon_attack.png | Шабуыл | Шабуылдың белгісі, басқару подсказкасы |
| icon_ricochet.png | Рикошет | Қабырғадан кері серпілетін тас |
| icon_dash.png | Серпіліс | Жылдам жалтару |
| icon_ability_zhelayak.png | Жел екпіні | Желаяқ босатылғаннан кейінгі қабілет |
| icon_ability_koltausar.png | Су толқыны | Көлтаусардың қабілеті |
| icon_ability_saqqulaq.png | Сезімтал құлақ | Саққұлақтың анықтау қабілеті |
| icon_ability_tolagai.png | Алыптың күші | Толағайдың күш қабілеті |
| icon_gold.png | Алтын | Түпнұсқа Суыр монетасы; алтын балансы, бағалар |
| icon_health_pickup.png | Емделу | Емдік зат/HP толықтыру (HP индикаторынан бөлек) |
| icon_key.png | Кілт | Кілт санақтары, құпия сандық |
| icon_auction.png | Аукцион | Аукционға кіру, әрекет белгісі |
| icon_portal.png | Портал | Келесі аймақ, портал |
| icon_chest.png | Сандық | Сандық, сыйлық |
| icon_settings.png | Баптаулар | Баптаулар мәзірі |
| icon_sound.png | Дыбыс | SFX параметрі |
| icon_music.png | Музыка | Музыка параметрі |
| icon_pause.png | Пауза | Пауза батырмасы |
| icon_dialogue.png | Диалог | Сөйлесу әрекеті |
| icon_quest.png | Тапсырма | Мақсат, тапсырма журналы |
| icon_lock.png | Құлып | Құлыпталған мүмкіндік |
| icon_shield.png | Қорғаныс | Сауыт, қорғаныс |

Алдыңғы архивтегі `_coin.png` атауларымен үйлесімді көшірмелер `optional_legacy_aliases/art/ui/` ішінде бар. Олар да дөңгелек жақтаусыз. Қолданыстағы файлды алмастырмас бұрын сілтемелерін тексер. `icon_gold.png` — жалғыз монета және ойын валютасының белгісі.

## 3. Godot редакторында PNG қосу
1. `art/ui/` папкасына қажетті PNG көшір.
2. FileSystem панелінде импортталғанын тексер. Import параметрлерінде қарапайым UI үшін Compress Mode = Lossless, mipmaps off ұсынылады; өзгеріс керек болса Reimport бас. Жобаның жалпы texture параметрлерін өзгертпе.
3. HUD сахнасында тиісті HBoxContainer/VBoxContainer қос немесе барын қолдан.
4. `TextureRect` нодын қосып, Texture өрісіне PNG сүйреп апар.
5. Custom Minimum Size: 64×64; Expand Mode: Ignore Size; Stretch Mode: Keep Aspect Centered; Mouse Filter: Ignore. Егер Container ішінде болса, size flags арқылы орын бер. `CanvasItem.texture_filter` Linear — тегіс 2D үшін.
6. Жанына Label (HP, алтын, нақты мән) қой. Иконка басылатын болса `Button.icon` немесе `TextureButton` қолдан; TextureRect өздігінен батырма емес.

## 4. Кодпен пайдалану (GDScript)

Мысал: бар `TextureRect` пен `Label` қолдану. NodePath-тарды нақты HUD құрылымына бейімде.

```gdscript
@onready var gold_icon: TextureRect = $GoldRow/GoldIcon
@onready var gold_label: Label = $GoldRow/GoldValue

func _ready() -> void:
    gold_icon.texture = preload("res://art/ui/icon_gold.png")
    gold_icon.custom_minimum_size = Vector2(48, 48)
    gold_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    gold_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    gold_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_gold(value: int) -> void:
    gold_label.text = str(value)
```

`set_gold()` тек экрандағы санды жаңартады. Алтынды қосу/алу логикасын HUD ішінде қайталама. Аукцион және мини-ойын негізгі ойынның расталған балансына сүйенеді.

## 5. Одақтас қабілеттерінің визуалдық күйлері
- Ашылмаған: иконка күңгірт, «Жабық» мәтіні немесе `icon_lock.png` шағын қабаты.
- Дайын: толық түс, алтын немесе қабілет түсімен жиек.
- Қалпына келуде: күңгірт қабат және нақты қалған секунд. Мысалы, 4.2.
- Hover: жұмсақ ашық жиек, tooltip-те қабілеттің аты мен түсіндірмесі.
- Батырма пернесін жапсырма Label арқылы көрсет. Q/E/R/F тек алдыңғы дизайнның мысалы; нақты Input Map-ты тексер.

Берілген `ui/ability_icon_slot.gd` визуалдық компонент ретінде қолданылуы мүмкін:

```gdscript
const AbilitySlot = preload("res://ui/ability_icon_slot.gd")

func add_wind_slot(parent: Control) -> PanelContainer:
    var slot := AbilitySlot.new()
    parent.add_child(slot)
    slot.set_icon_texture(preload("res://art/ui/icon_ability_zhelayak.png"))
    slot.set_locked(true)
    slot.set_key_text("") # Нақты пернені Input Map-тан анықтаған соң ғана көрсет.
    return slot
```

Одақтас босатылғанда gameplay сигналынан `slot.set_locked(false)` шақыр. Қабілет cooldown-ы жаңарғанда `slot.set_cooldown(remaining_seconds)` шақыр. Компонент өзі соққы жасамайды, алтын бермейді және cooldown-ды есептемейді. Демо ғана 5 секундты визуалдық тест үшін есептейді.

## 6. Тестілеу
- 22 PNG ашылады және фон шынымен мөлдір.
- 64×64 px өлшемде белгілер ажыратылады.
- Денсаулық жүрегі мен емделу белгісі шатаспайды; Суыр монетасы алтын балансында тұр.
- Одақтас құлыпталған кезде күңгірт; ашылғанда түсі қалпына келеді.
- Cooldown көрінісі нақты ойын таймерінен жаңарады.
- Мәзір және HUD пернетақта/тышқанмен басқаруға кедергі жасамайды.
- Қазақша әріптер дұрыс шығады; Windows және macOS-та тексер.
- Git diff тек келісілген art/ui және бөлек UI файлдарын қамтиды.

Демоның GDScript коды Godot-та іске қосылып тексерілмеген. Қате шықса Debugger мәтінін көшіріп, Claude Code арқылы тек тиісті UI файлын түзет.
