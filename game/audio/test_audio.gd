extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://audio/test_audio.gd

const Synth := preload("res://audio/synth.gd")
const Sfx := preload("res://core/sfx.gd")

const EXPECTED_LEGACY := [
	"bolt", "pierce", "cannon", "spark", "jump", "coin",
	"boom", "rain", "hit", "evolve", "start", "end",
]
const EXPECTED_NEW := [
	"shell", "flash", "laser", "gallop", "mortar", "stamp", "element", "award",
]
const EXPECTED_SIEGE := [
	"core_hit", "core_low", "core_lost", "level_up", "round_start", "round_won",
	"edict_charge", "edict_strike", "giant_step", "giant_strike", "giant_fall", "wing_shot", "swap",
	"bow_draw", "bow_shot", "gun_shot", "gun_whistle", "gun_impact", "ram_charge", "ram_clang", "shatter", "thrust",
]

var checks := 0
var failures := 0


class _CueEmitter extends Node:
	signal cue(id: String)


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)


func _test() -> void:
	# 1. Cue registry completeness (12 legacy + 8 new + 13 siege + 9 of the enemies, the spear and the stamp = 43)
	var ids := Synth.cue_ids()
	_check(ids.size() == 43, "cue_ids returns all 43 cues")
	for id in EXPECTED_LEGACY:
		_check(ids.has(id), "legacy cue listed: " + id)
	for id in EXPECTED_NEW:
		_check(ids.has(id), "new cue listed: " + id)
	for id in EXPECTED_SIEGE:
		_check(ids.has(id), "siege cue listed: " + id)

	# 2. Build bank & verify global RNG is undisturbed
	seed(123456)
	var expected_rng: Array[float] = []
	for i in 6:
		expected_rng.append(randf())

	seed(123456)
	var bank_a := Synth.build_bank()
	var bank_b := Synth.build_bank()
	var actual_rng: Array[float] = []
	for i in 6:
		actual_rng.append(randf())
	_check(actual_rng == expected_rng, "build_bank does not disturb global randf()")

	# 3. Validate all 43 waves: format, mix_rate, non-empty, non-silent, bounded, deterministic
	_check(bank_a.size() == 43 and bank_b.size() == 43, "both banks contain 43 cues")
	for id in ids:
		_check(bank_a.has(id) and bank_b.has(id), "bank contains cue: " + id)
		var entry_a: Array = bank_a[id]
		var entry_b: Array = bank_b[id]
		_check(entry_a.size() == 2, "entry pair shape for: " + id)
		var wave_a := entry_a[0] as AudioStreamWAV
		var wave_b := entry_b[0] as AudioStreamWAV
		var vol_a := float(entry_a[1])
		_check(wave_a != null and wave_b != null, "AudioStreamWAV present for: " + id)
		_check(vol_a <= 0.0 and vol_a >= -30.0, "volume_db in sane mix range for: " + id)
		var info := Synth.validate_wave(wave_a)
		_check(bool(info["valid"]), "wave valid for: " + id)
		_check(int(info["format"]) == AudioStreamWAV.FORMAT_16_BITS, "16-bit PCM for: " + id)
		_check(int(info["mix_rate"]) == 24000, "24000 Hz mix rate for: " + id)
		_check(int(info["sample_count"]) >= 1200, "non-empty sample count for: " + id)
		_check(bool(info["non_silent"]), "non-silent waveform for: " + id)
		_check(bool(info["bounded"]), "bounded 16-bit PCM for: " + id)
		_check(float(info["peak_amplitude"]) > 0.05 and float(info["peak_amplitude"]) <= 1.0, "healthy peak amplitude for: " + id)
		_check(wave_a.data == wave_b.data, "deterministic byte-identical output for: " + id)
		_check(wave_a != wave_b, "build_bank constructs fresh deterministic waves for: " + id)

	# Siege cues leave 1 dB of headroom and neither start nor end with a click.
	for id in EXPECTED_SIEGE:
		var wave: AudioStreamWAV = bank_a[id][0]
		_check(float(Synth.validate_wave(wave)["peak_amplitude"]) < 0.89, "headroom for: " + id)
		_check(absi(wave.data.decode_s16(0)) < 1700 and absi(wave.data.decode_s16(wave.data.size() - 2)) < 60, "no click at the ends of: " + id)

	# 4. Validate edge cases on Synth.validate_wave
	var null_info := Synth.validate_wave(null)
	_check(not bool(null_info["valid"]) and not bool(null_info["non_silent"]), "validate_wave rejects null")
	var silent_wave := AudioStreamWAV.new()
	silent_wave.format = AudioStreamWAV.FORMAT_16_BITS
	silent_wave.mix_rate = 24000
	var zero_bytes := PackedByteArray()
	zero_bytes.resize(400)
	silent_wave.data = zero_bytes
	var silent_info := Synth.validate_wave(silent_wave)
	_check(not bool(silent_info["valid"]) and not bool(silent_info["non_silent"]), "validate_wave flags silence")

	# 5. Combo pitch clamping curve
	_check(is_equal_approx(Sfx.combo_pitch(-4), 1.0), "negative streak stays 1.0")
	_check(is_equal_approx(Sfx.combo_pitch(0), 1.0), "zero streak stays 1.0")
	_check(Sfx.combo_pitch(1) > 1.0 and Sfx.combo_pitch(5) > Sfx.combo_pitch(1), "positive streak lifts pitch")
	_check(Sfx.combo_pitch(999) <= Sfx.MAX_PITCH and Sfx.combo_pitch(999) >= Sfx.MIN_PITCH, "extreme streak clamped within pitch bounds")
	_check(is_equal_approx(Sfx.combo_pitch(12), Sfx.combo_pitch(500)), "streak caps cleanly at COMBO_MAX_STREAK")

	# 6. Sfx node behavior in headless Dummy environment
	var sfx := Sfx.new()
	_check(sfx.has_cue("shell") and sfx.has_cue("flash") and not sfx.has_cue("nonexistent"), "has_cue works pre-ready")
	root.add_child(sfx)
	_check(sfx.process_mode == Node.PROCESS_MODE_ALWAYS, "sfx processes while paused")
	_check(sfx.clips.size() == 43, "sfx pre-bakes all 43 clips at ready")
	_check(sfx.has_cue("bolt") and sfx.has_cue("shell") and sfx.has_cue("flash") and sfx.has_cue("award"), "has_cue reports all expected cues")
	_check(not sfx.has_cue("nonexistent"), "has_cue rejects unknown cue")
	if DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy":
		_check(sfx.voices.is_empty(), "headless Dummy skips voice creation to avoid mixer backlog")

	# Safe unknown-cue handling & API calls (must never crash)
	sfx.cue("nonexistent")
	sfx.cue("nonexistent", 1.5)
	sfx.cue("shell")
	sfx.cue("flash", 0.1)
	sfx.cue("award", 9.9)
	sfx.cue_combo("bolt", 4)
	sfx.cue_combo("nonexistent", 4)
	_check(sfx.index == 0, "headless Dummy does not advance voices")

	# 1-arg signal connection compatibility (matches main.gd: unit.cue.connect(sfx.cue))
	var emitter := _CueEmitter.new()
	root.add_child(emitter)
	emitter.cue.connect(sfx.cue)
	emitter.cue.emit("shell")
	emitter.cue.emit("flash")
	emitter.cue.emit("nonexistent")
	emitter.queue_free()

	# Mute / unmute toggle
	sfx.muted = true
	_check(sfx.muted, "mute sets flag")
	sfx.cue("bolt")
	sfx.muted = false
	_check(not sfx.muted, "unmute clears flag")

	# 7. Exercise active-voice routing, pitch clamping, unknown cue guard, mute silence, and exit cleanup
	var v1 := AudioStreamPlayer.new()
	var v2 := AudioStreamPlayer.new()
	sfx.add_child(v1)
	sfx.add_child(v2)
	sfx.voices.append(v1)
	sfx.voices.append(v2)

	sfx.cue("nonexistent")
	_check(sfx.index == 0 and v1.stream == null and v2.stream == null, "unknown cue ignored without crash or voice use")

	sfx.cue("shell", 0.1)
	_check(sfx.index == 1 and v1.stream == sfx.clips["shell"][0], "known cue assigns pre-baked stream")
	_check(is_equal_approx(v1.pitch_scale, Sfx.MIN_PITCH), "low pitch clamped to MIN_PITCH")
	_check(is_equal_approx(v1.volume_db, float(sfx.clips["shell"][1])), "volume_db applied from bank")

	sfx.cue("flash", 5.0)
	_check(sfx.index == 0 and v2.stream == sfx.clips["flash"][0], "voices rotate round-robin")
	_check(is_equal_approx(v2.pitch_scale, Sfx.MAX_PITCH), "high pitch clamped to MAX_PITCH")

	sfx.cue_combo("award", 6)
	_check(sfx.index == 1 and v1.stream == sfx.clips["award"][0], "cue_combo plays pre-baked stream")
	_check(is_equal_approx(v1.pitch_scale, Sfx.combo_pitch(6)), "cue_combo sets lifted pitch_scale")

	sfx.muted = true
	_check(v1.stream == null and v2.stream == null, "mute silences and clears active voice streams")
	sfx.cue("bolt")
	_check(sfx.index == 1 and v2.stream == null, "muted cue does not trigger playback")

	sfx.muted = false
	sfx.cue("element", 1.15)
	_check(v2.stream == sfx.clips["element"][0] and is_equal_approx(v2.pitch_scale, 1.15), "unmuted cue resumes with pitch")

	# 8. A crowd cue is thinned out and gets softer, everything else always sounds
	for id: String in Sfx.CROWD:
		_check(sfx.has_cue(id), "crowd cue exists: " + id)
	sfx.set_process(false)
	var loud := float(sfx.clips["shatter"][1])
	var played: Array[float] = []
	for frame in 120:
		sfx._process(1.0 / 60.0)
		var before: int = sfx.index
		var voice: AudioStreamPlayer = sfx.voices[before]
		for i in 5:
			sfx.cue("shatter")
		if sfx.index != before:
			played.append(voice.volume_db)
	_check(played.size() >= 20 and played.size() <= 25, "600 breaking enemies in 2 s give %d sounds" % played.size())
	_check(is_equal_approx(played[0], loud) and played[-1] < loud - 7.0, "a crowd is softer: %.1f to %.1f dB" % [played[0], played[-1]])
	sfx._process(2.0)
	sfx.cue("shatter")
	_check(is_equal_approx(maxf(v1.volume_db, v2.volume_db), loud), "full volume again after a rest")
	sfx.index = 0
	sfx.cue("award")
	sfx.cue("award")
	_check(sfx.index == 0 and v1.stream == v2.stream, "single events are never held back")

	# Clean exit teardown
	sfx.queue_free()
	await process_frame
	_check(not is_instance_valid(sfx), "sfx freed cleanly after exit_tree")

	print("AUDIO ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
