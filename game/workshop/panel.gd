extends Control
## A passive view. The caller owns transactions, shortcuts and pause state.
signal sell(index: int)
signal buy(index: int)
signal closed()

const Say := preload("res://tongue/say.gd")
const FRAME := Vector2(1600,900)
const BRASS := Color("e3bf7c")
const PAPER := Color("f4eedf")
const FADED := Color("b1bcb4")
const HAIR := Color("655b43")
const INK := Color("0d1718")
const TINT := [Color("ffd34f"), Color("44ef87"), Color("3bbcff"), Color("ff5835"), Color("d18e60")]
const ELEMENTS := ["金","木","水","火","土"]
const KEYS := ["Z","X","C","V","B"]

var _song: Font = preload("res://fonts/serif.tres")
var _stock: Array = []
var _prices: Array = []
var _offers: Array = []
var _wallet := 0
var _delta := 0
var _flash := 0.0
var _tween: Tween
var _message := ""
var _buttons: Array[Button] = []
var _boxes: Array[Rect2] = []


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for i in 5:
		_button("Sell" + str(i),Rect2(551,276+i*90,184,54))
	for i in 3:
		_button("Buy" + str(i),Rect2(1269,324+i*154,146,54))
	_button("Close",Rect2(1198,99,244,61))
	resized.connect(_layout)
	_layout()
	if not _stock.is_empty():
		_refresh()


func present(stock: Array, prices: Array, wallet: int, offers: Array, message: String) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_flash = 0.0
	if is_visible_in_tree() and not _stock.is_empty() and wallet != _wallet:
		_delta = wallet - _wallet
		_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_tween.tween_method(_pulse,1.0,0.0,1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_stock = stock.duplicate()
	_prices = prices.duplicate()
	_wallet = wallet
	_offers = offers.duplicate(true)
	_message = Say.of(message).replace("\n"," ").strip_edges()
	if is_node_ready():
		_refresh()
	show()


func _pulse(amount: float) -> void:
	_flash = amount
	queue_redraw()


func _refresh() -> void:
	for i in 5:
		_enable(i, _stock[i] > 0)
	for i in 3:
		_enable(5+i, _offers[i].enabled and _wallet >= _offers[i].price)
	queue_redraw()


func _enable(i: int, available: bool) -> void:
	_buttons[i].disabled = not available
	_buttons[i].mouse_default_cursor_shape = CURSOR_POINTING_HAND if available else CURSOR_ARROW


func _button(node_name: String, box: Rect2) -> void:
	var b := Button.new()
	b.name = node_name
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(_activate.bind(_buttons.size()))
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	b.button_down.connect(queue_redraw)
	b.button_up.connect(queue_redraw)
	_buttons.append(b)
	_boxes.append(box)
	add_child(b)


func _activate(index: int) -> void:
	if not is_visible_in_tree() or _buttons[index].disabled:
		return
	if index < 5:
		sell.emit(index)
	elif index < 8:
		buy.emit(index - 5)
	else:
		closed.emit()


func _layout() -> void:
	for i in _buttons.size():
		_buttons[i].position = _boxes[i].position * size / FRAME
		_buttons[i].size = _boxes[i].size * size / FRAME


func _label(text: String, x: float, y: float, px: int, tint: Color, width: float, centered := false, song := false) -> void:
	var font: Font = _song if song else get_theme_default_font()
	text = Say.of(text)
	var measured := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if measured > width:
		px = maxi(17 if Say.code == "zh" else 13,floori(width*px/measured))
		while text.length() > 1 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
			text = text.left(text.length()-2)+"…"
	if centered:
		x -= font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
	draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)


func _plate(r: Rect2, base: Color, edge: Color, cut := 8.) -> void:
	var a := r.position
	var b := r.end
	var outline := PackedVector2Array([a+Vector2(cut,0),Vector2(b.x,a.y),b-Vector2(0,cut),
		b-Vector2(cut,0),Vector2(a.x,b.y),a+Vector2(0,cut)])
	draw_colored_polygon(outline,base)
	outline.append(outline[0])
	draw_polyline(outline,edge,1.5,true)


