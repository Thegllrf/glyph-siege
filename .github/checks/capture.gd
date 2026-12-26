extends SceneTree
## Debug version: prints where the time goes.
## Usage: <game> --fixed-fps 60 -s capture.gd -- <output folder>

const TEXT := "汉字机甲快速出击生存挑战暂停重开"

var began := Time.get_ticks_msec()
var phase := "boot"
var frames := 0
var beat := Thread.new()


func _initialize() -> void:
	process_frame.connect(func(): frames += 1)
	beat.start(_heartbeat)
	_run.call_deferred()


func _heartbeat() -> void:
	var last := -1
	while phase != "end":
		OS.delay_msec(100)
		var second := int((Time.get_ticks_msec() - began) / 5000.0)
		if second != last:
			last = second
			_say("  beat: %s, frame %d" % [phase, frames])


func _say(text: String) -> void:
	printerr("%7.2f  %s" % [(Time.get_ticks_msec() - began) / 1000.0, text])


func _pipelines() -> String:
	var out := []
	for what in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		out.append(RenderingServer.get_rendering_info(what))
	return "pipelines canvas/mesh/surface/draw/special=%s" % [out]


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	_say("method=%s driver=%s adapter=%s cores=%d" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name(), OS.get_processor_count()])
	RenderingServer.render_loop_enabled = false
	phase = "load main scene"
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	phase = "title frames"
	await _wait(60)
	_draw(folder, "title")
	_draw(folder, "title")
	phase = "start(60)"
	current_scene.start(60)
	_say("start(60) returned")
	for second in [1, 8, 30]:
		phase = "battle frames to %d s" % second
		await _wait((second - (0 if second == 1 else (1 if second == 8 else 8))) * 60)
		_say("reached battle second %d, paused=%s focus=%s" % [second, paused, DisplayServer.window_is_focused()])
		_draw(folder, "battle-%02d" % second)
		_draw(folder, "battle-%02d" % second)
	phase = "end"
	beat.wait_to_finish()
	quit()


func _wait(count: int) -> void:
	for i in count:
		await process_frame


func _draw(folder: String, label: String) -> void:
	phase = "draw " + label
	var t := Time.get_ticks_msec()
	RenderingServer.force_draw()
	var drawn := Time.get_ticks_msec()
	var picture := root.get_texture().get_image()
	var read := Time.get_ticks_msec()
	picture.save_png(folder + "/" + label + ".png")
	_say("%s: draw %d ms, read back %d ms, save %d ms, %s" % [label, drawn - t, read - drawn, Time.get_ticks_msec() - read, _pipelines()])
