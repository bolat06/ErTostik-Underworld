# Глава 1 · Жер асты қақпасы

При первом запуске одиночной игры открывается обучающая пещера. Нажатие F у её ворот сохраняет переход и сразу открывает главу 2 «Қараңғы үңгір». После прохождения второй главы игра показывает существующее лобби с выбором подземелья. Первую главу можно повторить из одиночного лобби.

Светящиеся метки ведут от сурка Куә к площадкам обучения. **WASD** или стрелки управляют движением, **Shift** включает бег, **ЛКМ** запускает удар по направлению курсора, **Пробел** запускает перекат, **F** продолжает диалог и открывает сундук или выход. После поражения **F** восстанавливает Ер Төстіка перед боем. **Esc** возвращает в главное меню.

Переходы и подсказки находятся в `scripts/tutorial_cave.gd`, реплики на казахском, русском и английском — в `narrative/dialogue/ch1_cave.dialogue`. Проходимость соответствует 2-метровой сетке исходного `layout.json` пещеры. В главе используются модели `er_tostik_combat.glb`, `marmot_animated.glb` и `konayak_animated.glb` из каталога `art/characters/`, а также два существующих противника Qara Qaqpa. Удары и перекат Ер Төстіка используют длительности и события из `art/vfx/manifest.json`.

## Глава 2 · Қараңғы үңгір

Змеиный коридор ведёт к боевому залу. Войдите в зал, чтобы начать бой с Көнаяқом. Используются тот же набор приёмов из арены, окна попадания и предупреждения. **Q** — тяжёлый удар. Пока Көнаяқ жив, дальние ворота закрыты. После поражения **F** или **R** возвращает к входу в главу. После победы подойдите к светящейся метке за воротами и нажмите **F**.

При выходе из игры до завершения главы старт одиночной игры возобновляется со входа во вторую пещеру. Сохранение хранит пройденную главу, состояние отдельного боя восстанавливается при старте.

## Проверка

Из корня проекта в Godot 4.7.2:

```sh
godot --headless --path . --editor --import
godot --path . --script res://tests/tutorial_cave.gd
godot --path . --rendering-method gl_compatibility --script res://tests/tutorial_cave.gd
godot --path . -- --test-solo
```

Тест использует отдельное сохранение. Он проверяет маршрут и бой первой главы, переход через ворота без лобби, возобновление второй главы, закрытые ворота, телеграф и уклонение от удара Көнаяқа, повтор после поражения, победу и завершение главы. Оконный запуск сохраняет кадры в `test_shots/`.

## Глава 3 · Желаяқтың тұтқыны

После второй главы игра сразу открывает третью (`scripts/zhelayak_prison.gd`, сцена `scenes/chapters/zhelayak_prison.tscn`). Комнаты те же, что во второй главе. У входа стоит **флюгер** (`wind_vane.glb`, секретное слово), он указывает на север, к клетке. В зале бой с Көк бұқа (Charge, HornSweep, Stomp). После победы ворота открываются, у клетки **F** освобождает Желаяқа: клетка открывается, Ер Төстік играет `Rescue`, Желаяқ — `Freed` и выходит из клетки. Повторное **F** завершает главу и открывает главу 4.

«Батырлар бірлігі»: освобождённые герои хранятся в `Game.data.freed`. Желаяқ даёт +20% к ходьбе, бегу и перекату (`speed_bonus()` в `scripts/tutorial_cave.gd`), действует во всех главах.

Проверка: `godot --path . --max-fps 120 --script res://tests/zhelayak_prison.gd`

## Общая основа глав с освобождением

`scripts/rescue_chapter.gd` — общий код для глав «победи стража → освободи батыра»: бой в комнатах второй главы, клетка в конце северного коридора, освобождение по **F**, запись в `Game.data.freed`. Глава переопределяет `ally()`, `enemy()`, `text_key()` (префикс строк `<key>_title/_entry/_combat/_cage/_freed` в `Game.STR`) и `decorate()` (декор, свет, `tint()`). Главы 3 и 4 построены на ней; 5 и 6 можно делать так же.

## Глава 4 · Көлтаусар мекені

`scripts/koltausar_lake.gd`, сцена `scenes/chapters/koltausar_lake.tscn`. Подземное озеро: глубокая вода во входном коридоре замедляет Ер Төстіка до 55% (новое препятствие, проскакивается перекатом), чаши с водой и волновые тотемы в зале непроходимы. Страж — Су перісі (WaterBolt, SirenSong, Charm). После освобождения Көлтаусар даёт пассивку: каждые 6 секунд вокруг героя бьёт водяная волна (`ally_wave()` в `scripts/combat_arena.gd`, радиус 3,2 м, 1 урона), действует во всех боях на основе арены. После главы 4 игра открывает главу 5.

Проверка: `godot --path . --max-fps 120 --script res://tests/koltausar_lake.gd`

## Глава 5 · Саққұлақ құпиясы

