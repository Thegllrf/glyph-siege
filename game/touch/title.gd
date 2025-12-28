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
	for i in words.size():
		_button(["setup", "sound", "exit"][i + 3 - words.size()], Rect2(_right - (words.size() - i) * 172 + 16, y, 156, 100), words[i], false, true, 34)


func _title() -> void:
	draw_texture_rect(_app.menu.gradient, Rect2(Vector2.ZERO, size), false)
	var x := _left + 12
	# In the browser the way back stands in the corner, and the name beside it: smaller where the screen is not wide enough.
	var beside := maxf(x, Touch.corner(size.y) + 26.0)
	var big := minf(1.0, (_right - 528.0 - beside) / 660.0)
	draw_set_transform(Vector2(beside, 22 + 91 * (1.0 - big)), 0.0, Vector2(big, big))
	draw_texture_rect(Menu.WORD, Rect2(Vector2(-6, 0), Menu.WORD.get_size() * 0.5), false)
	draw_rect(Rect2(610, 52, 50, 92), CINNABAR)
	draw_rect(Rect2(614, 56, 42, 84), Color("f6ce98"), false, 1.5)
	for i in 2:
		_text(Names.SUBTITLE[i], 635, 94 + i * 37, 34, PAPER, 0.5, true)
	draw_set_transform(Vector2.ZERO)
	for i in Menu.GLYPHS.size():
		var glyph: String = Menu.GLYPHS[i]
		var box := Rect2(x + i * 214, 222, 200, 172)
		var chosen: bool = _app.menu.selected == i
		var coming := Packs.words(glyph)
		var ink := _button(glyph, box, "", chosen, not coming)
		_text(glyph, box.get_center().x, box.position.y + 96, 88, ink, 0.5, true)
		_text(coming if coming else Menu.SPECS[i], box.get_center().x, box.position.y + 146, 32, ink if chosen else PAPER, 0.5, false, 190)
	var record: String = Options.record(Menu.GLYPHS[_app.menu.selected])
	_text(_say if _say else Menu.HINTS[_app.menu.selected], x, 440, 30, BRASS if _say else PAPER)
	var start := Rect2(x, 466, 560, 134)
	if Last.look():
		var last := Rect2(x, 466, 346, 134)
		_button("last", last, "", true)
		_text("继续上局", last.get_center().x, 527, 50, INK, 0.5)
		_text(Ask.told(), last.get_center().x, 573, SMALL, INK, 0.5, false, 322)
		_button("long", Rect2(x + 360, 466, 200, 134), "新的一局", false, true, 40)
	else:
		_button("long", start, "", true)
		_text("守核挑战", start.position.x + 34, start.position.y + 87, 60, INK)
		_text("10 回合", start.end.x - 34, start.position.y + 62, 34, INK, 1.0)
		_text(record, start.end.x - 34, start.position.y + 104, SMALL, Color(INK, 0.8), 1.0)
	var level := Rect2(start.end.x + 14, 466, 268, 134)
	_button("level", level)
	_text("难度", level.get_center().x, level.position.y + 50, SMALL, FADED, 0.5)
	_text(Tiers.LEVELS[Options.tier].name, level.get_center().x, level.position.y + 103, 46, BRASS, 0.5)
	_row(_trials(), x, 614)
	_row(_more(), x, 736)
	_text(("左手移动，右手瞄准开火" if Aim.manual else "左手移动，自动瞄准开火") + "　v" + str(ProjectSettings.get_setting("application/config/version")), _right, _low - 14, SMALL, FADED, 1.0)


func _row(more: Array, x: float, y: float) -> void:
	var wide: float = (842.0 - (more.size() - 1) * 14.0) / more.size()
	for i in more.size():
		var box := Rect2(x + i * (wide + 14), y, wide, 110)
		var ink := _button(more[i][0], box)
		var small: String = more[i][2] if more[i].size() > 2 else ""
		_text(more[i][1], box.get_center().x - (52 if more[i].size() > 3 else 0), box.position.y + (52 if small else 70), 40, ink, 0.5)
		if more[i].size() > 3: # The name moves aside for its tag.
			_tag(more[i][3], box.get_center().x + 44, box.position.y + 20)
		if small:
			_text(small, box.get_center().x, box.position.y + 91, SMALL, GAIN if more[i][0] == "strokes" and Book.can_any() else FADED, 0.5)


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
	return [["zaozi", "造字", Menu.Spelling.told().get_slice(" 回合", 0) + " 回合" if Menu.Spelling.slot.look() else ""], ["strokes", "永字八法", "可以练字" if Book.can_any() else "%d 墨" % Book.ink()], ["drill", "彩蛋演练"]]


func _pause() -> void:
	_veil(0.86)
	_text("战斗暂停", size.x * 0.5, 128 if Web.on else 172, 78, PAPER, 0.5, true)
	for i in 5 if Web.on else 4: # The last one leads out of the game, to the page with all games.
		var row := Rect2(size.x * 0.5 - 290, 172 + i * 126, 580, 112) if Web.on else Rect2(size.x * 0.5 - 290, 232 + i * 138, 580, 120)
		_button(["resume", "retry", "menu", "setup", "hall"][i], row, ["继续战斗", "重新开始", "返回主菜单", "设置", "返回仁熙宇宙"][i], i == 0, true, 44)
	_text(_app.menu.note, size.x * 0.5, 826, 32, FADED, 0.5)


func _act(key: String) -> void:
	if key != "level":
		_say = ""
	if key == "setup":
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
		_say = "通关%s后开放%s" % [Tiers.LEVELS[next - 1].name, Tiers.LEVELS[next].name]
		next = 0
	_app.menu.tiers.pick(next)
