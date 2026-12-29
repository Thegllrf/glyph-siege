extends "res://zaozi/paper.gd"
## Everything that is drawn over a short game: health, clock and strip in the fight, the cards between two stages, pause
## and report. One size for the computer and for the phone, so nothing is smaller than 28 and no button lower than 104.
## A finger that lands anywhere but on a button is the stick.

const Touch := preload("res://touch/touch.gd")
const Stick := preload("res://touch/stick.gd")
const Web := preload("res://web/bridge.gd")
const Say := preload("res://tongue/say.gd")
const MOVES := [&"move_left", &"move_right", &"move_up", &"move_down"]
const DEAD := 0.14
const CINNABAR := Color("a53c28")
const JADE := Color("82e6ba")
const GUARD := 350 # Milliseconds in which a finger that is still busy with the fight chooses nothing.
const SEALS := {"weapon": "新武器", "boost": "属性加强"}

var app: Node3D
var stick := Stick.new()
var since := 0
var _time := 0.0
var _moved := 0.0 # Seconds in which the mech was driven. Until then the picture shows how.
var _rows := {} # What `block` has found out: [text, size, box] -> [size, lines].


func _ready() -> void:
	super()
	process_mode = PROCESS_MODE_ALWAYS
	least = 24 if Say.code == "zh" else 20
	app.radar.set_anchors_preset(PRESET_TOP_LEFT)


## Another page than the fight.
func open() -> void:
	since = Time.get_ticks_msec()
	_let_go()
	queue_redraw()


func playing() -> bool:
	return app.mode == app.Mode.RUNNING


func _process(delta: float) -> void:
	_time += delta
	if playing() and Input.get_vector(MOVES[0], MOVES[1], MOVES[2], MOVES[3]).length() > 0.3:
		_moved += delta
	mouse_filter = MOUSE_FILTER_IGNORE if playing() else MOUSE_FILTER_STOP
	app.radar.visible = playing()
	var edge := Touch.edges()
	app.radar.position = Vector2(size.x - edge.z - 1600.0 + 8.0, size.y - edge.w - 900.0 + 12.0)
	queue_redraw()


# ---- Fingers ----

func _input(event: InputEvent) -> void:
	if not playing():
		return
	if event is InputEventScreenTouch:
		if stick.finger == event.index:
			stick.release()
		if event.pressed and not event.canceled:
			if _pause_box().has_point(event.position):
				app._action("pause")
				get_viewport().set_input_as_handled()
				return
			if stick.finger < 0:
				stick.grab(event.index, event.position)
		_steer()
	elif event is InputEventScreenDrag and stick.finger == event.index:
		stick.move(event.position)
		_steer()
	elif event is InputEventMouseButton and event.pressed and not Touch.on and _pause_box().has_point(event.position):
		app._action("pause")
		get_viewport().set_input_as_handled()


func _let_go() -> void:
	stick.release()
	_steer()


func _steer() -> void:
	var pull := stick.pull()
	var power := pull.length()
	var way := pull.normalized() * remap(minf(power, 0.8), DEAD, 0.8, 0.52, 1.0) if power > DEAD else Vector2.ZERO
	for i in 4:
		var strength := maxf(0.0, [-way.x, way.x, -way.y, way.y][i])
		if strength > 0.0:
			Input.action_press(MOVES[i], strength)
		else:
			Input.action_release(MOVES[i])


# ---- Buttons ----

func _pause_box() -> Rect2:
	var edge := Touch.edges()
	return Rect2(size.x - edge.z - 22 - 104, 20, 104, 104)


func _card_box(i: int) -> Rect2:
	var n: int = app.cards.size()
	return Rect2(size.x * 0.5 - n * 226.0 + 8 + i * 452.0, 240, 436, 520)


func doors() -> Array[Dictionary]:
	var x := size.x * 0.5
	var phone := Touch.on
	match app.mode:
		app.Mode.PAUSED:
			var made: Array[Dictionary] = []
			for i in 5 if Web.on else 4: # The last one leads out of the game, to the page with all games.
				made.append({"id": ["resume", "again", "sound", "leave", "hall"][i], "box": Rect2(x - 260, (222 if Web.on else 260) + i * 126, 520, 108), "px": 38,
					"text": Say.of(["接着打", "重新开始", "开声音" if app.sfx.muted else "静音", "回到标题", "返回仁熙宇宙"][i]) + ("" if phone else ["　Esc", "　R", "　M", "　H", "　←"][i]), "strong": i == 0})
			return _fitted(made)
		app.Mode.RESULT:
			return _fitted([{"id": "again", "box": Rect2(x - 420, 728, 460, 116), "text": Say.of("再来一局") + ("" if phone else Say.of("　空格")), "strong": true, "px": 42},
				{"id": "leave", "box": Rect2(x + 70, 728, 350, 116), "text": Say.of("回到标题") + ("" if phone else "　Esc"), "px": 34}])
	return []


