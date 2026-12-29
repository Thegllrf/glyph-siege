extends RefCounted
## The battle report at the right side, so that the last picture stays free. round/hud.gd draws with
## it and owns the buttons. Warm after a victory, cold after a defeat.

const Say := preload("res://tongue/say.gd")
const PANEL := Rect2(1004, 62, 556, 776)
const SHORT := 176.0 # The quick modes have less to tell, their page begins this much lower.
const LEFT := 1034.0
const WIDE := 496.0
const MIDDLE := 1282.0
## 再次出击 and 返回主菜单, and with 继续无尽 in front of them after a victory over the ten rounds.
const BOXES := [Rect2(1034, 662, 496, 66), Rect2(1034, 744, 496, 66)]
const WON_BOXES := [Rect2(1034, 744, 264, 66), Rect2(1314, 744, 216, 66), Rect2(1034, 662, 496, 66)]
const COLD := Color("a9cbd8")
const COLD_EDGE := Color("55707c")
const COLD_INK := Color("070f14ea")
const COLD_CARD := Color("111e26")
const RIM := Color("c7a669")
const TILE := 45.0
const STEP := 50.1
const ROW := 10
const TONES := [Color("8f9a94"), Color("86d6ba"), Color("e3bf7c"), Color("ffcf7d")] # As in the shop.

static var _song: Font


static func draw(hud: Control) -> void:
	if not _song:
		_song = preload("res://phases/elements.gd").song()
	var run: Node = hud.run
	var facts: Dictionary = hud.facts
	var edge: Color = hud.EDGE if run.won else COLD_EDGE
	var tint: Color = hud.CYAN if run.won else COLD
	_shade(hud, run.won)
	var top := PANEL.position.y + (0.0 if facts else SHORT)
	hud._panel(Rect2(PANEL.position.x, top, PANEL.size.x, PANEL.end.y - top), hud.INK if run.won else COLD_INK, edge, 30.0)
	hud.draw_rect(Rect2(MIDDLE - 90, top - 2, 180, 5), hud.GOLD if run.won else hud.RED)
	_say(hud, "战   斗   报   告", MIDDLE, top + 46, 20, hud.MUTED, 460.0, true)
	_say(hud, _title(run), MIDDLE, top + 114, 54, tint, WIDE, true, 30)
	_mech(hud, facts, top + 178, tint)
	_rule(hud, top + 226, edge)
	_numbers(hud, top + 260)
	if facts:
		_rule(hud, top + 328, edge)
		_beaten(hud, facts.beaten, top + 372)
		_rule(hud, top + 412, edge)
		_items(hud, facts.items, top + 446)
	_buttons(hud, edge, tint)


## The picture sinks into the dark towards the report. After a defeat the edges are dark too.
static func _shade(hud: Control, won: bool) -> void:
	var deep := Color(.01, .02, .03, .62 if won else .78)
	var none := Color(deep, 0.0)
	hud.draw_polygon(PackedVector2Array([Vector2(760, 0), Vector2(1600, 0), Vector2(1600, 900), Vector2(760, 900)]), PackedColorArray([none, deep, deep, none]))
	if won:
		return
	var rim := Color(.01, .03, .05, .55)
	none = Color(rim, 0.0)
	hud.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(300, 0), Vector2(300, 900), Vector2(0, 900)]), PackedColorArray([rim, none, none, rim]))
	hud.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1600, 0), Vector2(1600, 190), Vector2(0, 190)]), PackedColorArray([rim, rim, none, none]))
	hud.draw_polygon(PackedVector2Array([Vector2(0, 710), Vector2(1600, 710), Vector2(1600, 900), Vector2(0, 900)]), PackedColorArray([none, none, rim, rim]))


static func _title(run: Node) -> String:
	if run.duration == 30 and run.hp > 0:
		return "演练完成" if run.won else "演练未完成"
	if run.endless:
		return Say.put("无尽第 %d 回合", run.held + 1)
	if run.core_lost:
		return "太极核心失守"
	if run.won:
		return "核心守住了" if run.duration == run.SIEGE else "生存成功"
	return "机体损毁"


## The second line is the record, from setup/result.gd.
static func _mech(hud: Control, facts: Dictionary, y: float, tint: Color) -> void:
	_seal(hud, Vector2(LEFT + 36, y), 34.0, hud.run.chassis, tint)
	var level := Say.put("  ·  等级 %d", facts.level) if facts else ""
	_say(hud, Say.put("出战机甲「%s」%s", [hud.run.chassis, level]), LEFT + 88, y - 6 if facts else y + 8, 23, hud.WHITE, WIDE - 88)


static func _numbers(hud: Control, y: float) -> void:
	var run: Node = hud.run
	var siege: bool = run.duration == run.SIEGE
	var drill: bool = run.duration == 30
	var held := str(run.held) if run.endless else "%d / %d" % [run.held, run.Schedule.count()]
	var rows := [
		["演练用时" if drill else "生存时间", hud._clock(floori(run.elapsed - run.skipped))],
		["击破数", str(run.kills)],
		["守住回合", held] if siege else ["最终机体", Say.word(run.current_glyph)],
		["本局金币", str(run.coins)] if drill else ["余款（文）", str(run.balance)],
	]
	for i in 4:
		var x := LEFT + WIDE * (i + .5) / 4.0
		_say(hud, rows[i][0], x, y, 19, hud.MUTED, 118.0, true, 11)
		_say(hud, rows[i][1], x, y + 43, 33, hud.GOLD if i == 3 else hud.WHITE, INF if Say.code == "zh" else 118.0, true, 18)


