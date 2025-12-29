extends Control
## The pause between rounds: 交易 → 升级 → 部署. A passive view, the caller decides what a card does.
## Add it after the workshop panel, so that its strip is drawn and clicked on top of it.
signal chosen(index: int)
signal skipped()

const Say := preload("res://tongue/say.gd")
## Gets a card and says what it changes, "1.00 → 1.20". Asked once, when the cards are dealt.
var preview := Callable()

const FRAME := Vector2(1600,900)
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const INK := Color("0d1718")
const CINNABAR := Color("a53c28")
const ALARM := Color("ff785e")
const GAIN := Color("82e6ba")
const STEPS := ["交易","升级","部署","强化","开局"]
## A level gained in the middle of a round. It has no neighbours in the strip.
const LEVEL := 3
## Before the first round, for whoever has every stroke of 永.
const GIFT := 4
const HINTS := ["","选好强化，迎接下一回合。","选好支援，迎接下一回合。","选一项强化，立即生效。","永字八笔齐了，挑一件带上战场。"]
const STRIP := Rect2(105,4,1390,47)
const SKIP := Rect2(1287,9,200,37)
const CARDS := [Rect2(330,97,354,626), Rect2(708,97,354,626), Rect2(1086,97,354,626)]
## The eight trigrams clockwise from the top, the innermost line in the lowest bit.
const TRIGRAMS := [7,6,2,4,0,1,5,3]
## Players still hammer keys when a round ends, so the first moments take no input.
const GUARD := 0.25
const URGENT := 5.0
const LEAST := 17 # Size of a text.

var _song: Font = preload("res://fonts/serif.tres")
var _step := 0
var _round := 1
var _cards: Array = []
var _total := 0.0
var _left := 0.0
var _guard := 0.0
var _live := false # Still owes the caller its one signal.
var _fresh := false
var _picked := -1
var _buttons: Array[Button] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in 3:
		_button("Card" + str(i),_choose.bind(i))
	_button("Skip",_skip)
	resized.connect(_layout)
	_layout()
	_refresh()


func present(step: int, round_number: int, cards: Array, seconds: float) -> void:
	_open(step,round_number,cards,seconds)


func present_header(round_number: int, seconds: float) -> void:
	_open(0,round_number,[],seconds)


func close() -> void:
	_live = false
	_refresh()
	hide()


func _open(step: int, round_number: int, cards: Array, seconds: float) -> void:
	_step = step
	_round = round_number
	_cards = cards.duplicate(true)
	for card: Dictionary in _cards:
		card.change = preview.call(card) if preview.is_valid() else ""
	_total = maxf(seconds,0.01)
	_left = seconds
	_guard = GUARD
	_live = true
	_fresh = true
	_picked = -1
	mouse_filter = MOUSE_FILTER_IGNORE if step == 0 else MOUSE_FILTER_STOP
	_refresh()
	show()


func _process(delta: float) -> void:
	if not _live:
		return
	if _fresh:
		# This delta belongs to the frame before the panel opened.
		_fresh = false
		return
	_left -= delta
	if _guard > 0.0:
		_guard -= delta
		if _guard <= 0.0:
			_refresh()
	if is_finite(_left): # Without a clock nothing on it moves.
		queue_redraw()
	if _left <= 0.0:
		_left = 0.0
		_settle()
		skipped.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed:
		return
	var card := maxi([KEY_1,KEY_2,KEY_3].find(event.keycode),[KEY_KP_1,KEY_KP_2,KEY_KP_3].find(event.keycode))
	var enter: bool = event.keycode in [KEY_ENTER,KEY_KP_ENTER]
	# The workshop owns the number keys while only the strip is shown.
	if not enter and (card < 0 or _step == 0):
		return
	get_viewport().set_input_as_handled()
	if event.echo:
		return
	if enter:
		_skip()
	else:
		_choose(card)


