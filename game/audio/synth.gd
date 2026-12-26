extends RefCounted
## Pure deterministic zero-allocation WAV synthesizer (24000 Hz, 16-bit signed PCM).
## Pre-bakes all legacy and extended combat/UI cues with local RNG seeds so global RNG is never touched.

const Siege := preload("res://audio/siege.gd")
const MIX_RATE := 24000
const FORMAT := AudioStreamWAV.FORMAT_16_BITS
const MAX_PCM := 32767
const SILENCE_THRESHOLD_RAW := 500

const LEGACY_CUES: PackedStringArray = [
	"bolt",
	"pierce",
	"cannon",
	"spark",
	"jump",
	"coin",
	"boom",
	"rain",
	"hit",
	"evolve",
	"start",
	"end",
]

const NEW_CUES: PackedStringArray = [
	"shell",
	"flash",
	"laser",
	"gallop",
	"mortar",
	"element",
	"award",
	"slash",
]

const CUE_IDS: PackedStringArray = [
	"bolt",
	"pierce",
	"cannon",
	"spark",
	"jump",
	"coin",
	"boom",
	"rain",
	"hit",
	"evolve",
	"start",
	"end",
	"shell",
	"flash",
	"laser",
	"gallop",
	"mortar",
	"element",
	"award",
	"slash",
	"core_hit",
	"core_low",
	"core_lost",
	"level_up",
	"round_start",
	"round_won",
	"edict_charge",
	"edict_strike",
	"giant_step",
	"giant_strike",
	"giant_fall",
	"wing_shot",
	"swap",
	"bow_draw",
	"bow_shot",
	"gun_shot",
	"gun_whistle",
	"gun_impact",
	"ram_charge",
	"ram_clang",
	"shatter",
	"thrust",
	"stamp",
]


static func cue_ids() -> PackedStringArray:
	return PackedStringArray(CUE_IDS)


static func build_bank() -> Dictionary:
	var bank := {}
	# Legacy 12 cues (preserved parameters & gain staging)
	bank["cannon"] = [_sweep(275.0, 43.0, 0.24), -15.0]
	bank["spark"] = [_sweep(1320.0, 119.0, 0.16), -16.0]
	bank["jump"] = [_sweep(270.0, 640.0, 0.13), -17.0]
	bank["coin"] = [_texture("coin", 0.32), -14.0]
	bank["boom"] = [_texture("boom", 0.50), -11.0]
	bank["rain"] = [_texture("rain", 0.45), -14.0]
	for item in [
		["bolt", 680.0, 130.0, 0.11, -20.0],
		["pierce", 1400.0, 200.0, 0.19, -18.0],
		["hit", 190.0, 41.0, 0.29, -11.0],
		["evolve", 118.0, 1570.0, 0.46, -14.0],
		["start", 560.0, 850.0, 0.083, -14.0],
		["end", 380.0, 68.0, 0.42, -12.0],
	]:
		bank[item[0]] = [_sweep(item[1], item[2], item[3]), item[4]]

	# Extended 7 cues for merged & upcoming modules
	bank["shell"] = [_synth_shell(0.28), -12.0]
	bank["flash"] = [_synth_flash(0.34), -13.0]
	bank["laser"] = [_synth_laser(0.22), -16.0]
	bank["slash"] = [_synth_slash(0.2), -17.0]
	bank["gallop"] = [_synth_gallop(0.24), -14.0]
	bank["mortar"] = [_synth_mortar(0.48), -10.0]
	bank["stamp"] = [_synth_stamp(0.30), -13.0]
	bank["element"] = [_synth_element(0.38), -14.0]
	bank["award"] = [_synth_award(0.42), -13.0]
	bank.merge(Siege.build())
	return bank