`scripts/sakkulak_secret.gd`, сцена `scenes/chapters/sakkulak_secret.tscn`. Тёмная тема теней.
- Ловушки: две плиты с шипами во входном коридоре, цикл 2,4 с, шипы подняты последнюю секунду. Попадание — 15 урона, перекат проходит безопасно.
- Скрытый враг: Күлдіргіш невидим до входа в зал, затем появляется у **Инкубатора** (`monster_incubator.glb`, пульсирующий свет) с эффектом `ghost_illusion`.
- **Дешифровка / Алгоритм**: после победы ворота запирает рунный терминал (`rune_decoder.glb`) с тремя камнями (синий, золотой, красный). Саққұлақ подсказывает алгоритм «золотой → синий → красный»; F у камня. Ошибка сбрасывает ввод. Правильный порядок открывает ворота.
- После освобождения Саққұлақ даёт пассивку `danger_alert()` (`scripts/combat_arena.gd`): перед каждой атакой врага звучит сигнал и вокруг героя появляется кольцо.
После главы 5 игра открывает главу 6.

Проверка: `godot --path . --max-fps 120 --script res://tests/sakkulak_secret.gd`

## Глава 6 · Толағайдың түрмесі

`scripts/tolagay_prison.gd`, сцена `scenes/chapters/tolagay_prison.tscn`. Древняя темница: печать под клеткой, камни с цепями, разрушенные столбы, тотем Көк бұқа у входа. Страж — Албасты (Curse, Summon, Slam, GroundPound).
- После освобождения Толағай рассказывает историю в три реплики (F — дальше). В них явно звучат секретные слова: **жертва** (шаг в сторону ради сурка), **свидетель** (сурок), **алиби** (слово свидетеля), **наследник** (Ер Төстік).
- Бонус Толағая: **E** — удар Толағая, раз за бой, 4 урона (`tolagay_strike()` в `scripts/combat_arena.gd`). Толағай появляется рядом с врагом, играет `Smash`, эффект `heavy_shock`. Перезапуск боя возвращает заряд. Эту же функцию может вызвать сценарий финального боя.
После главы 6 игра возвращается в лобби.

Проверка: `godot --path . --max-fps 120 --script res://tests/tolagay_prison.gd`

## Chapter 7 · Жер бетіне жол (`scripts/duley_finale.gd`)

Final boss Duley Zhyn in the Chapter 2 rooms (extends `dark_cave.gd`), dressed with steppe props
(`07_steppe_arena`: final_sun_gate, fire_brazier, steppe_menhir).

- **Boss**: 30 HP, attacks FireWave → Summon → FireWave → PhaseShift.
- **Батырлар бірлігі**: every freed batyr (`Game.data.freed`) stands in a hall corner; all passive bonuses stay active.
- **Phase 2** at 15 HP: `dulei_rage`, red light, attack recovery clamped to 0.3 s, and Tolagay strikes once on his own
  (the player's E stays charged).
- **«Рикошет»** (secret word): an attack rolled through with Dodge_Roll bounces back to the boss for 1 damage.
- **Victory**: hero `Victory`, allies `Thank`, dawn light, F at the Sun Gate → chapter 7 saved → lobby.
- Test: `tests/duley_finale.gd`. Chapter 6 exit now opens chapter 7.

## Auction · Байдың базары (`scripts/auction_room.gd`) — between chapters 4 and 5

Secret word «Аукцион». Rakhat's `auction_market.glb` (turned 180°) replaces the combat room; no enemies.

- F next to Bai or Aldar Kose opens the UI team's screen `ui/auction.tscn` (6 relics from
  `narrative/auction.json`, haggling −30% once, «Арик-марик-шарик» for 50 gold). It is laid out for 1920×1080 and
  scaled into the 1280×720 window (`fit_shop`).
- **Gold**: `Game.data.gold`. Every chapter boss pays 40 once (`tutorial_cave.reward_gold`, called from the
  chapter-1 guard and `dark_cave.remove_foe`). The auction screen is the only place that spends it; its
  `gold_changed(balance)` is copied into the save (no double charge).
- **Relics** go to `Game.data.items` (`item_bought` / `item_won`). Effects:

| id | name | effect in game |
|---|---|---|
| weathervane | Желбағар | Рикошет deals +1 damage (chapter 7) |
| amulet | Киелі тұмар | 20% less damage taken (= +25% health), `combat_arena.take_arena_damage` |
| horn | Қуат мүйізі | 20% chance a hit deals double, `tutorial_cave.hero_damage` |
| boots | Жел етік | +15% speed, `tutorial_cave.speed_bonus` |
| asyk | Сиқырлы асық | boss reward +5 gold 20% of the time |
| key | Алтын кілт | opens the bazaar's locked chest once: +60 gold |

- Visiting saves `"auction"`; a chapter-4 save opens the auction until it is seen, then chapter 5.
- Test: `tests/auction_room.gd`. Credits: `docs/ui/*ASSET_CREDITS.md` (AI-assisted 2D art, declare per jam rules).

## Chapter HUD + dialogue box (`scripts/chapter_hud.gd`)

Built by `tutorial_cave.build_chapter_hud`, so every chapter has it.
- Top right: ally icons (`art/ui/icon_ability_*.png`): locked (not freed), ready, cooldown (Koltausar's wave
  timer in a fight, Tolagay after E); gold with the marmot coin (`icon_gold.png`).
- Bottom: parchment dialogue box with the original portraits (`art/ui/portraits/`) for the marmot (chapter 1)
  and Tolagay's story (chapter 6). The hint card hides while it is open.
