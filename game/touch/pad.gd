extends Control
## The fight on a phone: a stick for the left thumb wherever it lands, buttons for the right one, and
## everything the small HUD tells, large enough to be read. It draws what the game already knows and presses
## the keys that the game already understands.

const Touch := preload("res://touch/touch.gd")
const Page := preload("res://touch/page.gd")
const Say := preload("res://tongue/say.gd")
const Stick := preload("res://touch/stick.gd")
const Aim := preload("res://aim/aim.gd")
const Wheel := preload("res://five/wheel.gd")
const Elements := preload("res://phases/elements.gd")
const Radar := preload("res://core/drive/radar.gd")
const Rack := preload("res://swap/rack.gd")
const Rare := preload("res://core/rare_panel.gd")
const Tiles := preload("res://swap/tiles.gd")
const INK := Color("0a1414d0")
const EDGE := Color("86724e")
const GOLD := Color("efca84")
const PAPER := Color("fff4da")
const FADED := Color("b9c1b4")
const RED := Color("ff785e")
const CYAN := Color("8cdbc9")
const CINNABAR := Color("a53c28")
const MOVES := [&"move_left", &"move_right", &"move_up", &"move_down"]
const DEAD := 0.14 # Share of the way in which a stick does nothing.
const FIRE := 0.3 # From here on the right one also fires.
const FAR := 16.0 # Metres that the right one means at full strength.
const STRIKE := 98.0 # The radius of the button for 滅.
const NAP := 0.1 # Seconds between two pictures of the plates: each takes new memory on the graphics card.
const KEY := 108.0 # The side of every other button: 40 px on a phone that is 340 px high.

var _app: Node
var _run: CanvasLayer
var _hud: Control
var _away := Control.new() # Holds the small widgets, which go on counting but are not drawn.
var _lens := Control.new() # Cuts the picture of the radar out of its page.
var _quick := Control.new() # What moves in every picture: thumbs, the flash of a hit, the arrow to the rare one.
var _nap := 0.0
var _next: Control # Knows whether the next formation can be called.
var _song := Elements.song()
var _walk := Stick.new()
var _aim := Stick.new()
var _boxes := {} # Name -> Rect2 of the buttons that are there now.
var _flash := {} # Name -> what is left of the light after a touch.


func _init(app: Node) -> void:
	_app = app
	_run = app.run
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud = _run.get_node("HUD")
	_hud.hide() # What it tells is drawn here, and its report in report.gd.
	_away.hide()
	add_child(_away)
	var small: Array = [_app.tiles]
	if _app.siege:
		small.append_array([_app.siege.bar, _app.siege.meter, _app.forge.belt])
	for widget: Control in small:
		if widget:
			widget.reparent(_away, false)
	_lens.clip_contents = true
	_lens.mouse_filter = MOUSE_FILTER_IGNORE
	_lens.size = Vector2.ONE * 208.0
	add_child(_lens)
	_app.radar.reparent(_lens, false)
	_app.radar.set_anchors_preset(PRESET_TOP_LEFT)
	_app.radar.position = _lens.size * 0.5 - Radar.CENTER
	_quick.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_quick.mouse_filter = MOUSE_FILTER_IGNORE
	_quick.draw.connect(_draw_quick)
	add_child(_quick)
	visibility_changed.connect(_let_go)
	_seek()
	_place()


## feel.gd makes it. That is a picture after this page when the start had to wait for files of the web version.
func _seek() -> void:
	for widget: Control in _app.find_children("*", "Control", true, false):
		if widget.get_script() == preload("res://feel/next.gd"):
			_next = widget
			widget.reparent(_away, false)


func playing() -> bool:
	return _app.mode == _app.Mode.RUNNING and not _run.finished and not get_tree().paused


