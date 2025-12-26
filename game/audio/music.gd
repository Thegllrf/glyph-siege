extends Node
## Plays the layers of score.gd in one synchronised stream, so changing the intensity keeps the bar.

const Score := preload("res://audio/score.gd")
const VOLUME := -15.0
const FADE := 1.0
const HOLD := 0.2

## Baked once per process and shared by every restart, like the meshes.
static var stems: Array[AudioStreamWAV] = []

var level := -1
var muted := false
## Accelerated headless runs have no audio output: nothing is baked or played there.
var silent := DisplayServer.get_name() == "headless" and AudioServer.get_driver_name() == "Dummy"

var _player := AudioStreamPlayer.new()
var _mix := AudioStreamSynchronized.new()
var _gains := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _open := 1.0
var _running := false
var _score: Score
var _job := -1


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_player)


## 1 to 3: battle, louder and denser. 0: the pause between rounds. -1: off.
## Battle music also holds its place while the tree is paused, so 0 is the only sound of a pause.
func music(intensity: int) -> void:
	level = clampi(intensity, -1, 3)


func _ready() -> void:
	set_process(not silent)


func _enter_tree() -> void:
	if not silent and stems.is_empty():
		_score = Score.new()
		_job = WorkerThreadPool.add_task(_score.bake)


func _exit_tree() -> void:
	if _job != -1:
		_score.stopped = true
		_collect()
	if _running:
		_halt()
		settle()


## The mixer drops a stopped sound on its next pass. Leaving before that leaks it when the game quits.
static func settle() -> void:
	var since := AudioServer.get_time_since_last_mix()
	var limit := Time.get_ticks_msec() + 200
	while Time.get_ticks_msec() < limit:
		var now := AudioServer.get_time_since_last_mix()
		OS.delay_msec(2)
		if now < since:
			return
		since = now


func _collect() -> void:
	WorkerThreadPool.wait_for_task_completion(_job)
	_job = -1
	if not _score.stopped:
		stems = _score.stems
	_score = null


func _process(delta: float) -> void:
	if _job != -1:
		if not WorkerThreadPool.is_task_completed(_job):
			return
		_collect()
	var held := level > 0 and get_tree().paused
	if not _running:
		if level >= 0 and not muted and not held:
			_begin()
		return
	# A long frame must not turn the fade into a jump.
	var time := minf(delta, 0.05)
	var sounding := 0.0
	for i in _gains.size():
		_gains[i] = move_toward(_gains[i], _target(i), time / FADE)
		sounding += _gains[i]
	_open = move_toward(_open, 0.0 if held else 1.0, time / HOLD)
	_apply()
	var quiet := muted or _open == 0.0
	if _player.stream_paused != quiet:
		_player.stream_paused = quiet
	if sounding == 0.0:
		_halt()


func _target(layer: int) -> float:
	return float(level == 0) if layer == 0 else float(level >= layer)


## From silence the music enters at once on the first beat.
func _begin() -> void:
	_mix.stream_count = stems.size()
	for i in stems.size():
		_mix.set_sync_stream(i, stems[i])
		_gains[i] = _target(i)
	_open = 1.0
	_apply()
	_player.stream = _mix
	_player.play()
	_running = true


func _halt() -> void:
	_player.stop()
	_player.stream = null
	_running = false


## Sine-shaped gains keep the loudness level while one loop replaces another.
func _apply() -> void:
	for i in _gains.size():
		_mix.set_sync_stream_volume(i, linear_to_db(maxf(sin(_gains[i] * PI / 2.0), 0.0001)))
	_player.volume_db = VOLUME + linear_to_db(maxf(_open, 0.0001))
