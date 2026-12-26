extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://audio/test_music.gd

const Score := preload("res://audio/score.gd")
const Music := preload("res://audio/music.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)


func _node() -> Music:
	var node := Music.new()
	# Play into the dummy driver, which the game itself avoids.
	node.silent = false
	root.add_child(node)
	return node


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _playing(node: Music, layers: Array) -> bool:
	for i in 4:
		if not is_equal_approx(node._gains[i], float(i in layers)):
			return false
	return node._running


func _test() -> void:
	_test_rows()
	await _test_early_exit()
	_test_stems()
	await _test_player()
	await _test_silent()
	print("MUSIC ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)


func _test_rows() -> void:
	for rows: Array in [
		Score.CALM_LINE, Score.CALM_BASS, Score.CALM_BEAT, Score.MARCH_LINE, Score.MARCH_DRUM, Score.MARCH_BLOCK,
		Score.DRIVE_BASS, Score.DRIVE_BEAT, Score.STORM_BEAT, Score.STORM_STEEL, Score.STORM_DRUM, Score.STORM_LINE,
	]:
		_check(8 % rows.size() == 0 or rows.size() == 16, "rows fill the loop")
		for row: String in rows:
			_check(row.length() == 16, "a bar has 16 steps: " + row)


# Leaving during the bake, several times in a row, must not leave a task or a node behind.
func _test_early_exit() -> void:
	for i in 4:
		var node := _node()
		node.music(1)
		await _wait(i)
		_check(not node._running, "nothing plays before the bake is done")
		node.queue_free()
		await _wait(2)
	_check(Music.stems.is_empty(), "a stopped bake leaves no half-finished music")


func _test_stems() -> void:
	var score := Score.new()
	score.bake()
	_check(score.stems.size() == 4, "four layers")
	for stem in score.stems:
		var data := stem.data
		_check(stem.loop_mode == AudioStreamWAV.LOOP_FORWARD and stem.loop_begin == 0, "loops from the start")
		_check(stem.loop_end % Score.BAR == 0 and data.size() == (stem.loop_end + Score.GUARD) * 2, "whole bars and a guard")
		_check(data.slice(0, Score.GUARD * 2) == data.slice(stem.loop_end * 2), "the guard repeats the start")
		var seam := absi(data.decode_s16(stem.loop_end * 2 - 2) - data.decode_s16(0))
		_check(seam < 400, "no jump over the seam: %d" % seam)
	var calm := 0
	var loudest := 0
	for i in 16 * Score.BAR:
		calm = maxi(calm, absi(score.stems[0].data.decode_s16(i * 2)) if i % 8 == 0 else 0)
	var march := score.stems[1].data
	var drive := score.stems[2].data
	var storm := score.stems[3].data
	for i in 16 * Score.BAR:
		var half := i % (8 * Score.BAR)
		loudest = maxi(loudest, absi(march.decode_s16(i * 2) + drive.decode_s16(half * 2) + storm.decode_s16(half * 2)))
	_check(calm > 3000 and calm < 29200, "calm loop level: %d" % calm)
	_check(loudest > 10000 and loudest < 29200, "all battle layers together stay 1 dB below full scale: %d" % loudest)
	Music.stems = score.stems


func _test_player() -> void:
	var node := _node()
	await _wait(3)
	_check(not node._running, "silent until asked")
	node.music(1)
	await _wait(2)
	_check(_playing(node, [1]), "round 1 starts at full level")

	node.music(3)
	await _wait(30)
	_check(node._gains[1] == 1.0 and node._gains[3] > 0.3 and node._gains[3] < 0.7, "half way after half a second")
	await _wait(35)
	_check(_playing(node, [1, 2, 3]), "round 3 adds two layers in a second")

	paused = true
	var stream := node._player.stream
	var playback := node._player.get_stream_playback()
	node.music(0)
	await _wait(65)
	_check(_playing(node, [0]) and node._open == 1.0 and not node._player.stream_paused, "the calm loop plays in a paused tree")
	node.music(2)
	await _wait(20)
	_check(node._player.stream_paused, "battle music holds while the tree is paused")
	paused = false
	await _wait(65)
	_check(_playing(node, [1, 2]) and not node._player.stream_paused and node._open == 1.0, "and goes on afterwards")
	_check(node._player.stream == stream and node._player.get_stream_playback() == playback, "in the same playback, so the bar is kept")

	node.muted = true
	await _wait(1)
	_check(node._player.stream_paused, "mute")
	node.music(1)
	await _wait(65)
	node.muted = false
	await _wait(1)
	_check(not node._player.stream_paused and _playing(node, [1]), "unmute in the present state")

	for i in 300:
		node.music(i % 6 - 2)
		if i % 3 == 0:
			await process_frame
	_check(node._player.get_stream_playback() == playback, "calling often restarts nothing")
	_check(node.level <= 3 and node.level >= -1, "level stays in range")
	node.music(-1)
	await _wait(65)
	_check(not node._running and node._player.stream == null, "off after the fade")

	node.muted = true
	node.music(1)
	await _wait(3)
	_check(not node._running, "a muted start waits")
	node.muted = false
	await _wait(2)
	_check(node._running, "and begins with the sound switched on")
	node.queue_free()
	await _wait(2)
	_check(not is_instance_valid(node), "freed while playing")
	var next := _node()
	next.music(3)
	await _wait(2)
	_check(next._job == -1 and next._running, "a restart plays the finished loops at once")
	next.free()


func _test_silent() -> void:
	Music.stems = []
	var node := Music.new()
	root.add_child(node)
	node.music(2)
	await _wait(3)
	_check(node.level == 2 and node._job == -1 and not node._running, "headless runs bake and play nothing")
	node.free()