static func validate_wave(wave: AudioStreamWAV) -> Dictionary:
	if wave == null:
		return {
			"valid": false,
			"format": -1,
			"mix_rate": 0,
			"byte_count": 0,
			"sample_count": 0,
			"duration": 0.0,
			"peak_raw": 0,
			"peak_amplitude": 0.0,
			"rms": 0.0,
			"non_silent": false,
			"bounded": false,
		}
	var bytes := wave.data
	var byte_count := bytes.size()
	var even_bytes := (byte_count % 2) == 0
	var sample_count := byte_count / 2
	var peak_raw := 0
	var bounded := true
	var sum_sq := 0.0
	for i in sample_count:
		var s := bytes.decode_s16(i * 2)
		if s < -MAX_PCM or s > MAX_PCM:
			bounded = false
		var a := absi(s)
		if a > peak_raw:
			peak_raw = a
		var norm := float(s) / float(MAX_PCM)
		sum_sq += norm * norm
	var peak_amp := float(peak_raw) / float(MAX_PCM)
	var rms := sqrt(sum_sq / float(sample_count)) if sample_count > 0 else 0.0
	var non_silent := peak_raw >= SILENCE_THRESHOLD_RAW
	var ok := (
		wave.format == FORMAT
		and wave.mix_rate == MIX_RATE
		and even_bytes
		and sample_count > 0
		and non_silent
		and bounded
	)
	return {
		"valid": ok,
		"format": wave.format,
		"mix_rate": wave.mix_rate,
		"byte_count": byte_count,
		"sample_count": sample_count,
		"duration": float(sample_count) / float(maxi(1, wave.mix_rate)),
		"peak_raw": peak_raw,
		"peak_amplitude": peak_amp,
		"rms": rms,
		"non_silent": non_silent,
		"bounded": bounded,
	}


static func _new_wave(seconds: float) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = FORMAT
	wave.mix_rate = MIX_RATE
	var count := maxi(1, int(seconds * MIX_RATE))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	wave.data = bytes
	return wave


static func _encode_sample(bytes: PackedByteArray, index: int, value: float) -> void:
	var scaled := clampi(int(roundf(clampf(value, -1.0, 1.0) * 31000.0)), -MAX_PCM, MAX_PCM)
	bytes.encode_s16(index * 2, scaled)


static func _sweep(from_hz: float, to_hz: float, seconds: float) -> AudioStreamWAV:
	var wave := AudioStreamWAV.new()
	wave.format = FORMAT
	wave.mix_rate = MIX_RATE
	var count := maxi(1, int(seconds * MIX_RATE))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var phase := 0.0
	for i in count:
		var f := float(i) / float(count)
		phase += TAU * lerpf(from_hz, to_hz, sqrt(f)) / float(MIX_RATE)
		var pulse := sin(phase) * 0.72 + sin(phase * 2.14) * 0.23
		var env := minf(f * 45.0, 1.0) * (1.0 - f) * (1.0 - f)
		var raw := clampi(int(pulse * 30000.0 * env), -MAX_PCM, MAX_PCM)
		bytes.encode_s16(i * 2, raw)
	wave.data = bytes
	return wave


static func _texture(id: String, seconds: float) -> AudioStreamWAV:
	# Local RNG keeps synthesis independent of wave and combat randomness.
	var noise := RandomNumberGenerator.new()
	noise.seed = 492
	var wave := AudioStreamWAV.new()
	wave.format = FORMAT
	wave.mix_rate = MIX_RATE
	var count := maxi(1, int(seconds * MIX_RATE))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var low := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := t / seconds
		var sample := noise.randf_range(-1.0, 1.0)
		low = lerpf(low, sample, 0.09)
		match id:
			"coin":
				var age := t if t < 0.11 else t - 0.11
				sample = (0.53 * sin(11630.0 * age) + 0.29 * sin(17280.0 * age) + 0.14 * sample) * exp(-21.0 * age)
			"boom":
				sample = low * 1.6 + sin(450.0 * t - 300.0 * t * t) * 0.53 + sample * 0.15
			"rain":
				sample = (sample - low) * (0.44 + 0.27 * cos(59.0 * t))
		var volume := minf(t * 540.0, 1.0) * (1.0 - f)
		var raw := clampi(int(31000.0 * clampf(sample * volume, -1.0, 1.0)), -MAX_PCM, MAX_PCM)
		bytes.encode_s16(i * 2, raw)
	wave.data = bytes
	return wave


