extends SceneTree
## The pictures of the store page, rendered from the machines and the battlefield of the game.
## It lies outside of game/, so nothing of it gets into the exported game. Needs a window. From the root of the repository:
##   $GODOT --path game --resolution 480x270 -s "$PWD/store/capsule.gd" -- <folder> [plan=a,b,c] [size=main,small] [sub=出战] [en=NAME] [fit=1]
## fit=1 also writes the 120 x 45 version of the small capsule, which Steam makes itself.

const Lettering := preload("lettering.gd")
const Names := preload("res://core/names.gd") # What stands on every picture.
const Factory := preload("res://glyph/factory.gd")
const General := preload("res://boss/general.gd")
const Giant := preload("res://giant/giant.gd")
const EDGE := 16
const TICK := 1.0 / 60.0
const SCALE := 2 # Rendered larger, then reduced.
## docs/STEAM.md, section 3.
const SIZES := {
	"main": Vector2i(1232, 706), "small": Vector2i(462, 174), "header": Vector2i(920, 430), "vertical": Vector2i(748, 896),
	"library": Vector2i(600, 900), "library_header": Vector2i(920, 430), "hero": Vector2i(3840, 1240), "background": Vector2i(1438, 810),
	"logo": Vector2i(1280, 720), "icon": Vector2i(512, 512), "app_icon": Vector2i(184, 184),
	"title": Vector2i(1184, 364), # For the title screen of the game, core/title.png.
	"page": Vector2i(2400, 1100), "share": Vector2i(1200, 630), # For the page around the browser version, store/web/cover.jpg and share.jpg.
}
const CLEAR := ["logo", "title"] # Only letters, nothing behind them.
const BARE := ["hero", "background", "icon", "app_icon", "page"] # Without any text.
const CINNABAR := Color("a8321f")

var opt := {"plan": "a,b,c", "size": "main,small", "sub": Names.SUBTITLE, "en": Names.ENGLISH, "fit": "1"}
var folder: String
var arena := preload("res://core/arena.gd").new()
var stage: Node3D
var sheet := SubViewport.new()
var troupe := {} # The figures of D1, by character.
var face := Vector3.ZERO
var halves: Array[Node3D] = [] # Two versions of one figure, shown left and right of the middle.
var cam := Camera3D.new()
var cover := Control.new()
var serif: Font = load("res://fonts/serif.tres")
var sans: Font = load("res://fonts/sans.ttf")


func _initialize() -> void:
	var words := OS.get_cmdline_user_args()
	folder = words[0]
	for word in words.slice(1):
		opt[word.get_slice("=", 0)] = word.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	seed(4471)
	root.add_child(arena)
	arena.showroom()
	arena.deploy()
	var horizon := preload("res://core/drive/horizon.gd").new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	sheet.world_3d = root.find_world_3d()
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sheet.msaa_3d = Viewport.MSAA_4X
	sheet.positional_shadow_atlas_size = 4096
	root.add_child(sheet)
	cam.far = 175.0
	sheet.add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	sheet.add_child(layer)
	layer.add_child(cover)
	for plan: String in opt.plan.split(","):
		stage = Node3D.new()
		arena.add_child(stage)
		await call("_plan_" + plan)
		for kind: String in opt.size.split(","):
			await _render(plan, kind)
		stage.queue_free()
		halves.clear()
		await process_frame
	quit()


func _render(plan: String, kind: String) -> void:
	var size: Vector2i = SIZES[kind]
	sheet.size = size * SCALE
	sheet.transparent_bg = kind in CLEAR
	sheet.disable_3d = kind in CLEAR
	stage.visible = kind not in CLEAR
	call("_view_" + plan, kind, float(size.x) / size.y)
	for old in cover.get_children():
		old.free()
	if kind not in BARE:
		_title(plan, kind, Vector2(size * SCALE))
	var picture := await _picture()
	if halves:
		halves[1].hide()
		halves[0].show()
		picture = await _picture()
		halves[0].hide()
		halves[1].show()
		var other := await _picture()
		var from := picture.get_width() / 2
		picture.blit_rect(other, Rect2i(from, 0, from, picture.get_height()), Vector2i(from, 0))
	picture.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGBA8 if kind in CLEAR else Image.FORMAT_RGB8)
	var path := folder.path_join("%s_%s_%dx%d" % [plan, kind, size.x, size.y])
	if kind == "app_icon": # Steam wants this one as a JPG.
		picture.save_jpg(path + ".jpg", 0.95)
	else:
		picture.save_png(path + ".png")
	print(plan, " ", kind)
	if kind == "small" and opt.fit == "1":
		picture.resize(120, 45, Image.INTERPOLATE_LANCZOS)
		picture.save_png(folder.path_join("%s_small_120x45.png" % plan))


