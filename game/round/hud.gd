extends Control

# The HUD is authored on a 1600 x 900 grid, matching the game's stretch viewport.
const FRAME := Vector2(1600, 900)
const CYAN := Color("60f2e6")
const GOLD := Color("ffc059")
const RED := Color("ff6474")
const WHITE := Color("f1f8ff")
const MUTED := Color("a4bfcc")
const EDGE := Color("325067")
const INK := Color("061421ef")
const DIM := Color("020914c9")
const CARD := Color("0c2134")
const ACTIVE := Color("123447")
const VIOLET := Color("b69cff")
const EMBER := Color("ff9061")
const WEAPONS := {
	"弓": {
		"color": CYAN, "boost": GOLD,
		"title": ["改装为「引」", "贯穿箭"],
		"detail": ["自动瞄准最近的敌机", "每 3 箭触发一次，最多命中 3 台"],
		"notice": "弓   →   引      贯穿箭已装填",
	},
	"光": {
		"color": VIOLET, "boost": CYAN,
		"title": ["激光", "宽幅激光"],
		"detail": ["每束直线穿透，最多命中 2 台", "光束加宽，最多穿透 4 台"],
		"notice": "激光加宽，最多穿透 4 台",
	},
	"火": {
		"color": EMBER, "boost": GOLD,
		"title": ["聚能炮", "重型聚能炮"],
		"detail": ["满 2.75 米引爆，额外命中至多 4 台", "满 2.75 米引爆，额外命中至多 7 台"],
		"notice": "爆炸扩大，最多波及另 7 台",
	},
}
const TITLES := ["高速装填", "破甲弹头", "应急护盾"]
const DETAILS := ["射击间隔缩短 25%", "每次命中伤害 +1", "抵消下一次伤害"]
const OFFER_BOXES := [Rect2(304, 377, 308, 190), Rect2(646, 377, 308, 190), Rect2(988, 377, 308, 190)]
const RETRY_BOX := Rect2(500, 545, 310, 68)
const MENU_BOX := Rect2(830, 545, 270, 68)

@onready var run = get_parent()
var _options: Array[Button] = []
var _replay: Button
var _menu: Button


func _ready() -> void:
	for i in 3:
		_options.append(_button(TITLES[i], run.choose.bind(run.UPGRADES[i])))
	_replay = _button("再次出击", run.request_exit.bind(true))
	_menu = _button("返回主菜单", run.request_exit.bind(false))
	resized.connect(_layout)
	_layout()
	refresh_buttons()


func _button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = title
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(action)
	button.mouse_entered.connect(queue_redraw)
	button.mouse_exited.connect(queue_redraw)
	add_child(button)
	return button


func _place(button: Button, area: Rect2) -> void:
	button.position = area.position * size / FRAME
	button.size = area.size * size / FRAME


func _layout() -> void:
	for i in 3:
		_place(_options[i], OFFER_BOXES[i])
	_place(_replay, RETRY_BOX)
	_place(_menu, MENU_BOX)
	queue_redraw()


func refresh_buttons() -> void:
	if not is_node_ready():
		return
	for option in _options:
		option.visible = run.choosing
	_replay.visible = run.finished
	_menu.visible = run.finished
	mouse_filter = MOUSE_FILTER_STOP if run.choosing or run.finished else MOUSE_FILTER_IGNORE
	queue_redraw()