func _choose(index: int) -> void:
	if is_visible_in_tree() and not _buttons[index].disabled:
		_picked = index
		_settle()
		chosen.emit(index)


func _skip() -> void:
	if is_visible_in_tree() and not _buttons[3].disabled:
		_settle()
		skipped.emit()


## Runs before the signal, because its handler may present the next step at once.
func _settle() -> void:
	_live = false
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	var open := _live and _guard <= 0.0
	for i in 4:
		var b := _buttons[i]
		b.visible = i == 3 or _step > 0
		# Disabling also drops a press that began before this presentation.
		b.disabled = not (open and (i == 3 or _step > 0 and _cards[i].enabled))
		b.mouse_default_cursor_shape = CURSOR_ARROW if b.disabled else CURSOR_POINTING_HAND
	queue_redraw()


func _button(node_name: String, action: Callable) -> void:
	var b := Button.new()
	b.name = node_name
	b.focus_mode = FOCUS_NONE
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(action)
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	b.button_down.connect(queue_redraw)
	b.button_up.connect(queue_redraw)
	_buttons.append(b)
	add_child(b)


func _layout() -> void:
	for i in 4:
		var box: Rect2 = SKIP if i == 3 else CARDS[i]
		_buttons[i].position = box.position * size / FRAME
		_buttons[i].size = box.size * size / FRAME


## Shrinks a text to the width, then shortens it. Returns the text and its size.
func _fit(text: String, font: Font, px: int, width: float) -> Array:
	var measured := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if measured > width:
		px = maxi(LEAST if Say.code == "zh" else 13,floori(width*px/measured))
		while text.length() > 1 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
			text = text.left(text.length()-2)+"…"
	return [text,px]


func _label(text: String, x: float, y: float, px: int, tint: Color, width: float, centered := false, song := false) -> void:
	var font: Font = _song if song else get_theme_default_font()
	var fitted := _fit(Say.of(text).replace("\n"," "),font,px,width)
	if centered:
		x -= font.get_string_size(fitted[0],HORIZONTAL_ALIGNMENT_LEFT,-1,fitted[1]).x*.5
	draw_string(font,Vector2(x,y),fitted[0],HORIZONTAL_ALIGNMENT_LEFT,width,fitted[1],tint)


## In the middle of a card. What is too long for one line in another language gets two smaller ones.
func _lines(text: String, x: float, y: float, px: int, tint: Color, width: float) -> void:
	text = Say.of(text)
	var font := get_theme_default_font()
	if Say.code == "zh" or Say.fit(font,text,px,width,16) > 16:
		_label(text,x,y,px,tint,width,true)
		return
	px = 17
	var rows := Say.rows(font,text,px,width)
	while px > 13 and rows.size() > 2:
		px -= 1
		rows = Say.rows(font,text,px,width)
	for i in rows.size():
		_label(rows[i],x,y-5+(i-(rows.size()-1)*.5)*(px+2),px,tint,width,true)


## The Chinese characters one below the other are a picture. A translation takes their place if it has as many.
func _pillar(text: String) -> String:
	var said := Say.of(text)
	return said if said.length() == text.length() and Say.is_chinese(said) else text


func _plate(r: Rect2, base: Color, edge: Color, cut := 8.) -> void:
	var a := r.position
	var b := r.end
	var outline := PackedVector2Array([a+Vector2(cut,0),Vector2(b.x,a.y),b-Vector2(0,cut),
		b-Vector2(cut,0),Vector2(a.x,b.y),a+Vector2(0,cut)])
	draw_colored_polygon(outline,base)
	outline.append(outline[0])
	draw_polyline(outline,edge,1.5,true)


func _draw() -> void:
	if has_meta(&"away"): # On a phone, see touch/touch.gd.
		return
	draw_set_transform(Vector2.ZERO,0.,size/FRAME)
	if _step > 0:
		_page()
	_strip()


