extends RefCounted
## The music as four loops on one bar grid. 0 is the calm loop for the pause between rounds, 1 to 3
## are layers: round 2 plays 1 and 2 together, round 3 plays all three.
## 112.5 beats a minute, so a sixteenth is exactly STEP samples and every loop is a whole number of bars.
##
## One string is one bar of sixteen steps. Digits count up the scale D F G A C from the root (5 is an
## octave above 0). In percussion rows a capital is an accent.

const Kit := preload("res://audio/kit.gd")
const STEP := 3200
const BAR := STEP * 16
## Samples repeated after the loop end, because the mixer looks one sample ahead.
const GUARD := 4
const SCALE := [0, 3, 5, 7, 10]
const D2 := 73.416
const D3 := 146.832

const CALM_LINE := [
	"5.......4.......", "3...........2...", "0...........2...", "3...............",
	"5.......7.......", "6.....5.....4...", "3.......2...3...", "0...............",
	"8.......7.......", "5...........4...", "6.......5...3...", "4...............",
	"3.......2.......", "0.......3...4...", "5...............", "............0...",
]
const CALM_BASS := ["0...............", "........3.......", "0...............", "........2......."]
const CALM_BEAT := ["x..x....o.......", "........o.....o."]

const MARCH_LINE := [
	"5..4..3.2...3...", "5.....7...6.5...", "3..4..5.4...2...", "0.......3..23...",
	"5..4..3.2...3...", "5.....8...7.6...", "7..6..5.3...4...", "5...........5.5.",
	"8..8..7.8...9...", "a.....9...8.7...", "6..7..8.7...5...", "4.......6..54...",
	"3..2..0.2...3...", "5.....4...3.2...", "3..4..5.7...6...", "5.......0.......",
]
const MARCH_DRUM := ["X.....x...x.....", "X.....x...x..xx.", "X.....x...x.....", "X..x..X..x..xxX."]
const MARCH_BLOCK := ["..o...o...o...o.", "..o...o...o.o.oo"]

const DRIVE_BASS := [
	"0..0..0.3..0..2.", "0..0..0.3..0..4.", "2..2..2.5..2..4.", "0..0..0.3..4..3.",
	"0..0..0.3..0..2.", "1..1..1.4..1..2.", "4..4..4.2..4..3.", "0..0..0.0.0.2.3.",
]
const DRIVE_BEAT := ["r.r.D.r.r.rrD.r.", "r.r.D.r.r.r.D.dd"]

const STORM_BEAT := ["RrrrRrrrRrrrRrrr", "RrrrRrrrRrrrRrRr"]
const STORM_STEEL := [
	"g.....s...s.....", "......s...s...s.", "......s...s.....", "......s...s.s.s.",
]
const STORM_DRUM := ["X.X.......X.X...", "X.X.......X.xxxx"]
const STORM_LINE := [
	"................", "................", "................", "8888777755557777",
	"................", "................", "................", "5555777788889999",
]

## Set from outside to end the work early.
var stopped := false
var stems: Array[AudioStreamWAV] = []


## About a second of work, meant for a worker thread.
func bake() -> void:
	for layer: Callable in [_calm, _march, _drive, _storm]:
		var mix: PackedFloat32Array = layer.call()
		if stopped:
			return
		mix.append_array(mix.slice(0, GUARD))
		var stem := Kit.wave(mix)
		stem.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stem.loop_end = mix.size() - GUARD
		stems.append(stem)


func _calm() -> PackedFloat32Array:
	var mix := _bars(16)
	_play(mix, CALM_LINE, _strings(CALM_LINE, D3, 0.9, 2.2, 0.19))
	_play(mix, CALM_BASS, _strings(CALM_BASS, D2, 1.3, 3.0, 0.2))
	_play(mix, CALM_BEAT, {"x": [_drum(87.31), 0.11], "o": [_block(), 0.05]})
	_play(mix, ["g..............."] + _rest(7), {"g": [_gong(293.66), 0.07]})
	return mix