func _process(delta: float) -> void:
	visible = playing()
	if not visible:
		return
	if _app.siege and not _next:
		_seek()
	for key: String in _flash.keys():
		_flash[key] -= delta * 5.0
		if _flash[key] <= 0.0:
			_flash.erase(key)
	_place()
	_nap -= delta
	if _nap <= 0.0 or _flash:
		_nap = NAP
		queue_redraw()
	if _run.feedback_time > 0.0 or is_instance_valid(_app.scanner.unit) or _nap == NAP:
		_quick.queue_redraw()


# ---- Fingers ----

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		for stick: Stick in [_walk, _aim]:
			if stick.finger == event.index: # Lifted, or the browser has lost it and gives the number again.
				stick.release()
		if event.pressed and not event.canceled:
			_down(event.index, event.position)
		_steer()
	elif event is InputEventScreenDrag:
		for stick: Stick in [_walk, _aim]:
			if stick.finger == event.index:
				stick.move(event.position)
				_steer()


func _down(finger: int, at: Vector2) -> void:
	for key: String in _boxes:
		if _boxes[key].has_point(at):
			_press(key)
			return
	var stick := _walk if at.x < size.x * 0.45 else _aim
	if stick.finger < 0 and (stick == _walk or Aim.manual):
		stick.grab(finger, at)


func _let_go() -> void:
	if not visible:
		_walk.release()
		_aim.release()
		_steer()


func _steer() -> void:
	_quick.queue_redraw()
	var pull := _walk.pull()
	var power := pull.length()
	# The actions swallow the first half, which is meant for the sticks of a gamepad.
	var way := pull.normalized() * remap(minf(power, 0.8), DEAD, 0.8, 0.52, 1.0) if power > DEAD else Vector2.ZERO
	for i in 4:
		var strength := maxf(0.0, [-way.x, way.x, -way.y, way.y][i])
		if strength > 0.0:
			Input.action_press(MOVES[i], strength)
		else:
			Input.action_release(MOVES[i])
	if not Aim.manual:
		return
	pull = _aim.pull()
	power = pull.length()
	Aim.hand = pull if power > DEAD else Vector2.ZERO
	Aim.trigger = power > FIRE
	Aim.far = power * FAR if _run.chassis == "炮" else 0.0


func _press(key: String) -> void:
	_flash[key] = 1.0
	match key:
		"strike": _key(KEY_SPACE)
		"items": _key(KEY_TAB)
		"view": _key(KEY_F)
		"next": _key(KEY_ENTER)
		"pause": _app._action("pause")
		_: _key(KEY_1 + int(key))


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


# ---- Picture ----

func _place() -> void:
	var edge := Touch.edges()
	var left := edge.x + 22.0
	var right := size.x - edge.z - 22.0
	var low := size.y - edge.w - 20.0
	_boxes = {
		"pause": Rect2(right - KEY, 18, KEY, KEY),
		"items": Rect2(right - KEY, 18 + KEY + 14, KEY, KEY),
		"view": Rect2(right - KEY, 18 + (KEY + 14) * 2, KEY, KEY),
	}
	if Page.far(): # The names of two of them are longer.
		for key: String in ["items", "view"]:
			_boxes[key] = _boxes[key].grow_individual(46, 0, 0, 0)
	if not _app.forge:
		_boxes.erase("items")
	if _app.siege:
		_boxes.strike = Rect2(right - STRIKE * 2.0 - 14, low - STRIKE * 2.0 - 14, STRIKE * 2.0, STRIKE * 2.0)
	if _next and _next.ready_to_call():
		_boxes.next = Rect2(size.x * 0.5 + 206, 14, 284, KEY)
	if _app.rack and _app.siege.bag.count("type"):
		for i in 4:
			_boxes[str(i)] = Rect2(Vector2(right - STRIKE * 2.0 - 50 - KEY * 2.0 + (i % 2) * (KEY + 10), low - KEY * 2.0 - 16 + (i / 2) * (KEY + 10)), Vector2.ONE * KEY)
	_lens.position = Vector2(left, 208)


