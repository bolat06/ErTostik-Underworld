extends RefCounted
const M = preload("res://scripts/models.gd")
const QF = M.QF
const QSLIME = M.QSLIME
const QDRAGON = M.QDRAGON
## Enemy & boss data for all 7 gate ranks, plus per-rank dungeon themes.
## ai: "melee" / "ranged". proj = projectile style for ranged enemies.
## model: builder + params understood by models.gd (humanoid / beast / flyer / boss / legacy E-rank builders).

const ET := {
	# ---------------- E: Misty graveyard
	"albra": {"n": "Albra", "hp": 30.0, "spd": 4.4, "dmg": 7.0, "xp": 6.0, "cd": .8, "r": .45, "ai": "melee", "model": {"rig": {"file": "Skeleton_Rogue", "tint": Color(.85, .92, 1.0), "atk": "1H_Melee_Attack_Slice_Diagonal"}, "b": "albra"}},
	"vorgal": {"n": "Vorgal", "hp": 38.0, "spd": 5.8, "dmg": 9.0, "xp": 8.0, "cd": .7, "r": .5, "ai": "melee", "model": {"mon": {"file": "GreenDemon", "h": 1.5, "tint": Color(.45, .3, .6)}, "b": "vorgal"}},
	"lumora": {"n": "Lumora", "hp": 26.0, "spd": 3.0, "dmg": 10.0, "xp": 10.0, "cd": 1.8, "r": .4, "ai": "ranged",
		"proj": {"col": Color(1, .5, .15), "spd": 11.0}, "model": {"mon": {"file": "Ghost", "h": 1.3, "hover": .5, "tint": Color(1, .55, .2), "glow": .6}, "b": "lumora"}},
	# ---------------- D: Stone canyon
	"daurok": {"n": "Daurok", "hp": 95.0, "spd": 2.6, "dmg": 15.0, "xp": 15.0, "cd": 1.3, "r": .85, "ai": "melee",
		"model": {"rig": {"file": "Barbarian", "s": 1.45, "props": ["2H_Axe"], "tint": Color(.8, .65, .5), "atk": "2H_Melee_Attack_Chop"}, "b": "humanoid", "s": 1.5, "c1": Color(.3, .2, .12), "c2": Color(.22, .15, .08), "sk": Color(.5, .36, .25), "eye": Color(1, .8, .1), "weapon": "club", "horns": true}},
	"karkhai": {"n": "Karkhai", "hp": 34.0, "spd": 6.2, "dmg": 9.0, "xp": 9.0, "cd": .8, "r": .55, "ai": "melee",
		"model": {"mon": {"file": "Bat", "h": 1.1, "hover": .9, "tint": Color(.75, .55, .35), "anims": QF}, "b": "flyer", "c1": Color(.3, .2, .12), "c2": Color(.85, .8, .7), "eye": Color(1, .6, .1), "wings": true}},
	"rokkaz": {"n": "Rokkaz", "hp": 50.0, "spd": 4.8, "dmg": 10.0, "xp": 10.0, "cd": .9, "r": .55, "ai": "melee",
		"model": {"mon": {"file": "Crab", "h": 1.0, "tint": Color(.65, .6, .55)}, "b": "beast", "c1": Color(.42, .4, .36), "c2": Color(.6, .5, .3), "eye": Color(1, .85, .2), "low": true, "spikes": true}},
	# ---------------- C: Poison swamp
	"zhezra": {"n": "Zhezra", "hp": 34.0, "spd": 3.0, "dmg": 9.0, "xp": 11.0, "cd": 1.7, "r": .45, "ai": "ranged",
		"proj": {"col": Color(1, .55, .18), "spd": 13.0, "count": 3, "spread": .3, "shape": "bolt"}, "model": {"rig": {"file": "Skeleton_Mage", "props": ["Skeleton_Staff"], "tint": Color(1.0, .75, .5), "atk": "Spellcast_Shoot"}, "b": "zhez"}},
	"nerelis": {"n": "Nerelis", "hp": 32.0, "spd": 4.6, "dmg": 9.0, "xp": 9.0, "cd": .8, "r": .45, "ai": "melee",
		"model": {"mon": {"file": "Ghost", "h": 1.3, "hover": .5, "tint": Color(.4, .7, 1), "glow": .5}, "b": "flyer", "c1": Color(.2, .5, .9), "c2": Color(.5, .85, 1), "eye": Color(.8, 1, 1), "glow": true}},
	"toxagor": {"n": "Toxagor", "hp": 48.0, "spd": 3.6, "dmg": 11.0, "xp": 10.0, "cd": 1.0, "r": .6, "ai": "melee",
		"model": {"mon": {"file": "LP_Slime", "h": 1.2, "tint": Color(.5, 1, .35), "anims": QSLIME}, "b": "beast", "c1": Color(.25, .45, .15), "c2": Color(.6, .8, .2), "eye": Color(1, .9, .2), "squat": true}},
	# ---------------- B: Dark forest
	"mysthane": {"n": "Mysthane", "hp": 36.0, "spd": 3.0, "dmg": 12.0, "xp": 12.0, "cd": 1.6, "r": .45, "ai": "ranged",
		"proj": {"col": Color(.7, .3, 1), "spd": 10.0}, "model": {"rig": {"file": "Skeleton_Mage", "props": ["Skeleton_Staff"], "tint": Color(.8, .6, 1.0), "atk": "Spellcast_Shoot"}, "b": "humanoid", "c1": Color(.15, .1, .2), "c2": Color(.3, .12, .4), "sk": Color(.55, .6, .5), "eye": Color(.8, .3, 1), "hat": true, "weapon": "staff", "wcol": Color(.7, .3, 1)}},
	"obrax": {"n": "Obrax", "hp": 40.0, "spd": 6.0, "dmg": 10.0, "xp": 11.0, "cd": .7, "r": .45, "ai": "melee", "lifesteal": true,
		"model": {"rig": {"file": "Skeleton_Rogue", "props": ["Skeleton_Blade"], "tint": Color(1.0, .55, .55), "atk": "1H_Melee_Attack_Stab"}, "b": "humanoid", "c1": Color(.1, .05, .06), "c2": Color(.5, .05, .08), "sk": Color(.85, .82, .8), "eye": Color(1, .1, .1), "cape": true, "claws": Color(1, .2, .2)}},
	"perith": {"n": "Perith", "hp": 30.0, "spd": 4.0, "dmg": 10.0, "xp": 11.0, "cd": 1.4, "r": .4, "ai": "ranged",
		"proj": {"col": Color(.4, 1, .5), "spd": 12.0}, "model": {"mon": {"file": "Skull", "h": 1.2, "hover": .6, "tint": Color(.5, 1, .6), "glow": .4}, "b": "flyer", "c1": Color(.3, .8, .4), "c2": Color(.6, 1, .7), "eye": Color(.1, .2, .1), "glow": true}},
	# ---------------- A: Fire mountain
	"jynnar": {"n": "Jynnar", "hp": 36.0, "spd": 3.4, "dmg": 12.0, "xp": 12.0, "cd": 1.5, "r": .45, "ai": "ranged",
		"proj": {"col": Color(1, .35, .1), "spd": 12.0, "size": 1.3}, "model": {"rig": {"file": "Skeleton_Mage", "props": ["Skeleton_Staff"], "tint": Color(1.0, .5, .35), "atk": "Spellcast_Shoot"}, "b": "humanoid", "c1": Color(.6, .15, .05), "c2": Color(1, .4, .1), "sk": Color(.9, .3, .1), "eye": Color(1, 1, .4), "float": true, "glow": true, "horns": true}},
	"magdaur": {"n": "Magdaur", "hp": 115.0, "spd": 2.4, "dmg": 17.0, "xp": 16.0, "cd": 1.4, "r": .9, "ai": "melee",
		"model": {"rig": {"file": "Barbarian", "s": 1.55, "props": ["2H_Axe"], "tint": Color(.55, .35, .3), "atk": "2H_Melee_Attack_Chop"}, "b": "humanoid", "s": 1.6, "c1": Color(.12, .08, .07), "c2": Color(1, .4, .05), "sk": Color(.15, .1, .08), "eye": Color(1, .6, .1), "cracks": true}},
	"ignathra": {"n": "Ignathra", "hp": 40.0, "spd": 5.6, "dmg": 10.0, "xp": 10.0, "cd": .8, "r": .5, "ai": "melee",
		"model": {"mon": {"file": "YellowDragon", "h": 1.3, "hover": .5, "tint": Color(1, .45, .2), "anims": QF}, "b": "beast", "c1": Color(.7, .2, .05), "c2": Color(1, .6, .1), "eye": Color(1, 1, .3), "snake": true}},
	# ---------------- S: Frozen peak
	"ayaren": {"n": "Ayaren", "hp": 34.0, "spd": 3.6, "dmg": 12.0, "xp": 12.0, "cd": 1.5, "r": .45, "ai": "ranged",
		"proj": {"col": Color(.6, .9, 1), "spd": 14.0, "count": 2, "spread": .25, "shape": "bolt"}, "model": {"mon": {"file": "Ghost", "h": 1.4, "hover": .5, "tint": Color(.75, .92, 1), "glow": .5}, "b": "flyer", "c1": Color(.6, .85, 1), "c2": Color(.9, 1, 1), "eye": Color(.2, .5, 1), "glow": true, "wings": true}},
	"glacdaur": {"n": "Glacdaur", "hp": 115.0, "spd": 2.4, "dmg": 17.0, "xp": 16.0, "cd": 1.4, "r": .9, "ai": "melee",
		"model": {"rig": {"file": "Barbarian", "s": 1.55, "props": ["2H_Axe"], "tint": Color(.7, .85, 1.0), "atk": "2H_Melee_Attack_Chop"}, "b": "humanoid", "s": 1.6, "c1": Color(.55, .7, .85), "c2": Color(.8, .95, 1), "sk": Color(.6, .75, .9), "eye": Color(.3, .7, 1), "spikes": true, "weapon": "club"}},
	"akvorg": {"n": "Akvorg", "hp": 44.0, "spd": 6.0, "dmg": 11.0, "xp": 10.0, "cd": .7, "r": .5, "ai": "melee",
		"model": {"mon": {"file": "Yeti", "h": 1.7, "tint": Color(.95, .97, 1)}, "b": "beast", "c1": Color(.88, .9, .95), "c2": Color(.6, .65, .75), "eye": Color(.3, .7, 1)}},
	# ---------------- S+: Underworld
	"ossar": {"n": "Ossar", "hp": 42.0, "spd": 4.0, "dmg": 11.0, "xp": 11.0, "cd": .9, "r": .45, "ai": "melee",
		"model": {"rig": {"file": "Skeleton_Warrior", "props": ["Skeleton_Blade", "Skeleton_Shield_Small_A"], "atk": "1H_Melee_Attack_Chop"}, "b": "humanoid", "c1": Color(.85, .82, .72), "c2": Color(.3, .25, .2), "sk": Color(.9, .87, .78), "eye": Color(.6, .2, 1), "skull": true, "weapon": "sword", "wcol": Color(.6, .55, .5)}},
	"umbrax": {"n": "Umbrax", "hp": 38.0, "spd": 6.4, "dmg": 10.0, "xp": 11.0, "cd": .7, "r": .45, "ai": "melee", "lifesteal": true,
		"model": {"mon": {"file": "Bat", "h": 1.2, "hover": .9, "tint": Color(.45, .25, .6), "anims": QF}, "b": "flyer", "c1": Color(.08, .05, .12), "c2": Color(.3, .1, .45), "eye": Color(1, .2, .3), "wings": true}},
	"erlik_guard": {"n": "Erlik Guard", "hp": 95.0, "spd": 3.0, "dmg": 15.0, "xp": 15.0, "cd": 1.2, "r": .75, "ai": "melee",
		"model": {"rig": {"file": "Skeleton_Warrior", "s": 1.35, "props": ["Skeleton_Axe"], "tint": Color(.75, .55, 1.0), "atk": "2H_Melee_Attack_Chop"}, "b": "humanoid", "s": 1.35, "c1": Color(.1, .08, .14), "c2": Color(.45, .15, .7), "sk": Color(.2, .15, .25), "eye": Color(.8, .3, 1), "horns": true, "weapon": "sword", "wcol": Color(.7, .3, 1)}},
	# ---------------- bosses
	"zhalmora": {"n": "Zhalmora", "hp": 1100.0, "spd": 3.2, "dmg": 20.0, "xp": 260.0, "cd": 1.0, "r": 1.4, "ai": "melee", "boss": true,
		"skills": {"wave": 4.5, "summon": 10.0, "charge": 5.5}, "model": {"b": "zhalmora"}},
	"tepekron": {"n": "Tepekron", "hp": 1300.0, "spd": 2.8, "dmg": 22.0, "xp": 300.0, "cd": 1.0, "r": 1.6, "ai": "melee", "boss": true,
		"skills": {"wave": 4.0, "rocks": 3.5, "charge": 6.0, "summon": 12.0},
		"model": {"mon": {"file": "Cyclops", "h": 4.8, "tint": Color(.8, .75, .65)}, "rig": {"file": "Barbarian", "s": 2.4, "props": ["2H_Axe"], "tint": Color(.8, .72, .6), "atk": "2H_Melee_Attack_Slice"}, "b": "boss", "c1": Color(.45, .4, .34), "c2": Color(.3, .25, .2), "sk": Color(.55, .45, .35), "eye": Color(1, .7, .1), "one_eye": true, "weapon": "club"}},
	"zhezaria": {"n": "Zhezaria", "hp": 1200.0, "spd": 3.4, "dmg": 21.0, "xp": 320.0, "cd": 1.0, "r": 1.4, "ai": "melee", "boss": true,
		"skills": {"fan": 3.5, "wave": 5.0, "summon": 10.0, "teleport": 6.0},
		"model": {"rig": {"file": "Skeleton_Mage", "s": 2.3, "props": ["Skeleton_Staff"], "tint": Color(1.0, .7, .45), "extra": "crown", "atk": "Spellcast_Long"}, "b": "boss", "c1": Color(.2, .3, .2), "c2": Color(.78, .45, .16), "sk": Color(.7, .6, .48), "eye": Color(.8, 1, .2), "crown": true, "claws": Color(1, .55, .18), "hair": Color(.6, .6, .58)}},
	"morvessa": {"n": "Morvessa", "hp": 1300.0, "spd": 3.2, "dmg": 22.0, "xp": 340.0, "cd": 1.0, "r": 1.4, "ai": "melee", "boss": true,
		"skills": {"summon": 8.0, "teleport": 5.0, "fan": 4.0, "wave": 6.0},
		"model": {"rig": {"file": "Mage", "s": 2.3, "props": ["2H_Staff"], "tint": Color(.55, .85, .55), "atk": "Spellcast_Long"}, "b": "boss", "c1": Color(.12, .2, .12), "c2": Color(.35, .6, .3), "sk": Color(.5, .6, .45), "eye": Color(.4, 1, .4), "hat": true, "weapon": "staff", "wcol": Color(.4, 1, .4)}},
	"azhdrak": {"n": "Azhdrak", "hp": 1500.0, "spd": 3.6, "dmg": 24.0, "xp": 380.0, "cd": 1.0, "r": 1.8, "ai": "melee", "boss": true,
		"skills": {"breath": 3.5, "charge": 5.0, "wave": 6.0},
		"model": {"mon": {"file": "LP_Dragon", "h": 4.6, "hover": .3, "tint": Color(1, .45, .35), "anims": QDRAGON}, "b": "dragon", "c1": Color(.55, .08, .06), "c2": Color(1, .55, .15), "eye": Color(1, .9, .2)}},
	"kharvos": {"n": "Kharvos", "hp": 1600.0, "spd": 3.8, "dmg": 25.0, "xp": 420.0, "cd": 1.0, "r": 1.4, "ai": "melee", "boss": true,
		"skills": {"charge": 4.0, "wave": 4.5, "fan": 5.0, "summon": 11.0},
		"model": {"rig": {"file": "Knight", "s": 2.3, "props": ["2H_Sword"], "tint": Color(.4, .4, .5), "extra": "crown", "atk": "2H_Melee_Attack_Slice"}, "b": "boss", "c1": Color(.08, .07, .1), "c2": Color(.6, .5, .2), "sk": Color(.35, .3, .3), "eye": Color(.4, .7, 1), "crown": true, "weapon": "sword", "wcol": Color(.5, .7, 1), "cape": true}},
	"erlikor": {"n": "Erlikor", "hp": 1900.0, "spd": 3.6, "dmg": 27.0, "xp": 500.0, "cd": 1.0, "r": 1.6, "ai": "melee", "boss": true,
		"skills": {"wave": 3.8, "summon": 9.0, "fan": 4.5, "charge": 6.0, "teleport": 7.0, "breath": 5.5},
		"model": {"rig": {"file": "Skeleton_Warrior", "s": 2.5, "props": ["Skeleton_Axe"], "tint": Color(.7, .5, 1.0), "extra": "big_horns", "atk": "2H_Melee_Attack_Spin"}, "b": "boss", "c1": Color(.06, .03, .1), "c2": Color(.5, .15, .8), "sk": Color(.18, .12, .22), "eye": Color(.9, .3, 1), "big_horns": true, "weapon": "staff", "wcol": Color(.8, .3, 1), "cape": true, "aura": true}},
}

