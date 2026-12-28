extends SceneTree
## Pictures of the title with the short games. Give an empty folder after --, and `phone` for the phone.

func _initialize() -> void:
	var given := OS.get_cmdline_user_args()
	load("res://touch/touch.gd").on = "phone" in given
	_show.call_deferred(given[0])


func _show(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	if load("res://touch/touch.gd").on:
		app.add_child(load("res://touch/touch.gd").new())
	for i in 60:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join("title.png"))
	for kind: String in ["write", "train"]:
		app._action(kind)
		for i in 90:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(kind + ".png"))
		current_scene._action("leave")
		for i in 10:
			await process_frame
		app = current_scene
	quit()
