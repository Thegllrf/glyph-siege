extends Control
## Two small buttons at the foot of the settings page: 制作名单 and 打开日志文件夹.

const Page := preload("res://credits/page.gd")
const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const BRASS := Color("e3bf7c")
const HAIR := Color("655b43")
const PAGE_BUTTON := Rect2(636, 727, 118, 42)
const LOG_BUTTON := Rect2(766, 727, 160, 42)

var page := Page.new()
var _doors := {} # Button -> its Chinese text.


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_button("制作名单", PAGE_BUTTON, page.open)
	if not OS.has_feature("web"): # The browser has no folder to open.
		_button("打开日志文件夹", LOG_BUTTON, open_logs)
	add_child(page)
	_retell()


## The words on the buttons, in the language of now.
func _retell() -> void:
	for button: Button in _doors:
		var made := [19, PackedStringArray([Say.of(_doors[button])])]
		if not Flow.han():
			made = Flow.lay(button.get_theme_font("font"), made[1][0], 19, button.size.x - 12, 2, 12)
		button.text = "\n".join(made[1])
		button.add_theme_font_size_override("font_size", made[0])
		button.add_theme_constant_override("line_spacing", -4 if made[1].size() > 1 else 0)


## The last five starts are kept there. Players can send the files when something goes wrong.
func open_logs() -> void:
	if DisplayServer.get_name() != "headless":
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(ProjectSettings.get_setting("debug/file_logging/log_path").get_base_dir()), true)


func _button(text: String, box: Rect2, action: Callable) -> void:
	var button := Button.new()
	button.name = text
	button.focus_mode = FOCUS_NONE
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, BRASS)
	for state: String in ["normal", "hover", "pressed"]:
		var plate := StyleBoxFlat.new()
		plate.bg_color = Color("1e2a2a") if state == "normal" else Color("38433b")
		plate.border_color = HAIR if state == "normal" else BRASS
		plate.set_border_width_all(1)
		button.add_theme_stylebox_override(state, plate)
	button.position = box.position
	button.size = box.size
	button.pressed.connect(action)
	add_child(button)
	_doors[button] = text