func _picture() -> Image:
	for i in 8:
		await RenderingServer.frame_post_draw
	return sheet.get_texture().get_image()


# --- The machines -------------------------------------------------------------------------------------------------

func _mech(text: String, at: Vector3, turn := 0.0, big := 1.0, tilt := -0.05) -> Node3D:
	var rig := Factory.make(text)
	stage.add_child(rig)
	rig.position = at
	rig.rotation.y = turn
	rig.scale = Vector3.ONE * big
	rig.get_node("Chassis").rotation.x = tilt
	for part: GeometryInstance3D in rig.find_children("*", "GeometryInstance3D", true, false):
		part.layers |= EDGE
	return rig


func _lord(maker: Script, at: Vector3, big: float, turn := 0.0, seconds := 1.0) -> Node3D:
	var goal := Node3D.new()
	stage.add_child(goal)
	goal.position = Vector3(0, 0, 20)
	var lord: Node3D = maker.new()
	stage.add_child(lord)
	lord.set_physics_process(false)
	if maker == General:
		lord.pilot = goal
	lord.deploy(goal)
	for i in roundi(seconds / TICK):
		lord._physics_process(TICK)
	lord.position = at
	lord.rotation.y = turn
	lord.scale = Vector3.ONE * big
	lord.get_node("Chassis").rotation.x = 0.0
	return lord


