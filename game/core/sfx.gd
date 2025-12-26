extends Node
## Short, synthesized cues backed by pre-baked PCM buffers. No streams are allocated during combat.

const Synth := preload("res://audio/synth.gd")
const Music := preload("res://audio/score/stage.gd")
const VOICE_COUNT := 12
const MIN_PITCH := 0.5
const MAX_PITCH := 2.0
const COMBO_MAX_STREAK := 12
## Cues that a crowd repeats, with the seconds that must pass before the same one sounds again.
## Each repeat is also WEAR dB softer, down to MAX_WEAR, and gets REST dB back in a second.
const CROWD := {
	"shatter": 0.08, "ram_clang": 0.12, "ram_charge": 0.5, "wing_shot": 0.06,
	"bow_draw": 0.3, "bow_shot": 0.15, "gun_shot": 0.25, "gun_whistle": 0.3, "gun_impact": 0.25,
}
const WEAR := 2.0
const MAX_WEAR := 9.0
const REST := 8.0

var voices: Array[AudioStreamPlayer] = []
var clips := {}
var index := 0
var score: Music # The one of the whole program.
var _time := 0.0
var _heard := {} # Crowd cue -> [time it was last played, how many dB softer the next one is].
var _dice := RandomNumberGenerator.new()
var muted := false:
	set(value):
		muted = value
		if score:
			score.muted = value
		if muted:
			_silence()


static func combo_pitch(streak: int) -> float:
	if streak <= 0:
		return 1.0
	var steps := mini(streak, COMBO_MAX_STREAK)
	# Subtle half-semitone musical lift per streak step, safely bounded.
	return clampf(pow(2.0, float(steps) * 0.5 / 12.0), MIN_PITCH, MAX_PITCH)


## The music looks for itself what it has to play.
func music(_intensity: int) -> void:
	pass


func _silence() -> void:
	for voice in voices:
		voice.stop()
		voice.stream = null


func _exit_tree() -> void:
	_silence()
	if not voices.is_empty():
		Music.settle()


func _is_headless_dummy() -> bool:
	return DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	score = Music.shared()
	score.muted = muted
	if not score.is_inside_tree():
		get_tree().root.add_child.call_deferred(score)
	clips = Synth.build_bank()
	# Accelerated headless matches can finish before the dummy mixer drains.
	# Never enqueue playback when the process has no audio output.
	if _is_headless_dummy():
		return
	for i in VOICE_COUNT:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)


func _process(delta: float) -> void:
	_time += delta


func has_cue(id: String) -> bool:
	if clips.is_empty():
		return Synth.cue_ids().has(id)
	return clips.has(id)


func _trigger_voice(voice: AudioStreamPlayer) -> void:
	if not _is_headless_dummy():
		voice.play()


func cue(id: String, pitch := 1.0) -> void:
	if muted or voices.is_empty() or not clips.has(id):
		return
	var free := _free_voice()
	var softer := 0.0
	if CROWD.has(id):
		var last: Array = _heard.get(id, [-INF, 0.0])
		var past: float = _time - last[0]
		if past < CROWD[id] or voices[free].playing:
			return
		softer = maxf(0.0, last[1] - REST * past)
		_heard[id] = [_time, minf(MAX_WEAR, softer + WEAR)]
		pitch *= _dice.randf_range(0.93, 1.07)
	var entry: Array = clips[id]
	var voice := voices[free]
	index = (free + 1) % voices.size()
	voice.stream = entry[0]
	voice.volume_db = entry[1] - softer
	voice.pitch_scale = clampf(pitch, MIN_PITCH, MAX_PITCH)
	_trigger_voice(voice)


## The next voice that is silent. If all are busy, the one after the last used:
## a single event takes it over, a crowd cue stays out.
func _free_voice() -> int:
	for i in voices.size():
		var next := (index + i) % voices.size()
		if not voices[next].playing:
			return next
	return index


func cue_combo(id: String, streak: int) -> void:
	cue(id, combo_pitch(streak))