const RANK_POOL := [
	["albra", "albra", "vorgal", "lumora"],
	["daurok", "karkhai", "rokkaz", "karkhai"],
	["zhezra", "nerelis", "toxagor", "nerelis"],
	["mysthane", "obrax", "perith", "obrax"],
	["jynnar", "magdaur", "ignathra", "ignathra"],
	["ayaren", "glacdaur", "akvorg", "akvorg"],
	["ossar", "umbrax", "erlik_guard", "ossar"],
]
const RANK_BOSS := ["zhalmora", "tepekron", "zhezaria", "morvessa", "azhdrak", "kharvos", "erlikor"]

## dungeon look per rank
const THEME := [
	{"floor": Color(.07, .075, .1), "wall": Color(.13, .135, .17), "torch": Color(1, .6, .3), "amb": Color(.3, .36, .6), "fog": Color(.02, .025, .06), "cry": [Color(.25, .66, 1), Color(.69, .42, 1)]},
	{"floor": Color(.11, .085, .06), "wall": Color(.2, .15, .1), "torch": Color(1, .55, .2), "amb": Color(.55, .4, .3), "fog": Color(.05, .03, .02), "cry": [Color(1, .7, .2), Color(.9, .5, .2)]},
	{"floor": Color(.06, .09, .06), "wall": Color(.1, .15, .1), "torch": Color(.6, 1, .3), "amb": Color(.3, .5, .3), "fog": Color(.02, .05, .02), "cry": [Color(.5, 1, .2), Color(1, .6, .2)]},
	{"floor": Color(.05, .07, .05), "wall": Color(.08, .12, .08), "torch": Color(.5, 1, .6), "amb": Color(.25, .4, .3), "fog": Color(.01, .03, .02), "cry": [Color(.4, 1, .5), Color(.7, .3, 1)]},
	{"floor": Color(.1, .05, .04), "wall": Color(.17, .07, .05), "torch": Color(1, .4, .1), "amb": Color(.6, .25, .15), "fog": Color(.06, .015, .01), "cry": [Color(1, .4, .1), Color(1, .7, .2)]},
	{"floor": Color(.13, .15, .19), "wall": Color(.24, .28, .34), "torch": Color(.6, .85, 1), "amb": Color(.45, .55, .75), "fog": Color(.05, .07, .1), "cry": [Color(.6, .9, 1), Color(.85, 1, 1)]},
	{"floor": Color(.06, .04, .08), "wall": Color(.11, .07, .14), "torch": Color(.8, .3, 1), "amb": Color(.4, .2, .55), "fog": Color(.03, .01, .05), "cry": [Color(.8, .3, 1), Color(1, .2, .3)]},
]
