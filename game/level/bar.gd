extends Control
## The thin experience bar under the weapon panel. It reads the track, nobody has to notify it.

const Say := preload("res://tongue/say.gd")
const FRAME := Vector2(1600, 900)
const BOX := Rect2(38, 872, 377, 14)
const TROUGH := Rect2(89, 875, 323, 8) # Its outline ends at the edge of BOX.
const INK := Color("0d1718")
const EDGE := Color("86724e")
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FLASH := 0.7

var _track: RefCounted
var _shown := 0.0 # Level and share of the next one, follows the track smoothly.
var _flash := 0.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Shows this track from now on; null hides the bar.
func watch(track: RefCounted) -> void:
	_track = track
	_shown = _goal() if track else 0.0
	_flash = 0.0
	visible = track != null
	queue_redraw()


func _goal() -> float:
	return _track.level + float(_track.xp) / _track.next_xp()


func _process(delta: float) -> void:
	if _track == null:
		return
	var goal := _goal()
	if _shown == goal and _flash == 0.0:
		return
	var before := int(_shown)
	_shown = lerpf(_shown, goal, 1.0 - exp(-9.0 * delta))
	if absf(goal - _shown) < 0.002:
		_shown = goal
	_flash = FLASH if int(_shown) > before else maxf(0.0, _flash - delta)
	queue_redraw()


func _draw() -> void:
	if _track == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var glow := _flash / FLASH
	var tone := BRASS.lerp(PAPER, glow)
	draw_rect(BOX, INK)
	# The number is larger than the unit, because the whole bar is only 14 high.
	var font := get_theme_default_font()
	var number := str(int(_shown))
	if Say.code == "zh":
		var width := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(font, Vector2(65 - width, 885), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, tone)
		draw_string(font, Vector2(68, 884), "级", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tone)
	else: # "Lv. 10": each language has its own order.
		var level := Say.put("%d 级", int(_shown))
		draw_string(font, Vector2(BOX.position.x + 4, 884), level, HORIZONTAL_ALIGNMENT_RIGHT, TROUGH.position.x - BOX.position.x - 9, Say.fit(font, level, 15, TROUGH.position.x - BOX.position.x - 9, 10), tone)
	draw_rect(TROUGH, Color("2a3430"))
	draw_rect(Rect2(TROUGH.position, Vector2(TROUGH.size.x * fposmod(_shown, 1.0), TROUGH.size.y)), tone)
	for i in range(1, 4):
		draw_rect(Rect2(TROUGH.position.x + TROUGH.size.x * i / 4.0, TROUGH.position.y, 1.5, TROUGH.size.y), INK)
	draw_rect(TROUGH.grow(2.0), EDGE.lerp(PAPER, glow), false, 1.5)
