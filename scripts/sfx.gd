extends Node
## Procedurally synthesized sound effects and music (no audio files needed).

const RATE := 22050
var streams := {}
var players: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var tracks := {}
var cur_track := ""
var next_player := 0

func _ready() -> void:
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	music = AudioStreamPlayer.new()
	music.volume_db = -11
	add_child(music)
	streams.slash = tone(700, 180, .13, "noise", .32, .55, .004, 2.0)
	streams.shoot = tone(1300, 500, .12, "tri", .3, .1, .002, 1.5)
	streams.magic = tone(300, 900, .35, "sine", .32, .15, .03, 1.2)
	streams.boom = tone(160, 40, .45, "noise", .5, .7, .003, 1.4)
	streams.hit = tone(320, 120, .08, "square", .22, .4, .001, 2.0)
	streams.crit = tone(900, 300, .14, "square", .26, .3, .001, 1.6)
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
	streams.heal = arp([660, 880, 1100], .08, .22)
	call_deferred("_make_music")

func _make_music() -> void:
	tracks.menu = make_menu_music()
	tracks.dungeon = make_dungeon_music()
	tracks.boss = make_boss_music()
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

func play_music(name: String, pitch := 1.0) -> void:
	if not Game.data.get("sound", true):
		music.stop()
		cur_track = name
		return
	if name == cur_track and music.playing:
		music.pitch_scale = pitch
		return
	cur_track = name
	if not tracks.has(name): return
	music.stream = tracks[name]
	music.pitch_scale = pitch
	music.play()

func set_enabled(on: bool) -> void:
	Game.data.sound = on
	Game.save()
	if on:
		var c := cur_track
		cur_track = ""
		play_music(c)
	else:
		music.stop()

# ------------------------------------------------------------ synthesis helpers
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