## The words of a button keep away from its edge.
func _fitted(made: Array[Dictionary]) -> Array[Dictionary]:
	for door in made:
		door.px = Say.fit(bold, door.text, door.px, door.box.size.x - 40.0, least)
	return made


func door_at(at: Vector2) -> String:
	if app.mode == app.Mode.CARDS:
		for i in app.cards.size():
			if _card_box(i).has_point(at):
				return "card%d" % i
		return ""
	return super(at)


func press(id: String) -> void:
	if Time.get_ticks_msec() - since < GUARD:
		return
	if id.begins_with("card"):
		app.choose(int(id.trim_prefix("card")))
	elif id == "again":
		again()
	elif id == "leave" and app.mode == app.Mode.RESULT:
		leave()
	else:
		app._action(id)


func again() -> void:
	if app.mode == app.Mode.PAUSED or Time.get_ticks_msec() - since >= GUARD:
		app._action("again")


func leave() -> void:
	if Time.get_ticks_msec() - since >= GUARD:
		app._action("leave")


# ---- Picture ----

func _draw() -> void:
	match app.mode:
		app.Mode.RUNNING: _fight()
		app.Mode.CARDS: _cards()
		app.Mode.PAUSED:
			draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.86))
			words(Rect2(40, 90 if Web.on else 110, size.x - 80, 110), "先歇一下", 72, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
			draw_doors()
		app.Mode.RESULT: _report()


## Everything on these pages goes through here, `outlined` or `block`, and is translated there.
func words(box: Rect2, text: String, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, heavy := false) -> void:
	super(box, Say.of(text), px, color, align, heavy)


## The same on several lines if the language needs them, in the middle of the box and as large as it allows. Chinese is
## short enough for one: that stands in `line`, where it has always been.
func block(box: Rect2, line: Rect2, text: String, px: int, color: Color, heavy := false) -> void:
	if Say.code == "zh":
		words(line, text, px, color, HORIZONTAL_ALIGNMENT_CENTER, heavy)
		return
	var font := bold if heavy else get_theme_default_font()
	var key := [Say.of(text), px, box.size]
	if not _rows.has(key):
		_rows[key] = _broken(font, key[0], px, box.size)
	var large: int = _rows[key][0]
	var rows: PackedStringArray = _rows[key][1]
	var high := large * 1.22
	for i in rows.size():
		var y := box.get_center().y + (i - (rows.size() - 1) * 0.5) * high + large * 0.36
		draw_string(font, Vector2(box.position.x, y), rows[i], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, large, color)


func _broken(font: Font, text: String, px: int, room: Vector2) -> Array:
	var one := Say.fit(font, text, px, room.x, px * 4 / 5)
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, one).x <= room.x:
		return [one, PackedStringArray([text])]
	for large in range(px, least, -1):
		var rows := Say.rows(font, text, large, room.x)
		if rows.size() * large * 1.22 <= room.y and Array(rows).all(func(row: String) -> bool: return font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, large).x <= room.x):
			return [large, rows]
	return [least, Say.rows(font, text, least, room.x)]


## A label on the left and its value on the right. The label gets the room that the value leaves.
func pair(box: Rect2, label: String, px: int, color: Color, value: String, large: int, tint: Color, heavy := false) -> void:
	var wide := minf(bold.get_string_size(Say.of(value), HORIZONTAL_ALIGNMENT_LEFT, -1, large).x + 4.0, box.size.x * 0.66)
	words(Rect2(box.position, Vector2(box.size.x - wide - 12.0, box.size.y)), label, px, color, HORIZONTAL_ALIGNMENT_LEFT, heavy)
	words(Rect2(box.end.x - wide, box.position.y, wide, box.size.y), value, large, tint, HORIZONTAL_ALIGNMENT_RIGHT, true)


