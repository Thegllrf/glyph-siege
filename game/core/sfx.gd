extends Node
## Plays the effects of audio/synth.gd. All of them are loaded at the start, nothing is allocated during combat.

const Synth := preload("res://audio/synth.gd")
const Music := preload("res://audio/score/stage.gd")
const VOICE_COUNT := 12
const MIN_PITCH := 0.5
const MAX_PITCH := 2.0
const COMBO_MAX_STREAK := 12
## Cues that a crowd repeats, with the seconds that must pass before the same one sounds again.
## Each repeat is also WEAR dB softer, down to MAX_WEAR, and gets REST dB back in a second.
## They have CROWD_VOICES of their own, so that they never cut off anything else.
const CROWD := {
	"shatter": 0.08, "ram_clang": 0.12, "wing_shot": 0.06, "iron": 0.07, "burst": 0.1, "token": 0.07,
	"arm_thunder": 0.3, "arm_moon": 0.25, "arm_arrow": 0.3, "bow_draw": 0.3, "bow_shot": 0.15, "gun_shot": 0.25, "gun_impact": 0.25,
}
const CROWD_VOICES := 12
const WEAR := 2.0
const MAX_WEAR := 9.0
const REST := 8.0
## The own blows and what they hit. In a crowd many fall together: of those within TOGETHER seconds the first FREE have their
## full volume, each further one is LESS dB softer, and after MOST there are no more.
const STRIKES := ["slash", "thrust", "pierce", "cannon", "burst", "stamp", "stamp_hard", "wing_shot", "iron", "shatter", "ram_clang"]
const TOGETHER := 0.12
const FREE := 2
const LESS := 2.5
const MOST := 5
## What must be heard at once: for how many seconds everything else gives way, and by how many dB.
const WARNINGS := {
	"core_low": [1.2, 6.0], "ram_charge": [0.8, 6.0], "gun_whistle": [0.55, 6.0], "edict_charge": [0.66, 6.0],
	"core_hit": [0.3, 6.0], "hit": [0.35, 10.0], "giant_strike": [0.35, 6.0],
}
const DIP_IN := 240.0 # dB per second
const DIP_OUT := 25.0
const AGAIN := 0.3 # The same warning, in seconds.
const SAME := 0.03 # Any other single event.
const DRIFT := 0.03 # How far the pitch of a single event may be off, a crowd twice as much.

var voices: Array[AudioStreamPlayer] = []
var clips := {}
var index := 0
var score: Music # The one of the whole program.
var _time := 0.0
var _heard := {} # Cue -> [time it was last played, how many dB softer the next one is, its last take].
var _parts := {} # Voice -> [cue, volume without the dip].
var _crowd := 0
var _strikes: Array[float] = [] # When the last ones began.
var _newest: AudioStreamPlayer
var _alarms := {} # Warning -> until when the rest gives way to it.
var _dip := 0.0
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


func _init() -> void:
	add_child(preload("res://audio/ears.gd").new())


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
	_add_voices()


func _add_voices() -> void:
	for i in VOICE_COUNT + CROWD_VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)


func _process(delta: float) -> void:
	_time += delta
	var target := 0.0
	for id: String in _alarms:
		if _time < _alarms[id]:
			target = maxf(target, WARNINGS[id][1])
	if _dip != target:
		_dip = move_toward(_dip, target, delta * (DIP_IN if target > _dip else DIP_OUT))
		for voice in voices:
			if voice.playing:
				voice.volume_db = _volume(voice)


func _volume(voice: AudioStreamPlayer) -> float:
	var part: Array = _parts[voice]
	return part[1] - (0.0 if WARNINGS.has(part[0]) else _dip)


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
	var crowd := CROWD.has(id)
	var last: Array = _heard.get(id, [-INF, 0.0, -1])
	var past: float = _time - last[0]
	if past < CROWD.get(id, AGAIN if WARNINGS.has(id) else SAME):
		return
	var strike := STRIKES.has(id)
	if strike:
		while _strikes and _time - _strikes[0] >= TOGETHER:
			_strikes.pop_front()
		if _strikes.size() >= MOST:
			return
	var voice := _free_voice(crowd)
	if crowd and voice.playing:
		return
	var softer := maxf(0.0, last[1] - REST * past) if crowd else 0.0
	var less := 0.0
	if strike:
		less = LESS * maxi(0, _strikes.size() + 1 - FREE)
		_strikes.append(_time)
	var entry: Array = clips[id]
	var take := _other(entry[0].size(), last[2])
	_heard[id] = [_time, minf(MAX_WEAR, softer + WEAR), take]
	_parts[voice] = [id, entry[1] - softer - less]
	_newest = voice
	if WARNINGS.has(id):
		_alarms[id] = _time + WARNINGS[id][0]
	var drift := DRIFT * (2.0 if crowd else 1.0)
	voice.stream = entry[0][take]
	voice.volume_db = _volume(voice)
	voice.pitch_scale = clampf(pitch * _dice.randf_range(1.0 - drift, 1.0 + drift), MIN_PITCH, MAX_PITCH)
	_trigger_voice(voice)


## What has just begun as `id` is really `better`. For a listener that knows more than the caller.
func instead(id: String, better: String) -> void:
	if id == better or not _newest or _parts[_newest][0] != id or _heard[id][0] != _time:
		return
	_newest.stop()
	cue(better)


## Never the same take twice in a row.
func _other(takes: int, last: int) -> int:
	if takes == 1:
		return 0
	var take := _dice.randi_range(0, takes - 1 if last < 0 else takes - 2)
	return take + 1 if last >= 0 and take >= last else take


## The next silent voice of this group. If all are busy, the one after the last used that does not warn.
func _free_voice(crowd: bool) -> AudioStreamPlayer:
	var events := mini(VOICE_COUNT, voices.size())
	var count := voices.size() - events if crowd else events
	var first := events if crowd else 0
	var from := _crowd if crowd else index
	var found := -1
	for i in count:
		var next := (from + i) % count
		if not voices[first + next].playing:
			found = next
			break
		if found < 0 and not WARNINGS.has(_parts[voices[first + next]][0]):
			found = next
	found = maxi(found, 0)
	if crowd:
		_crowd = (found + 1) % count
	else:
		index = (found + 1) % count
	return voices[first + found]


func cue_combo(id: String, streak: int) -> void:
	cue(id, combo_pitch(streak))
