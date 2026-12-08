# Er Tostik · Underworld (Ер Төстік · Жер асты әлемі)

**English** · [Русский](README.md)

## ⬇️ [Download the game (Windows, ErTostik_Windows.zip)](https://github.com/bolat06/ErTostik-Underworld/releases/download/v1.0-jam/ErTostik_Windows.zip)

The compiled build is in **[Releases → v1.0-jam](https://github.com/bolat06/ErTostik-Underworld/releases/tag/v1.0-jam)**. At 137 MB it is over GitHub's 100 MB file limit, so it is not stored in the repository itself. Unzip it and run `ErTostik.exe`.

**Team Baursak Overflow:** bolat06 (programming), Rakhat — [L1bnoss](https://github.com/L1bnoss) (art, chapters), [bauyrsaq01](https://github.com/bauyrsaq01) (UI design).

Our entry for **Dungeon Game Jam SU 2026** (theme: "The magic of AI in a fantasy world"). A story-driven adventure based on the Kazakh folk tale *Er Tostik*: the hero descends into the underworld, frees four batyrs (heroes) and defeats Duley Zhyn. Languages: Kazakh, Russian and English (choose on the title screen or in Settings → General; the choice applies to the whole game).

## Screenshots

| | |
| --- | --- |
| ![Main menu](docs/screenshots/1_menu.png) | ![Underworld map](docs/screenshots/2_map.png) |
| Main menu | Underworld map: 7 chapters |
| ![Dark cave](docs/screenshots/3_dark_cave.png) | ![Copper mine](docs/screenshots/4_copper_mine.png) |
| Chapter 2 · Dark Cave | Chapter 3 · Copper Mine |
| ![Underground lake](docs/screenshots/5_lake.png) | ![Allies](docs/screenshots/6_allies.png) |
| Chapter 4 · Koltausar's Lake | Chapter 7 · The freed batyrs |

## Running the game

* **Prebuilt:** download `ErTostik_Windows.zip` from **Releases** (or the itch.io page), unzip it and run `ErTostik.exe`. Windows 10/11 x64, no installation needed.
* **From source:** open `project.godot` in Godot 4.7.2 and press **F5**.

## Controls

| Action | Keys |
| --- | --- |
| Move / run | WASD / Shift |
| Sword strike | Arrow keys ↑←↓→ (or left mouse button; the cursor sets the direction) |
| Heavy strike | Q |
| Magic | R (or right mouse button) |
| Bow | X |
| Dodge roll | Space |
| Interact, talk | E |
| Allies | 1–4 select, T summon |
| Bandage | V |
| Floor map | Tab |
| Pause | Esc (resume, main menu, restart chapter, quit) |

## AI magic: "Zhyn Akyly" (the mind of Duley Zhyn)

The final boss learns from the way you play. Throughout all chapters the game records what you fight with (sword, heavy strike, magic, bow), which way you roll, and whether you stay close or keep your distance (`scripts/boss_mind.gd`). In the final fight Duley Zhyn revises its tactics every 3 seconds: it raises a −40% shield against your favourite weapon, throws fire where you usually roll, rushes players who keep their distance, and pushes back with fire those who stay close. A purple AI panel on the left shows what it has "learned". Change your style and the zhyn adapts.

## Secret words

All ten jam words are built into the story and mechanics; the full list is in `narrative/SECRET_WORDS.md` (Russian).

* **Auction** — Bay's Bazaar between chapters 4 and 5: bid on items with the gold you earned.
* **Decryption** — a rune cipher locks a hidden cache in each of chapters 3–7; in chapter 5 you decode the bell-ringer's marks.
* **Algorithm** — chapter 5: the order in which three stones ring opens the way down.
* **Incubator** — chapter 5: a mistake wakes a shadow incubator; a heavy strike (Q) destroys it.
* **Weathervane** — chapter 3: a weathervane shows the draught that leads to a secret storeroom.
* **Ricochet** — finale: rolling through an attack bounces damage back to the boss; two ricochets break its shield.
* **Victim, Witness, Alibi, Heir** — chapter 6: Tolagay's story of why the mountain fell, the marmot witness and its alibi.

## Chapters and fights

| Chapter | Before the boss | End of the level |
| --- | --- | --- |
| 1. Gates of the Underworld | Er Tostik and Sarshunak fall in together. Running, a target, rolling and two enemies teach the basics | Training Konayak, 58 HP. Bait a tail miss, open the chest and reach the exit |
| 2. Dark Cave | Pick a wing, beat the patrol and charge a seal. Both seals open the treasury. A side path runs through a trap | Konayak, 148 HP. Lure it onto the spikes to strip its armour |
| 3. Copper Mine | Guards hold the loading platform. Send the mine cart along the rails. A storeroom hides behind the western tunnel; follow the weathervane through the draught | Kok Buka, 184 HP. Bait its charge into the mine cart and strike after the crash |
| 4. Underground Lake | Two sluice gates and two patrols on the shores. Drain the passage to come back over the central bridge | Su Perisi, 218 HP. The water returns at half health. Rescuing Koltausar opens the bazaar |
| 5. Echo Galleries | The ringing order opens the lock. Clear at least one gallery. A mistake wakes the incubator; a heavy strike on it stops new spawns | Kuldirgish, 256 HP. Reach the echo stone and dispel the doubles |
| 6. Dungeon | Free the two cell blocks in any order. The eastern gallery leads to a hidden cache | Albasty, 296 HP. Find the two anchors and break them with Q strikes |
| 7. The Pass | Three signal fires bring out escort squads with the wounded. After two waves the way down to the last fight opens | Duley Zhyn, 350 HP. A shield appears at half health. Break it with three fires or two roll ricochets. Victory opens the way to the surface |

Attacks are telegraphed by animation and a marker on the ground. Bosses choose a move based on distance, their previous action and shield state. If a straight line crosses a pit, the boss pathfinds around its arena. Arena shapes and walkability come from one shared layout. The full floor map marks the hero, mechanisms and the boss hall. A side chest's reward is counted in the save only once.

## Testing

The project includes 25+ automated Godot test scenes in `tests/`, including a bot that plays through the whole campaign. Playthrough results and the commands to repeat them are in `docs/ertostik/living-dungeon-checks.md`. `docs/ertostik/chapter-one.md` describes the early prototype.

## Team and licenses

Team **Baursak Overflow**: bolat06, Rakhat (L1bnoss), bauyrsaq01.

* Code: MIT (see `LICENSE`).
* 3D models and music: CC0 / CC BY (see `CREDITS.md`).
* Fonts PT Sans / PT Serif: OFL.
