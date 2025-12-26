extends Control

# The HUD is authored on a 1600 x 900 grid, matching the game's stretch viewport.
const FRAME := Vector2(1600, 900)
const CYAN := Color("8cdbc9")
const GOLD := Color("efca84")
const RED := Color("ff785e")
const WHITE := Color("fff4da")
const MUTED := Color("c3c8b9")
const EDGE := Color("86724e")
const INK := Color("091312e5")
const DIM := Color("050c0cd5")
const CARD := Color("101e1f")
const ACTIVE := Color("253934")
const EMBER := Color("ff9061")
const WEAPONS := {
	"馬": {
		"color": CYAN, "boost": GOLD,
		"title": ["四发连射", "穿甲连射"],
		"detail": ["自动瞄准最近的敌机", "每 3 轮触发一次，最多命中 3 台"],
		"notice": "穿甲连射已就绪",
	},
	"車": {
		"color": CYAN, "boost": CYAN,
		"title": ["多束激光", "宽幅激光"],
		"detail": ["沿直线穿透，最多命中 2 台", "光束加宽，最多穿透 4 台"],
		"notice": "激光加宽，最多穿透 4 台",
	},
	"炮": {
		"color": EMBER, "boost": GOLD,
		"title": ["聚能炮", "重型聚能炮"],
		"detail": ["距 2.75 米起，额外命中至多 4 台", "距 2.75 米起，额外命中至多 7 台"],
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
	_panel(Rect2(35, 28, 326, 67), INK, EDGE)
	draw_circle(Vector2(76,61),26.,accent,false,1.6,true)
	_text(run.current_glyph,76,74,35,accent,true)
	_text("耐久",122,58,20,WHITE)
	_text("%d / %d" % [run.hp,run.MAX_HP],277,58,21,hp_color)
	for i in run.MAX_HP:
		draw_rect(Rect2(123+i*43,69,39,9), hp_color if i < run.hp else EDGE)
	if run.shield:
		_text("双盾" if run.reserve_shield else "护盾",193,58,19,CYAN)
	_panel(Rect2(658,23,284,68), INK, EDGE, 16.)
	var stage := "第 %d 波" % (1+mini(2,int(run.elapsed/60.)))
	if run.duration!=180:
		stage = "彩蛋演练" if run.duration == 30 else "快速出击"
	_text(stage,728,65,21,GOLD,true)
	_text(_clock(remaining),858,71,39,RED if remaining<=10 else WHITE,true)
	draw_rect(Rect2(678,89,244.*float(remaining)/run.duration,3.),GOLD)
	_panel(Rect2(1360,28,205,67),INK,EDGE)
	_text("击破",1385,69,21,MUTED)
	_text("%03d" % run.kills,1499,75,38,WHITE,true)
	if run.duration == 30:
		_panel(Rect2(1190,28,157,67),INK,EDGE)
		_text("金币",1208,68,20,MUTED)
		_text(str(run.coins),1296,72,30,GOLD,true)
	_panel(Rect2(38, 790, 377, 79), INK, EDGE)
	draw_rect(Rect2(48, 809, 4, 41), accent)
	var tier := int(run.upgraded)
	var title_text: String = weapon.title[tier]
	if run.duration == 30 and run.chassis == "馬":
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
	if not run.skill_hint.is_empty():
		_panel(Rect2(541,730,518,42),INK,EDGE,7.)
		_text(run.skill_hint,800,759,21,WHITE,true)
	# Keep temporary messages above the action instead of covering the pilot.
	var message: String = run.notice
	if message.is_empty() and run.evolution_time > 0.0:
		message = weapon.notice
	if not message.is_empty():
		var width := clampf(get_theme_default_font().get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+68,274,700)
		_panel(Rect2(800-width*.5,110,width,51),INK,GOLD)
		_text(message,800,144,23,GOLD,true)


func _upgrade_title(index: int) -> String:
	if run.chassis == "車":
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
	var stats := [_clock(floori(run.elapsed)), str(run.kills), run.current_glyph, str(run.coins if run.duration == 30 else run.balance)]
	for i in 4:
		var x := 560 + i * 160
		_text(["演练用时" if run.duration==30 else "生存时间", "击破数", "最终机体", "本局金币" if run.duration == 30 else "余款（文）"][i], x, 439, 21, MUTED, true)
		_text(stats[i], x, 491, 37, GOLD if i == 3 else WHITE, true)
	_panel(RETRY_BOX, Color("a3fff7") if _replay.is_hovered() else CYAN, CYAN)
	_panel(MENU_BOX, ACTIVE if _menu.is_hovered() else CARD, CYAN if _menu.is_hovered() else EDGE)
	_text("再次出击   ENTER", 655, 589, 26, INK, true)
	_text("返回主菜单", 965, 589, 26, WHITE, true)
