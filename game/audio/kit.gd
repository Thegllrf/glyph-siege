extends RefCounted
## Struck and plucked instruments for the siege cues and the music. A sound is a buffer of floats
## that each stroke adds to. Everything is a sum of damped partials plus filtered noise.

const RATE := 24000
const BLOCK := 48


static func blank(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	return out


## Four partials. `fade` holds the time each one needs to fall to 37 %. The pitch starts at
## `bend` times its final value and settles within about `glide` seconds.
static func ring(out: PackedFloat32Array, at: float, hz: Vector4, gain: Vector4, fade: Vector4, bend := 1.0, glide := 0.05) -> void:
	var first := int(at * RATE)
	var i := first
	var keep := Vector4(exp(-1.0 / (fade.x * RATE)), exp(-1.0 / (fade.y * RATE)), exp(-1.0 / (fade.z * RATE)), exp(-1.0 / (fade.w * RATE)))
	var real := gain
	var wave := Vector4.ZERO
	# After seven fade times a partial is 60 dB down.
	var end := mini(out.size(), first + int(7.0 * maxf(maxf(fade.x, fade.y), maxf(fade.z, fade.w)) * RATE))
	while i < end:
		var turn := hz * (TAU / RATE * (1.0 + (bend - 1.0) * exp((first - i) / (glide * RATE))))
		var along := Vector4(cos(turn.x), cos(turn.y), cos(turn.z), cos(turn.w)) * keep
		var across := Vector4(sin(turn.x), sin(turn.y), sin(turn.z), sin(turn.w)) * keep
		for k in mini(BLOCK, end - i):
			out[i] += wave.x + wave.y + wave.z + wave.w
			var turned := real * along - wave * across
			wave = real * across + wave * along
			real = turned
			i += 1


## Noise between two frequencies. It swells for `rise` seconds and then fades like a partial.
static func hiss(out: PackedFloat32Array, at: float, gain: float, fade: float, low: float, high: float, rise := 0.001, noise_seed := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	var under := 1.0 - exp(-TAU * low / RATE)
	var over := 1.0 - exp(-TAU * high / RATE)
	var keep := exp(-1.0 / (fade * RATE))
	var swell := 1.0 / (rise * RATE)
	var level := 0.0
	var held := false
	var a := 0.0
	var b := 0.0
	var first := int(at * RATE)
	for i in range(first, mini(out.size(), first + int((rise + 7.0 * fade) * RATE))):
		var white := rng.randf_range(-1.0, 1.0)
		a += (white - a) * under
		b += (white - b) * over
		if held:
			level *= keep
		else:
			level += swell
			held = level >= 1.0
		out[i] += (b - a) * level * gain


## 堂鼓. 87 Hz is the large drum, 147 Hz the small one.
static func drum(out: PackedFloat32Array, at: float, hz: float, gain: float) -> void:
	ring(out, at, hz * Vector4(1.0, 1.59, 2.14, 2.65), gain * Vector4(0.9, 0.5, 0.32, 0.2), Vector4(0.24, 0.15, 0.1, 0.07), 1.5, 0.028)
	hiss(out, at, gain * 0.5, 0.012, 300.0, 2600.0)


## Stick on the drum's wooden edge.
static func rim(out: PackedFloat32Array, at: float, gain: float) -> void:
	ring(out, at, Vector4(440, 716, 1290, 2010), gain * Vector4(0.5, 0.5, 0.35, 0.2), Vector4(0.026, 0.022, 0.015, 0.009))
	hiss(out, at, gain * 0.5, 0.005, 900.0, 6000.0)


## 梆子, a hollow wood block.
static func block(out: PackedFloat32Array, at: float, gain: float) -> void:
	ring(out, at, Vector4(1046, 1712, 2630, 3480), gain * Vector4(0.7, 0.4, 0.18, 0.1), Vector4(0.032, 0.02, 0.012, 0.008), 1.04, 0.006)


## 小锣. Its pitch climbs right after the stroke.
static func gong(out: PackedFloat32Array, at: float, hz: float, gain: float) -> void:
	ring(out, at, hz * Vector4(1.0, 1.52, 2.03, 2.74), gain * Vector4(0.5, 0.34, 0.3, 0.2), Vector4(0.42, 0.33, 0.26, 0.2), 0.86, 0.07)
	ring(out, at, hz * Vector4(3.37, 4.12, 5.23, 6.31), gain * Vector4(0.16, 0.12, 0.08, 0.05), Vector4(0.16, 0.12, 0.09, 0.06), 0.93, 0.05)
	hiss(out, at, gain * 0.2, 0.02, 1500.0, 7000.0)


## 大锣. Its pitch sinks slowly.
static func great_gong(out: PackedFloat32Array, at: float, hz: float, gain: float) -> void:
	ring(out, at, hz * Vector4(1.0, 1.48, 2.09, 2.77), gain * Vector4(0.5, 0.42, 0.34, 0.26), Vector4(0.8, 0.66, 0.52, 0.42), 1.14, 0.4)
	ring(out, at, hz * Vector4(3.52, 4.41, 5.63, 7.18), gain * Vector4(0.22, 0.17, 0.13, 0.09), Vector4(0.36, 0.3, 0.22, 0.16), 1.08, 0.3)
	hiss(out, at, gain * 0.35, 0.09, 700.0, 4200.0, 0.012)


## Struck steel, short and hard.
static func steel(out: PackedFloat32Array, at: float, hz: float, gain: float) -> void:
	ring(out, at, hz * Vector4(1.0, 1.59, 2.51, 3.52), gain * Vector4(0.42, 0.36, 0.24, 0.14), Vector4(0.1, 0.075, 0.05, 0.03))
	hiss(out, at, gain * 0.3, 0.004, 2500.0, 9000.0)


## A plucked string: eight harmonics of a string picked close to its bridge.
static func pluck(out: PackedFloat32Array, at: float, hz: float, gain: float, length := 0.5) -> void:
	for low in [1.0, 5.0]:
		var n := Vector4(low, low + 1.0, low + 2.0, low + 3.0)
		var stiff := Vector4.ONE + n * n * 0.0003
		var picked := Vector4(sin(n.x * 0.5), sin(n.y * 0.5), sin(n.z * 0.5), sin(n.w * 0.5)) / n
		var fade := Vector4.ONE * length / (Vector4.ONE + n * n * 0.09)
		ring(out, at, hz * n * stiff, gain * 1.3 * picked, fade, 1.012, 0.02)
	hiss(out, at, gain * 0.16, 0.003, 1200.0, 5000.0)


## Fades the last part to silence and scales the loudest sample to `peak`.
static func finish(out: PackedFloat32Array, peak: float, tail := 0.04) -> PackedFloat32Array:
	var loudest := 0.0001
	var closing := mini(int(tail * RATE), out.size())
	for i in closing:
		out[out.size() - 1 - i] *= float(i) / closing
	for value in out:
		loudest = maxf(loudest, absf(value))
	for i in out.size():
		out[i] *= peak / loudest
	return out


static func wave(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