func _strip() -> void:
	var urgent := _left <= URGENT
	# Beats once a second: 1 when a new second starts, then fading.
	var beat := fposmod(_left,1.) if urgent and _live else 0.
	_plate(STRIP,Color("0c1516").lerp(CINNABAR,.55*beat),ALARM if urgent else BRASS,12)
	if _step == LEVEL:
		_label(Say.put("升到 %d 级",_round),129,36,23,BRASS,400)
	elif _step == GIFT:
		_label("永字八法  ·  八笔齐全",129,36,23,BRASS,400)
	else:
		_label(Say.put("第 %d 回合结束",_round),129,36,23,PAPER,184)
		for i in 3:
			_arrow(i,Vector2(322+i*196,9))
	if is_finite(_left):
		var tone := ALARM if urgent else PAPER
		var rest := Say.of("剩余")
		var rest_px := Say.fit(get_theme_default_font(),rest,21,124)
		var wide := get_theme_default_font().get_string_size(rest,HORIZONTAL_ALIGNMENT_LEFT,-1,rest_px).x
		_label(rest,990 if Say.code == "zh" else 1038-wide,35,rest_px,ALARM if urgent else FADED,126)
		_label(str(ceili(_left)),1070,39,roundi(33+5*beat),tone,60,true)
		draw_rect(Rect2(1110,25,156,5),Color("2a3430"))
		draw_rect(Rect2(1110,25,156*clampf(_left/_total,0.,1.),5),ALARM if urgent else BRASS)
	var b := _buttons[3]
	var fill := BRASS
	if b.button_pressed:
		fill = Color("ad884e")
	elif b.is_hovered() and not b.disabled:
		fill = Color("ffdda0")
	_plate(SKIP,fill if _live else Color("162021"),BRASS if _live else Color("34413f"))
	var ink := INK if _live else Color("88928a")
	var cap := Rect2(1390,14,82,27)
	if Say.code != "zh":
		cap = Rect2(1418,16,60,23)
	_label(["下一步","跳过","跳过","选首张","选首张"][_step],(1288+cap.position.x)*.5,36,23,ink,cap.position.x-1314 if Say.code == "zh" else cap.position.x-1302,true)
	draw_rect(cap,ink,false,1.25)
	_label("Enter",cap.get_center().x,35 if Say.code == "zh" else 33,20,ink,cap.size.x-8,true)


func _arrow(i: int, at: Vector2) -> void:
	var now := i == _step
	var shape := PackedVector2Array([at,at+Vector2(176,0),at+Vector2(193,18.5),at+Vector2(176,37),at+Vector2(0,37),at+Vector2(17,18.5)])
	draw_colored_polygon(shape,BRASS if now else Color("1b2827") if i < _step else Color("111b1c"))
	shape.append(shape[0])
	draw_polyline(shape,BRASS if now else HAIR,1.25,true)
	var tick := 0. if Say.code == "zh" else -15. # Longer words begin where the mark ends.
	_label(STEPS[i],at.x+99-tick*.35,at.y+27,23,INK if now else BRASS if i < _step else FADED,90,true)
	if i < _step:
		at.x += tick
		draw_polyline(PackedVector2Array([at+Vector2(44,19),at+Vector2(50,25),at+Vector2(61,12)]),BRASS,2.5,true)