## Like `words`, with a dark rim: readable on the board without a plate.
func outlined(box: Rect2, text: String, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	text = Say.of(text)
	px = Say.fit(bold, text, px, box.size.x, px * 7 / 10)
	var at := box.position + Vector2(0, box.size.y * 0.5 + px * 0.36)
	draw_string_outline(bold, at, text, align, box.size.x, px, 10, Color(NIGHT, 0.85))
	draw_string(bold, at, text, align, box.size.x, px, color)


## A bar with its number.
func gauge(box: Rect2, title: String, now: int, most: int, color: Color) -> void:
	draw_rect(box, Color(NIGHT, 0.8))
	var part := clampf(float(now) / maxf(1.0, most), 0.0, 1.0)
	draw_rect(Rect2(box.position, Vector2(box.size.x * part, box.size.y)), Color(color if part > 0.34 else BAD, 0.75))
	draw_rect(box, EDGE, false, 1.5)
	pair(box.grow_individual(-14, 0, -14, 0), title, 28, TEXT, "%d / %d" % [now, most], 28, TEXT, true)


func _fight() -> void:
	var run: Node = app.run
	var edge := Touch.edges()
	var left := edge.x + 24.0
	if run.flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(BAD, 0.55 * run.flash / 0.36), false, 44.0)
	if run.max_hp > 0:
		gauge(Rect2(left, 22, 330, 46), "机甲", run.hp, run.max_hp, JADE)
		for i in run.shields:
			draw_circle(Vector2(left + 356 + i * 34, 45), 13, GOLD)
	if app.keep:
		gauge(Rect2(left, 76 if run.max_hp > 0 else 22, 330, 46), "核心", app.keep.hp, app.keep.max_hp, GOLD)
	var box := Rect2(size.x * 0.5 - 150, 16, 300, 66)
	draw_rect(box, Color(NIGHT, 0.8))
	draw_rect(box, EDGE, false, 1.5)
	var late: bool = run.bound and run.left <= 0.0
	pair(box.grow_individual(-18, 0, -18, 0), "%d / %d" % [run.number, app._plans.size()], 30, DIM,
		"击倒它" if late else Say.put("%d 秒", ceili(run.left)), 36, BAD if late or run.left < 6.0 else TEXT)
	var pause := _pause_box()
	draw_rect(pause, Color(NIGHT, 0.7))
	draw_rect(pause, EDGE, false, 1.5)
	for i in 2:
		draw_rect(Rect2(pause.position + Vector2(33 + i * 24, 30), Vector2(14, 44)), TEXT)
	if app.notice_time > 0.0:
		outlined(Rect2(140, 118, size.x - 280, 60), app.notice, 38, Color(GOLD, minf(1.0, app.notice_time * 3.0)), HORIZONTAL_ALIGNMENT_CENTER)
	app.rules.paint(self, Rect2(size.x * 0.5 - 400, size.y - edge.w - 150, 800, 134))
	if _moved < 0.6 and app.run.number == 1:
		_how_to_move(minf(1.0, _time * 3.0) * (1.0 - _moved / 0.6))
	if stick.finger >= 0:
		draw_circle(stick.from, 110, Color(TEXT, 0.08))
		draw_arc(stick.from, 110, 0, TAU, 48, Color(TEXT, 0.35), 3.0, true)
		draw_circle(stick.at, 46, Color(TEXT, 0.3))


