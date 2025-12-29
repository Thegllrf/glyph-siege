extends "res://touch/page.gd"
## The report after a round of ten. See finale/report.gd.

const Report := preload("res://finale/report.gd")
const Copybook := preload("res://touch/copybook.gd")
const Tally := preload("res://strokes/tally.gd")
const Book := preload("res://strokes/book.gd")


func _open() -> bool:
	if _app.run == null or not _app.run.finished:
		return false
	var paper := Copybook.slip(get_tree())
	return paper == null or not paper.page.visible


func _process(delta: float) -> void:
	super(delta)
	if visible:
		modulate = _app.run.get_node("HUD").modulate # The picture before it comes first, see finale/ending.gd.


func _paint() -> void:
	var run: CanvasLayer = _app.run
	var hud: Control = run.get_node("HUD")
	var won: bool = run.won
	var tint := JADE if won else Color("a9cbd8")
	var box := Rect2(_right - 860, 20, 860, _low - 24)
	_plate(box, Color("0a1414ee"), tint, 26)
	var x := box.position.x + 40
	var middle := box.get_center().x
	_text(Report._title(run), middle, box.position.y + 100, 76, tint, 0.5, false, box.size.x - 60)
	var facts: Dictionary = hud.facts
	_text(Say.put("出战机甲「%s」%s", [run.chassis, Say.put("  ·  等级 %d", facts.level) if facts else ""]), middle, box.position.y + 156, 34, PAPER, 0.5, false, _room(box.size.x - 60))
	for record: Node in get_tree().get_nodes_in_group(&"report"):
		if "_text" in record:
			_text(record._text, middle, box.position.y + 202, 32, BRASS, 0.5, false, box.size.x - 60)
	var siege: bool = run.duration == run.SIEGE
	var rows := [["用时", hud._clock(floori(run.elapsed - run.skipped))], ["击破", str(run.kills)],
		["守住回合", str(run.held) if run.endless else "%d / %d" % [run.held, run.Schedule.count()]] if siege else ["最终机体", run.current_glyph],
		["余款", Say.put("%d 文", run.balance if siege else run.coins)]]
	var quarter := (box.size.x - 80) / 4.0
	for i in 4:
		var at := x + (i + 0.5) * quarter
		_text(rows[i][0], at, box.position.y + 268, SMALL, FADED, 0.5, false, _room(quarter - 10), 56)
		_text(rows[i][1], at, box.position.y + 326, 48, PAPER, 0.5, false, _room(quarter - 10))
	if facts:
		_found(facts, Vector2(x, box.position.y + 372), box.size.x - 80)
	var y := box.end.y - 30 - 124
	var half := (box.size.x - 80 - 20) * 0.5
	_button("again", Rect2(x, y, half, 124), "再次出击", true, true, 46)
	_button("menu", Rect2(x + half + 20, y, half, 124), "返回主菜单", false, true, 42)
	var paper := Copybook.slip(get_tree())
	if paper: # The ink of this game, below the last picture.
		var strip := Rect2(_left, y - 16, box.position.x - _left - 24, 140)
		_plate(strip, Color("0a1414ee"), HAIR, 16)
		_text(Say.put("+%d 墨", Tally.sum(paper._rows)), strip.position.x + 30, strip.position.y + 88, 56, BRASS, 0.0, false, _room(strip.size.x - 386))
		_button("strokes", Rect2(strip.end.x - 336, y, 320, 108), "去练字" if Book.can_any() else "永字八法", Book.can_any(), true, 42)
	if siege:
		_guests(_app.deeds.rows(), Rect2(_left, y - 16 - 12 - 164, box.position.x - _left - 24, 164))
	if hud._can_go_on():
		_button("on", Rect2(x, y - 142, box.size.x - 80, 124), "继续无尽", true, true, 46)


## How many 雨 became a 鸡 and so on, above the ink. See finale/deeds.gd.
func _guests(rows: Array, strip: Rect2) -> void:
	if rows.is_empty():
		return
	_plate(strip, Color("0a1414ee"), HAIR, 16)
	var wide := strip.size.x / rows.size()
	for i in rows.size():
		var deed: Dictionary = rows[i][0]
		var here: int = rows[i][1]
		var middle := strip.position + Vector2(wide * (i + 0.5), 0)
		if i:
			draw_line(middle + Vector2(-wide * 0.5, 24), middle + Vector2(-wide * 0.5, strip.size.y - 24), HAIR, 2)
		_text(deed.says, middle.x, middle.y + 42, SMALL, PAPER, 0.5, false, wide - 12, 62)
		var two := Say.code != "zh" and _wide(deed.says, SMALL) * LEAST / SMALL > wide - 12 # Then the number makes room.
		_text(str(here), middle.x, middle.y + (108 if two else 100), 42 if two else 54, deed.tint if here else FADED, 0.5)
		_text(Say.put("累计 %d", rows[i][2]), middle.x, middle.y + 144, SMALL - 2, FADED, 0.5, false, wide - 12)


## What was beaten and what was bought.
func _found(facts: Dictionary, at: Vector2, room: float) -> void:
	draw_line(at, at + Vector2(room, 0), HAIR, 2)
	var beaten := PackedStringArray()
	for glyph: String in ["死", "將", "龍"]:
		if facts.beaten.get(glyph, 0):
			beaten.append("%s ×%d" % [Say.word(glyph), facts.beaten[glyph]])
	_text(Say.of("击倒敌将  ") + ("  ".join(beaten) if beaten else Say.of("还没有")), at.x, at.y + 46, 32, PAPER, 0.0, false, _room(room))
	var many := floori(room / 78.0)
	for i in mini(many, facts.items.size()):
		var item: Dictionary = facts.items[i]
		var tile := Rect2(at.x + i * 78, at.y + 66, 70, 70)
		var tone: Color = Report.TONES[clampi(item.tier, 0, 3)]
		_plate(tile, Color("10191a"), Color(tone, 0.8), 8)
		if i == many - 1 and facts.items.size() > many:
			_text("+%d" % (facts.items.size() - i), tile.get_center().x, tile.get_center().y + 12, 32, FADED, 0.5)
		else:
			_text(item.glyph, tile.get_center().x, tile.get_center().y + 16, 44, tone, 0.5, true)


func _act(key: String) -> void:
	match key:
		"again": _app.run.request_exit(true)
		"menu": _app.run.request_exit(false)
		"on": _app.run.go_on()
		"strokes": Copybook.slip(get_tree()).open()
