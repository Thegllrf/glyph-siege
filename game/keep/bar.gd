extends Control
## Health of the taiji core, below the pilot's own panel. A passive view.

const Say := preload("res://tongue/say.gd")
const FRAME := Vector2(1600, 900)
const BOX := Rect2(35, 103, 326, 62)
const TRACK := Rect2(123, 140, 211, 9)
const SEAL := Vector2(76, 134)
const CYAN := Color("8cdbc9")
const RED := Color("ff785e")
const WHITE := Color("fff4da")
const EDGE := Color("86724e")
const INK := Color("091312e5")
const ALARM_TIME := 0.7

var _core: Node3D
var _alarm := 0.0
var _hp := 0
var _max_hp := 0
var _yang := PackedVector2Array()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# Left half, plus the head above the centre, minus the tail below it. The outer arc needs
	# finer steps: where it meets the tail the two outlines would cross otherwise.
	for i in 49:
		_yang.append(SEAL + Vector2.from_angle(PI * 0.5 + i * PI / 48) * 19)
	for i in range(1, 13):
		_yang.append(SEAL + Vector2(0, -9.5) + Vector2.from_angle(-PI * 0.5 + i * PI / 12) * 9.5)
	for i in range(1, 12):
		_yang.append(SEAL + Vector2(0, 9.5) + Vector2.from_angle(-PI * 0.5 - i * PI / 12) * 9.5)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


## Shows this core from now on; null hides the bar.
func watch(core: Node3D) -> void:
	if is_instance_valid(_core):
		_core.struck.disconnect(_on_struck)
	_core = core
	_alarm = 0.0
	visible = core != null
	if core:
		core.struck.connect(_on_struck)
	queue_redraw()


func _on_struck(_amount: int, _left: int) -> void:
	_alarm = ALARM_TIME
	queue_redraw()


func _process(delta: float) -> void:
	if not is_instance_valid(_core):
		if visible:
			hide()
		return
	if _alarm > 0.0:
		_alarm = maxf(0.0, _alarm - delta)
		queue_redraw()
	elif _core.hp != _hp or _core.max_hp != _max_hp:
		queue_redraw()


func _text(message: String, x: float, y: float, px: int, color: Color, align := 0.0, room := 0.0) -> void:
	var font := get_theme_default_font()
	message = Say.of(message)
	if room and Say.code != "zh":
		px = Say.fit(font, message, px, room, 13)
	x -= font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * align
	draw_string(font, Vector2(x, y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	if not is_instance_valid(_core):
		return
	_hp = _core.hp
	_max_hp = _core.max_hp
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var share := float(_hp) / _max_hp
	var tint := RED if share < _core.DANGER else CYAN
	var heat := _alarm / ALARM_TIME
	var a := BOX.position
	var b := BOX.end
	var path := PackedVector2Array([a + Vector2(13, 0), Vector2(b.x, a.y), b - Vector2(0, 13),
		b - Vector2(13, 0), Vector2(a.x, b.y), a + Vector2(0, 13)])
	draw_colored_polygon(path, INK.lerp(Color("4a1712e5"), heat))
	path.append(path[0])
	draw_polyline(path, EDGE.lerp(RED, heat), 1.5 + 1.5 * heat, true)
	var seal := tint.lerp(RED, heat) if _hp > 0 else EDGE
	draw_colored_polygon(_yang, seal)
	draw_circle(SEAL + Vector2(0, -9.5), 2.8, INK)
	draw_circle(SEAL + Vector2(0, 9.5), 2.8, seal)
	draw_circle(SEAL, 22, seal, false, 1.6, true)
	# Same width in both states, so nothing jumps while the core is under attack.
	if _hp > 0 or Say.code == "zh":
		_text("核心受击" if heat > 0.0 and _hp > 0 else "太极核心", 122, 131, 20, RED if heat > 0.0 else WHITE, 0.0, 126)
	if _hp <= 0:
		_text("陷落", 208 if Say.code == "zh" else 122, 131, 17, RED, 0.0, 140)
	_text("%d / %d" % [_hp, _max_hp], TRACK.end.x, 131, 18, tint, 1.0)
	draw_rect(TRACK, Color(EDGE, 0.55))
	draw_rect(Rect2(TRACK.position, Vector2(TRACK.size.x * share, TRACK.size.y)), tint)
