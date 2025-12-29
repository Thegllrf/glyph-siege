extends Control
## The choice of the difficulty on the title: three small plates beside 守核挑战, also with the
## arrow keys. A difficulty that is still closed says how it opens.
signal chosen

const Options := preload("res://setup/options.gd")
const Tiers := preload("res://round/tiers.gd")
const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const PLATE := Vector2(150, 27)
const PITCH := 33.0
const BRASS := Color("e0b977")
const TEXT := Color("f2eee0")
const DIM := Color("b0b9b0")
const HAIR := Color("756648")
const INK := Color("101818")

var _buttons: Array[Button] = []
var _asked := -1 # The closed one that the player tried last.


func _init() -> void:
	position = Vector2(703, 500)
	size = Vector2(PLATE.x, PITCH * 2 + PLATE.y)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	Options.load_once()
	for i in Tiers.LEVELS.size():
		var button := Button.new()
		button.name = Tiers.LEVELS[i].name
		button.focus_mode = FOCUS_NONE
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.position = Vector2(0, i * PITCH)
		button.size = PLATE
		button.pressed.connect(pick.bind(i))
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		add_child(button)
		_buttons.append(button)


func pick(number: int) -> void:
	_asked = -1 if Options.choose(number) else number
	queue_redraw()
	chosen.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.is_pressed() or event.is_echo():
		return
	var step := int(event.keycode == KEY_DOWN) - int(event.keycode == KEY_UP)
	if step:
		get_viewport().set_input_as_handled()
		pick(clampi(Options.tier + step, 0, Tiers.LEVELS.size() - 1))


func _draw() -> void:
	var font := get_theme_default_font()
	for i in _buttons.size():
		var open := Options.is_open(i)
		var active := i == Options.tier
		var hot := _buttons[i].is_hovered()
		var box := _buttons[i].get_rect()
		draw_rect(box, BRASS if active else Color("2d3938") if hot and open else Color("121d1eeb"))
		draw_rect(box, BRASS if active or hot and open else HAIR, false, 1.5)
		var ink := INK if active else TEXT if open else Color(DIM, 0.6)
		var han := Flow.han()
		if han:
			draw_string(font, box.position + Vector2(14, 20), Say.of(Tiers.LEVELS[i].name), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ink)
		else:
			Flow.write(self, font, Say.of(Tiers.LEVELS[i].name), box.position + Vector2(14, 20), 18, PLATE.x - 62, ink)
		if not open:
			var need := Say.put("通关%s后开放", Tiers.LEVELS[i - 1].name)
			if hot or i == _asked:
				draw_string(font, box.position + Vector2(PLATE.x + 12, 20), need, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, BRASS)
			if han:
				draw_string(font, box.position + Vector2(0, 19), Say.of("未开放"), HORIZONTAL_ALIGNMENT_RIGHT, PLATE.x - 12, 14, ink)
			else: # No room for words: a lock.
				var lock := box.position + Vector2(PLATE.x - 21, 15)
				draw_rect(Rect2(lock + Vector2(-6, -2), Vector2(12, 9)), ink)
				draw_arc(lock + Vector2(0, -2), 4.0, PI, TAU, 9, ink, 1.6, true)
		elif active:
			draw_string(font, box.position + Vector2(0, 20), "↑ ↓", HORIZONTAL_ALIGNMENT_RIGHT, PLATE.x - 12, 16, ink)
