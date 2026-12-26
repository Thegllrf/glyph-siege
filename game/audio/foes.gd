extends RefCounted
## Cues of the enemies with a craft of their own, of a breaking character and of the spear.
## Built together with the cues in siege.gd. `gun_` is 「砲」, `bow_` is 「弩」, `ram_` is 「冲」.

const Kit := preload("res://audio/kit.gd")


static func cues() -> Dictionary:
	return {
		"bow_draw": [_bow_draw, -21.0],
		"bow_shot": [_bow_shot, -16.0],
		"gun_shot": [_gun_shot, -14.0],
		"gun_whistle": [_gun_whistle, -23.0],
		"gun_impact": [_gun_impact, -13.0],
		"ram_charge": [_ram_charge, -14.0],
		"ram_clang": [_ram_clang, -17.0],
		"shatter": [_shatter, -19.0],
		"thrust": [_thrust, -18.0],
	}


static func _bow_draw() -> PackedFloat32Array:
	# A ratchet that quickens over a creaking string, then the catch. Shorter than the 0.8 s of aiming.
	var out := Kit.blank(0.56)
	var at := 0.0
	for i in 5:
		Kit.rim(out, at, 0.35 + 0.09 * i)
		at += 0.13 - 0.02 * i
	Kit.block(out, 0.49, 0.6)
	var phase := 0.0
	var grain := 0.0
	for i in out.size():
		var f := float(i) / out.size()
		phase += TAU * lerpf(118.0, 196.0, f) / Kit.RATE
		grain += TAU * lerpf(24.0, 52.0, f) / Kit.RATE
		var creak := pow(0.5 + 0.5 * sin(grain), 6.0)
		out[i] += (sin(phase) + 0.6 * sin(phase * 3.0) + 0.4 * sin(phase * 5.0)) * creak * 0.3 * sin(PI * minf(1.0, f * 1.15))
	return out


static func _bow_shot() -> PackedFloat32Array:
	# The catch, a heavy string, the bolt in the air.
	var out := Kit.blank(0.42)
	Kit.block(out, 0.0, 0.5)
	Kit.pluck(out, 0.004, 110.0, 1.0, 0.16)
	Kit.pluck(out, 0.004, 164.81, 0.5, 0.1)
	Kit.hiss(out, 0.01, 0.8, 0.07, 900.0, 4800.0, 0.02, 81)
	return out


static func _gun_shot() -> PackedFloat32Array:
	# A hollow tube coughs. Drier and higher than the player's own cannon.
	var out := Kit.blank(0.5)
	Kit.ring(out, 0.0, Vector4(98, 197, 352, 548), Vector4(0.9, 0.55, 0.35, 0.2), Vector4(0.12, 0.09, 0.05, 0.03), 2.0, 0.03)
	Kit.hiss(out, 0.0, 0.9, 0.035, 180.0, 2200.0, 0.002, 82)
	Kit.ring(out, 0.012, Vector4(392, 627, 981, 1490), Vector4(0.14, 0.12, 0.08, 0.05), Vector4(0.11, 0.08, 0.05, 0.03))
	return out


static func _gun_whistle() -> PackedFloat32Array:
	# The second half of the flight, 0.6 s: the pitch falls and the shell comes closer.
	var out := Kit.blank(0.6)
	var phase := 0.0
	for i in out.size():
		var f := float(i) / out.size()
		phase += TAU * 1720.0 * pow(0.38, f) * (1.0 + 0.006 * sin(TAU * 21.0 * f)) / Kit.RATE
		out[i] = (sin(phase) + 0.22 * sin(phase * 2.0)) * f * f * minf(1.0, i / 240.0)
	Kit.hiss(out, 0.0, 0.5, 0.05, 700.0, 3200.0, 0.55, 83)
	return out


static func _gun_impact() -> PackedFloat32Array:
	# Earth and iron, then a few splinters come down.
	var out := Kit.blank(0.72)
	Kit.ring(out, 0.0, Vector4(71, 114, 174, 262), Vector4(0.9, 0.65, 0.45, 0.3), Vector4(0.16, 0.13, 0.09, 0.06), 2.3, 0.035)
	Kit.hiss(out, 0.0, 1.2, 0.07, 130.0, 2600.0, 0.002, 84)
	Kit.hiss(out, 0.06, 0.4, 0.14, 300.0, 1900.0, 0.03, 85)
	for i in 5:
		Kit.rim(out, 0.17 + 0.07 * i + 0.02 * ((i * 3) % 4), 0.22 - 0.03 * i)
	return out


static func _ram_charge() -> PackedFloat32Array:
	# An ox horn swells while the ram braces for 0.8 s, a drum as it breaks loose.
	var out := Kit.blank(1.1)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / Kit.RATE
		var f := minf(1.0, t / 0.8)
		phase += TAU * lerpf(87.3, 130.8, f * f) / Kit.RATE
		var flutter := 0.8 + 0.2 * sin(TAU * 23.0 * t)
		var voice := sin(phase) + 0.7 * sin(phase * 2.0) + 0.55 * sin(phase * 3.0) + 0.35 * sin(phase * 4.0) + 0.2 * sin(phase * 6.0)
		out[i] = voice * 0.3 * flutter * minf(1.0, t / 0.05) * (0.35 + 0.65 * f) * exp(-maxf(0.0, t - 0.8) * 16.0)
	Kit.hiss(out, 0.25, 0.35, 0.05, 1400.0, 5200.0, 0.5, 86)
	Kit.drum(out, 0.8, 82.0, 0.9)
	return out


static func _ram_clang() -> PackedFloat32Array:
	# A shot glances off thick iron: bright, short, no weight behind it.
	var out := Kit.blank(0.32)
	Kit.steel(out, 0.0, 830.0, 0.9)
	Kit.ring(out, 0.0, Vector4(415, 1171, 1893, 2977), Vector4(0.3, 0.28, 0.2, 0.12), Vector4(0.07, 0.09, 0.06, 0.04), 0.985, 0.03)
	return out


static func _shatter() -> PackedFloat32Array:
	# Lacquered strokes snap apart: one crack and four dry pieces, each a little deeper.
	var out := Kit.blank(0.26)
	Kit.hiss(out, 0.0, 0.8, 0.008, 1300.0, 6500.0, 0.001, 87)
	Kit.ring(out, 0.0, Vector4(233, 390, 610, 940), Vector4(0.55, 0.4, 0.3, 0.2), Vector4(0.03, 0.025, 0.018, 0.012), 1.5, 0.012)
	var at := 0.018
	for i in 4:
		var size := 1.0 - 0.17 * i
		Kit.ring(out, at, Vector4(1240, 1930, 2870, 4010) * (1.0 - 0.13 * ((i * 3) % 4)), size * Vector4(0.42, 0.3, 0.18, 0.1), Vector4(0.02, 0.015, 0.01, 0.006))
		at += 0.028 + 0.016 * i
	return out


static func _thrust() -> PackedFloat32Array:
	# The spear of 馬: air parts, the point rings.
	var out := Kit.blank(0.22)
	Kit.hiss(out, 0.0, 1.0, 0.03, 1100.0, 5600.0, 0.045, 88)
	Kit.steel(out, 0.045, 1397.0, 0.28)
	Kit.ring(out, 0.04, Vector4(196, 311, 494, 740), Vector4(0.3, 0.2, 0.12, 0.08), Vector4(0.03, 0.025, 0.018, 0.012), 1.4, 0.015)
	return out
