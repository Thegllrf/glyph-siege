extends "res://touch/page.gd"
## Title and pause. See core/menu.gd.

const Menu := preload("res://core/menu.gd")
const Options := preload("res://setup/options.gd")
const Tiers := preload("res://round/tiers.gd")
const Packs := preload("res://packs/packs.gd")
const Web := preload("res://web/bridge.gd")
const Aim := preload("res://aim/aim.gd")
const Book := preload("res://strokes/book.gd")
const Names := preload("res://core/names.gd")
const Last := preload("res://last/last.gd")
const Ask := preload("res://last/ask.gd")
const Picker := preload("res://tongue/picker.gd")

var _say := "" # Why a difficulty is closed.


func _open() -> bool:
	return _app.menu.visible and not _app.menu.setup.visible and not _app.menu.strokes.page.visible


func _paint() -> void:
	if _app.menu.pausing:
		_pause()
	else:
		_title()
	var y := 20.0
	var words := ["开声音" if _app.muted else "静音", "全屏" if Web.on else "退出"]
	if not _app.menu.pausing:
		words.push_front("设置")
	var step := 212 if far() else 172
	for i in words.size():
		_button(["setup", "sound", "exit"][i + 3 - words.size()], Rect2(_right - (words.size() - i) * step + 16, y, step - 16, 100), words[i], false, true, 34)


func _retell() -> void:
	_say = ""


## The way to the languages, for somebody who cannot read the others: a globe and the name of the language in itself.
func _tongue() -> void:
	var box := Rect2(_right - 328, 134, 328, 100)
	var ink := _button("tongue", box)
	_globe(box.position + Vector2(52, 50), 25, ink)
	write(self, get_theme_default_font(), Say.LIST[Say.number(Say.code)][1], Vector2(box.position.x + 96, box.position.y + 62), 34, ink, 0.0, 220)


func _title() -> void:
	draw_texture_rect(_app.menu.gradient, Rect2(Vector2.ZERO, size), false)
	var x := _left + 12
	# In the browser the way back stands in the corner, and the name beside it: smaller where the screen is not wide enough.
	var beside := maxf(x, Touch.corner(size.y) + 26.0)
	var big := minf(1.0, (_right - 528.0 - beside) / 660.0)
	var top := 22 + 91 * (1.0 - big)
	if far(): # The picture leaves room for the name that can be read.
		big = minf(big, 0.76)
		top = 14 + 69 * (0.76 - big)
		_text(Say.of(Names.TITLE) + "  ·  " + Say.of(Names.SUBTITLE), beside, 200, 44, PAPER, 0.0, true, _right - 344 - beside)
	draw_set_transform(Vector2(beside, top), 0.0, Vector2(big, big))
	draw_texture_rect(Menu.WORD, Rect2(Vector2(-6, 0), Menu.WORD.get_size() * 0.5), false)
	draw_rect(Rect2(610, 52, 50, 92), CINNABAR)
	draw_rect(Rect2(614, 56, 42, 84), Color("f6ce98"), false, 1.5)
	for i in 2:
		_text(Say.sign_of(Names.SUBTITLE)[i], 635, 94 + i * 37, 34, PAPER, 0.5, true)
	draw_set_transform(Vector2.ZERO)
	_tongue()
	for i in Menu.GLYPHS.size():
		var glyph: String = Menu.GLYPHS[i]
		var box := Rect2(x + i * 214, 222, 200, 172)
		var chosen: bool = _app.menu.selected == i
		var coming := Packs.words(glyph)
		var ink := _button(glyph, box, "", chosen, not coming)
		if far():
			_text(glyph, box.get_center().x, box.position.y + 66, 64, ink, 0.5, true)
			_text(Say.word(glyph), box.get_center().x, box.position.y + 102, 32, ink, 0.5, false, 186)
			_text(coming if coming else Menu.SPECS[i], box.get_center().x, box.position.y + 146, 28, ink if chosen else PAPER, 0.5, false, 188, 64)
			continue
		_text(glyph, box.get_center().x, box.position.y + 96, 88, ink, 0.5, true)
		_text(coming if coming else Menu.SPECS[i], box.get_center().x, box.position.y + 146, 32, ink if chosen else PAPER, 0.5, false, 190)
	var record: String = Options.record(Menu.GLYPHS[_app.menu.selected])
	_text(_say if _say else Menu.HINTS[_app.menu.selected], x, 440, 30, BRASS if _say else PAPER, 0.0, false, _room(842), 68)
	var start := Rect2(x, 466, 560, 134)
	if Last.look():
		var last := Rect2(x, 466, 346, 134)
		_button("last", last, "", true)
		var high := 516 if far() else 527
		_text("继续上局", last.get_center().x, high, 50, INK, 0.5, false, 322)
		_text(Ask.told(), last.get_center().x, high + 46, SMALL, INK, 0.5, false, 322, 64)
		_button("long", Rect2(x + 360, 466, 200, 134), "新的一局", false, true, 40)
	elif far():
		_button("long", start, "", true)
		_text("守核挑战", start.position.x + 34, 528, 54, INK, 0.0, false, 492)
		_text(Say.of("10 回合") + "  ·  " + Say.of(record), start.position.x + 34, 575, SMALL, Color(INK, 0.85), 0.0, false, 492)
	else:
		_button("long", start, "", true)
		_text("守核挑战", start.position.x + 34, start.position.y + 87, 60, INK, 0.0, false, _room(330))
		_text("10 回合", start.end.x - 34, start.position.y + 62, 34, INK, 1.0, false, _room(170))
		_text(record, start.end.x - 34, start.position.y + 104, SMALL, Color(INK, 0.8), 1.0, false, _room(170))
	var level := Rect2(start.end.x + 14, 466, 268, 134)
	_button("level", level)
	_text("难度", level.get_center().x, level.position.y + 50, SMALL, FADED, 0.5, false, 244)
	_text(Tiers.LEVELS[Options.tier].name, level.get_center().x, level.position.y + 103, 46, BRASS, 0.5, false, 244)
	_row(_trials(), x, 614)
	_row(_more(), x, 736)
	_text(Say.of("左手移动，右手瞄准开火" if Aim.manual else "左手移动，自动瞄准开火") + "　v" + str(ProjectSettings.get_setting("application/config/version")), _right, _low - 14, SMALL, FADED, 1.0, false, _right - x - 870)


