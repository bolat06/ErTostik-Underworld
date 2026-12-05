extends Node
## Procedurally synthesized sound effects and music (no audio files needed).

const RATE := 22050
var streams := {}
var players: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var tracks := {}
var cur_track := ""
var next_player := 0
# recorded music (see CREDITS.md): files win over the synthesized fallbacks
const MUSIC_FILES := {
	"menu": ["res://audio/music/menu.mp3", -9.0],
	"dungeon": ["res://audio/music/ambient.ogg", -4.0],
	"battle": ["res://audio/music/battle.mp3", -12.0],
	"boss": ["res://audio/music/boss.mp3", -8.0],
}
const STINGER_FILES := {
	"rescue": ["res://audio/music/rescue.mp3", -7.0],
	"fanfare": ["res://audio/music/fanfare.wav", -6.0],
}
const FADE := 1.4
const BATTLE_RANGE := 12.0
const BATTLE_HOLD := 4.0
var fade_out: AudioStreamPlayer
var stinger: AudioStreamPlayer
var gains := {}
var stingers := {}
var duck := 0.0
var auto_music := false
var director_clock := 0.0
var battle_hold := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music keeps playing under the pause menu
	for bus in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	apply_volumes()
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		players.append(p)
	music = AudioStreamPlayer.new()
	music.volume_db = -11
	add_child(music)
	music.bus = "Music"
	fade_out = AudioStreamPlayer.new()
	fade_out.bus = "Music"
	add_child(fade_out)
	stinger = AudioStreamPlayer.new()
	stinger.bus = "Music"
	add_child(stinger)
	# sword: a soft airy whoosh, and a short bright "ting" with a warm body when it connects
	streams.slash = whoosh(.2, .3)
	streams.shoot = tone(1300, 500, .12, "tri", .3, .1, .002, 1.5)
	streams.magic = tone(300, 900, .35, "sine", .32, .15, .03, 1.2)
	streams.boom = tone(160, 40, .45, "noise", .5, .7, .003, 1.4)
	streams.hit = blade_hit(740.0, .26, .22)
	streams.crit = blade_hit(990.0, .42, .3)
	streams.kill = tone(220, 60, .25, "saw", .3, .45, .002, 1.8)
	streams.hurt = tone(180, 90, .2, "square", .32, .3, .002, 1.5)
	streams.down = tone(400, 60, .7, "saw", .3, .2, .01, 1.0)
	streams.pickup = tone(900, 1600, .12, "sine", .3, 0.0, .002, 1.0)
	streams.coin = chord([1318, 1760], .18, "tri", .22)
	streams.levelup = arp([523, 659, 784, 1046], .09, .3)
	streams.portal = tone(200, 800, .9, "sine", .3, .1, .2, .8)
	streams.quake = tone(70, 30, .7, "noise", .55, .8, .01, 1.0)
	streams.roar = tone(110, 70, .8, "saw", .4, .5, .05, 1.0)
	streams.chest = tone(140, 220, .25, "noise", .3, .6, .002, 2.0)
	streams.reveal = arp([392, 523, 659, 784, 1046], .07, .3)
	streams.click = tone(1000, 800, .04, "sine", .2, 0.0, .001, 2.0)
	streams.ping = tone(1500, 1500, .15, "sine", .12, 0.0, .002, 2.0)
	streams.step = footstep()
	streams.blip = tone(520, 470, .05, "tri", .16, 0.0, .004, 2.2)
	streams.heal = arp([660, 880, 1100], .08, .22)
	streams.bow = bow_release()
	streams.armor = blade_hit(520.0, .3, .2)
	call_deferred("_make_music")