## `room` and `high` count for translations only, see page.gd.
func _text(words: String, x: float, y: float, px: int, tint: Color, align := 0.0, seal := false, room := INF, high := 0.0) -> void:
	Page.write(self, _song if seal else get_theme_default_font(), Say.of(words), Vector2(x, y), px, tint, align, INF if Say.code == "zh" else room, high)


func _plate(box: Rect2, fill := INK, edge := EDGE, notch := 14.0) -> void:
	var a := box.position
	var b := box.end
	var path := PackedVector2Array([a + Vector2(notch, 0), Vector2(b.x, a.y), b - Vector2(0, notch), b - Vector2(notch, 0), Vector2(a.x, b.y), a + Vector2(0, notch)])
	draw_colored_polygon(path, fill)
	path.append(path[0])
	draw_polyline(path, edge, 2.0, true)


func _draw_quick() -> void:
	if _run.feedback_time > 0.0:
		var tint := CYAN if _run.blocked_hit else RED
		_quick.draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.3 * _run.feedback_time))
		_quick.draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 2.5 * _run.feedback_time), false, 24)
	_arrow()
	_thumbs()


func _draw() -> void:
	_health()
	_clock()
	if _app.siege:
		_five()
		_strike()
	_buttons()
	_rare()
	if _run.notice and Say.code != "zh":
		_notice(Say.of(Page.plain(_run.notice)))
	elif _run.notice:
		var words := Page.plain(_run.notice)
		var wide := clampf(get_theme_default_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 76, 340, 1000)
		_plate(Rect2(size.x * 0.5 - wide * 0.5, 118, wide, 62), INK, GOLD)
		_text(words, size.x * 0.5, 161, 34, GOLD, 0.5)


## A translated one: in more lines when it would lie over the plate on the left.
func _notice(words: String) -> void:
	var font := get_theme_default_font()
	var limit := clampf(size.x - 2.0 * (_lens.position.x + 440) - 76, 520, 924)
	var wide := Page.reach(font, words, 34)
	var px := 34
	var high := 62.0
	if wide > limit:
		var shape := Page.broken(font, words, 32, limit, 100)
		px = shape[0]
		wide = limit
		high = shape[1].size() * px * Page.PITCH + 20
	var box := Rect2(size.x * 0.5 - maxf(340, wide + 76) * 0.5, 118, maxf(340, wide + 76), high)
	_plate(box, INK, GOLD)
	if px == 34:
		_text(words, size.x * 0.5, 161, px, GOLD, 0.5)
		return
	var at := Vector2(size.x * 0.5, box.position.y + 10 + px * 0.95)
	for row: String in Page.broken(font, words, 32, limit, 100)[1]:
		Page.write(self, font, row, at, px, GOLD, 0.5)
		at.y += px * Page.PITCH


## Mech and core in one plate.
func _health() -> void:
	var a := Vector2(_lens.position.x, 18)
	var core: Node3D = _app.siege.keep if _app.siege else null
	_plate(Rect2(a, Vector2(430, 172 if core else 92)))
	var tint := RED if _run.hp <= 2 else CYAN
	draw_circle(a + Vector2(50, 46), 32, tint, false, 2.5, true)
	_text(_run.current_glyph, a.x + 50, a.y + 62, 44, tint, 0.5, true)
	_text("%d" % _run.hp, a.x + 412, a.y + 61, 42, tint, 1.0)
	var wide := 226.0
	var pip: float = wide / _run.max_hp
	for i: int in _run.max_hp:
		draw_rect(Rect2(a.x + 98 + i * pip, a.y + 44, pip - (4 if _run.max_hp < 12 else 2), 16), tint if i < _run.hp else Color(EDGE, 0.6))
	var extra := PackedStringArray()
	if _run.shields > 0:
		extra.append(Say.put("护盾 %d", _run.shields))
	if _run.lives > 0:
		extra.append(Say.put("备用 %d", _run.lives))
	_text("  ".join(extra) if extra else "机甲", a.x + 98, a.y + 35, 28, CYAN if extra else FADED, 0.0, false, 260)
	if not core:
		return
	var share: float = float(core.hp) / core.max_hp
	tint = RED if share < core.DANGER else CYAN
	var middle := a + Vector2(50, 128)
	draw_circle(middle, 28, tint, false, 2.5, true)
	draw_circle(middle, 14, tint, true, -1, true)
	_text("核心", a.x + 98, a.y + 118, 28, FADED, 0.0, false, 230)
	draw_rect(Rect2(a.x + 98, a.y + 128, wide, 16), Color(EDGE, 0.6))
	draw_rect(Rect2(a.x + 98, a.y + 128, wide * share, 16), tint)
	_text("%d" % core.hp, a.x + 412, a.y + 144, 42, tint, 1.0)