func _march() -> PackedFloat32Array:
	var mix := _bars(16)
	_play(mix, MARCH_LINE, _strings(MARCH_LINE, D3, 0.42, 1.2, 0.21))
	var drum := _drum(87.31)
	_play(mix, MARCH_DRUM, {"X": [drum, 0.28], "x": [drum, 0.17]})
	_play(mix, MARCH_BLOCK, {"o": [_block(), 0.1]})
	return mix


func _drive() -> PackedFloat32Array:
	var mix := _bars(8)
	_play(mix, DRIVE_BASS, _strings(DRIVE_BASS, D2, 0.3, 0.8, 0.2))
	var drum := _drum(146.83)
	_play(mix, DRIVE_BEAT, {"D": [drum, 0.17], "d": [drum, 0.11], "r": [_rim(), 0.09]})
	return mix


func _storm() -> PackedFloat32Array:
	var mix := _bars(8)
	var rim := _rim()
	_play(mix, STORM_BEAT, {"R": [rim, 0.11], "r": [rim, 0.05]})
	_play(mix, STORM_STEEL, {"s": [_steel(), 0.085], "g": [_gong(587.33), 0.12]})
	var drum := _drum(73.42)
	_play(mix, STORM_DRUM, {"X": [drum, 0.19], "x": [drum, 0.12]})
	_play(mix, STORM_LINE, _strings(STORM_LINE, D3 * 2.0, 0.16, 0.5, 0.085))
	return mix


func _bars(count: int) -> PackedFloat32Array:
	var mix := PackedFloat32Array()
	mix.resize(count * BAR)
	return mix


func _rest(bars: int) -> Array:
	var rows := []
	rows.resize(bars)
	rows.fill("................")
	return rows


## Repeats the rows over the whole loop. A sound that rings past the end goes on at the start.
func _play(mix: PackedFloat32Array, rows: Array, voices: Dictionary) -> void:
	for step in mix.size() / STEP:
		var mark: String = rows[(step / 16) % rows.size()][step % 16]
		if not voices.has(mark):
			continue
		if stopped:
			return
		var sound: PackedFloat32Array = voices[mark][0]
		var gain: float = voices[mark][1] * (1.0 if step % 4 == 0 else 0.86)
		var at := step * STEP
		for value in sound:
			mix[at] += value * gain
			at += 1
			if at == mix.size():
				at = 0


func _strings(rows: Array, root: float, length: float, seconds: float, gain: float) -> Dictionary:
	var voices := {}
	for mark: String in "".join(rows):
		if stopped or mark == "." or voices.has(mark):
			continue
		var degree := mark.hex_to_int()
		var out := Kit.blank(seconds)
		Kit.pluck(out, 0.0, root * pow(2.0, degree / 5 + SCALE[degree % 5] / 12.0), 1.0, length)
		voices[mark] = [Kit.finish(out, 1.0, 0.1), gain]
	return voices


func _drum(hz: float) -> PackedFloat32Array:
	var out := Kit.blank(0.7)
	Kit.drum(out, 0.0, hz, 1.0)
	return Kit.finish(out, 1.0)


func _rim() -> PackedFloat32Array:
	var out := Kit.blank(0.1)
	Kit.rim(out, 0.0, 1.0)
	return Kit.finish(out, 1.0)


func _block() -> PackedFloat32Array:
	var out := Kit.blank(0.14)
	Kit.block(out, 0.0, 1.0)
	return Kit.finish(out, 1.0)


func _steel() -> PackedFloat32Array:
	var out := Kit.blank(0.4)
	Kit.steel(out, 0.0, 1174.66, 1.0)
	return Kit.finish(out, 1.0)


func _gong(hz: float) -> PackedFloat32Array:
	var out := Kit.blank(1.6)
	Kit.gong(out, 0.0, hz, 1.0)
	return Kit.finish(out, 1.0, 0.2)