static func _beaten(hud: Control, beaten: Dictionary, y: float) -> void:
	var x := LEFT + maxf(132.0, _say(hud, "击倒敌将", LEFT, y + 7, 20, hud.MUTED, 140.0) + 45.0)
	for glyph: String in ["死", "將", "龍"]:
		var count: int = beaten.get(glyph, 0)
		if count == 0:
			continue
		_seal(hud, Vector2(x, y), 25.0, glyph, hud.GOLD if glyph == "將" else hud.RED)
		if count > 1:
			hud._text("×%d" % count, x + 32, y + 8, 21, hud.WHITE)
		x += 72 if count == 1 else 112
	if beaten.is_empty():
		_say(hud, "还没有", x - 25, y + 7, 20, hud.WHITE, LEFT + WIDE - x + 25)


static func _items(hud: Control, items: Array, y: float) -> void:
	var total := items.reduce(func(sum: int, item: Dictionary) -> int: return sum + item.count, 0) as int
	_say(hud, Say.put("买下的道具  %d 件", total) if total else "没有买过道具", LEFT, y, 20, hud.MUTED, WIDE)
	var shown := mini(items.size(), ROW * 2)
	if items.size() > shown:
		shown -= 1
	for i in shown:
		var item: Dictionary = items[i]
		var at := _place(i, y)
		var tone: Color = TONES[clampi(item.tier, 0, 3)]
		hud._panel(Rect2(at, Vector2.ONE * TILE), Color("10191a"), Color(tone, .75), 6.0)
		_glyph(hud, at + Vector2.ONE * TILE * .5, 27, item.glyph, tone)
		if item.count > 1:
			var count := str(item.count)
			hud.draw_circle(at + Vector2(TILE - 7, TILE - 8), 9.0, Color("050c0c"), true, -1, true)
			hud._text(count, at.x + TILE - 7, at.y + TILE - 3, 14, hud.WHITE, true)
	if items.size() > shown:
		var last := _place(shown, y) + Vector2(TILE * .5, TILE * .66)
		hud._text("+%d" % (items.size() - shown), last.x, last.y, 20, hud.MUTED, true)


static func _place(i: int, y: float) -> Vector2:
	return Vector2(LEFT + (i % ROW) * STEP, y + 12 + (i / ROW) * STEP)


static func _buttons(hud: Control, edge: Color, tint: Color) -> void:
	var boxes: Array = WON_BOXES if hud._can_go_on() else BOXES
	var again: Rect2 = boxes[0]
	var menu: Rect2 = boxes[1]
	var hot: bool = hud._menu.is_hovered()
	hud._panel(again, tint.lightened(.3) if hud._replay.is_hovered() else tint, tint)
	hud._panel(menu, hud.ACTIVE if hot else (hud.CARD if hud.run.won else COLD_CARD), tint if hot else edge)
	_say(hud, "再次出击   ENTER", again.get_center().x, again.get_center().y + 9, 26 if boxes.size() == 2 else 24, hud.INK, again.size.x - 28, true)
	_say(hud, "返回主菜单", menu.get_center().x, menu.get_center().y + 9, 26 if boxes.size() == 2 else 24, hud.WHITE, menu.size.x - 28, true)
	if boxes.size() > 2:
		hud._panel(boxes[2], Color("ffdfa1") if hud._endless.is_hovered() else hud.GOLD, hud.GOLD)
		_say(hud, "继续无尽   E", boxes[2].get_center().x, boxes[2].get_center().y + 10, 27, hud.INK, boxes[2].size.x - 28, true)


## A sentence in the language of the player, smaller where it would not fit into `room`. Returns its width.
static func _say(hud: Control, text: String, x: float, y: float, px: int, tint: Color, room: float, centered := false, least := 13) -> float:
	var font := hud.get_theme_default_font()
	text = Say.of(text)
	px = Say.fit(font, text, px, room, least)
	hud._text(text, x, y, px, tint, centered)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static func _rule(hud: Control, y: float, edge: Color) -> void:
	hud.draw_line(Vector2(LEFT, y), Vector2(LEFT + WIDE, y), Color(edge, .8), 1.0)


static func _seal(hud: Control, at: Vector2, r: float, glyph: String, tint: Color) -> void:
	hud.draw_circle(at, r, Color("0b1415"), true, -1, true)
	hud.draw_circle(at, r, RIM if hud.run.won else COLD_EDGE, false, 2.0, true)
	hud.draw_circle(at, r * .86, Color(tint, .45), false, 1.0, true)
	_glyph(hud, at, roundi(r * 1.22), glyph, tint)


static func _glyph(hud: Control, at: Vector2, px: int, glyph: String, tint: Color) -> void:
	var wide := _song.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	hud.draw_string(_song, at + Vector2(-wide * .5, px * .36), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