func _clock() -> void:
	var siege: bool = _app.siege != null
	var span := float(_run.Schedule.seconds(_run.held + 1) if siege else _run.duration)
	var left := maxi(0, ceili((_run.Schedule.ends(_run.held + 1) if siege else _run.duration) - _run.elapsed))
	var a := Vector2(size.x * 0.5 - 192, 14)
	_plate(Rect2(a, Vector2(384, 88)))
	_text(_hud.stage(), a.x + 22, a.y + 55, 30, GOLD, 0.0, false, 205, 66)
	if _run.bound and left == 0:
		_text(Say.put("加时 +%d", floori(_run.extra())), a.x + 364, a.y + 58, 38, RED, 1.0, false, 128, 70)
		return
	_text("%d:%02d" % [left / 60, left % 60], a.x + 364, a.y + 62, 52, RED if left <= 10 else PAPER, 1.0)
	draw_rect(Rect2(a.x + 18, a.y + 80, 348.0 * left / span, 4), GOLD)
	if not _next:
		return
	var seen: Array = _next._seen
	var last: bool = seen[0] == _next.LAST or seen[0] == Say.of(_next.LAST)
	var name := "·".join(Array(seen[0].split("·")).map(Say.of)) # Several shapes may come together.
	if _boxes.has("next"):
		var box: Rect2 = _boxes.next
		_plate(box, GOLD.lerp(PAPER, _flash.get("next", 0.0)), GOLD)
		_text("提前收兵" if seen[1] <= 0 else "提前收尾" if last else Say.put("叫%s", name), box.get_center().x, box.get_center().y + 13, 38, Color("0d1718"), 0.5, false, box.size.x - 20, 96)
	elif seen[3] or seen[1] > 0:
		_plate(Rect2(a.x + 398, a.y, 284, 88))
		if seen[3]:
			_text("清场即收兵", a.x + 540, a.y + 57, 32, PAPER, 0.5, false, 264, 78)
		else:
			_text("下一波", a.x + 416, a.y + 37, 28, FADED, 0.0, false, 190)
			_text(name, a.x + 416, a.y + 73, 32, GOLD, 0.0, false, 190)
			_text(str(seen[1]), a.x + 664, a.y + 62, 50, RED if seen[1] <= _next.SOON else PAPER, 1.0)


