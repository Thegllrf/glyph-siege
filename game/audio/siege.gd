extends RefCounted
## Cues for the siege: the core, the edict, the giant, the wingman, and the marks between rounds.

const Kit := preload("res://audio/kit.gd")
const Foes := preload("res://audio/foes.gd")
const PEAK := 0.8


## Same shape as the bank in synth.gd: id -> [stream, volume in dB]. The cues are made side by side
## on the worker threads while the caller waits.
static func build() -> Dictionary:
	var cues := {
		"core_hit": [_core_hit, -13.0],
		"core_low": [_core_low, -11.0],
		"core_lost": [_core_lost, -7.0],
		"level_up": [_level_up, -13.0],
		"round_start": [_round_start, -11.0],
		"round_won": [_round_won, -11.0],
		"edict_charge": [_edict_charge, -14.0],
		"edict_strike": [_edict_strike, -8.0],
		"giant_step": [_giant_step, -14.0],
		"giant_strike": [_giant_strike, -10.0],
		"giant_fall": [_giant_fall, -10.0],
		"wing_shot": [_wing_shot, -24.0],
		"swap": [_swap, -15.0],
	}
	cues.merge(Foes.cues())
	var ids := cues.keys()
	var made := []
	made.resize(ids.size())
	var job := WorkerThreadPool.add_group_task(
		func(i: int) -> void: made[i] = Kit.finish(cues[ids[i]][0].call(), PEAK), ids.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(job)
	for i in ids.size():
		cues[ids[i]][0] = Kit.wave(made[i])
	return cues


static func _core_hit() -> PackedFloat32Array:
	# A hammer on thick bronze: body first, then a short dull ring.
	var out := Kit.blank(0.36)
	Kit.drum(out, 0.0, 118.0, 0.8)
	Kit.ring(out, 0.0, Vector4(311, 498, 836, 1247), Vector4(0.42, 0.36, 0.24, 0.14), Vector4(0.12, 0.09, 0.06, 0.04))
	return out


static func _core_low() -> PackedFloat32Array:
	# Two hurried gong strokes a rough semitone apart.
	var out := Kit.blank(0.85)
	Kit.gong(out, 0.0, 494.0, 0.7)
	Kit.gong(out, 0.17, 466.0, 1.0)
	Kit.drum(out, 0.0, 104.0, 0.6)
	Kit.drum(out, 0.17, 98.0, 0.8)
	return out


static func _core_lost() -> PackedFloat32Array:
	# The great gong falls, stone follows.
	var out := Kit.blank(1.9)
	Kit.great_gong(out, 0.0, 98.0, 1.0)
	Kit.drum(out, 0.0, 62.0, 1.0)
	Kit.drum(out, 0.3, 74.0, 0.6)
	Kit.drum(out, 0.52, 66.0, 0.45)
	Kit.hiss(out, 0.05, 0.9, 0.5, 90.0, 900.0, 0.08, 11)
	return out


static func _level_up() -> PackedFloat32Array:
	# A quick run up the strings: D F G A C D.
	var out := Kit.blank(0.8)
	var notes := [293.66, 349.23, 392.0, 440.0, 523.25, 587.33]
	for i in notes.size():
		Kit.pluck(out, 0.048 * i, notes[i], 0.5 + 0.1 * i, 0.4)
	Kit.steel(out, 0.24, 1174.66, 0.3)
	return out


static func _round_start() -> PackedFloat32Array:
	# Three drum strokes and the small gong on the third.
	var out := Kit.blank(1.15)
	Kit.drum(out, 0.0, 98.0, 0.6)
	Kit.rim(out, 0.1, 0.4)
	Kit.drum(out, 0.2, 98.0, 0.75)
	Kit.rim(out, 0.3, 0.5)
	Kit.drum(out, 0.4, 73.42, 1.0)
	Kit.gong(out, 0.4, 587.33, 0.55)
	return out


static func _round_won() -> PackedFloat32Array:
	# Drum and gong together, then an open fifth on the strings.
	var out := Kit.blank(1.6)
	Kit.drum(out, 0.0, 87.31, 0.9)
	Kit.drum(out, 0.14, 87.31, 0.6)
	Kit.drum(out, 0.28, 73.42, 1.0)
	Kit.gong(out, 0.28, 440.0, 0.45)
	Kit.pluck(out, 0.28, 146.83, 0.8, 0.8)
	Kit.pluck(out, 0.33, 220.0, 0.8, 0.8)
	Kit.pluck(out, 0.38, 293.66, 0.9, 0.8)
	Kit.pluck(out, 0.56, 440.0, 0.9, 0.7)
	return out


static func _edict_charge() -> PackedFloat32Array:
	# Five brush strokes for the 0.42 s of writing, under a tone that climbs until the seal lands at 0.66 s.
	var out := Kit.blank(0.66)
	for i in 5:
		Kit.hiss(out, 0.084 * i, 0.5 + 0.08 * i, 0.03, 1100.0 + 250.0 * i, 5200.0, 0.02, 20 + i)
	Kit.hiss(out, 0.0, 0.8, 0.2, 300.0, 1500.0, 0.6, 31)
	var phase := 0.0
	for i in out.size():
		var f := float(i) / out.size()
		phase += TAU * 98.0 * pow(4.0, f * f) / Kit.RATE
		out[i] += (sin(phase) + 0.5 * sin(phase * 1.5) + 0.3 * sin(phase * 2.0)) * 0.35 * f * f
	return out


static func _edict_strike() -> PackedFloat32Array:
	# The seal hits the ground: drum, blast, great gong, a rim of steel.
	var out := Kit.blank(1.35)
	Kit.ring(out, 0.0, Vector4(58, 87, 131, 196), Vector4(0.9, 0.6, 0.5, 0.35), Vector4(0.34, 0.26, 0.18, 0.12), 2.4, 0.045)
	Kit.hiss(out, 0.0, 1.5, 0.11, 120.0, 3200.0, 0.002, 41)
	Kit.hiss(out, 0.04, 0.8, 0.32, 80.0, 700.0, 0.03, 42)
	Kit.great_gong(out, 0.0, 131.0, 0.55)
	Kit.steel(out, 0.0, 988.0, 0.4)
	return out


static func _giant_step() -> PackedFloat32Array:
	# Dead weight, then the plates settle.
	var out := Kit.blank(0.42)
	Kit.ring(out, 0.0, Vector4(56, 91, 139, 203), Vector4(0.9, 0.7, 0.5, 0.3), Vector4(0.12, 0.1, 0.07, 0.05), 1.7, 0.03)
	Kit.hiss(out, 0.0, 0.7, 0.05, 90.0, 800.0, 0.003, 51)
	Kit.ring(out, 0.09, Vector4(287, 463, 742, 1130), Vector4(0.1, 0.09, 0.07, 0.05), Vector4(0.07, 0.05, 0.04, 0.03))
	return out


static func _giant_strike() -> PackedFloat32Array:
	# An iron slab swung into stone.
	var out := Kit.blank(0.85)
	Kit.ring(out, 0.0, Vector4(64, 103, 158, 231), Vector4(0.9, 0.7, 0.55, 0.35), Vector4(0.2, 0.16, 0.12, 0.08), 2.1, 0.035)
	Kit.hiss(out, 0.0, 1.2, 0.08, 150.0, 2600.0, 0.002, 61)
	Kit.ring(out, 0.0, Vector4(218, 351, 573, 921), Vector4(0.35, 0.32, 0.26, 0.18), Vector4(0.22, 0.17, 0.12, 0.08), 0.97, 0.05)
	Kit.hiss(out, 0.12, 0.45, 0.16, 200.0, 1800.0, 0.02, 62)
	return out


static func _giant_fall() -> PackedFloat32Array:
	# A groan, then plates of falling pitch hit the ground at uneven times.
	var out := Kit.blank(1.75)
	Kit.hiss(out, 0.0, 1.0, 0.55, 70.0, 520.0, 0.25, 71)
	var at := 0.06
	for i in 7:
		var size := 1.0 - 0.09 * i
		Kit.drum(out, at, 70.0 + 13.0 * ((i * 3) % 5), 0.9 * size)
		Kit.ring(out, at, (1.0 + 0.17 * ((i * 2) % 7)) * Vector4(243, 389, 640, 1015), 0.3 * size * Vector4(0.8, 0.7, 0.5, 0.35), Vector4(0.13, 0.1, 0.07, 0.05))
		at += 0.11 + 0.05 * ((i * 5) % 4)
	Kit.hiss(out, 0.5, 0.5, 0.4, 500.0, 2600.0, 0.1, 72)
	return out


static func _wing_shot() -> PackedFloat32Array:
	# A dry tick, it is heard several times a second.
	var out := Kit.blank(0.08)
	Kit.ring(out, 0.0, Vector4(880, 1420, 2210, 3100), Vector4(0.6, 0.4, 0.2, 0.1), Vector4(0.018, 0.014, 0.01, 0.007), 1.5, 0.008)
	return out


static func _swap() -> PackedFloat32Array:
	# A ratchet that quickens and locks.
	var out := Kit.blank(0.36)
	Kit.rim(out, 0.0, 0.5)
	Kit.rim(out, 0.075, 0.6)
	Kit.rim(out, 0.135, 0.7)
	Kit.rim(out, 0.18, 0.8)
	Kit.steel(out, 0.235, 740.0, 0.8)
	Kit.drum(out, 0.235, 150.0, 0.6)
	return out
