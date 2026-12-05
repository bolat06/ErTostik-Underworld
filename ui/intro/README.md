# Ашылу реті / Launch sequence

Логотип, «Өткізу» батырмасы және видео **ErTostik_main_2026-12-04** жобасынан алынды.

1. **Baursak Overflow** логотипі (`ui/startup/art/baursak_overflow_splash.png`) — кез келген перне өткізеді.
2. **Qara Qaqpa** титулы (`ui/menu/assets/title_language.png`): «Бастау», «Тіл» және Қазақша / Русский / English. Таңдалған тіл сақталады.
3. `er_tostik_intro.ogv` — 30 с кіріспе видео (Ogg Theora, 1280×720). «Өткізу» батырмасы 2 секундтан кейін шығады; Esc / Enter / Space да өткізеді. Бір іске қосуда бір рет ойнайды.
4. Басты мәзір «ЕР ТӨСТІК».

Код: `ui/menu/main_menu.gd` (play_splash, show_title, play_intro). Тексеру: `ui/tests/intro_preview.gd`.
Видеоны ауыстыру: `ffmpeg -i intro.mp4 -an -c:v libtheora -q:v 6 er_tostik_intro.ogv`.