func _make_music() -> void:
	tracks.menu = make_menu_music()
	tracks.dungeon = make_dungeon_music()
	tracks.boss = make_boss_music()
	gains = {"menu": -11.0, "dungeon": -11.0, "boss": -11.0}
	for key in MUSIC_FILES:
		var stream := _load_track(MUSIC_FILES[key][0], true)
		if stream:
			tracks[key] = stream
			gains[key] = MUSIC_FILES[key][1]
	if not tracks.has("battle"):
		tracks.battle = tracks.boss
		gains.battle = -11.0
	for key in STINGER_FILES:
		var stream := _load_track(STINGER_FILES[key][0], false)
		if stream:
			stingers[key] = [stream, STINGER_FILES[key][1]]
	if cur_track != "":
		var c := cur_track
		cur_track = ""
		play_music(c)

func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not Game.data.get("sound", true) or not streams.has(name): return
	var p := players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = streams[name]
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(.95, 1.05)
	p.play()

## settings menu: 0..1 for music and for effects, stored in the save
func apply_volumes() -> void:
	for bus in [["Music", "music_vol"], ["SFX", "sfx_vol"]]:
		var level: float = clampf(float(Game.data.get(bus[1], .8)), 0.0, 1.0)
		var index := AudioServer.get_bus_index(bus[0])
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(level, .0001)))
		AudioServer.set_bus_mute(index, level <= .01)


func play_music(name: String, pitch := 1.0) -> void:
	# chapters ask for "dungeon"/"boss"; from then on the director picks explore / fight / boss by itself
	auto_music = name in ["dungeon", "battle", "boss"]
	battle_hold = 0.0
	_switch(name, pitch)


func _switch(name: String, pitch := 1.0) -> void:
	if not Game.data.get("sound", true):
		music.stop()
		cur_track = name
		return
	if name == cur_track and music.playing:
		music.pitch_scale = pitch
		return
	cur_track = name
	if not tracks.has(name): return
	# crossfade: the old track slides out on the spare player while the new one rises
	if music.playing:
		fade_out.stream = music.stream
		fade_out.volume_db = music.volume_db
		fade_out.pitch_scale = music.pitch_scale
		fade_out.play(music.get_playback_position())
		var out := create_tween()
		out.tween_property(fade_out, "volume_db", -60.0, FADE)
		out.tween_callback(fade_out.stop)
		music.volume_db = -50.0
	else:
		music.volume_db = _target_db()
	music.stream = tracks[name]
	music.pitch_scale = pitch
	music.play()


## short piece over the music (rescue / victory); the loop ducks underneath and comes back
func play_stinger(name: String) -> void:
	if not Game.data.get("sound", true) or not stingers.has(name): return
	stinger.stream = stingers[name][0]
	stinger.volume_db = stingers[name][1]
	stinger.play()
	duck = stinger.stream.get_length()


func _target_db() -> float:
	return float(gains.get(cur_track, -11.0)) - (16.0 if duck > 0.0 else 0.0)


func _process(delta: float) -> void:
	duck = maxf(0.0, duck - delta)
	if music.playing:
		music.volume_db = move_toward(music.volume_db, _target_db(), delta * 60.0 / FADE)
	director_clock -= delta
	if auto_music and director_clock <= 0.0:
		director_clock = .3
		_direct(.3)


## looks at the running chapter: boss hall → boss, enemies close by → battle, otherwise the ambient loop
func _direct(step: float) -> void:
	var chapter: Node = get_tree().current_scene
	if is_instance_valid(chapter) and chapter.get("stage") is Node:
		chapter = chapter.get("stage")  # the campaign shell holds the running chapter as `stage`
	if not is_instance_valid(chapter):
		return
	var hero = chapter.get("hero")
	if not hero is Node3D:
		return
	var want := "dungeon"
	var foe = chapter.get("foe")
	var boss_alive: bool = foe != null and foe.get("hp") != null and int(foe.hp) > 0 and is_instance_valid(foe.body) and foe.body.visible
	if chapter.get("encounter_started") == true and boss_alive and not String(chapter.get("enemy_id") if chapter.get("enemy_id") != null else "").is_empty():
		want = "boss"
	elif _enemy_near(chapter, (hero as Node3D).global_position):
		battle_hold = BATTLE_HOLD
	battle_hold = maxf(0.0, battle_hold - step)
	if want != "boss" and battle_hold > 0.0:
		want = "battle"
	if int(chapter.get("hp") if chapter.get("hp") != null else 1) <= 0:
		return
	_switch(want)