static func _synth_shell(seconds: float) -> AudioStreamWAV:
	# Crisp metallic shell crack for ReturnUnit / 熙 / 雨 armor break.
	var rng := RandomNumberGenerator.new()
	rng.seed = 701
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	var low := 0.0
	var ph1 := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.16)
		var high := white - low
		var sag := 1.0 - 0.16 * f
		ph1 += TAU * (980.0 * sag) / float(MIX_RATE)
		ph2 += TAU * (1545.0 * sag) / float(MIX_RATE)
		ph3 += TAU * (2460.0 * sag) / float(MIX_RATE)
		var crack := high * exp(-72.0 * t) * 0.85
		var ring := (0.44 * sin(ph1) + 0.30 * sin(ph2) + 0.20 * sin(ph3)) * exp(-13.5 * t)
		var shard := 0.0
		if t >= 0.055:
			var st := t - 0.055
			shard = (0.40 * high + 0.32 * sin(TAU * 1890.0 * st)) * exp(-28.0 * st)
		var env := minf(t * 900.0, 1.0) * (1.0 - f * f)
		_encode_sample(bytes, i, (crack + ring + shard) * env)
	wave.data = bytes
	return wave


static func _synth_flash(seconds: float) -> AudioStreamWAV:
	# Bright rising sweep + harmonic shimmer for FlashGate 「门→闪」.
	var rng := RandomNumberGenerator.new()
	rng.seed = 702
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	var low := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.20)
		var air := white - low
		var freq := lerpf(420.0, 2240.0, pow(f, 0.72))
		phase += TAU * freq / float(MIX_RATE)
		var sweep := 0.50 * sin(phase) + 0.26 * sin(phase * 1.5) + 0.18 * sin(phase * 2.0)
		var shimmer := (0.22 * sin(TAU * 1760.0 * t) + 0.16 * sin(TAU * 2637.0 * t)) * (0.5 + 0.5 * sin(TAU * 19.0 * t))
		var sparkle := air * 0.22 * exp(-18.0 * absf(t - 0.09))
		var env := minf(t * 280.0, 1.0) * pow(1.0 - f, 1.35)
		_encode_sample(bytes, i, (sweep + shimmer + sparkle) * env)
	wave.data = bytes
	return wave


static func _synth_laser(seconds: float) -> AudioStreamWAV:
	# Focused high-energy beam hum for 光 / 車.
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	var phase := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		var freq := lerpf(640.0, 440.0, f * f)
		phase += TAU * freq / float(MIX_RATE)
		var body := (
			0.48 * sin(phase)
			+ 0.24 * sin(phase * 2.0)
			+ 0.15 * sin(phase * 3.0)
			+ 0.08 * sin(phase * 4.0)
		)
		var pulse := 0.82 + 0.18 * sin(TAU * 38.0 * t)
		var zap := 0.35 * sin(TAU * lerpf(2100.0, 700.0, minf(t / 0.03, 1.0)) * t) * exp(-85.0 * t)
		var env := minf(t * 600.0, 1.0) * pow(1.0 - f, 1.15)
		_encode_sample(bytes, i, (body * pulse + zap) * env)
	wave.data = bytes
	return wave


static func _synth_slash(seconds: float) -> AudioStreamWAV:
	# A sword of 車 cuts the air: a rush of noise that falls in pitch, and a short ring of the blade.
	var rng := RandomNumberGenerator.new()
	rng.seed = 731
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	var band := 0.0
	var low := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		# Band-passed noise. Its middle falls while the blade slows down.
		var reach := lerpf(0.62, 0.12, sqrt(f))
		band += reach * (rng.randf_range(-1.0, 1.0) - band)
		low += reach * 0.3 * (band - low)
		var rush := (band - low) * 1.5 * sin(PI * pow(f, 0.45))
		var ring := (0.16 * sin(TAU * 2310.0 * t) + 0.1 * sin(TAU * 3470.0 * t)) * exp(-26.0 * t)
		_encode_sample(bytes, i, (rush + ring) * minf(t * 500.0, 1.0) * pow(1.0 - f, 0.8))
	wave.data = bytes
	return wave


static func _synth_gallop(seconds: float) -> AudioStreamWAV:
	# Punchy double-beat percussive burst for 馬.
	var rng := RandomNumberGenerator.new()
	rng.seed = 704
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	var low := 0.0
	var ph_a := 0.0
	var ph_b := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.22)
		var click := white - low
		var sample := 0.0
		# Beat 1 at t = 0.0
		var fa := lerpf(230.0, 68.0, minf(t / 0.08, 1.0))
		ph_a += TAU * fa / float(MIX_RATE)
		sample += (0.72 * sin(ph_a) + 0.24 * click * exp(-90.0 * t)) * exp(-24.0 * t)
		# Beat 2 at t = 0.092s
		if t >= 0.092:
			var t2 := t - 0.092
			var fb := lerpf(260.0, 76.0, minf(t2 / 0.085, 1.0))
			ph_b += TAU * fb / float(MIX_RATE)
			sample += (0.82 * sin(ph_b) + 0.28 * click * exp(-95.0 * t2)) * exp(-22.0 * t2)
		var env := minf(t * 700.0, 1.0) * (1.0 - pow(f, 3.0))
		_encode_sample(bytes, i, sample * env)
	wave.data = bytes
	return wave


