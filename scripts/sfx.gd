extends Node
## Every sound is synthesised at startup into AudioStreamWAV buffers: no audio files.
## Music runs on its own bus with a low-pass that closes while you're dead or in menus.

const RATE := 22050
const BASS := [0, 0, 12, 0, 3, 0, 12, 0, 7, 0, 12, 0, 5, 0, 3, 2]

var sounds := {}
var pool: Array = []
var pool_i := 0
var music: AudioStreamPlayer
var music2: AudioStreamPlayer       # combo intensity layer, kept in sync
var intensity := 0.0
var music_on := true
var music_bus := 0
var buf := PackedFloat32Array()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.add_bus()
	music_bus = AudioServer.bus_count - 1
	AudioServer.set_bus_name(music_bus, "Music")
	AudioServer.set_bus_send(music_bus, "Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 700.0
	AudioServer.add_bus_effect(music_bus, lp)
	AudioServer.set_bus_effect_enabled(music_bus, 0, false)
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	music = AudioStreamPlayer.new()
	music.bus = "Music"
	music.volume_db = -9.0
	add_child(music)
	music2 = AudioStreamPlayer.new()
	music2.bus = "Music"
	music2.volume_db = -80.0
	add_child(music2)
	_build_sfx()
	_build_music.call_deferred()


func play(sound: String, vol_db := 0.0) -> void:
	if not sounds.has(sound):
		return
	var p: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = sounds[sound]
	p.volume_db = vol_db
	p.pitch_scale = randf_range(0.95, 1.05)
	p.play()


func start_music() -> void:
	if music_on and music.stream and not music.playing:
		music.play()
		music2.play()


func toggle_music() -> void:
	music_on = not music_on
	if music_on:
		music.play()
		music2.play()
	else:
		music.stop()
		music2.stop()


## 0..1: fades in the combo layer.
func set_intensity(v: float) -> void:
	intensity = move_toward(intensity, v, 0.05)
	music2.volume_db = lerpf(-60.0, -8.0, intensity) if intensity > 0.01 else -80.0


func set_muffled(m: bool) -> void:
	if AudioServer.is_bus_effect_enabled(music_bus, 0) != m:
		AudioServer.set_bus_effect_enabled(music_bus, 0, m)


# ---------------------------------------------------------------- synthesis

func _new(sec: float) -> void:
	buf = PackedFloat32Array()
	buf.resize(int(sec * RATE))
	buf.fill(0.0)


## wave: 0 sine, 1 square, 2 saw, 3 triangle
func _tone(t0: float, dur: float, f0: float, f1: float, vol: float, wave: int) -> void:
	var n := int(dur * RATE)
	var s0 := int(t0 * RATE)
	var ph := 0.0
	for i in n:
		var idx := s0 + i
		if idx >= buf.size():
			break
		var k := float(i) / n
		ph += f0 * pow(f1 / f0, k) / RATE
		var fr := ph - floorf(ph)
		var w := 0.0
		if wave == 0:
			w = sin(TAU * ph)
		elif wave == 1:
			w = 1.0 if fr < 0.5 else -1.0
		elif wave == 2:
			w = fr * 2.0 - 1.0
		else:
			w = 4.0 * absf(fr - 0.5) - 1.0
		buf[idx] += w * vol * pow(0.001, k) * minf(1.0, i / 40.0)


func _noise(t0: float, dur: float, vol: float, cutoff: float, highpass := false) -> void:
	var n := int(dur * RATE)
	var s0 := int(t0 * RATE)
	var al := 1.0 - exp(-TAU * cutoff / RATE)
	var y := 0.0
	for i in n:
		var idx := s0 + i
		if idx >= buf.size():
			break
		var xv := randf() * 2.0 - 1.0
		y += al * (xv - y)
		var o := (xv - y) if highpass else y
		buf[idx] += o * vol * pow(0.001, float(i) / n)


func _wav(loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = buf.size()
	return s


func _build_sfx() -> void:
	_new(0.3); _noise(0, 0.16, 1.6, 2400); _tone(0, 0.15, 140, 40, 0.5, 1); sounds["shot"] = _wav()
	_new(0.2); _tone(0, 0.06, 880, 880, 0.25, 1); _tone(0.06, 0.1, 1320, 1320, 0.25, 1); sounds["pick"] = _wav()
	_new(0.3); _noise(0, 0.22, 2.0, 700); _tone(0, 0.16, 90, 40, 0.6, 0); sounds["kill"] = _wav()
	_new(0.15); _tone(0, 0.1, 520, 180, 0.25, 2); sounds["eshot"] = _wav()
	_new(0.12); _tone(0, 0.08, 1900, 900, 0.35, 3); _noise(0, 0.05, 0.4, 5000, true); sounds["clank"] = _wav()
	_new(0.08); _tone(0, 0.06, 4200, 3600, 0.18, 3); _tone(0.02, 0.05, 5200, 4800, 0.1, 3); sounds["tink"] = _wav()
	_new(0.12); _noise(0, 0.1, 0.5, 3000, true); sounds["dash"] = _wav()
	_new(0.16); _noise(0, 0.13, 0.7, 4200, true); _tone(0, 0.08, 300, 900, 0.08, 2); sounds["swing"] = _wav()
	_new(0.22); _noise(0, 0.16, 1.8, 1500); _tone(0, 0.09, 900, 200, 0.3, 2); sounds["slash"] = _wav()
	_new(0.18); _tone(0, 0.12, 110, 50, 0.7, 0); _noise(0, 0.08, 1.2, 600); sounds["thud"] = _wav()
	_new(0.75); _tone(0, 0.7, 320, 35, 0.4, 2); _noise(0, 0.4, 1.6, 900); sounds["die"] = _wav()
	_new(0.5)
	for i in 4:
		var f: float = [523.0, 659.0, 784.0, 1046.0][i]
		_tone(i * 0.07, 0.14, f, f, 0.18, 1)
	sounds["clear"] = _wav()
	_new(0.5)
	for i in 3:
		var f: float = [392.0, 523.0, 784.0][i]
		_tone(i * 0.08, 0.18, f, f, 0.25, 3)
	sounds["exit"] = _wav()
	_new(0.45); _tone(0, 0.4, 70, 35, 0.6, 2); _noise(0, 0.3, 1.6, 500); sounds["boss"] = _wav()
	_new(0.2); _tone(0, 0.15, 500, 760, 0.18, 3); sounds["huh"] = _wav()
	_new(0.2); _tone(0, 0.06, 1100, 1100, 0.16, 1); _tone(0.07, 0.08, 1500, 1500, 0.16, 1); sounds["alert"] = _wav()
	_new(0.6)
	for i in 5:
		var f: float = [440.0, 554.0, 659.0, 880.0, 1109.0][i]
		_tone(i * 0.05, 0.25, f, f * 1.01, 0.14, 2)
	sounds["tier"] = _wav()
	_new(0.6); _tone(0, 0.5, 1800, 60, 0.3, 2); _noise(0, 0.4, 1.4, 3000, true); sounds["emp"] = _wav()
	_new(0.2); _tone(0, 0.12, 2600, 1400, 0.3, 3); _noise(0, 0.04, 0.5, 6000, true); sounds["ricochet"] = _wav()
	_new(0.35); _noise(0, 0.3, 2.2, 900); _tone(0, 0.1, 160, 60, 0.5, 0); _noise(0.06, 0.12, 1.2, 2600); sounds["gore"] = _wav()
	_new(0.3); _tone(0, 0.05, 90, 40, 0.9, 1); _noise(0, 0.07, 2.4, 1800); _noise(0.05, 0.2, 1.0, 500); sounds["crunch"] = _wav()
	_new(0.12); _noise(0, 0.08, 1.0, 700); sounds["squelch"] = _wav()
	_new(0.35); _tone(0, 0.05, 3200, 2400, 0.25, 3); _tone(0.03, 0.08, 4100, 3000, 0.2, 3); _noise(0, 0.25, 1.2, 6000, true); sounds["glass"] = _wav()
	_new(0.4); _tone(0, 0.08, 120, 45, 0.9, 1); _noise(0, 0.1, 2.4, 1200); _tone(0.04, 0.25, 260, 180, 0.2, 3); _noise(0.1, 0.25, 0.8, 3000, true); sounds["kick"] = _wav()
	_new(0.3); _tone(0, 0.25, 180, 140, 0.15, 3); _noise(0, 0.15, 0.3, 900); sounds["door"] = _wav()
	_new(0.6); _tone(0, 0.55, 95, 70, 0.5, 2); _tone(0, 0.55, 142, 100, 0.25, 1); _noise(0, 0.5, 0.8, 500); sounds["roar"] = _wav()
	_new(0.4); _noise(0, 0.35, 1.4, 1500); _tone(0, 0.3, 60, 90, 0.4, 2); sounds["charge"] = _wav()
	_new(0.75); _tone(0, 0.36, 700, 1200, 0.2, 2); _tone(0.36, 0.36, 1200, 700, 0.2, 2); sounds["siren"] = _wav()


func _build_music() -> void:
	var step := 60.0 / 132.0 / 4.0
	_new(64 * step)
	for s in 64:
		var bar := s / 16
		var s16 := s % 16
		var t := s * step
		var root: int = [45, 45, 43, 41][bar]
		if s16 % 4 == 0:
			_tone(t, 0.14, 150, 45, 0.9, 0)
		if s16 % 2 == 1:
			_noise(t, 0.03, 0.25, 8000, true)
		if s16 % 8 == 4:
			_noise(t, 0.12, 1.6, 1800)
		var midi: int = root + BASS[s16]
		var f := 440.0 * pow(2.0, (midi - 69) / 12.0)
		_tone(t, 0.11, f, f, 0.2, 2)
		if s16 == 0 or s16 == 10:
			_tone(t, 0.22, f * 4.0, f * 4.0, 0.05, 1)
	music.stream = _wav(true)
	# intensity layer: driving 16th-note arpeggio over the same four bars
	_new(64 * step)
	for s in 64:
		var bar := s / 16
		var root: int = [57, 57, 55, 53][bar]
		var arp: int = [0, 7, 12, 15, 12, 7, 3, 7][s % 8]
		var f := 440.0 * pow(2.0, (root + arp - 69) / 12.0)
		_tone(s * step, step * 0.9, f, f, 0.09, 1)
		if s % 4 == 2:
			_noise(s * step, 0.05, 0.35, 6000, true)
	music2.stream = _wav(true)
	if music_on and get_tree().current_scene and get_tree().current_scene.get("state") != 0:
		music.play()
		music2.play()
