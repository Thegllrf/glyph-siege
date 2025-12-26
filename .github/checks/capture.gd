extends SceneTree
## Saves pictures of the title, of a battle and of the shop, and checks that the machine has
## a font for the Chinese text. Runs on machines without a graphics card: only
## the saved frames are drawn.
## Usage: <game> --fixed-fps 60 -s capture.gd -- <output folder>

const TEXT := "汉字机甲快速出击守核挑战暂停重开弩砲冲將尸炎森"
const CATALOG := "res://items/catalog.gd"
const BATTLE_SECONDS := [8, 30]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	print("driver=%s adapter=%s" % [RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_name()])
	var missing := _missing_glyphs()
	# Switching the loop off is not enough: Godot still draws every frame in which
	# something was freed, and that takes 2 s each on a software renderer.
	RenderingServer.render_loop_enabled = false
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_DISABLED)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await _wait(60)
	var saved := _save(folder + "/title.png")
	current_scene.start(60)
	var passed := 0
	for second: int in BATTLE_SECONDS:
		await _wait((second - passed) * 60)
		passed = second
		saved = _save(folder + "/battle-%02d.png" % second) and saved
	current_scene._reload(480)
	await _wait(60)
	current_scene._open_shop()
	await _wait(60)
	saved = _save(folder + "/shop.png") and saved
	if missing != "":
		print("FAIL no font for: ", missing)
	if not saved:
		print("FAIL blank or missing picture")
	quit(0 if saved and missing == "" else 1)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _missing_glyphs() -> String:
	var server := TextServerManager.get_primary_interface()
	var line := server.create_shaped_text()
	var text := TEXT
	for item: Dictionary in load(CATALOG).ITEMS.values():
		text += item.glyph + item.title
	server.shaped_text_add_string(line, text, root.get_theme_default_font().get_rids(), 32)
	var missing := ""
	var fonts := {}
	for glyph: Dictionary in server.shaped_text_get_glyphs(line):
		if glyph.font_rid.is_valid() and glyph.index != 0:
			fonts[server.font_get_name(glyph.font_rid)] = true
		else:
			missing += text[glyph.start]
	server.free_rid(line)
	print("fonts=", fonts.keys())
	return missing


func _save(path: String) -> bool:
	RenderingServer.viewport_set_update_mode(root.get_viewport_rid(), RenderingServer.VIEWPORT_UPDATE_ONCE)
	RenderingServer.force_draw()
	var picture := root.get_texture().get_image()
	if picture == null or picture.save_png(path) != OK:
		return false
	# A frame of one flat color means that nothing was drawn.
	picture.resize(32, 18, Image.INTERPOLATE_BILINEAR)
	var colors := {}
	for y in 18:
		for x in 32:
			colors[picture.get_pixel(x, y).to_html()] = true
	# The game pauses itself when its window loses the focus.
	print("%s colors=%d paused=%s after %.1f s" % [path.get_file(), colors.size(), paused, Time.get_ticks_msec() / 1000.0])
	return colors.size() > 50