func _row(more: Array, x: float, y: float) -> void:
	var wide: float = (842.0 - (more.size() - 1) * 14.0) / more.size()
	for i in more.size():
		var box := Rect2(x + i * (wide + 14), y, wide, 110)
		var ink := _button(more[i][0], box)
		var small: String = more[i][2] if more[i].size() > 2 else ""
		if Say.code != "zh":
			_cell(more[i], box, ink)
			continue
		_text(more[i][1], box.get_center().x - (52 if more[i].size() > 3 else 0), box.position.y + (52 if small else 70), 40, ink, 0.5)
		if more[i].size() > 3: # The name moves aside for its tag.
			_tag(more[i][3], box.get_center().x + 44, box.position.y + 20)
		if small:
			_text(small, box.get_center().x, box.position.y + 91, SMALL, GAIN if more[i][0] == "strokes" and Book.can_any() else FADED, 0.5)


## The same for a translation: the tag stands behind the name wherever that ends, and the small line may be two.
func _cell(one: Array, box: Rect2, ink: Color) -> void:
	var middle := box.get_center().x
	var small: String = one[2] if one.size() > 2 else ""
	var beside := _wide(one[3], 25) + 30 if one.size() > 3 else 0.0
	var room := box.size.x - 24 - beside
	var px := Say.fit(get_theme_default_font(), Say.of(one[1]), 38, room, LEAST)
	var y := box.position.y + (43 if small else 68)
	_text(one[1], middle - beside * 0.5, y, px, ink, 0.5, false, room, 0.0 if small else 96.0)
	if beside:
		var x := middle + (_wide(one[1], px) - beside) * 0.5 + 10
		draw_rect(Rect2(x, y - 30, beside - 10, 38), Color("a73a25"))
		_text(one[3], x + (beside - 10) * 0.5, y - 2, 25, Color("fff4d2"), 0.5)
	if small:
		_text(small, middle, box.position.y + 87, SMALL, GAIN if one[0] == "strokes" and Book.can_any() else FADED, 0.5, false, box.size.x - 16, 60)


func _tag(words: String, x: float, y: float) -> void:
	draw_rect(Rect2(x, y, 96, 38), Color("a73a25"))
	_text(words, x + 48, y + 28, 25, Color("fff4d2"), 0.5)


## The short games, see trial/.
func _trials() -> Array:
	var made := []
	for kind: Array in [["write", "边走边写", "碰偏旁，写成字替你打"], ["train", "一字长蛇", "收字成队，三个并大字"]]:
		var played := Menu.Trials.told(kind[0])
		made.append([kind[0], kind[1], played if played else kind[2], "Beta版"])
	return made


## What the title offers beside the ten rounds. The quick mode needs a keyboard.
func _more() -> Array:
	return [["zaozi", "造字", Say.put("第 %d 回合", Menu.Spelling.slot.look().number) if Menu.Spelling.slot.look() else ""], ["strokes", "永字八法", "可以练字" if Book.can_any() else Say.put("%d 墨", Book.ink())], ["drill", "彩蛋演练"]]


func _pause() -> void:
	_veil(0.86)
	_text("战斗暂停", size.x * 0.5, 128 if Web.on else 172, 78, PAPER, 0.5, true, _room(size.x - 900))
	for i in 5 if Web.on else 4: # The last one leads out of the game, to the page with all games.
		var row := Rect2(size.x * 0.5 - 290, 172 + i * 126, 580, 112) if Web.on else Rect2(size.x * 0.5 - 290, 232 + i * 138, 580, 120)
		_button(["resume", "retry", "menu", "setup", "hall"][i], row, ["继续战斗", "重新开始", "返回主菜单", "设置", "返回仁熙宇宙"][i], i == 0, true, 44)
	_text(_app.menu.note, size.x * 0.5, 826, 32, FADED, 0.5, false, _room(size.x - 200))


func _act(key: String) -> void:
	if key != "level":
		_say = ""
	if key == "tongue":
		Picker.open(self)
	elif key == "setup":
		_app.menu.setup.open()
	elif key == "strokes":
		_app.menu.strokes.page.open()
	elif key == "level":
		_level()
	else:
		_app.menu.select.emit(key)


## Goes round the open ones and says what opens the next one.
func _level() -> void:
	var next := posmod(Options.tier + 1, Tiers.LEVELS.size())
	_say = ""
	if not Options.is_open(next):
		_say = Say.put("通关%s后开放%s", [Tiers.LEVELS[next - 1].name, Tiers.LEVELS[next].name])
		next = 0
	_app.menu.tiers.pick(next)