func _page() -> void:
	draw_rect(Rect2(Vector2.ZERO,FRAME),Color("030708c8"))
	_plate(Rect2(105,57,1390,786),Color("0c1516fa"),BRASS,32)
	_plate(Rect2(113,65,1374,770),Color("0d1718ea"),HAIR,27)
	var pillar := _pillar(STEPS[_step])
	for i in 2:
		_label(pillar[i],217,250+i*122,108,PAPER,120,true,true)
	if pillar != Say.of(STEPS[_step]): # The word itself, below the picture of it.
		_label(STEPS[_step],217,430,30,PAPER,200,true,true)
		draw_line(Vector2(217,450),Vector2(217,500),HAIR,1.5)
	else:
		draw_line(Vector2(217,412),Vector2(217,500),HAIR,1.5)
	draw_rect(Rect2(192,520,50,122),CINNABAR)
	draw_rect(Rect2(196,524,42,114),Color("f6ce98"),false,1)
	var seal := _pillar("三选一")
	for i in 3:
		_label(seal[i],217,556+i*35,27,PAPER,38,true,true)
	for i in 3:
		_card(i)
	draw_line(Vector2(151,743),Vector2(1449,743),HAIR,1.5)
	draw_rect(Rect2(159,774,5,26),FADED)
	_label(HINTS[_step],183,796,23,FADED,770)
	_label("按 1 / 2 / 3 或点击卡片",1130,796,22,FADED,300,true)
	_label("战斗已暂停",1372,796,22,FADED,140,true)


func _card(i: int) -> void:
	var card: Dictionary = _cards[i]
	var b := _buttons[i]
	var usable: bool = card.enabled and (_live or _picked == i)
	var hot: bool = _picked == i or b.is_hovered() and not b.disabled
	var down := b.button_pressed
	var r: Rect2 = CARDS[i]
	var x := r.get_center().x
	var y := r.position.y + (3. if down else 0.)
	var base := Color("152122")
	var edge := Color("6d6548")
	if not usable:
		base = Color("101a1b")
		edge = Color("2c3836")
	elif down:
		base = Color("1c2723")
		edge = BRASS
	elif hot:
		base = Color("26332e")
		edge = Color("ffe5b9")
	_plate(Rect2(r.position.x,y,r.size.x,r.size.y),base,edge,22)
	var dim := Color("6f7a74")
	var brass := BRASS if usable else Color("4a5450")
	_ring(Vector2(x,y+176),i,brass if hot else brass.lerp(base,.45))
	_label(card.glyph,x,y+176+53,146,(Color("ffe5b9") if hot else BRASS) if usable else dim,170,true,true)
	_label(card.title,x,y+376,41,PAPER if usable else Color("8f9992"),302,true,true)
	draw_line(Vector2(x-60,y+396),Vector2(x+60,y+396),brass.lerp(base,.4),1.5)
	_lines(card.detail,x,y+431 if card.change else y+438,23,FADED if usable else dim,302)
	if card.change:
		_label(card.change,x,y+468,26,dim if not usable else GAIN if "→" in card.change else FADED,302,true)
	_lines(card.status,x,y+506 if card.change else y+490,20 if card.change else 22,brass if usable else dim if card.enabled else Color("e89272"),302)
	var box := Rect2(r.position.x+26,y+534,r.size.x-52,62)
	var fill := BRASS
	var ink := INK
	if not usable:
		fill = Color("162021")
		ink = Color("88928a")
	elif down:
		fill = Color("ad884e")
	elif hot:
		fill = Color("ffdda0")
	_plate(box,fill,edge if not usable else fill)
	draw_rect(Rect2(box.position+Vector2(16,14),Vector2(34,34)),ink,false,1.25)
	_label(str(i+1),box.position.x+33,box.position.y+40,24,ink,30,true)
	var caption := "选择" if card.enabled else "不可选"
	_label("已选定" if _picked == i else caption,x+20,box.position.y+40,25,ink,200,true)


## The trigrams around the glyph, turned a little further on each card.
func _ring(p: Vector2, turn: int, tint: Color) -> void:
	draw_circle(p,101,tint,false,1.4,true)
	for k in 8:
		var out := Vector2.UP.rotated((k+turn/3.)*TAU/8)
		var side := out.orthogonal()
		for j in 3:
			var at := p + out*(113.+j*9.)
			if TRIGRAMS[k] >> j & 1:
				draw_line(at-side*18,at+side*18,tint,3.5,true)
			else:
				draw_line(at-side*18,at-side*4,tint,3.5,true)
				draw_line(at+side*4,at+side*18,tint,3.5,true)
