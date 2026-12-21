extends SceneTree
## 効果音の wav を assets/sounds/ に書き出す（0048）。音を直したらこれを動かし、そのあと --import する。
##   godot --headless --path . --script res://tools/make_sounds.gd
##   godot --headless --path . --import
## 名前は Audio.SOUNDS とそろえる（テストは Audio.SOUNDS の名前の wav があることだけを確かめるので、ここで音を足したら Audio.SOUNDS にも足す）。
## Autoload の Audio も動くので、wav がまだないと読めないというエラーが出る。clone 直後で .godot がないときは
## Identifier "Rules" not declared と Failed to instantiate an autoload も出る。どちらも wav の書き出しはできる。

const DIR := "res://assets/sounds"
const MIX_RATE := 22050
## 鳴らす音量。今までの起動時に作っていた音と同じ。
const AMPLITUDE := 0.3
## 終わりの切れ目でプツッと鳴らないように、最後のこの秒数で 0 まで下げる。
const FADE_OUT := 0.01

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	# 何度動かしても同じ wav になるように seed を固定する。
	_rng.seed = 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var sounds := {
		# 壊す音: 木は軽く、石・銅は硬く、金・ダイヤはキラッと。
		&"break_wood": _mix([_tone(420.0, 160.0, 0.08, 0.002, 30.0, &"triangle"), _gain(_noise(0.05, 40.0, 0.6), 0.5)]),
		&"break_stone": _mix([_noise(0.14, 18.0, 0.3), _tone(150.0, 55.0, 0.13, 0.002, 14.0, &"square", 0.5)]),
		&"break_copper": _mix([_gain(_noise(0.12, 20.0, 0.3), 0.8), _tone(130.0, 60.0, 0.1, 0.002, 16.0, &"square", 0.5),
			_gain(_bell(880.0, 0.3), 0.45)]),
		&"break_gold": _mix([_gain(_noise(0.08, 28.0, 0.4), 0.6),
			_gain(_notes([988.0, 1319.0], 0.055, &"pulse25", 0.1), 0.6)]),
		&"break_diamond": _mix([_gain(_noise(0.08, 28.0, 0.5), 0.6),
			_gain(_echo(_notes([1568.0, 2093.0, 2637.0], 0.04, &"triangle", 0.06), 0.09, 0.35, 2), 0.7)]),
		# フェーズクリア（0105）: 短いファンファーレ。2声で駆け上がって高いドを伸ばし、低音で支え、鐘のきらめきと山びこで広げる。
		# ノイズは使わない（後ろの音の乱数を変えないため）。
		&"phase_clear": _mix([
			_echo(_mix([_notes([523.0, 659.0, 784.0], 0.07, &"pulse25", 0.05), _delay(_vibrato_note(1047.0, 0.45, &"pulse25"), 0.21)]), 0.08, 0.3, 1),
			_gain(_mix([_notes([392.0, 523.0, 659.0], 0.07, &"square", 0.05), _delay(_tone(784.0, 784.0, 0.45, 0.004, 3.0, &"square"), 0.21)]), 0.35),
			_gain(_mix([_tone(131.0, 131.0, 0.21, 0.003, 2.0, &"triangle"), _delay(_tone(65.4, 65.4, 0.5, 0.004, 2.5, &"triangle"), 0.21)]), 0.8),
			_delay(_gain(_chord([523.0, 659.0, 784.0, 1047.0], 0.45), 0.5), 0.21),
			_delay(_gain(_bell(2093.0, 0.5), 0.35), 0.21)]),
		&"game_over": _mix([_notes([392.0, 330.0], 0.18, &"triangle", 0.4),
			_delay(_tone(262.0, 220.0, 0.6, 0.004, 4.0, &"triangle"), 0.36),
			_gain(_notes([98.0, 82.0, 65.0], 0.2, &"square", 0.5), 0.25)]),
		# ボタンを押した音と乗った音（0099）。ほかの効果音にそろえた三角波の「ポロン」と、小さく短い高い音。
		&"menu_select": _notes([784.0, 1047.0], 0.045, &"triangle", 0.08),
		&"menu_hover": _gain(_tone(1047.0, 1047.0, 0.025, 0.002, 20.0, &"triangle"), 0.3),
		&"boom": _mix([_noise(0.55, 5.0, 0.12), _tone(110.0, 32.0, 0.45, 0.002, 5.0, &"sine")]),
		&"power": _echo(_tone(300.0, 1200.0, 0.45, 0.01, 3.0, &"square", 0.55, 14.0), 0.1, 0.35, 2),
		&"revive": _echo(_notes([392.0, 523.0, 659.0, 784.0, 1175.0], 0.07, &"pulse25", 0.2), 0.12, 0.35, 2),
		# ほかの効果音（平均 −31 dB あたり）にそろえ、そのあとのレア度の音より小さくする（#270）。
		&"pray_charge": _tone(220.0, 880.0, 0.4, 0.02, 0.5, &"triangle", 0.2),
		# ガチャで出たレア度。高いほど音が増えて長くなる。
		&"rarity_N": _notes([440.0], 0.12, &"triangle", 0.15),
		&"rarity_R": _notes([440.0, 587.0], 0.08, &"pulse25", 0.2),
		&"rarity_SR": _echo(_notes([440.0, 587.0, 740.0, 988.0], 0.07, &"pulse25", 0.2), 0.1, 0.35, 2),
		&"rarity_SSR": _mix([_echo(_notes([523.0, 659.0, 784.0, 1047.0, 1319.0, 1568.0], 0.07, &"pulse25", 0.2), 0.1, 0.35, 3),
			_delay(_gain(_chord([523.0, 659.0, 784.0, 1047.0], 0.6), 0.6), 0.42),
			_gain(_noise(0.9, 3.0, 0.8), 0.25)]),
		# 初めてのカードの大写し（0084）。きらっと駆け上がって鐘が残る。ノイズは使わない（tick の乱数を変えないため）。
		&"new_card": _mix([_notes([784.0, 988.0, 1175.0, 1568.0], 0.05, &"triangle", 0.1),
			_delay(_gain(_bell(2093.0, 0.6), 0.6), 0.2), _delay(_gain(_bell(1568.0, 0.6), 0.4), 0.2)]),
		# パーフェクト（0101）。フェーズクリアより高く速く駆け上がり、きらっと鐘を重ねる。ノイズは使わない（tick の乱数を変えないため）。
		&"perfect": _mix([_echo(_notes([784.0, 988.0, 1175.0, 1568.0, 1976.0, 2349.0], 0.05, &"pulse25", 0.15), 0.09, 0.35, 2),
			_delay(_gain(_chord([1047.0, 1319.0, 1568.0, 2093.0], 0.5), 0.5), 0.3), _delay(_gain(_bell(3136.0, 0.6), 0.4), 0.3)]),
		# 時間切れの警告。時計のカチッ: 高く短い音に乾いたノイズを重ねる。
		# 最後に置く（ノイズの乱数を使うので、前に置くとほかの音が変わる）。
		&"tick": _mix([_tone(2000.0, 1700.0, 0.03, 0.001, 30.0, &"square", 0.5), _gain(_noise(0.02, 50.0, 0.9), 0.5)]),
		# 素材が焚き火に着いた（0076）。小さく「ボッ」。高さは鳴らすときに素材で変える。たくさん鳴るので小さめ。
		&"feed": _gain(_mix([_noise(0.09, 22.0, 0.5), _tone(200.0, 90.0, 0.08, 0.002, 22.0, &"triangle")]), 0.55),
		# 炎が金・虹に入った（0076）。上がっていく音に燃える音を重ねる。虹は高く鳴らす。
		&"blaze": _mix([_echo(_tone(330.0, 1320.0, 0.32, 0.01, 4.0, &"triangle"), 0.08, 0.3, 2), _gain(_noise(0.4, 6.0, 0.4), 0.4)]),
		# カードを押した音と乗った音（0099）。カードを置く「パタッ」と、紙をこする「シュッ」。ボタンと聞き分けられるよう音の高さを持たせない。
		&"card_select": _mix([_gain(_noise(0.05, 25.0, 0.5), 0.5), _delay(_gain(_tone(220.0, 160.0, 0.06, 0.002, 18.0, &"triangle"), 0.6), 0.02)]),
		&"card_hover": _gain(_noise(0.04, 30.0, 0.35), 0.3),
		# 硬いブロックが壊れた（0138）。石より低く重い「ゴロッ」。ノイズを使うので最後に置く（前に置くとほかの音が変わる）。
		&"break_hard": _mix([_noise(0.28, 9.0, 0.15), _tone(95.0, 32.0, 0.26, 0.002, 8.0, &"square", 0.5),
			_gain(_tone(60.0, 28.0, 0.3, 0.003, 6.0, &"sine"), 0.8)]),
	}
	for sound: StringName in sounds:
		var path := "%s/%s.wav" % [DIR, sound]
		var error := _to_stream(sounds[sound]).save_to_wav(path)
		if error != OK:
			push_error("could not write %s (%d)" % [path, error])
	print("make_sounds: wrote %d sounds" % sounds.size())
	quit()