## A thumb that pushes its stick to the right, or the four keys.
func _how_to_move(strength: float) -> void:
	var middle := Vector2(Touch.edges().x + 250, size.y - 250)
	var push := smoothstep(0.1, 0.55, fposmod(_time, 1.6)) * (1.0 - smoothstep(1.25, 1.5, fposmod(_time, 1.6)))
	if Touch.on:
		draw_circle(middle, 116, Color(NIGHT, 0.45 * strength))
		draw_arc(middle, 116, 0, TAU, 48, Color(TEXT, 0.8 * strength), 4.0, true)
		draw_circle(middle + Vector2(74 * push, 0), 52, Color(GOLD, 0.9 * strength))
		var wide := maxf(200.0, minf(400.0, bold.get_string_size(Say.of("按住拖动"), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x) + 40.0)
		draw_rect(Rect2(middle + Vector2(-wide * 0.5, 132), Vector2(wide, 58)), Color(NIGHT, 0.8 * strength))
		outlined(Rect2(middle + Vector2(-200, 130), Vector2(400, 60)), "按住拖动", 38, Color(TEXT, strength), HORIZONTAL_ALIGNMENT_CENTER)
		return
	for i in 4:
		var box := Rect2(middle + [Vector2(-36, -80), Vector2(-114, 0), Vector2(-36, 0), Vector2(42, 0)][i], Vector2(72, 72))
		var down := push if i == 3 else 0.0
		draw_rect(box, Color(Color(NIGHT).lerp(GOLD, down), 0.85 * strength))
		draw_rect(box, Color(TEXT, 0.8 * strength), false, 2.0)
		words(box, "WASD"[i], 34, Color(TEXT.lerp(NIGHT, down), strength), HORIZONTAL_ALIGNMENT_CENTER, true)
	outlined(Rect2(middle + Vector2(-200, 84), Vector2(400, 60)), "移动", 34, Color(TEXT, strength), HORIZONTAL_ALIGNMENT_CENTER)


## A new weapon and more of the same must not look alike: seal, colour and size of the character tell them apart.
func _cards() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.8))
	words(Rect2(40, 96, size.x - 80, 90), app.rules.question(app.run.number), 60, TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	for i in app.cards.size():
		var card: Dictionary = app.cards[i]
		var box := _card_box(i)
		var weapon: bool = card.get("kind", "boost") == "weapon"
		var color: Color = card.get("color", GOLD if weapon else JADE)
		var hot := box.has_point(pointer)
		if weapon:
			for k in 3:
				draw_rect(box.grow(6.0 + k * 7.0 + 4.0 * sin(_time * 4.0)), Color(color, 0.16 - k * 0.045))
		draw_rect(box, Color("2a1a15") if weapon else PANEL)
		draw_rect(box, color if weapon or hot else EDGE, false, 5.0 if hot else 3.0 if weapon else 1.5)
		var mark: String = SEALS["weapon" if weapon else "boost"]
		var room := box.size.x - 40.0 - 50.0 # Beside it stands the key.
		var wide := bold.get_string_size(Say.of(mark), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 28.0
		var seal := Rect2(box.position + Vector2(20, 20), Vector2(clampf(wide, 150 if weapon else 170, room), 54))
		draw_rect(seal, CINNABAR if weapon else Color("2c4a42"))
		words(seal.grow_individual(-8, 0, -8, 0), mark, 34, Color("fff4d2"), HORIZONTAL_ALIGNMENT_CENTER, true)
		if not Touch.on:
			words(Rect2(box.end.x - 70, box.position.y + 20, 50, 54), str(i + 1), 34, DIM, HORIZONTAL_ALIGNMENT_RIGHT, true)
		var middle := Vector2(box.get_center().x, box.position.y + 210)
		if weapon:
			draw_circle(middle, 118, Color(color, 0.14 + 0.05 * sin(_time * 4.0)))
		glyph(middle, card.glyph, 190 if weapon else 130, color)
		var lower := Rect2(box.position.x + 20, box.position.y + 332, box.size.x - 40, 76)
		block(lower, Rect2(lower.position + Vector2(0, 8), Vector2(lower.size.x, 60)), card.name, 44, TEXT, true)
		lower = Rect2(lower.position + Vector2(0, 78), Vector2(lower.size.x, 104))
		block(lower, Rect2(lower.position + Vector2(0, 2), Vector2(lower.size.x, 60)), card.text, 34, GOLD if weapon else JADE)


func _report() -> void:
	var told: Dictionary = app.rules.report(app.run.won)
	draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, 0.88))
	words(Rect2(40, 70, size.x - 80, 120), told.title, 84, GOLD if app.run.won else BAD, HORIZONTAL_ALIGNMENT_CENTER, true)
	words(Rect2(40, 190, size.x - 80, 56), told.get("line", ""), 34, TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var rows: Array = told.get("rows", [])
	for i in rows.size():
		var box := Rect2(size.x * 0.5 - 420, 280 + i * 70, 840, 62)
		draw_rect(box, Color(PANEL, 0.9))
		pair(box.grow_individual(-24, 0, -24, 0), rows[i][0], 32, DIM, str(rows[i][1]), 38, TEXT)
	block(Rect2(120, 640, size.x - 240, 80), Rect2(0, 650, size.x, 60), told.get("next", ""), 34, GOLD, true)
	draw_doors()
