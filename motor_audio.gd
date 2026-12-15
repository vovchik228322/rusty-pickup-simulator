extends Node3D

const RATE := 22050
const CRANK_TIME := 1.15
var running := AudioStreamPlayer3D.new()
var starter := AudioStreamPlayer3D.new()
var playback: AudioStreamGeneratorPlayback
static var crank_clips := {}
var audio_buffer:=PackedVector2Array()
var rng := RandomNumberGenerator.new()
var phase := 0.0
var firing := 0
var filtered := 0.0
var cylinders := 8
var audio_rpm := 750.0
var audio_load := 0.0

func build(count: int) -> void:
	cylinders = count
	rng.seed = 112978
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = RATE
	stream.buffer_length = 0.14
	running.stream = stream
	running.unit_size = 6.0
	running.volume_db = -6
	add_child(running)
	starter.unit_size = 6.0
	starter.volume_db = -4
	add_child(starter)
	# Both trucks use the same starter. Synthesize it once during loading
	# so the first press of the ignition key never builds a waveform.
	if count==4 and crank_clips.is_empty() and DisplayServer.get_name()!="headless":
		crank_clips[true]=crank_sample(true)
		crank_clips[false]=crank_sample(false)

func crank(success: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not crank_clips.has(success):
		crank_clips[success] = crank_sample(success)
	starter.stream = crank_clips[success]
	starter.play()

func silence() -> void:
	starter.stop()
	update_motor(false, 0, 0)

func update_motor(active: bool, rpm: float, load: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not active:
		if running.playing:
			running.stop()
		playback = null
		return
	if not running.playing:
		audio_rpm = rpm
		running.play()
		playback = running.get_stream_playback()
	if playback == null:
		return
	audio_buffer.resize(playback.get_frames_available())
	for i in audio_buffer.size():
		audio_rpm = lerpf(audio_rpm, rpm, 0.0017)
		audio_load = lerpf(audio_load, absf(load), 0.0015)
		var pulses := audio_rpm / 120.0 * cylinders
		var variation := 1.0 + 0.08 * sin(float(firing) * 2.4)
		phase += pulses / RATE * variation
		if phase >= 1:
			phase -= 1
			firing += 1
		var noise := rng.randf_range(-1, 1)
		filtered = lerpf(filtered, noise, 0.19)
		var envelope := exp(-phase * (7.2 if cylinders > 1 else 12.0))
		var exhaust := envelope * (sin(phase * TAU * 1.8) * 0.55 + filtered * 0.48)
		var bass := sin((float(firing % 4) + phase) * TAU * 0.25) * 0.17
		var vibration := sin(phase * TAU * 2) * 0.075 + noise * envelope * 0.055
		var sample := (exhaust + bass + vibration) * (0.48 + 0.38 * audio_load)
		audio_buffer[i]=Vector2.ONE*sample
	if not audio_buffer.is_empty(): playback.push_buffer(audio_buffer)

func crank_sample(success: bool) -> AudioStreamWAV:
	var duration := CRANK_TIME if success else 0.42
	var frames := PackedByteArray()
	frames.resize(roundi(duration * RATE) * 2)
	var whine_phase := 0.0
	var crank_phase := 0.0
	var noise_low := 0.0
	for i in frames.size() / 2:
		var t := float(i) / RATE
		var compression := 0.62 + 0.38 * sin(crank_phase * TAU)
		whine_phase += (320 + 80 * compression + 100 * t) / RATE
		crank_phase += (8.0 + t * 9.0) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		noise_low = lerpf(noise_low, noise, 0.17)
		var click := exp(-t * 95) + exp(-absf(t - 0.055) * 190) * 0.4
		var engaged := smoothstep(0.06, 0.13, t) * (1.0 - smoothstep(0.78, 0.96, t))
		var starter_motor := (sin(TAU * whine_phase) * 0.12 + sin(TAU * whine_phase * 1.99) * 0.05 + noise_low * 0.27) * (0.56 + compression * 0.44)
		var firing_envelope := exp(-fposmod((t - 0.69) * (22.0 + 26.0 * t), 1.0) * 7.5)
		var catch_motor := (sin(TAU * t * (39 + t * 25)) * 0.26 + firing_envelope * (0.35 + noise_low * 0.6))
		catch_motor *= smoothstep(0.67, 1.02, t) * (1.0 - smoothstep(1.05, CRANK_TIME, t))
		var sample := click * (noise * 0.41 + sin(TAU * t * 145) * 0.16)
		if success:
			sample += starter_motor * engaged + catch_motor
		else:
			sample += exp(-absf(t - 0.21) * 75) * noise_low * 0.53
		frames.encode_s16(i * 2, roundi(clampf(sample, -1.0, 1.0) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = frames
	return wav

func _exit_tree() -> void:
	playback = null
