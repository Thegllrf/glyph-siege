extends Node
## Short, synthesized cues backed by pre-baked PCM buffers. No streams are allocated during combat.

const Synth := preload("res://audio/synth.gd")
const Music := preload("res://audio/music.gd")
const VOICE_COUNT := 12
const MIN_PITCH := 0.5
const MAX_PITCH := 2.0
const COMBO_MAX_STREAK := 12

var voices: Array[AudioStreamPlayer] = []
var clips := {}
var index := 0
var score := Music.new()
var muted := false:
	set(value):
		muted = value
		score.muted = value
		if muted:
			_silence()


static func combo_pitch(streak: int) -> float:
	if streak <= 0:
		return 1.0
	var steps := mini(streak, COMBO_MAX_STREAK)
	# Subtle half-semitone musical lift per streak step, safely bounded.
	return clampf(pow(2.0, float(steps) * 0.5 / 12.0), MIN_PITCH, MAX_PITCH)


func _init() -> void:
	add_child(score)


func music(intensity: int) -> void:
	score.music(intensity)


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
	clips = Synth.build_bank()
	# Accelerated headless matches can finish before the dummy mixer drains.
	# Never enqueue playback when the process has no audio output.
	if _is_headless_dummy():
		return
	for i in VOICE_COUNT:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)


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
	var entry: Array = clips[id]
	var voice := voices[index]
	index = (index + 1) % voices.size()
	voice.stream = entry[0]
	voice.volume_db = entry[1]
	voice.pitch_scale = clampf(pitch, MIN_PITCH, MAX_PITCH)
	_trigger_voice(voice)


func cue_combo(id: String, streak: int) -> void:
	cue(id, combo_pitch(streak))