## The five elements, what they are together, level and money.
func _five() -> void:
	var held: Array = _app.forge.wheel.held
	var fate := Wheel.read(held)
	var low := size.y - Touch.edges().w - 14.0
	var a := Vector2(size.x * 0.5 - 350, low - 122)
	if Say.code != "zh" and _boxes.has("0"): # On a narrow phone the four mechs would lie over the money.
		a.x = minf(a.x, _boxes["0"].position.x - 712)
	_plate(Rect2(a, Vector2(700, 122)))
	var track: RefCounted = _app.siege.track
	_text(Say.put("%d 级", track.level), a.x + 22, a.y + 40, 30, PAPER, 0.0, false, 96)
	var bar := Rect2(a.x + 126, a.y + 22, 136, 14) if Page.far() else Rect2(a.x + 112, a.y + 22, 150, 14)
	draw_rect(bar, Color(EDGE, 0.6))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * track.xp / track.next_xp(), 14)), GOLD)
	var total: int = held.reduce(func(sum: int, each: int) -> int: return sum + each, 0)
	_text(Wheel.title(fate) if fate.kind else Say.put("命格 %d / %d", [total, Wheel.FORMED]), a.x + 284, a.y + 40, 30, RED if fate.kind == Wheel.CLASH else GOLD if fate.kind else FADED, 0.0, false, 400)
	if Page.far(): # There is no room for the word: a coin.
		var money := str(_app.forge.wallet)
		var at := Vector2(a.x + 680 - Page.reach(get_theme_default_font(), money, 34) - 26, a.y + 88)
		draw_circle(at, 14, GOLD, false, 6, true)
		draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), GOLD, false, 2)
		_text(money, a.x + 680, a.y + 100, 34, GOLD, 1.0)
	else:
		_text(Say.put("%d 文", _app.forge.wallet), a.x + 680, a.y + 100, 34, GOLD, 1.0, false, 134)
	for i in 5:
		var x := a.x + 18 + i * 104
		var tint: Color = Elements.COLORS[i]
		if i == fate.lead or i == fate.second or fate.kind == Wheel.WHOLE:
			draw_rect(Rect2(x, a.y + 56, 98, 56), Color(tint, 0.2))
		_text(Elements.GLYPHS[i], x + 6, a.y + 100, 42, tint if held[i] else Color(tint, 0.5), 0.0, true)
		_text(str(held[i]), x + 92, a.y + 98, 34, PAPER if held[i] else FADED, 1.0)


## The rare one: its strength, and in _arrow() where it is when it has left the picture. See core/rare_panel.gd.
func _rare() -> void:
	var unit: Node3D = _app.scanner.unit
	if not is_instance_valid(unit) or not unit.alive:
		return
	var tint := Color.from_string(Rare.COLORS[unit.glyph], PAPER)
	var a := Vector2(_lens.position.x, 430)
	_plate(Rect2(a, Vector2(310, 92)))
	Page.write(self, _song, unit.glyph, Vector2(a.x + 48, a.y + 62), 44 if unit.glyph.length() == 1 else 34, tint, 0.5)
	_text("短暂保护" if unit.guarded else Rare.LABELS[unit.glyph], a.x + 98, a.y + 40, 28, PAPER, 0.0, false, 204)
	var pip: float = 196.0 / unit.max_hp
	for i: int in unit.max_hp:
		draw_rect(Rect2(a.x + 98 + i * pip, a.y + 58, pip - 4, 14), tint if i < unit.current_hp else Color(EDGE, 0.6))


func _arrow() -> void:
	var unit: Node3D = _app.scanner.unit
	if not is_instance_valid(unit) or not unit.alive:
		return
	var tint := Color.from_string(Rare.COLORS[unit.glyph], PAPER)
	var camera := get_viewport().get_camera_3d()
	var at := unit.global_position + Vector3.UP
	var way := camera.unproject_position(at) - size * 0.5
	if camera.to_local(at).z > 0.0:
		way = -way # The projection of a point behind the camera is mirrored.
	var over := maxf(absf(way.x) / (size.x * 0.5 - 170), absf(way.y) / 290.0)
	if over > 1.0:
		var tip := size * 0.5 + way / over
		var axis := way.normalized()
		var side := axis.orthogonal() * 20.0
		_quick.draw_colored_polygon(PackedVector2Array([tip, tip - axis * 50.0 + side, tip - axis * 38.0, tip - axis * 50.0 - side]), tint)


