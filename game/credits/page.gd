extends Control
## 制作名单: who made what, and the full text of the licences on a second leaf. It lies over the
## settings page, which hears nothing while it is open.

const Licences := preload("res://credits/licences.gd")
const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const FRAME := Vector2(1600, 900)
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const INK := Color("0d1718")
const PAGE := Rect2(270, 60, 1060, 780)
const TEXT := Rect2(330, 196, 940, 536)
const LEAF := Rect2(330, 756, 220, 56)
const DONE := Rect2(1010, 756, 260, 56)
const SONG := preload("res://fonts/serif.tres")
## The first two paragraphs belong together: whoever reads the one must see the other.
const CREDITS := [
	["", "受汉字机甲题材启发，代码和美术全部独立制作。\n代码、模型、特效、音乐、音效和文字，都是在 AI 工具帮助下制作的。\n模型由脚本生成，音乐和音效由程序合成。游戏运行时不使用 AI。"],
	["引擎", "Godot Engine %s，MIT 许可\n© 2014 至今 Godot Engine contributors，© 2007–2014 Juan Linietsky, Ariel Manzur"],
	["字体", "Glyph Siege Sans，由 Noto Sans SC 2.004 删减而来\nGlyph Siege Serif，由 Noto Serif SC 2.003 删减而来\n© Adobe，SIL Open Font License 1.1\n西文和数字用引擎自带的字体"],
	["第三方组件", "引擎用到的 %d 个组件，各有自己的许可，写在「许可全文」里"],
]

var _text := RichTextLabel.new()
var _full := false # The leaf with the licences.
var _under := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_text.position = TEXT.position
	_text.size = TEXT.size
	_text.focus_mode = FOCUS_NONE
	_text.threaded = true # The licences are long.
	_text.add_theme_constant_override("line_separation", 6)
	_text.add_theme_color_override("default_color", PAPER)
	add_child(_text)
	visibility_changed.connect(func() -> void:
		if visible and not is_visible_in_tree():
			hide()) # The settings page was closed from outside.


func open() -> void:
	_turn(false)
	show()


func _retell() -> void:
	_turn(_full)


func _turn(full: bool) -> void:
	_full = full
	_text.clear()
	if full:
		_text.push_font_size(17)
		_text.push_color(FADED)
		_text.add_text(Licences.fonts() + "\n\n" + Licences.godot())
	else:
		for part: Array in CREDITS:
			if part[0] != "":
				_text.push_font_size(12)
				_text.add_text("\n")
				_text.pop()
				_text.push_font(SONG, 27)
				_text.push_color(BRASS)
				_text.add_text(Say.of(part[0]) + "\n")
				_text.pop()
				_text.pop()
			var words: String = part[1]
			if words.contains("%s"):
				words = Say.put(words, Licences.version())
			elif words.contains("%d"):
				words = Say.put(words, Engine.get_copyright_info().size() - 1)
			else:
				words = Say.of(words)
			_text.push_font_size(22)
			_text.add_text(words + "\n")
			_text.pop()
	_text.scroll_to_line(0)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or event.keycode == KEY_M or event.meta_pressed or event.ctrl_pressed or event.alt_pressed:
		return
	get_viewport().set_input_as_handled()
	if not event.pressed:
		return
	var bar := _text.get_v_scroll_bar()
	match event.keycode:
		KEY_UP, KEY_W: bar.value -= 60
		KEY_DOWN, KEY_S: bar.value += 60
		KEY_PAGEUP: bar.value -= bar.page * 0.9
		KEY_PAGEDOWN, KEY_SPACE: bar.value += bar.page * 0.9
		KEY_HOME: bar.value = 0
		KEY_END: bar.value = bar.max_value
		KEY_TAB:
			if not event.echo:
				_turn(not _full)
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				hide()


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		return
	accept_event()
	var at: Vector2 = event.position * FRAME / size
	_under = "leaf" if LEAF.has_point(at) else "done" if DONE.has_point(at) else ""
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _under == "leaf":
			_turn(not _full)
		elif _under == "done":
			hide()
	mouse_default_cursor_shape = CURSOR_ARROW if _under == "" else CURSOR_POINTING_HAND
	queue_redraw()


func _plate(r: Rect2, base: Color, edge: Color, cut := 8.0) -> void:
	var shape := PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(0, cut),
		r.end - Vector2(cut, 0), Vector2(r.position.x, r.end.y), r.position + Vector2(0, cut)])
	draw_colored_polygon(shape, base)
	shape.append(shape[0])
	draw_polyline(shape, edge, 1.5, true)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	draw_rect(Rect2(Vector2.ZERO, FRAME), Color("030708e0"))
	_plate(PAGE, Color("0c1516"), BRASS, 32)
	_plate(PAGE.grow(-8), Color("0d1718"), HAIR, 27)
	var title := Say.of("许可全文" if _full else "制作名单")
	if Flow.han():
		draw_string(SONG, Vector2(330, 152), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, PAPER)
	else:
		Flow.write(self, SONG, title, Vector2(330, 152), 52, 600, PAPER)
	var version := Say.of(preload("res://core/names.gd").FULL) + " " + str(ProjectSettings.get_setting("application/config/version"))
	draw_string(get_theme_default_font(), Vector2(970, 148), version, HORIZONTAL_ALIGNMENT_RIGHT, 300, 21, FADED)
	draw_line(Vector2(330, 178), Vector2(1270, 178), HAIR, 1.5)
	draw_line(Vector2(330, 742), Vector2(1270, 742), HAIR, 1.5)
	_action(LEAF, "制作名单" if _full else "许可全文", "Tab", _under == "leaf", false)
	_action(DONE, "返回", "Esc", _under == "done", true)


func _action(r: Rect2, text: String, key: String, hot: bool, solid: bool) -> void:
	var ink := INK if solid else BRASS
	_plate(r, Color("ffdda0") if hot and solid else BRASS if solid else Color("38433b") if hot else Color("1e2a2a"), BRASS if solid or hot else HAIR)
	if Flow.han():
		draw_string(get_theme_default_font(), Vector2(r.position.x + 24, r.position.y + 37), Say.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, ink)
	else:
		Flow.write(self, get_theme_default_font(), Say.of(text), Vector2(r.position.x + 22, r.position.y + 37), 25, r.size.x - 106, ink, 0.0, 2)
	var cap := Rect2(r.end.x - 74, r.position.y + 12, 56, 32)
	draw_rect(cap, ink, false, 1.25)
	draw_string(get_theme_default_font(), Vector2(cap.position.x, cap.position.y + 23), key, HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, 19, ink)