func _cash(p: Vector2) -> void:
	draw_circle(p,21,Color("6a4a24"),true,-1,true)
	draw_circle(p,19,BRASS,true,-1,true)
	draw_circle(p,15,Color("83562d"),false,1.7,true)
	draw_rect(Rect2(p-Vector2(6,6),Vector2(12,12)),INK)
	draw_rect(Rect2(p-Vector2(7,7),Vector2(14,14)),Color("83562d"),false,1.4)


func _seal(p: Vector2) -> void:
	draw_circle(p,37,BRASS,false,1.4,true)
	draw_circle(p,29,HAIR,false,1.5,true)
	var points := PackedVector2Array()
	for i in 5:
		var v := Vector2.UP.rotated(i*TAU/5)
		points.append(p + v*27.)
		draw_line(p+v*34,p+v*40,BRASS,2,true)
	for i in 5:
		draw_line(points[i],points[(i+2)%5],BRASS,1.9,true)
	for i in 5:
		draw_circle(points[i],8,INK,true,-1,true)
		draw_circle(points[i],5.4,TINT[i],true,-1,true)
	draw_circle(p,6.5,BRASS,true,-1,true)


func _heading() -> void:
	draw_rect(Rect2(Vector2.ZERO,FRAME),Color("030708c8"))
	_plate(Rect2(105,57,1390,786),Color("0c1516fa"),BRASS,32)
	_plate(Rect2(113,65,1374,770),Color("0d1718ea"),HAIR,27)
	_seal(Vector2(197,130))
	_label("五行工坊",260,150,61,PAPER,250,false,true)
	draw_rect(Rect2(526,96,35,67),Color("a53c28"))
	draw_rect(Rect2(529,99,29,61),Color("f6ce98"),false,1)
	for i in 2: # A seal is a picture. The line at the bottom says that the fight stands still.
		_label("暂停"[i],543,123+i*28,23,PAPER,28,true,true)
	if _flash > 0.0:
		var tone := Color("82e6ba") if _delta > 0 else Color("ff9c79")
		_label(Say.put("%+d 文",_delta),788,129+10*_flash,25,Color(tone,_flash),154,true)
	_cash(Vector2(892,130))
	_label("余额",930,138,24,FADED,62)
	_label(Say.put("%d 文",_wallet),1084,144,38,BRASS,173,true)
	var hot := _buttons[8].is_hovered()
	_plate(_boxes[8],Color("283836") if hot else Color("172425"),BRASS if hot else HAIR)
	_label("关闭",1221,139,25,PAPER,64)
	draw_line(Vector2(1291,113),Vector2(1291,146),HAIR)
	_label("Tab / Esc",1365,138,22,BRASS,126,true)
	draw_line(Vector2(151,191),Vector2(1449,191),HAIR,1.5)
	draw_line(Vector2(781,219),Vector2(781,710),HAIR,1.25)
	draw_line(Vector2(151,743),Vector2(1449,743),HAIR,1.5)


func _action_button(i: int, key: String, text: String, solid: bool) -> void:
	var b := _buttons[i]
	var r := _boxes[i]
	var hot := b.is_hovered()
	var fill := BRASS if solid else Color("1e2a2a")
	var edge := BRASS if solid else Color("9b875f")
	var ink := INK if solid else BRASS
	if b.disabled:
		fill = Color("162021")
		edge = Color("34413f")
		ink = Color("88928a")
	elif b.button_pressed:
		fill = Color("ad884e") if solid else Color("3c4638")
	elif hot:
		fill = Color("ffdda0") if solid else Color("38433b")
		edge = Color("ffe5b9")
		if not solid:
			ink = Color("ffe5b9")
	_plate(r,fill,edge)
	var a := r.position
	draw_rect(Rect2(a+Vector2(14,11),Vector2(32,32)),ink,false,1.25)
	_label(key,a.x+30,a.y+35,21,ink,29,true)
	_label(text,a.x+48+(r.size.x-48)*.5,a.y+35,22,ink,r.size.x-56 if Say.code == "zh" else r.size.x-64,true)