func _text(message: String, x: float, y: float, px: int, color: Color, centered := false) -> void:
	var font := get_theme_default_font()
	if centered:
		x -= font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	draw_string(font, Vector2(x, y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _panel(rect: Rect2, bg: Color, line: Color, notch := 13.0) -> void:
	var a := rect.position
	var b := rect.end
	var path := PackedVector2Array([a + Vector2(notch, 0), Vector2(b.x, a.y),
		b - Vector2(0, notch), b - Vector2(notch, 0), Vector2(a.x, b.y), a + Vector2(0, notch)])
	draw_colored_polygon(path, bg)
	path.append(path[0])
	draw_polyline(path, line, 1.5, true)


func _clock(seconds: int) -> String:
	return "%02d:%02d" % [seconds / 60, seconds % 60]


func _draw() -> void:
	if run == null or run.duration == 0:
		return
	draw_set_transform(Vector2.ZERO, 0.0, size / FRAME)
	if run.finished:
		_results()
	elif run.choosing:
		_chooser()
	else:
		_playing()


func _playing() -> void:
	var weapon: Dictionary = WEAPONS[run.chassis]
	var accent: Color = weapon.boost if run.upgraded else weapon.color
	var hp_color := RED if run.hp <= 2 else CYAN
	var remaining := ceili(run.duration - run.elapsed)
	if run.feedback_time > 0.0:
		var flash := CYAN if run.blocked_hit else RED
		var amount: float = run.feedback_time / 0.36
		draw_rect(Rect2(Vector2.ZERO, FRAME), Color(flash, 0.11 * amount))
		draw_rect(Rect2(Vector2.ZERO, FRAME), Color(flash, 0.90 * amount), false, 22)
	_panel(Rect2(38, 30, 365, 85), INK, EDGE)
	_panel(Rect2(50, 41, 65, 63), CARD, accent, 9)
	_text(run.current_glyph, 82, 88, 42, accent, true)
	_text("机体耐久", 134, 66, 22, WHITE)
	_text("%d / %d" % [run.hp, run.MAX_HP], 326, 66, 22, hp_color)
	for i in run.MAX_HP:
		draw_rect(Rect2(135 + i * 51, 80, 46, 13), hp_color if i < run.hp else EDGE)
	if run.shield:
		_text("护盾", 248, 66, 20, CYAN)
	_panel(Rect2(673, 24, 254, 91), INK, EDGE)
	_text("彩蛋演练" if run.duration == 30 else "生存倒计时", 800, 53, 19, MUTED, true)
	_text(_clock(remaining), 800, 97, 44, RED if remaining <= 10 else WHITE, true)
	var length: float = 220 * float(remaining) / run.duration
	draw_rect(Rect2(690, 111, 220, 4), EDGE)
	draw_rect(Rect2(690, 111, length, 4), GOLD if remaining <= 10 else CYAN)
	_panel(Rect2(1322, 30, 240, 85), INK, EDGE)
	_text("击破", 1345, 80, 23, MUTED)
	_text("%03d" % run.kills, 1484, 87, 43, WHITE, true)
	_panel(Rect2(1114, 30, 190, 85), INK, EDGE)
	_text("金币", 1132, 80, 22, MUTED)
	_text(str(run.coins), 1243, 87, 40, GOLD, true)
	_panel(Rect2(38, 790, 377, 79), INK, EDGE)
	draw_rect(Rect2(48, 809, 4, 41), accent)
	var tier := int(run.upgraded)
	var title_text: String = weapon.title[tier]
	if run.duration == 30 and run.chassis == "弓":
		title_text = "快速连射"
	_text(title_text, 71, 825, 24, accent)
	_text(weapon.detail[tier], 71, 853, 20, WHITE)
	if run.duration == 30:
		_text("目标  %d / 3" % run.kills, 315, 824, 19, MUTED, true)
	elif not run.upgraded:
		var progress := "击破 %d/%d 或存活 %d 秒" % [run.kills, run.EVOLVE_KILLS, run.EVOLVE_SECONDS]
		_text(progress, 307, 824, 18, MUTED, true)
	elif not run.chosen.is_empty():
		var title: String = _upgrade_title(run.UPGRADES.find(run.chosen))
		if run.chosen == "shield" and not run.shield:
			title = "护盾已消耗"
		_text(title, 324, 824, 19, MUTED, true)
	if run.evolution_time > 0.0:
		_panel(Rect2(563, 714, 474, 68), INK, accent)
		_text(weapon.notice, 800, 759, 30, accent, true)
	if not run.notice.is_empty():
		var message: String = run.notice
		if message.length() > 22:
			message = message.left(21) + "…"
		var width := clampf(get_theme_default_font().get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 68, 274, 690)
		_panel(Rect2(800 - width / 2, 803, width, 57), INK, GOLD)
		_text(message, 800, 841, 26, GOLD, true)


func _upgrade_title(index: int) -> String:
	if run.chassis == "光":
		return ["快速充能", "激光增幅", "应急护盾"][index]
	return TITLES[index]


func _chooser() -> void:
	draw_rect(Rect2(Vector2.ZERO, FRAME), DIM)
	_text("改   装   窗   口", 800, 235, 22, CYAN, true)
	_text("选择一项强化", 800, 312, 53, WHITE, true)
	for i in 3:
		var rect: Rect2 = OFFER_BOXES[i]
		var hot := _options[i].is_hovered()
		var tint := GOLD if i == 1 else CYAN
		var x := rect.get_center().x
		_panel(rect, ACTIVE if hot else CARD, tint if hot else EDGE)
		draw_rect(Rect2(x - 44, 376, 88, 4), tint)
		_text("[ %d ]" % (i + 1), x, 428, 24, tint, true)
		_text(_upgrade_title(i), x, 482, 34, WHITE, true)
		_text(DETAILS[i], x, 531, 22, MUTED, true)
	_text("战斗已暂停     按数字键 1 / 2 / 3 或点击选择", 800, 634, 22, MUTED, true)


func _results() -> void:
	draw_rect(Rect2(Vector2.ZERO, FRAME), DIM)
	var tint := CYAN if run.won else RED
	_panel(Rect2(427, 211, 746, 466), INK, EDGE, 30.0)
	draw_rect(Rect2(710, 209, 180, 5), tint)
	_text("战   斗   报   告", 800, 278, 22, MUTED, true)
	var result := "生存成功" if run.won else "机体损毁"
	if run.duration == 30 and run.hp > 0:
		result = "演练完成" if run.won else "演练未完成"
	_text(result, 800, 361, 60, tint, true)
	draw_line(Vector2(504, 397), Vector2(1096, 397), EDGE, 1.0)
	var stats := [_clock(floori(run.elapsed)), str(run.kills), run.current_glyph, str(run.coins)]
	for i in 4:
		var x := 560 + i * 160
		_text(["演练用时" if run.duration==30 else "生存时间", "击破数", "最终机体", "本局金币"][i], x, 439, 21, MUTED, true)
		_text(stats[i], x, 491, 37, GOLD if i == 3 else WHITE, true)
	_panel(RETRY_BOX, Color("a3fff7") if _replay.is_hovered() else CYAN, CYAN)
	_panel(MENU_BOX, ACTIVE if _menu.is_hovered() else CARD, CYAN if _menu.is_hovered() else EDGE)
	_text("再次出击   ENTER", 655, 589, 26, INK, true)
	_text("返回主菜单", 965, 589, 26, WHITE, true)