## from_hz から to_hz へ高さを動かす音。attack 秒で立ち上げ（頭のプツッを防ぐ）、decay で消える。
func _tone(from_hz: float, to_hz: float, duration: float, attack: float, decay: float, wave: StringName,
		volume := 1.0, vibrato_hz := 0.0) -> PackedFloat32Array:
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		var hz := lerpf(from_hz, to_hz, t)
		if vibrato_hz > 0.0:
			hz *= 1.0 + 0.02 * sin(TAU * vibrato_hz * i / MIX_RATE)
		phase = fmod(phase + hz / MIX_RATE, 1.0)
		var envelope := minf(1.0, float(i) / maxf(1.0, attack * MIX_RATE)) * exp(-decay * t)
		samples[i] = _wave(wave, phase) * envelope * volume
	return samples


func _wave(wave: StringName, phase: float) -> float:
	match wave:
		&"square":
			return 1.0 if phase < 0.5 else -1.0
		&"pulse25":
			return 1.0 if phase < 0.25 else -1.0
		&"triangle":
			return 4.0 * absf(phase - 0.5) - 1.0
	return sin(TAU * phase)


## 低い周波数ほど smoothing を小さくする（粒の荒いノイズ）。
func _noise(duration: float, decay: float, smoothing: float) -> PackedFloat32Array:
	var count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var smoothed := 0.0
	for i in count:
		var t := float(i) / count
		smoothed = lerpf(smoothed, _rng.randf_range(-1.0, 1.0), smoothing)
		samples[i] = smoothed * exp(-decay * t) * minf(1.0, i / 40.0)
	return samples