func _inventory() -> void:
	_label("五行库存",157,239,31,PAPER,144,false,true)
	_label("持有",353,238,21,FADED,110,true)
	_label("单价",479,238,21,FADED,110,true)
	draw_line(Vector2(155,257),Vector2(736,257),HAIR)
	for i in 5:
		var y := 303+i*90
		var p := Vector2(201,y)
		var color: Color = TINT[i].lerp(PAPER,.18)
		draw_circle(p+Vector2(0,3),32,Color("070c0c"),true,-1,true)
		draw_circle(p,31,INK.lerp(color,.13),true,-1,true)
		draw_circle(p,31,color,false,1.7,true)
		draw_circle(p,26,INK.lerp(color,.41),false,1,true)
		_label(ELEMENTS[i],p.x,p.y+11,34,color,47,true,true)
		var said := Say.word(ELEMENTS[i])
		if said != ELEMENTS[i]: # For those who cannot read the character.
			_label(said,240,y+7,18,color,62)
		_label(Say.put("%d 枚",_stock[i]),353 if said == ELEMENTS[i] else 362,y+9,25,PAPER if _stock[i] > 0 else FADED,115,true)
		_label(Say.put("%d 文",_prices[i]),479,y+9,24,BRASS,113,true)
		_action_button(i,KEYS[i],"出售 1 枚" if _stock[i] > 0 else "无库存",false)
		draw_line(Vector2(155,y+45),Vector2(736,y+45),Color("303c37"))


func _symbol(i: int, p: Vector2, tint: Color) -> void:
	var lines: Array
	match i:
		0: # Forging hammer
			lines = [[-15,-3, 3,-21, 14,-10, -4,8, -15,-3], [1,4, 15,18, 20,13, 6,-1], [-17,10,-10,14], [-6,13,-4,19]]
		1: # Return spring
			lines = [[-14,-18,14,-18,14,-15,-14,-8,-14,-5,14,-5,14,-2,-14,5,-14,8,14,8,14,11,-14,18,14,18]]
		_: # Armor plate
			lines = [[-16,-13,0,-19,16,-13,16,2,11,12,0,19,-11,12,-16,2,-16,-13], [-8,-1,8,-1], [0,-9,0,7]]
	for path in lines:
		var shape := PackedVector2Array()
		for j in range(0,path.size(),2):
			shape.append(p+Vector2(path[j],path[j+1]))
		draw_polyline(shape,tint,2.5,true)


func _upgrades() -> void:
	_label("机甲改装",824,239,31,PAPER,600,false,true)
	for i in 3:
		var item: Dictionary = _offers[i]
		var y := 258 + i*154
		var hot := _buttons[i+5].is_hovered() and not _buttons[i+5].disabled
		_plate(Rect2(824,y,620,142),Color("26332e") if hot else Color("152122"),BRASS if hot else Color("4f5141"),15)
		_symbol(i,Vector2(870,y+41),BRASS)
		_label(item.title,913,y+52,33,PAPER,182,false,true)
		var status: String = item.status
		if "/" in status:
			status = Say.of("等级  " if i < 2 else "耐久  ") + status
		_label(status,1156,y+49,21,FADED,144,true)
		_detail(item.detail,Vector2(850,y+105))
		_label(Say.put("%d 文",item.price),1342,y+48,27,BRASS if _wallet >= item.price else Color("e89272"),166,true)
		var caption := "购买"
		if _buttons[5+i].disabled:
			caption = Say.put("差%d文",item.price-_wallet) if _wallet < item.price else "不可购"
			if item.status in ["已满级","耐久已满"]:
				caption = "已满级" if i < 2 else "已满"
		_action_button(5+i,str(i+1),caption,true)


## In one line, or in two smaller ones where another language needs them.
func _detail(text: String, at: Vector2) -> void:
	text = Say.of(text)
	var font := get_theme_default_font()
	var px := Say.fit(font,text,22,387,17)
	var rows := PackedStringArray([text])
	if Say.code != "zh":
		rows = Say.rows(font,text,px,387)
	for i in rows.size():
		_label(rows[i],at.x,at.y+(i-(rows.size()-1)*.5)*(px+4),px,FADED,387)


func _draw() -> void:
	if _stock.is_empty():
		return
	draw_set_transform(Vector2.ZERO,0.,size/FRAME)
	_heading()
	_inventory()
	_upgrades()
	var msg := "出售五行材料换取铜钱，购买的强化仅本局有效。" if _message.is_empty() else _message
	var feedback := FADED if _message.is_empty() else BRASS
	draw_rect(Rect2(159,774,5,26),feedback)
	_label(msg,183,796,23,feedback,1010)
	_label("战斗已暂停",1372,796,22,FADED,140,true)
