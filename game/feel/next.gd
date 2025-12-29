extends Control
## What comes next, beside the clock: the name of the next large formation and the seconds until then.
## While the board is empty Enter calls it at once.

const Say := preload("res://tongue/say.gd")
const NAMES := {"arc": "弧阵", "pincer": "夹击", "ring": "合围", "front": "强攻", "knives": "刀阵"}
const LAST := "收尾"
const FRAME := Vector2(1600, 900)
const PLATE := Rect2(956, 28, 232, 58)
const INK := Color("0d1718e0")
const EDGE := Color("655b43")
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HOT := Color("ff8a5c")
const SOON := 3
const HOLD := 0.3 # So long the board has to be empty, or the offer would flicker.

var _app: Node
var _calm := 0.0
var _seen := ["", 0, false, false] # What is drawn: name, seconds, whether it can be called, whether the round is closing.


func _init(app: Node) -> void:
	_app = app
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Nobody here, nobody on the way and no giant to come.
func ready_to_call() -> bool:
	return _app.mode == _app.Mode.RUNNING and _calm >= HOLD and not _app.waves.closing


func call_next() -> bool:
	if not ready_to_call():
		return false
	_calm = 0.0
	var saved: float = _app.waves.hasten()
	_app.run.skip(saved)
	_app.siege.escort.skip(saved)
	return true


func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var waves: Node = _app.waves
	var giant: bool = _app.siege._guest_at != INF or is_instance_valid(_app.siege.giant) and _app.siege.giant.alive
	var free: bool = waves.calm() and not giant
	_calm = _calm + delta if free and not _app.run.settled else 0.0
	if waves.closing and _calm >= HOLD:
		_calm = 0.0
		_app.run.skip(_app.run.Schedule.ends(_app.run.held + 1) - _app.run.elapsed)


func _process(_delta: float) -> void:
	visible = _app.mode == _app.Mode.RUNNING and not _app.run.settled
	if not visible:
		return
	var next: Dictionary = _app.waves.outlook()
	var title := "·".join(next.forms.map(func(form: String) -> String: return NAMES[form])) if next.forms else LAST
	var now := [title, ceili(next.left), ready_to_call(), _app.waves.closing]
	if now != _seen:
		_seen = now
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER] and call_next():
		get_viewport().set_input_as_handled()


func _draw() -> void:
	var left: int = _seen[1]
	var open: bool = _seen[2]
	if left <= 0 and not open and not _seen[3]:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	var a := PLATE.position
	var b := PLATE.end
	var path := PackedVector2Array([a + Vector2(12, 0), Vector2(b.x, a.y), b - Vector2(0, 12), b - Vector2(12, 0), Vector2(a.x, b.y), a + Vector2(0, 12), a + Vector2(12, 0)])
	draw_colored_polygon(path, INK)
	draw_polyline(path, BRASS if open else EDGE, 1.5, true)
	if _seen[3]:
		_text(Say.of("清场即收兵"), 1072, 65, 22, PAPER, 208, true)
	elif open:
		draw_rect(Rect2(970, 42, 54, 30), BRASS)
		_text(Say.of("回车"), 997, 64, 19, Color("0d1718"), 48, true)
		var order := Say.of("提前收兵" if left <= 0 else "提前收尾") if left <= 0 or _seen[0] == LAST else Say.put("叫%s", names())
		_text(order, 1036, 65, 22, PAPER, 144)
	else:
		_text(Say.of("下一波"), 972, 52, 15, FADED, 160)
		_text(names(), 972, 75, 20, BRASS, 160)
		_text(str(left), 1160, 69, 32, HOT if left <= SOON else PAPER, 60, true)


## The formations in the language of the player.
func names() -> String:
	return "·".join(Array(_seen[0].split("·")).map(Say.of))


func _text(text: String, x: float, y: float, px: int, tint: Color, room: float, centered := false) -> void:
	var font := get_theme_default_font()
	if Say.code != "zh":
		px = Say.fit(font, text, px, room, 11)
	if centered:
		x -= font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