func _strike() -> void:
	var box: Rect2 = _boxes.strike
	var middle := box.get_center()
	var count: int = _app.siege.edict.charges
	var ready := count > 0
	draw_circle(middle, STRIKE, Color(CINNABAR, 0.92).lerp(PAPER, _flash.get("strike", 0.0) * 0.6) if ready else INK, true, -1, true)
	draw_circle(middle, STRIKE, Color(EDGE, 0.8), false, 8, true)
	var breath: float = clampf(_app.forge.breath / _app.forge.need(), 0.0, 1.0)
	if breath > 0.0:
		draw_arc(middle, STRIKE, -PI * 0.5, -PI * 0.5 + TAU * breath, 64, GOLD, 8, true)
	if Page.far(): # What it does stands below the character.
		_text("滅", middle.x, middle.y + 2, 72, PAPER if ready else Color(FADED, 0.6), 0.5, true)
		_text(Say.word("滅"), middle.x, middle.y + 34, 28, PAPER if ready else Color(FADED, 0.8), 0.5, false, 170)
	else:
		_text("滅", middle.x, middle.y + (22 if ready else 30), 88, PAPER if ready else Color(FADED, 0.6), 0.5, true)
	if ready:
		_text("× %d" % count, middle.x, middle.y + 68, 38, GOLD, 0.5)


func _buttons() -> void:
	for key: String in ["pause", "items", "view"]:
		if not _boxes.has(key):
			continue
		var box: Rect2 = _boxes[key]
		_plate(box, INK.lerp(GOLD, _flash.get(key, 0.0) * 0.6))
		var middle := box.get_center()
		if key == "pause":
			for x in [-17, 7]:
				draw_rect(Rect2(middle + Vector2(x, -22), Vector2(10, 44)), PAPER)
		else:
			_text("道具" if key == "items" else "视角", middle.x, middle.y + 12, 34, PAPER, 0.5, false, box.size.x - 12, 96)
	if not _boxes.has("0"):
		return
	var filled := 1.0 - clampf(_app.rack.cooldown / Rack.COOLDOWN, 0.0, 1.0)
	for i in 4:
		var box: Rect2 = _boxes[str(i)]
		var lit: bool = Rack.GLYPHS[i] == _app.rack.glyph
		var tint: Color = Tiles.COLORS[i]
		_plate(box, INK.lerp(Color(tint, INK.a), 0.25 if lit else 0.0), tint if lit else EDGE)
		_text(Rack.GLYPHS[i], box.get_center().x, box.get_center().y + 22, 62, tint if lit or filled == 1.0 else Color(tint, 0.4), 0.5, true)
		if not lit and filled < 1.0:
			draw_rect(Rect2(box.position + Vector2(16, KEY - 16), Vector2((KEY - 32) * filled, 6)), tint)


func _thumbs() -> void:
	if not _walk.used:
		_hint(Vector2(_lens.position.x + 210, size.y - 230), "拖动移动")
	if Aim.manual and not _aim.used:
		_hint(Vector2(size.x * 0.5 + 560, size.y - 430), "拖动瞄准")
	for stick: Stick in [_walk, _aim]:
		if stick.finger < 0:
			continue
		_ring(stick.from, 1.0)
		_quick.draw_circle(stick.at, 56, Color(RED if stick == _aim and Aim.trigger else PAPER, 0.35), true, -1, true)
		_quick.draw_circle(stick.at, 56, Color(PAPER, 0.8), false, 3, true)


func _hint(at: Vector2, words: String) -> void:
	_ring(at, 0.8)
	if Say.code == "zh":
		_quick.draw_string(get_theme_default_font(), at + Vector2(-200, 12), words, HORIZONTAL_ALIGNMENT_CENTER, 400, 34, PAPER)
	else:
		Page.write(_quick, get_theme_default_font(), Say.of(words), at + Vector2(0, 12), 34, PAPER, 0.5, 220, 120)


func _ring(at: Vector2, strength: float) -> void:
	_quick.draw_circle(at, Stick.REACH + 26, Color(INK, 0.35 * strength), true, -1, true)
	_quick.draw_circle(at, Stick.REACH + 26, Color(GOLD, 0.6 * strength), false, 3, true)
	for i in 4:
		var way := Vector2.from_angle(i * PI * 0.5)
		var tip := at + way * (Stick.REACH + 14)
		_quick.draw_polyline(PackedVector2Array([tip - way * 14 + way.orthogonal() * 14, tip, tip - way * 14 - way.orthogonal() * 14]), Color(GOLD, 0.7 * strength), 3, true)