func _lamp(at: Vector3, tint: Color, power: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = tint
	light.light_energy = power
	light.omni_range = reach
	stage.add_child(light)


func _look(at: Vector3, goal: Vector3, angle: float) -> void:
	cam.position = at
	cam.look_at(goal)
	cam.fov = angle
	cam.h_offset = 0.0
	cam.v_offset = 0.0


## A: the 車 with its two swords in front of the general 將, under the red moon.
func _plan_a() -> void:
	arena.mood(10, 0)
	_mech("車", Vector3(-2.7, 0, 7.2), 0.20, 1.25)
	_lord(General, Vector3(2.7, 0, 0.5), 1.2, -0.16, 2.2)
	_lamp(Vector3(-4.2, 3.0, 10.0), Color("bff5ea"), 2.2, 9.0)
	_lamp(Vector3(3.0, 1.0, 1.5), Color("ff5a2a"), 4.0, 11.0)
	for i in 30:
		await physics_frame


func _view_a(kind: String, wide: float) -> void:
	_look(Vector3(-0.85, 0.9, 14.3), Vector3(0.35, 1.75, 0), 59.0)
	if wide > 2.0:
		_look(Vector3(-0.8, 1.2, 14.4), Vector3(0.7, 2.6, 0), 31.0)


## B: all four machines in a row, the title in the evening sky above them.
func _plan_b() -> void:
	arena.mood(1, 0)
	_mech("馬", Vector3(-4.4, 0, 3.6), 0.18, 1.0)
	_mech("車", Vector3(-1.35, 0, 5.0), 0.10, 1.0)
	_mech("炮", Vector3(1.75, 0, 5.0), -0.10, 1.0)
	_mech("象", Vector3(4.7, 0, 3.6), -0.18, 1.0)
	_lamp(Vector3(0, 3.5, 10.0), Color("ffe3b5"), 3.0, 12.0)
	for i in 30:
		await physics_frame


func _view_b(kind: String, wide: float) -> void:
	_look(Vector3(0, 1.2, 15.2), Vector3(0, 4.0, 0), 42.0)
	if wide > 2.0:
		_look(Vector3(0, 1.6, 14.0), Vector3(0, 2.4, 0), 27.0)


## C: a duel seen from the ground, the small 車 against the towering 死.
func _plan_c() -> void:
	arena.mood(5, 0)
	_mech("車", Vector3(1.75, 0, 8.6), 0.30, 0.50)
	_lord(Giant, Vector3(4.0, 0, -0.6), 1.9, -0.22, 1.2)
	_lamp(Vector3(0.6, 1.8, 10.6), Color("a9fff0"), 1.6, 5.0)
	_lamp(Vector3(2.5, 0.8, 4.6), Color("ff4a22"), 5.0, 9.0)
	for i in 30:
		await physics_frame


func _view_c(kind: String, wide: float) -> void:
	_look(Vector3(0.2, 0.75, 13.2), Vector3(-0.1, 2.9, 0), 55.0)
	if wide > 2.0:
		_look(Vector3(-0.6, 0.5, 13.4), Vector3(0.3, 2.9, 0), 33.0)


## D: the rare enemies as on a theatre poster, 雨 in the middle. The models are those of the branch in --path.
func _guest(text: String, at: Vector3, turn: float, big: float, clock := 0.0, lamps := 4) -> Node3D:
	var guest: Node3D = load("res://specials/rare_rig.gd").new(text)
	stage.add_child(guest)
	guest.position = at
	guest.rotation.y = turn
	guest.scale = Vector3.ONE * big
	guest.clock = clock
	guest.gaze = at + Vector3(0, 0, 9)
	guest.get_node("Chassis").rotation.x = -0.03
	if text == "雨":
		guest.set_lamps(lamps)
	for part: GeometryInstance3D in guest.find_children("*", "GeometryInstance3D", true, false):
		part.lod_bias = 8.0
	return guest


## Character: [place, turn, size] for wide pictures, then for upright ones. The figures are open strokes: none may stand
## behind another, or nobody can read either.
const TROUPE := {
	"雨": [[Vector3(0.85, 1.55, 2.0), 0.0, 1.28], [Vector3(-0.55, 3.6, 0.5), 0.0, 1.32]],
	"奶奶": [[Vector3(-4.95, 0.1, 1.6), 0.14, 1.13], [Vector3(-2.0, 0.1, 2.6), 0.10, 0.78]],
	"熙": [[Vector3(5.95, 0.1, 1.8), -0.16, 1.28], [Vector3(2.65, 0.1, 2.9), -0.10, 0.90]],
	"車": [[Vector3(0.60, 0.72, 6.6), 0.0, 0.42], [Vector3(0.32, 0.05, 6.4), 0.0, 0.36]],
}
const DIVE := 0.62 # 車 lies on its back like a car: it has to tip towards the viewer to be read.


func _plan_d1() -> void:
	arena.mood(1, 0)
	troupe = {}
	for text: String in TROUPE:
		troupe[text] = _mech(text, Vector3.ZERO) if text == "車" else _guest(text, Vector3.ZERO, 0.0, 1.0, 1.7 if text == "熙" else 0.0)
	for part: GeometryInstance3D in troupe["奶奶"].find_children("*", "GeometryInstance3D", true, false):
		part.layers |= EDGE # Her outline, against the dark hills.
	_lamp(Vector3(-1.5, 4.2, 8.0), Color("ffe9cf"), 3.0, 10.0)
	_lamp(Vector3(3.0, 1.6, 7.0), Color("ff9ad0"), 1.4, 7.0)
	_lamp(Vector3(-6.6, 3.6, 0.4), Color("ffd9a0"), 5.0, 6.0)
	_lamp(Vector3(0.2, 1.6, 9.0), Color("bff5ea"), 1.6, 3.6)


func _view_d1(kind: String, wide: float) -> void:
	for text: String in TROUPE:
		var way: Array = TROUPE[text][int(wide < 1.0)]
		troupe[text].position = way[0]
		troupe[text].rotation.y = way[1]
		troupe[text].scale = Vector3.ONE * way[2]
		if text == "車":
			troupe[text].get_node("Chassis").rotation.x = DIVE
		else:
			troupe[text]._last = troupe[text].global_position
			troupe[text].gaze = way[0] + Vector3(0, 0, 9)
			troupe[text].visible = not kind.ends_with("icon")
	_look(Vector3(0, 1.6, 14.2), Vector3(0, 1.95, 0), 50.0)
	match kind:
		"small":
			_look(Vector3(0, 2.0, 14.0), Vector3(0, 3.0, 0), 27.0)
		"header", "library_header":
			_look(Vector3(0, 1.6, 14.2), Vector3(0, 1.95, 0), 51.0)
		"hero":
			_look(Vector3(0, 1.6, 14.2), Vector3(0, 2.75, 0), 43.0)
		"background":
			_look(Vector3(0, 1.6, 14.2), Vector3(0, 2.6, 0), 50.0)
		"page": # The words and buttons of the page stand below the figures.
			_look(Vector3(0, 1.9, 14.2), Vector3(0, 0.55, 0), 56.0)
		"vertical":
			_look(Vector3(0.1, 1.8, 16.2), Vector3(0.1, 2.55, 0), 51.0)
		"library":
			_look(Vector3(0.1, 1.8, 17.2), Vector3(0.1, 2.5, 0), 55.0)
		"icon", "app_icon": # Only our own machine, close.
			troupe["車"].position = Vector3(0, 0, 5.0)
			troupe["車"].scale = Vector3.ONE
			_look(Vector3(0, 1.5, 14.2), Vector3(0, 1.22, 5.0), 24.0)


func _plan_d2() -> void:
	arena.mood(8, 0)
	_guest("雨", Vector3(2.7, 0, 5.0), -0.12, 1.34)
	_guest("奶奶", Vector3(-3.2, 0, 2.6), 0.18, 1.7)
	_guest("熙", Vector3(0.95, 3.1, -5.0), 0.0, 1.5, 1.7)
	_lamp(Vector3(-1.5, 4.0, 9.5), Color("ffe9cf"), 3.0, 10.0)
	_lamp(Vector3(4.0, 2.0, 8.0), Color("9ad4ff"), 1.6, 7.0)
	_lamp(Vector3(0.8, 5.5, -1.5), Color("ffb0dc"), 4.0, 8.0)
	for i in 60:
		await physics_frame


func _view_d2(kind: String, wide: float) -> void:
	_look(Vector3(0, 1.6, 14.2), Vector3(0, 1.95, 0), 47.0)
	if wide > 2.0:
		_look(Vector3(0, 2.0, 14.0), Vector3(0, 3.0, 0), 27.0)


## Half of her face with perfect make-up, half of it ruined: the same pose twice, each shown on one side of the picture.
func _plan_d3() -> void:
	arena.mood(10, 0)
	halves = [_guest("雨", Vector3(0, 0, 4.0), 0.0, 2.6), _guest("雨", Vector3(0, 0, 4.0), 0.0, 2.6)]
	for i in 60:
		await physics_frame
	for i in 2:
		var half := halves[i]
		half.set_process(false)
		half._body.transform = Transform3D.IDENTITY
		half.get_node("Chassis").rotation.x = 0.0
		for id: String in half._homes:
			half._part(id).transform = Transform3D(Basis.IDENTITY, half._homes[id])
		half._face.set_shader_parameter(&"ruin", 3.0 * i)
		half._face.set_shader_parameter(&"blink", 0.0)
		half._part("Face").visible = i == 0
		for id: String in ["Fury", "Jaw", "Fangs"]:
			half._part(id).visible = i == 1
		half._part("Jaw").rotation.x = 0.16
	face = halves[0]._part("Head").global_position
	_lamp(face + Vector3(-3.5, 2.5, 5.0), Color("ffe9cf"), 3.0, 11.0)
	_lamp(face + Vector3(4.0, -1.0, 3.0), Color("ff4a2a"), 5.0, 9.0)


func _view_d3(kind: String, wide: float) -> void:
	_look(face + Vector3(0, 0.2, 10.6), face + Vector3(0, -0.35, 0), 38.0)
	if wide > 2.0:
		_look(face + Vector3(0, 0.4, 9.0), face + Vector3(0, 0.1, 0), 20.0)


# --- The title ----------------------------------------------------------------------------------------------------

## Where the name stands: its middle as a share of the picture, its width as a share, the number of lines,
## and the height at which the subtitle stands when that is not right below the name.
const PLACES := {
	"a": {"main": [0.5, 0.70, 0.70], "small": [0.5, 0.50, 0.93]},
	"b": {"main": [0.5, 0.21, 0.74, 1, 0.885], "small": [0.5, 0.50, 0.93]},
	"d1": {"share": [0.5, 0.74, 0.58], 
		"main": [0.5, 0.765, 0.58], "small": [0.5, 0.50, 0.93], "header": [0.5, 0.755, 0.50],
		"vertical": [0.5, 0.80, 0.88], "library": [0.5, 0.80, 0.90],
	},
	"d2": {"main": [0.5, 0.735, 0.62], "small": [0.5, 0.50, 0.93]},
	"d3": {"main": [0.5, 0.735, 0.62], "small": [0.5, 0.50, 0.93]},
	"c": {"main": [0.235, 0.45, 0.385, 2], "small": [0.5, 0.50, 0.93]},
}


func _title(plan: String, kind: String, area: Vector2) -> void:
	var small := kind == "small"
	var place: Array = [0.5, 0.48, 0.95] if kind == "title" else [0.5, 0.5, 0.94] if kind == "logo" else PLACES[plan].get(kind.trim_prefix("library_"), PLACES[plan].main)
	var word := Lettering.new()
	word.rows = place[3] if place.size() > 3 else 1
	word.size = area.x * place[2] / word.width() * word.size
	word.spread = 0.0 if small else 1.0
	word.rim = 4.5 if small else 3.2
	word.position = Vector2(area.x * place[0] - word.width() * 0.5, area.y * place[1] - word.height() * 0.5)
	if kind not in CLEAR:
		if word.rows == 1:
			_veil(Rect2(0, word.position.y - word.size * 0.55, area.x, word.size * 2.1), Vector2.DOWN, 0.45 if small else 0.60)
		else:
			_veil(Rect2(-area.x * 0.3, 0, area.x * 1.05, area.y), Vector2.RIGHT, 0.75)
	cover.add_child(word)
	if small or kind == "title":
		return
	var foot := word.position + Vector2(0, word.height() + word.size * 0.13)
	if place.size() > 4:
		foot.y = area.y * place[4]
	var tall := word.size * (0.21 if word.rows == 1 else 0.17)
	var x := foot.x
	if opt.sub:
		var wide := serif.get_string_size(opt.sub, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall)).x + tall * 0.9
		var seal := ColorRect.new()
		seal.color = CINNABAR
		seal.position = foot
		seal.size = Vector2(wide, tall * 1.42)
		cover.add_child(seal)
		_words(opt.sub, serif, Vector2(foot.x + tall * 0.45, foot.y), tall, Color("fff1d0"), 0.0)
		x += wide + tall * 0.7
	if opt.en:
		var free: float = foot.x + word.width() - x
		var plain := sans.get_string_size(opt.en, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tall)).x
		var gap: float = clampf((free - plain) / maxi(opt.en.length() - 1, 1), 0.0, tall * 0.55)
		_words(opt.en, sans, Vector2(x, foot.y), tall, Color("f0cf92"), gap)


func _words(text: String, font: Font, at: Vector2, tall: float, tint: Color, gap: float) -> void:
	var spaced := FontVariation.new()
	spaced.base_font = font
	spaced.spacing_glyph = int(gap)
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", spaced)
	label.add_theme_font_size_override("font_size", int(tall))
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_outline_color", Color("041013"))
	label.add_theme_constant_override("outline_size", int(tall * 0.3) if tint != Color("fff1d0") else 0)
	cover.add_child(label)
	label.reset_size()
	label.position = at + Vector2(0, tall * 0.71 - label.size.y * 0.5)


## Darkens a band behind the name. `way` is the direction in which it fades in and out.
func _veil(box: Rect2, way: Vector2, depth: float) -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.32, 0.72, 1.0])
	var dark := Color("031012", depth)
	fade.colors = PackedColorArray([Color(dark, 0), dark, dark, Color(dark, 0)])
	var paint := GradientTexture2D.new()
	paint.gradient = fade
	paint.fill_to = way
	paint.width = 512
	paint.height = 512
	var band := TextureRect.new()
	band.texture = paint
	band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	band.position = box.position
	band.size = box.size
	cover.add_child(band)
