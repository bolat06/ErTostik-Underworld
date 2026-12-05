extends RefCounted
## «Жын ақылы» — Duley Zhyn learns how YOU fight (local game AI: no key, no internet).
##
## All game long every swing, heavy blow, spell, arrow and roll is counted into a style profile
## (Game.data.style, saved with the game). In the final fight the newest actions weigh more,
## so the profile follows the player as they change tactics. Every few seconds the boss
## re-reads the profile and picks a counter:
##   * a shield against the player's favourite attack (that source deals less damage),
##   * a fire wave aimed where the player usually rolls,
##   * a closing lunge for players who keep their distance, a burst for players who hug him.
## The HUD shows what the demon has learned, so the "AI" is visible to the player.

const KINDS := ["sword", "heavy", "magic", "bow"]
const LIVE_WEIGHT := 3.0  # actions inside the final fight count three times
const RESIST := .4  # damage removed from the countered attack
const MIN_SAMPLES := 6

var live := {}


static func store() -> Dictionary:
	if not Game.data.has("style") or not Game.data.style is Dictionary:
		Game.data.style = {}
	return Game.data.style


## Called by the chapters for every player action (any chapter, whole campaign).
static func record(kind: String, amount := 1.0) -> void:
	var s := store()
	s[kind] = float(s.get(kind, 0.0)) + amount


func record_live(kind: String) -> void:
	live[kind] = float(live.get(kind, 0.0)) + 1.0
	record(kind)


func count(kind: String) -> float:
	return float(store().get(kind, 0.0)) + float(live.get(kind, 0.0)) * (LIVE_WEIGHT - 1.0)


func attack_total() -> float:
	var total := 0.0
	for k in KINDS:
		total += count(k)
	return total


func share(kind: String) -> float:
	var total := attack_total()
	return count(kind) / total if total > 0.0 else 0.0


## The attack the player leans on most, or "" while the demon has not seen enough.
func favourite() -> String:
	if attack_total() < MIN_SAMPLES:
		return ""
	var best := ""
	var best_share := 0.0
	for k in KINDS:
		var v := share(k)
		if v > best_share:
			best = k
			best_share = v
	return best if best_share >= .38 else ""


## -1 = usually rolls to the left of the demon, +1 = to the right, 0 = no habit yet.
func roll_side() -> int:
	var left := count("roll_left")
	var right := count("roll_right")
	if left + right < 4.0:
		return 0
	if left / (left + right) >= .6:
		return -1
	if right / (left + right) >= .6:
		return 1
	return 0


func side_share() -> float:
	var left := count("roll_left")
	var right := count("roll_right")
	return maxf(left, right) / maxf(1.0, left + right)


## "far", "near" or "".
func range_habit() -> String:
	var near := count("near")
	var far := count("far")
	if near + far < MIN_SAMPLES:
		return ""
	if far / (near + far) >= .5:
		return "far"
	if near / (near + far) >= .75:
		return "near"
	return ""


func range_share() -> float:
	var near := count("near")
	var far := count("far")
	return maxf(near, far) / maxf(1.0, near + far)


## Damage multiplier for one hit of the given source against the demon.
func damage_factor(source: String, counter: String) -> float:
	if counter.is_empty():
		return 1.0
	if source == counter:
		return 1.0 - RESIST
	return 1.0