## 音を順に並べる。各音は tail 秒だけ余韻を伸ばして次の音と重ねる。
func _notes(frequencies: Array[float], note_duration: float, wave: StringName, tail: float) -> PackedFloat32Array:
	var parts: Array[PackedFloat32Array] = []
	for i in frequencies.size():
		var hz := frequencies[i]
		parts.append(_delay(_tone(hz, hz, note_duration + tail, 0.003, 6.0 * (1.0 + tail / note_duration), wave),
			note_duration * i))
	return _mix(parts)


func _vibrato_note(hz: float, duration: float, wave: StringName) -> PackedFloat32Array:
	return _tone(hz, hz, duration, 0.004, 3.0, wave, 1.0, 7.0)


## 金属のキンという音。整数倍からずらした倍音を重ねる。
func _bell(hz: float, duration: float) -> PackedFloat32Array:
	return _mix([_tone(hz, hz, duration, 0.001, 9.0, &"sine"), _gain(_tone(hz * 2.76, hz * 2.76, duration, 0.001, 14.0, &"sine"), 0.5)])


func _chord(frequencies: Array[float], duration: float) -> PackedFloat32Array:
	var parts: Array[PackedFloat32Array] = []
	for hz in frequencies:
		parts.append(_gain(_tone(hz, hz, duration, 0.004, 4.0, &"triangle"), 1.0 / frequencies.size()))
	return _mix(parts)


## 山びこ。delay 秒ずつ遅らせ、feedback 倍ずつ小さくして repeats 回重ねる。
func _echo(samples: PackedFloat32Array, delay: float, feedback: float, repeats: int) -> PackedFloat32Array:
	var parts: Array[PackedFloat32Array] = [samples]
	for i in range(1, repeats + 1):
		parts.append(_delay(_gain(samples, pow(feedback, i)), delay * i))
	return _mix(parts)


func _delay(samples: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(int(MIX_RATE * seconds))
	result.append_array(samples)
	return result


func _gain(samples: PackedFloat32Array, volume: float) -> PackedFloat32Array:
	var result := samples.duplicate()
	for i in result.size():
		result[i] *= volume
	return result


func _mix(parts: Array) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	for part: PackedFloat32Array in parts:
		if part.size() > samples.size():
			samples.resize(part.size())
		for i in part.size():
			samples[i] += part[i]
	return samples


## 重ねて 1 を超えた音は、割れないように全体を下げてから音量をかける。
func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 1.0
	for sample in samples:
		peak = maxf(peak, absf(sample))
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	var fade := int(MIX_RATE * FADE_OUT)
	for i in samples.size():
		var tail := minf(1.0, float(samples.size() - 1 - i) / fade)
		bytes.encode_s16(i * 2, int(samples[i] / peak * AMPLITUDE * tail * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = bytes
	return stream
