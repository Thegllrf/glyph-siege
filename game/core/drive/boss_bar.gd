extends Control
## The strength of the giant under the clock: its own gauge can leave the picture.

const Say := preload("res://tongue/say.gd")
const BOX := Rect2(520, 176, 560, 16)
const RIM := Color("c7a669")
const PAPER := Color("fff4da")
const INK := Color("091312e5")
const RED := Color("ff5338")
const LOSS := Color("ffd9a0") # What the last hits took, for a moment.

var giant: Node3D
var _name := ""
var _level := 1.0
var _trail := 1.0
var _song := preload("res://phases/elements.gd").song()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func follow(target: Node3D, title: String) -> void:
	giant = target
	_name = title
	_level = 1.0
	_trail = 1.0
	show()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or get_tree().paused:
		return
	if not is_instance_valid(giant):
		hide()
		return
	var level: float = float(giant.hp) / giant.max_hp
	var trail := maxf(level, move_toward(_trail, level, delta * 0.25))
	if level == _level and trail == _trail:
		if level == 0.0:
			hide()
		return
	_level = level
	_trail = trail
	queue_redraw()


func _draw() -> void:
	draw_style_box(_plate(), BOX.grow(5))
	draw_rect(Rect2(BOX.position, Vector2(BOX.size.x * _trail, BOX.size.y)), LOSS)
	draw_rect(Rect2(BOX.position, Vector2(BOX.size.x * _level, BOX.size.y)), RED)
	for third in [1, 2]: # It changes its attacks at these marks.
		var x: float = BOX.position.x + BOX.size.x * third / 3.0
		draw_line(Vector2(x, BOX.position.y), Vector2(x, BOX.end.y), INK, 3)
	var called := Say.word(_name)
	if called != _name:
		var font := get_theme_default_font()
		for ink: Array in [[Vector2(1, 1), INK], [Vector2.ZERO, PAPER]]:
			draw_string(font, Vector2(BOX.position.x + 12, BOX.end.y - 2) + ink[0], called, HORIZONTAL_ALIGNMENT_LEFT, 170, 15, ink[1])
	var badge := Vector2(BOX.position.x - 30, BOX.get_center().y)
	draw_circle(badge, 24, INK, true, -1, true)
	draw_circle(badge, 24, RIM, false, 2, true)
	var wide := _song.get_string_size(_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string(_song, badge + Vector2(-wide * 0.5, 11), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, PAPER)


func _plate() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = INK
	plate.border_color = RIM
	plate.set_border_width_all(2)
	return plate