func _enemy_near(chapter: Node, at: Vector3) -> bool:
	var bodies: Array = []
	var foes = chapter.get("foes")
	if foes is Array:
		for f in foes:
			if f and f.get("hp") != null and int(f.hp) > 0:
				bodies.append(f.body)
	var route = chapter.get("approach")
	if route is Object:
		var groups = route.get("groups")
		if groups is Array:
			for group in groups:
				if group is Array:
					for patrol in group:
						var actor = patrol.get("actor") if patrol is Object else null
						if actor and int(actor.hp) > 0:
							bodies.append(actor.body)
		var pack = route.get("pack")
		if pack is Object:
			for beast in pack.beasts:
				if not beast.asleep and int(beast.actor.hp) > 0:
					bodies.append(beast.actor.body)
	var foe = chapter.get("foe")
	if foe != null and foe.get("hp") != null and int(foe.hp) > 0:
		bodies.append(foe.body)
	for body in bodies:
		if is_instance_valid(body) and (body as Node3D).visible and (body as Node3D).global_position.distance_to(at) < BATTLE_RANGE:
			return true
	return false


static func _load_track(path: String, loop: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream.loop = loop
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	return stream

func set_enabled(on: bool) -> void:
	Game.data.sound = on
	Game.save()
	if on:
		var c := cur_track
		cur_track = ""
		_switch(c)
	else:
		music.stop()
		fade_out.stop()
		stinger.stop()

# ------------------------------------------------------------ synthesis helpers
## swing: low-passed noise whose cutoff sweeps up then down, bell-shaped envelope — no harsh hiss
func whoosh(dur: float, vol: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var low := 0.0
	var low2 := 0.0
	for i in n:
		var t := float(i) / n
		var cutoff := lerpf(.04, .22, sin(t * PI))  # one-pole coefficient: brighter mid-swing
		low += (randf() * 2.0 - 1.0 - low) * cutoff
		low2 += (low - low2) * cutoff
		var env := pow(sin(t * PI), 1.6)
		buf[i] = low2 * env * vol * 3.2
	return to_wav(buf)


## bow: a warm, damped string "thrum" (falling a little in pitch), a soft wooden knock,
## and an airy arrow whoosh that trails after — round, not a harsh beep
func bow_release() -> AudioStreamWAV:
	var dur := .46
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var low := 0.0
	var low2 := 0.0
	for i in n:
		var sec := float(i) / RATE
		var f := lerpf(196.0, 168.0, minf(1.0, sec / .12))
		ph += f / RATE
		# string: fundamental + soft 2nd/3rd partials, quick decay, slight vibrato
		var wob := 1.0 + sin(TAU * 31.0 * sec) * .25 * exp(-sec * 12.0)
		var string := (sin(TAU * ph) + sin(TAU * ph * 2.0) * .32 * wob + sin(TAU * ph * 3.0) * .12) * exp(-sec * 13.0)
		# the limb's knock
		var knock := sin(TAU * 92.0 * sec) * exp(-sec * 60.0) * .9
		# the arrow leaving: filtered noise swelling after ~40 ms
		var cutoff := .05 + .12 * exp(-pow((sec - .12) / .09, 2.0))
		low += (randf() * 2.0 - 1.0 - low) * cutoff
		low2 += (low - low2) * cutoff
		var air := low2 * 3.0 * clampf((sec - .02) / .05, 0.0, 1.0) * exp(-sec * 7.0)
		var attack := minf(1.0, sec / .003)
		buf[i] = (string * .55 + knock * .35 + air * .5) * attack * .62
	return to_wav(buf)


## footstep: a short soft scuff of filtered noise with a tiny low thud
func footstep() -> AudioStreamWAV:
	var n := int(.09 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var low := 0.0
	for i in n:
		var sec := float(i) / RATE
		low += (randf() * 2.0 - 1.0 - low) * .09
		var env := minf(1.0, sec / .004) * exp(-sec * 45.0)
		buf[i] = (low * 2.2 + sin(TAU * 95.0 * sec) * .5) * env * .32
	return to_wav(buf)


## blade contact: a soft low thump plus a few inharmonic bell partials that ring out quickly
func blade_hit(pitch: float, dur: float, vol: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var partials := [[1.0, .5, 9.0], [2.76, .25, 14.0], [5.40, .12, 22.0], [.5, .35, 18.0]]
	for i in n:
		var sec := float(i) / RATE
		var attack := minf(1.0, sec / .002)
		var v := sin(TAU * 150.0 * sec) * exp(-sec * 38.0) * .55  # thump
		for p in partials:
			v += sin(TAU * pitch * p[0] * sec) * p[1] * exp(-sec * p[2])
		buf[i] = v * attack * vol * .7
	return to_wav(buf)

func osc(wave: String, ph: float) -> float:
	match wave:
		"sine": return sin(ph * TAU)
		"square": return 1.0 if fmod(ph, 1.0) < .5 else -1.0
		"saw": return 2.0 * (ph - floor(ph + .5))
		"tri": return 1.0 - 4.0 * absf(fmod(ph, 1.0) - .5)
	return randf() * 2.0 - 1.0

func to_wav(buf: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1, 1) * 32767))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w

func tone(f0: float, f1: float, dur: float, wave: String, vol: float, noise := 0.0, attack := .005, decay := 1.5) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / n
		ph += f0 * pow(f1 / f0, t) / RATE
		var s := osc(wave, ph)
		if noise > 0: s = lerpf(s, randf() * 2 - 1, noise)
		var env := minf(1.0, float(i) / RATE / attack) * pow(1.0 - t, decay)
		buf[i] = s * env * vol
	return to_wav(buf)

func chord(freqs: Array, dur: float, wave: String, vol: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for f in freqs:
		var ph := 0.0
		for i in n:
			ph += f / RATE
			buf[i] += osc(wave, ph) * pow(1.0 - float(i) / n, 2) * vol / freqs.size()
	return to_wav(buf)

func arp(freqs: Array, step: float, vol: float) -> AudioStreamWAV:
	var n := int((step * freqs.size() + .35) * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for k in freqs.size():
		var start := int(k * step * RATE)
		var len := int(.35 * RATE)
		var ph := 0.0
		for i in len:
			if start + i >= n: break
			ph += freqs[k] / RATE
			buf[start + i] += (osc("tri", ph) * .7 + osc("sine", ph * 2) * .3) * pow(1.0 - float(i) / len, 2) * vol
	return to_wav(buf)

## plucked string (dombra-like) added into buf
func pluck(buf: PackedFloat32Array, start: int, f: float, dur: float, vol: float) -> void:
	var len := int(dur * RATE)
	var ph := 0.0
	for i in len:
		if start + i >= buf.size(): return
		ph += f / RATE
		var t := float(i) / len
		var s := osc("saw", ph) * .45 + osc("tri", ph) * .55
		s *= (1.0 - minf(1.0, t * 1.5)) * .6 + .4 * exp(-t * 6)
		buf[start + i] += s * exp(-t * 4.5) * vol

func pad(buf: PackedFloat32Array, start: int, freqs: Array, dur: float, vol: float) -> void:
	var len := int(dur * RATE)
	for f in freqs:
		var ph := 0.0
		var ph2 := 0.0
		for i in len:
			if start + i >= buf.size(): break
			ph += f / RATE
			ph2 += f * 1.004 / RATE
			var t := float(i) / len
			var env := sin(t * PI)
			buf[start + i] += (sin(ph * TAU) + sin(ph2 * TAU) * .6) * env * vol / freqs.size()

func make_menu_music() -> AudioStreamWAV:
	# A-minor, steppe night: soft pads + dombra-like plucked rhythm
	var bar := 2.4
	var n := int(bar * 4 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var chords := [[110.0, 164.8, 220.0], [87.3, 130.8, 174.6], [130.8, 196.0, 261.6], [98.0, 146.8, 196.0]]
	var roots := [220.0, 174.6, 261.6, 196.0]
	var penta := [1.0, 1.189, 1.335, 1.498, 1.782, 2.0]
	for b in 4:
		pad(buf, int(b * bar * RATE), chords[b], bar * 1.05, .22)
		# "da-da-dam" pattern of a kui
		var pat := [0.0, .3, .6, 1.2, 1.5, 1.8]
		for k in pat.size():
			var f: float = roots[b] * penta[(k * 2 + b) % penta.size()]
			pluck(buf, int((b * bar + pat[k]) * RATE), f, .55, .16 if k % 3 == 2 else .1)
	return to_wav(buf, true)

func make_dungeon_music() -> AudioStreamWAV:
	var dur := 9.6
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	for i in n:
		var t := float(i) / RATE
		ph1 += 55.0 / RATE
		ph2 += 82.4 / RATE
		ph3 += 58.3 / RATE
		var drone := sin(ph1 * TAU) * .5 + sin(ph2 * TAU) * .25 + sin(ph3 * TAU) * .12 * (.5 + .5 * sin(t * .7))
		var beat := fmod(t, .6)
		var pulse := sin(t * TAU * 48) * exp(-beat * 18) * (.9 if fmod(t, 2.4) < .6 else .45)
		buf[i] = drone * .2 * (1.0 if t > .5 and t < dur - .5 else minf(t, dur - t) * 2) + pulse * .22
	# eerie high plucks
	var notes := [440.0, 466.2, 523.3, 415.3]
	for k in 8:
		pluck(buf, int((k * 1.2 + .3) * RATE), notes[k % 4] * (1.0 if k % 2 else .5), .9, .05)
	return to_wav(buf, true)


func make_boss_music() -> AudioStreamWAV:
	# fast, driving: kick + snare pulse, low saw bass ostinato and a minor arpeggio
	var bpm := 150.0
	var beat := 60.0 / bpm
	var bars := 4
	var n := int(beat * 4 * bars * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var bass := [55.0, 55.0, 65.4, 49.0]
	var arp := [220.0, 261.6, 329.6, 440.0, 392.0, 329.6, 261.6, 246.9]
	for i in n:
		var t := float(i) / RATE
		var b := fmod(t, beat)
		var kick := sin(TAU * (50.0 + 90.0 * exp(-b * 30.0)) * b) * exp(-b * 9.0)
		var half := fmod(t + beat, beat * 2.0)
		var snare := (randf() * 2.0 - 1.0) * exp(-half * 22.0) * (1.0 if half < beat else 0.0)
		var bar := int(t / (beat * 4.0)) % 4
		var f: float = bass[bar] * (2.0 if fmod(t, beat / 2.0) < beat / 4.0 else 1.0)
		var saw := 2.0 * (fmod(t * f, 1.0)) - 1.0
		var ar: float = arp[int(t / (beat / 2.0)) % arp.size()]
		var a8 := fmod(t, beat / 2.0)
		var lead := (1.0 - 4.0 * absf(fmod(t * ar, 1.0) - .5)) * exp(-a8 * 7.0)
		buf[i] = kick * .55 + snare * .22 + saw * .13 * exp(-fmod(t, beat / 2.0) * 3.0) + lead * .12
	return to_wav(buf, true)