static func _synth_mortar(seconds: float) -> AudioStreamWAV:
	# Deep low-end thump + filtered tail for 炮.
	var rng := RandomNumberGenerator.new()
	rng.seed = 705
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	var low := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.065)
		var freq := lerpf(160.0, 36.0, pow(f, 0.45))
		phase += TAU * freq / float(MIX_RATE)
		var thump := 0.78 * sin(phase) * exp(-5.8 * t)
		var punch := 0.28 * sin(phase * 2.0) * exp(-26.0 * t)
		var rumble := low * 1.35 * exp(-3.4 * t)
		var crack := (white - low) * 0.22 * exp(-55.0 * t)
		var env := minf(t * 480.0, 1.0) * (1.0 - f * f)
		_encode_sample(bytes, i, (thump + punch + rumble + crack) * env)
	wave.data = bytes
	return wave


static func _synth_stamp(seconds: float) -> AudioStreamWAV:
	# The foot of 象: a short thud and stone that settles. It comes twice a second, so no long tail.
	var rng := RandomNumberGenerator.new()
	rng.seed = 812
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	var low := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.12)
		phase += TAU * lerpf(118.0, 44.0, pow(f, 0.35)) / float(MIX_RATE)
		var thud := 0.85 * sin(phase) * exp(-11.0 * t)
		var stone := low * 1.1 * exp(-16.0 * t) * (0.6 + 0.4 * sin(t * 190.0))
		_encode_sample(bytes, i, (thud + stone) * minf(t * 600.0, 1.0) * (1.0 - f * f))
	wave.data = bytes
	return wave


static func _synth_element(seconds: float) -> AudioStreamWAV:
	# Clean resonant pentatonic bell chord for 五行 switching.
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		var c5 := sin(TAU * 523.25 * t) * 0.36 * exp(-6.8 * t)
		var e5 := sin(TAU * 659.25 * t) * 0.28 * exp(-7.6 * t)
		var g5 := sin(TAU * 783.99 * t) * 0.24 * exp(-8.5 * t)
		var overtone := sin(TAU * 1567.98 * t) * 0.16 * exp(-18.0 * t)
		var strike := sin(TAU * 2349.32 * t) * 0.14 * exp(-55.0 * t)
		var env := minf(t * 420.0, 1.0) * (1.0 - pow(f, 3.0))
		_encode_sample(bytes, i, (c5 + e5 + g5 + overtone + strike) * env)
	wave.data = bytes
	return wave


static func _synth_award(seconds: float) -> AudioStreamWAV:
	# Distinct bright two-note ascending chime for unlocking awards (e.g. 有来有回).
	var wave := _new_wave(seconds)
	var bytes := wave.data
	var count := bytes.size() / 2
	const SPLIT := 0.125
	for i in count:
		var t := float(i) / float(MIX_RATE)
		var f := float(i) / float(count)
		var note1 := (
			0.44 * sin(TAU * 659.25 * t)
			+ 0.22 * sin(TAU * 1318.51 * t)
			+ 0.10 * sin(TAU * 1977.76 * t)
		) * exp(-13.5 * t)
		var note2 := 0.0
		if t >= SPLIT:
			var t2 := t - SPLIT
			var attack2 := minf(t2 * 520.0, 1.0)
			note2 = (
				0.48 * sin(TAU * 987.77 * t2)
				+ 0.26 * sin(TAU * 1479.98 * t2)
				+ 0.16 * sin(TAU * 1975.53 * t2)
			) * attack2 * exp(-8.2 * t2)
		var env := minf(t * 520.0, 1.0) * (1.0 - pow(f, 3.0))
		_encode_sample(bytes, i, (note1 + note2) * env)
	wave.data = bytes
	return wave
