extends SceneTree
## Pictures of the settings page, of 制作名单 and of the licences:
## godot --path game --resolution 1600x900 -s res://credits/preview_credits.gd -- <folder>


func _initialize() -> void:
	_run.call_deferred()


func _shot(label: String) -> void:
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png"))


func _run() -> void:
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.menu.setup.open()
	await _shot("1-settings")
	var page: Control = app.menu.setup.find_child("制作名单", true, false).get_parent().page
	page.open()
	await _shot("2-credits")
	var from := Time.get_ticks_usec()
	page._turn(true)
	print("licences set in %.1f ms" % ((Time.get_ticks_usec() - from) / 1000.0))
	await _shot("3-licences")
	quit()
