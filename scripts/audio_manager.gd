extends Node

const SAMPLE_RATE := 22050

var _sfx_players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _sfx_cache: Dictionary = {}

func _ready() -> void:
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	_music_player.volume_db = -14.0
	add_child(_music_player)

	_build_sfx_cache()
	_start_music()
	apply_mute()

func apply_mute() -> void:
	AudioServer.set_bus_mute(0, GameState.muted)

func toggle_mute() -> bool:
	GameState.muted = not GameState.muted
	GameState.save_progress()
	apply_mute()
	return GameState.muted

func play_shoot() -> void:
	_play_cached("shoot", 1.0, -4.0)

func play_bounce() -> void:
	_play_cached("bounce", randf_range(0.95, 1.08), -6.0)

func play_pop(combo: int = 1) -> void:
	var pitch := clampf(0.95 + (combo - 1) * 0.08, 0.9, 1.6)
	_play_cached("pop", pitch, -2.0)

func play_drop() -> void:
	_play_cached("drop", randf_range(0.9, 1.1), -5.0)

func play_win() -> void:
	_play_cached("win", 1.0, -2.0)

func play_lose() -> void:
	_play_cached("lose", 1.0, -2.0)

## Mascot voice: a happy chirp, or a giggle on bigger combos.
func play_happy(combo: int = 1) -> void:
	var pitch := clampf(1.0 + (combo - 1) * 0.06, 1.0, 1.35) * randf_range(0.97, 1.03)
	if combo >= 3:
		_play_cached("giggle", pitch, -5.0)
	else:
		_play_cached("happy", pitch, -5.0)

func play_cheer() -> void:
	_play_cached("cheer", 1.0, -4.0)

func play_sad() -> void:
	_play_cached("sad", 1.0, -5.0)

func _play_cached(key: String, pitch: float, volume_db: float) -> void:
	if GameState.muted or not _sfx_cache.has(key):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _sfx_cache[key]
			p.pitch_scale = pitch
			p.volume_db = volume_db
			p.play()
			return
	# Fallback: reuse first player
	_sfx_players[0].stream = _sfx_cache[key]
	_sfx_players[0].pitch_scale = pitch
	_sfx_players[0].volume_db = volume_db
	_sfx_players[0].play()

func _build_sfx_cache() -> void:
	_sfx_cache["shoot"] = _make_sweep(0.14, 320.0, 680.0, "sine")
	_sfx_cache["bounce"] = _make_sweep(0.08, 520.0, 340.0, "triangle")
	_sfx_cache["pop"] = _make_sweep(0.11, 440.0, 880.0, "sine")
	_sfx_cache["drop"] = _make_sweep(0.18, 280.0, 140.0, "triangle")
	_sfx_cache["win"] = _make_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.11)
	_sfx_cache["lose"] = _make_arpeggio([392.0, 349.23, 311.13, 261.63], 0.15)
	# Kawaii voice: [duration, start Hz, end Hz, loudness] per syllable (0 loudness = pause)
	_sfx_cache["happy"] = _make_voice([[0.07, 760.0, 1180.0, 0.8], [0.025, 0.0, 0.0, 0.0], [0.15, 1050.0, 1560.0, 0.85]], true)
	_sfx_cache["giggle"] = _make_voice([
		[0.055, 1150.0, 1320.0, 0.7], [0.03, 0.0, 0.0, 0.0],
		[0.055, 1250.0, 1420.0, 0.7], [0.03, 0.0, 0.0, 0.0],
		[0.07, 1350.0, 1650.0, 0.75]], true)
	_sfx_cache["cheer"] = _make_voice([
		[0.09, 820.0, 1200.0, 0.8], [0.04, 0.0, 0.0, 0.0],
		[0.09, 930.0, 1320.0, 0.8], [0.04, 0.0, 0.0, 0.0],
		[0.26, 1100.0, 1850.0, 0.9]], true)
	_sfx_cache["sad"] = _make_voice([[0.2, 720.0, 540.0, 0.65], [0.32, 600.0, 380.0, 0.55]], false)

