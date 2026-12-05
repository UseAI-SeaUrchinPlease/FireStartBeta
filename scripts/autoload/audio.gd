extends Node

const MIX_RATE := 22050
const POOL_SIZE := 8
const AMPLITUDE := 0.3

var _streams: Dictionary[StringName, AudioStreamWAV] = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	# 一時停止中に押したボタンの音も鳴らす。
	process_mode = Node.PROCESS_MODE_ALWAYS
	_streams[&"break"] = _to_stream(_mix(_noise(0.12, 18.0), _sweep(140.0, 60.0, 0.14, 12.0, false)))
	_streams[&"phase_clear"] = _to_stream(_notes([523.0, 659.0, 784.0, 1047.0], 0.1, true))
	_streams[&"game_over"] = _to_stream(_notes([392.0, 330.0, 262.0], 0.16, false))
	_streams[&"menu_select"] = _to_stream(_sweep(600.0, 900.0, 0.08, 15.0, true))
	_streams[&"boom"] = _to_stream(_mix(_noise(0.45, 5.0), _sweep(110.0, 40.0, 0.4, 5.0, true)))
	_streams[&"power"] = _to_stream(_sweep(300.0, 1200.0, 0.5, 3.0, true))
	_streams[&"revive"] = _to_stream(_notes([392.0, 523.0, 659.0, 880.0, 1175.0], 0.07, false))
	# ガチャで出たレア度（試作の音の高さ）。
	_streams[&"rarity_N"] = _to_stream(_notes([440.0], 0.12, false))
	_streams[&"rarity_R"] = _to_stream(_notes([440.0, 587.0], 0.08, false))
	_streams[&"rarity_SR"] = _to_stream(_notes([440.0, 587.0, 740.0, 988.0], 0.07, false))
	_streams[&"rarity_SSR"] = _to_stream(_mix(_notes([523.0, 659.0, 784.0, 1047.0, 1319.0, 1568.0], 0.07, false), _noise(0.6, 4.0)))
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func play(sound: StringName) -> void:
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	player.stream = _streams[sound]
	player.play()


func _sweep(from_hz: float, to_hz: float, duration: float, decay: float, square: bool) -> PackedFloat32Array:
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, t) / MIX_RATE
		var wave := signf(sin(phase)) if square else sin(phase)
		samples[i] = wave * exp(-decay * t)
	return samples


func _noise(duration: float, decay: float) -> PackedFloat32Array:
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var smoothed := 0.0
	for i in count:
		var t := float(i) / count
		smoothed = lerpf(smoothed, rng.randf_range(-1.0, 1.0), 0.35)
		samples[i] = smoothed * exp(-decay * t)
	return samples


func _notes(frequencies: Array[float], note_duration: float, square: bool) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	for hz in frequencies:
		samples.append_array(_sweep(hz, hz, note_duration, 6.0, square))
	return samples


func _mix(a: PackedFloat32Array, b: PackedFloat32Array) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(maxi(a.size(), b.size()))
	for i in samples.size():
		var value := 0.0
		if i < a.size():
			value += a[i]
		if i < b.size():
			value += b[i]
		samples[i] = value
	return samples


func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * AMPLITUDE * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream
