extends Control

signal select(action: String)
const CYAN := Color("60F2E6")
const GOLD := Color("FFC059")
const TEXT := Color("F0F8FF")
const DIM := Color("A7BFD0")
const INK := Color("04111C")
var pausing := false
var buttons: Array[Button] = []
var bold: FontVariation
var gradient := GradientTexture2D.new()
var muted := false
var selected := 0
const GLYPHS := ["弓","光","火"]
const SPECS := ["连射","激光","聚能炮"]
const HINTS := ["装上竖轨进化为「引」，每第三箭贯穿敌群。","沿直线击穿敌机，升级后光束加宽。","命中后引爆周围目标，升级后扩大爆炸范围。"]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bold=FontVariation.new()
	bold.base_font=get_theme_default_font()
	bold.variation_embolden=.55
	var g := Gradient.new()
	g.offsets=PackedFloat32Array([0,.32,.59,1])
	g.colors=PackedColorArray([Color("030D18FF"),Color("05101CEF"),Color("020D1A24"),Color("030D1805")])
	gradient.gradient=g
	gradient.width=1024
	gradient.height=16
	gradient.fill_to=Vector2(1,0)
	_button("short",Rect2(113,451,570,90))
	_button("long",Rect2(113,559,570,90))
	_button("resume",Rect2(597,398,406,74))
	_button("retry",Rect2(597,488,406,74))
	_button("menu",Rect2(597,578,406,74))
	_button("sound",Rect2(1252,51,165,50))
	_button("exit",Rect2(1436,51,99,50))
	for i in 3:
		_button(GLYPHS[i],Rect2(113+i*194,288,182,68))
	_button("drill",Rect2(113,667,570,90))
	set_view(false)

func _button(action: String, box: Rect2) -> void:
	var b := Button.new()
	b.name = action
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.position=box.position
	b.size=box.size
	b.pressed.connect(func(): select.emit(action))
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	add_child(b)
	buttons.append(b)

func set_view(pause_mode: bool) -> void:
	pausing=pause_mode
	show()
	for i in buttons.size():
		buttons[i].visible = i in [5,6] or (i in [2,3,4])==pausing
	queue_redraw()

func label(s: String,x:float,y:float,px:int,color:Color,heavy:=false) -> void:
	draw_string(bold if heavy else get_theme_default_font(),Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func panel(i: int, primary:=false) -> Color:
	var box := buttons[i].get_rect()
	var a := box.position
	var b := box.end
	var col := CYAN if primary else Color("0C2334F7")
	if buttons[i].is_hovered():
		col = Color("B6FFF6") if primary else Color("175166")
	var coords := PackedVector2Array([a,Vector2(b.x,a.y),b-Vector2(0,18),b-Vector2(18,0),Vector2(a.x,b.y)])
	draw_colored_polygon(coords,col)
	coords.append(a)
	draw_polyline(coords,CYAN if primary or buttons[i].is_hovered() else Color("315368"),1.5,true)
	return INK if primary else TEXT

func _draw() -> void:
	var bounds := Rect2(0,0,1600,900)
	if pausing:
		draw_rect(bounds,Color("010A14DC"))
		label("战斗暂停",672,315,62,TEXT,true)
		for i in 3:
			var c := panel(i+2,i==0)
			label(["继续战斗","重新开始","返回主菜单"][i],639,445+i*90,25,c,true)
			label(["ESC","R","H"][i],919,444+i*90,20,c)
	else:
		draw_texture_rect(gradient,bounds,false)
		for i in 3:
			draw_rect(Rect2(114+13*i,77,7,23),CYAN)
		label("H A N Z I   M E C H A",174,98,24,CYAN,true)
		label("汉字机甲",108,245,112,TEXT,true)
		for i in 3:
			var x := 113+i*194
			var tint := panel(i+7,selected==i)
			label(GLYPHS[i],x+20,334,35,tint,true)
			label(SPECS[i],x+74,330,24,tint)
		label(HINTS[selected],114,405,23,DIM)
		for i in 3:
			var y := 508+108*i
			var c := panel(10 if i==2 else i,i==0)
			label(["快速出击","生存挑战","彩蛋演练"][i],147,y,32,GOLD if i==2 else c,true)
			label(["60 秒","180 秒","30 秒"][i],352,y-1,24,c)
			var k := Rect2(542,y-39,102,48)
			draw_rect(k,c,false,1.5)
			label(["ENTER","2","3"][i],561 if i==0 else 586,y-7,20,c,true)
		label("Q / E  选机       WASD / 方向键  移动       ESC  暂停",115,802,22,DIM)
		draw_line(Vector2(112,827),Vector2(683,827),Color("31465C"),1.3)
		label("原型版本   "+str(ProjectSettings.get_setting("application/config/version")),114,861,17,DIM)
		label("单人模式     /     本地运行",480,861,17,DIM)
	if pausing:
		draw_rect(Rect2(1240,40,312,67), Color("061421F0"))
	label("M    静音" if not muted else "M    开启声音",1261,85,21,CYAN if buttons[5].is_hovered() else TEXT)
	label("退出",1463,85,21,CYAN if buttons[6].is_hovered() else TEXT)