func _start_music() -> void:
	# Procedural 8-second looping ambient synthwave arpeggio
	var notes := [
		261.63, 329.63, 392.00, 523.25,
		220.00, 261.63, 329.63, 440.00,
		174.61, 220.00, 261.63, 349.23,
		196.00, 246.94, 293.66, 392.00,
	]
	var step_dur := 0.25
	var total_samples := int(notes.size() * step_dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var phase := 0.0
	for i in range(total_samples):
		var t := float(i) / SAMPLE_RATE
		var step := int(t / step_dur) % notes.size()
		var local_t := fmod(t, step_dur) / step_dur
		var env := sin(local_t * PI) * 0.35
		var freq: float = notes[step]
		phase += TAU * freq / SAMPLE_RATE
		var sample := (sin(phase) * 0.7 + sin(phase * 0.5) * 0.3) * env
		var s16 := clampi(int(sample * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s16)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = total_samples
	stream.data = data
	_music_player.stream = stream
	_music_player.play()

func _make_sweep(duration: float, f_start: float, f_end: float, wave: String) -> AudioStreamWAV:
	var n := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in range(n):
		var progress := float(i) / float(n)
		var freq := lerpf(f_start, f_end, progress)
		var env := (1.0 - progress) * 0.6
		phase += TAU * freq / SAMPLE_RATE
		var val := 0.0
		if wave == "triangle":
			val = 2.0 * absf(2.0 * (phase / TAU - floor(phase / TAU + 0.5))) - 1.0
		else:
			val = sin(phase)
		var s16 := clampi(int(val * env * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, s16)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream

func _make_arpeggio(freqs: Array, note_dur: float) -> AudioStreamWAV:
	var n_per := int(note_dur * SAMPLE_RATE)
	var total := n_per * freqs.size()
	var data := PackedByteArray()
	data.resize(total * 2)
	for idx in range(freqs.size()):
		var freq: float = freqs[idx]
		var phase := 0.0
		for i in range(n_per):
			var progress := float(i) / float(n_per)
			var env := (1.0 - progress) * 0.55
			phase += TAU * freq / SAMPLE_RATE
			var s16 := clampi(int(sin(phase) * env * 32767.0), -32768, 32767)
			data.encode_s16((idx * n_per + i) * 2, s16)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream

## Cute synthetic voice: gliding pitch with fast vibrato, a few harmonics for a
## soft "vowel" timbre, short attack/release per syllable, optional sparkle chime.
func _make_voice(segments: Array, sparkle: bool) -> AudioStreamWAV:
	var total := 0
	for seg in segments:
		total += int(float(seg[0]) * SAMPLE_RATE)
	var tail := int(0.35 * SAMPLE_RATE) if sparkle else 0
	var buf := PackedFloat32Array()
	buf.resize(total + tail)
	var phase := 0.0
	var idx := 0
	for seg in segments:
		var n := int(float(seg[0]) * SAMPLE_RATE)
		var f0: float = seg[1]
		var f1: float = seg[2]
		var amp: float = seg[3]
		for i in range(n):
			var prog := float(i) / float(n)
			if amp > 0.0:
				var t := float(idx) / SAMPLE_RATE
				var freq := lerpf(f0, f1, 1.0 - pow(1.0 - prog, 2.0))
				freq *= 1.0 + 0.035 * sin(TAU * 26.0 * t)
				phase += TAU * freq / SAMPLE_RATE
				var env := minf(prog / 0.12, 1.0) * pow(1.0 - prog, 0.6)
				var v := sin(phase) * 0.62 + sin(phase * 2.0) * 0.24 + sin(phase * 3.0) * 0.09 + sin(phase * 4.0) * 0.04
				buf[idx] = v * env * amp * 0.55
			idx += 1
	if sparkle:
		var start := maxi(total - int(0.06 * SAMPLE_RATE), 0)
		for i in range(tail + int(0.06 * SAMPLE_RATE)):
			var j := start + i
			if j >= buf.size():
				break
			var t := float(i) / SAMPLE_RATE
			var env := exp(-t * 11.0) * 0.16
			buf[j] += (sin(TAU * 2093.0 * t) + sin(TAU * 3136.0 * t) * 0.6 + sin(TAU * 4186.0 * t) * 0.3) * env
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in range(buf.size()):
		data.encode_s16(i * 2, clampi(int(buf[i] * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream
