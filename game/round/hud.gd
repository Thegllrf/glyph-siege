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
const CARD := Color("101e1f")
const ACTIVE := Color("253934")
const EMBER := Color("ff9061")
const WEAPONS := {
	"馬": {
		"color": CYAN, "boost": GOLD,
		"title": ["四发连射", "穿甲连射"],
		"detail": ["射速最快，单个目标受伤最多", "每 3 轮触发一次，一发贯穿多台"],
		"notice": "穿甲连射已就绪",
	},
	"車": {
		"color": CYAN, "boost": CYAN,
		"title": ["双剑剑气", "破阵剑气"],
		"detail": ["剑气沿直线飞出，最多斩中 2 台", "剑气加宽，最多斩穿 4 台"],
		"notice": "剑气加宽，最多斩穿 4 台",
	},
	"炮": {
		"color": EMBER, "boost": GOLD,
		"title": ["聚能炮", "重型聚能炮"],
		"detail": ["距 2.75 米起，额外命中至多 4 台", "距 2.75 米起，额外命中至多 7 台"],
		"notice": "爆炸扩大，最多波及另 7 台",
	},
	"象": {
		"color": CYAN, "boost": GOLD,
		"title": ["踏地震波", "裂地震波"],
		"detail": ["震开 3.2 米，圈内敌机全部受击", "震开 4.2 米，每 3 次震退敌机"],
		"notice": "震波扩大，每 3 次震退敌机",
	},
}
const Tiers := preload("res://round/tiers.gd")
const Options := preload("res://setup/options.gd")
const Report := preload("res://finale/report.gd")
const Say := preload("res://tongue/say.gd")

@onready var run = get_parent()
var _replay: Button
var _menu: Button
var _endless: Button
var _toast := [] # The message that is shown, its size and its lines.
var facts := {} # What the player did in the ten rounds, for the report.


func _ready() -> void:
	_replay = _button("再次出击", run.request_exit.bind(true))
	_menu = _button("返回主菜单", run.request_exit.bind(false))
	_endless = _button("继续无尽", run.go_on)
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
	var boxes := Report.WON_BOXES if _can_go_on() else Report.BOXES
	for i in boxes.size():
		_place([_replay, _menu, _endless][i], boxes[i])
	queue_redraw()


func _can_go_on() -> bool:
	return run.finished and run.won and run.duration == run.SIEGE


func refresh_buttons() -> void:
	if not is_node_ready():
		return
	_replay.visible = run.finished
	_menu.visible = run.finished
	_endless.visible = _can_go_on()
	_layout()
	mouse_filter = MOUSE_FILTER_STOP if run.finished else MOUSE_FILTER_IGNORE
	queue_redraw()


## A translation that is wider than `room` gets smaller. Returns the width.
func _text(message: String, x: float, y: float, px: int, color: Color, centered := false, room := 0.0) -> float:
	var font := get_theme_default_font()
	message = Say.of(message)
	if room and Say.code != "zh":
		px = Say.fit(font, message, px, room, maxi(11, roundi(px * 0.66)))
	var wide := font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if centered:
		x -= wide * 0.5
	draw_string(font, Vector2(x, y), message, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
	return wide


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
		Report.draw(self)
	else:
		_playing()


## Which round it is. After the victory there is no total any more.
func stage() -> String:
	if run.duration != run.SIEGE:
		return Say.of("彩蛋演练" if run.duration == 30 else "快速出击")
	var rounds: int = run.Schedule.count()
	if run.held >= rounds:
		return Say.put("无尽  第 %d 回合", run.held + 1)
	if Options.tier:
		return Say.put("%s  %d / %d", [Tiers.LEVELS[Options.tier].name, run.held + 1, rounds])
	return Say.put("第 %d / %d 回合", [run.held + 1, rounds])


func _playing() -> void:
	var weapon: Dictionary = WEAPONS[run.chassis]
	var accent: Color = weapon.boost if run.upgraded else weapon.color
	var hp_color := RED if run.hp <= 2 else CYAN
	var siege: bool = run.duration == run.SIEGE
	var rounds: int = run.Schedule.count()
	var span := float(run.Schedule.seconds(run.held + 1) if siege else run.duration)
	var remaining := ceili((run.Schedule.ends(run.held + 1) if siege else run.duration) - run.elapsed)
	if run.feedback_time > 0.0:
		var flash := CYAN if run.blocked_hit else RED
		var amount: float = run.feedback_time / 0.36
		draw_rect(Rect2(Vector2.ZERO, FRAME), Color(flash, 0.11 * amount))
		draw_rect(Rect2(Vector2.ZERO, FRAME), Color(flash, 0.90 * amount), false, 22)
	_panel(Rect2(35, 28, 326, 67), INK, EDGE)
	draw_circle(Vector2(76,61),26.,accent,false,1.6,true)
	_text(run.current_glyph,76,74,35,accent,true)
	var label := _text("耐久",122,58,20,WHITE,false,76 if run.shields > 0 else 146)
	_text("%d / %d" % [run.hp,run.max_hp],277,58,21,hp_color)
	var pip: float = 215.0 / run.max_hp
	for i in run.max_hp:
		draw_rect(Rect2(123+i*pip,69,pip-(4 if run.max_hp < 12 else 2),9), hp_color if i < run.hp else EDGE)
	if run.shields > 0:
		var x := 178.0 if Say.code == "zh" else 130.0 + label
		_text("护盾" if run.shields == 1 else Say.put("护盾×%d", run.shields),x,58,19,CYAN,false,270-x)
	_panel(Rect2(658,23,284,68), INK, EDGE, 16.)
	var late: bool = run.bound and remaining <= 0
	_text(stage(),732 if Say.code == "zh" or not late else 723,65,(17 if run.held >= rounds else 19) if siege else 21,GOLD,true,114 if late else 130)
	var extra: int = floori(run.extra())
	if late:
		_text("加时",824,67,22,RED,true,76)
		_text("+%d" % extra,892,70,31,RED,true)
	else:
		_text(_clock(remaining),858,71,39,RED if remaining<=10 else WHITE,true)
		draw_rect(Rect2(678,89,244.*float(remaining)/span,3.),GOLD)
	_panel(Rect2(1360,28,205,67),INK,EDGE)
	_text("击破",1385,69,21,MUTED,false,76)
	_text("%03d" % run.kills,1499,75,38,WHITE,true)
	if run.duration == 30:
		_panel(Rect2(1190,28,157,67),INK,EDGE)
		_text("金币",1208,68,20,MUTED,false,66)
		_text(str(run.coins),1296,72,30,GOLD,true)
	if siege:
		if run.lives > 0:
			_text(Say.put("备用机甲 × %d", run.lives), 326, 848, 20, WHITE, false, 154)
	else:
		_weapon(weapon, accent)
	if not run.skill_hint.is_empty():
		_panel(Rect2(541,730,518,42),INK,EDGE,7.)
		_text(run.skill_hint,800,759,21,WHITE,true,490)
	# Keep temporary messages above the action instead of covering the pilot.
	var message: String = run.notice
	if message.is_empty() and run.evolution_time > 0.0:
		message = weapon.notice
	if not message.is_empty():
		_say(Say.of(message))


## A translation that is too long for one line gets two smaller ones in the same panel.
func _say(message: String) -> void:
	var font := get_theme_default_font()
	if _toast.is_empty() or _toast[0] != message:
		var px := 23 if Say.code == "zh" else Say.fit(font,message,23,632,19)
		var rows := PackedStringArray([message])
		if Say.code != "zh" and font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > 632:
			px = 18
			rows = Say.rows(font,message,px,650)
		_toast = [message,px,rows]
	var width := 0.0
	for row: String in _toast[2]:
		width = maxf(width,font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,_toast[1]).x)
	width = clampf(width+68,274,700)
	_panel(Rect2(800-width*.5,110,width,51),INK,GOLD)
	var first := 144.0 if _toast[2].size() == 1 else 131.0
	for i in _toast[2].size():
		_text(_toast[2][i],800,first+i*22,_toast[1],GOLD,true)


func _weapon(weapon: Dictionary, accent: Color) -> void:
	_panel(Rect2(38, 790, 377, 79), INK, EDGE)
	draw_rect(Rect2(48, 809, 4, 41), accent)
	var tier := int(run.upgraded)
	var title_text: String = weapon.title[tier]
	if run.duration == 30 and run.chassis == "馬":
		title_text = "快速连射"
	var edge := 407.0 # Where the text at the right begins.
	if run.duration == 30:
		edge = 303.0 - 0.5 * _text(Say.put("目标  %d / 3", run.kills), 315, 824, 19, MUTED, true, 184)
	elif not run.upgraded:
		var progress := Say.put("击破 %d/%d 或存活 %d 秒", [run.kills, run.EVOLVE_KILLS, run.EVOLVE_SECONDS])
		edge = 295.0 - 0.5 * _text(progress, 307, 824, 18, MUTED, true, 200)
	elif run.lives > 0:
		edge = 312.0 - 0.5 * _text(Say.put("备用机甲 × %d", run.lives), 324, 824, 19, MUTED, true, 166)
	_text(title_text, 71, 825, 24, accent, false, edge - 71)
	_text(weapon.detail[tier], 71, 853, 20, WHITE, false, 336)
