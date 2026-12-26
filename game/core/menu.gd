extends Control

signal select(action: String)
const Options := preload("res://setup/options.gd")
const CYAN := Color("E0B977")
const GOLD := Color("D7B982")
const TEXT := Color("F2EEE0")
const DIM := Color("B0B9B0")
const INK := Color("101818")
var pausing := false
var buttons: Array[Button] = []
var song := SystemFont.new()
var bold: Font
var shown_at := 0
var gradient := GradientTexture2D.new()
var muted := false
var selected := 0
var setup := preload("res://setup/panel.gd").new()
var tiers := preload("res://setup/tiers.gd").new()
const GLYPHS := ["車","馬","炮","象"]
const SPECS := ["双剑剑气","四发连射","远程聚能","踏地震波"]
const HINTS := ["擅长打纵队：一道剑气斩穿一列敌人，升级后能穿四台。","擅长打巨敌：射速最快，单个目标受伤最多。","擅长清敌群：远处一炮引爆一片，被围住时炸不开。","擅长贴身战：多 4 点耐久，震开身边所有敌人，走得慢。"]
## Two rows of two cards.
const CARD := Vector2(284,54)
const DRILL := 11
const SETUP := 12

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	song.font_names = PackedStringArray(["Songti SC","STSong","SimSun","Noto Serif CJK SC","serif"])
	song.font_weight = 700
	bold=get_theme_font("bold","Menu")
	var g := Gradient.new()
	g.offsets=PackedFloat32Array([0,.35,.589,1])
	g.colors=PackedColorArray([Color("070f10ff"),Color("0a1315f7"),Color("09131329"),Color("0306070c")])
	gradient.gradient=g
	gradient.width=1024
	gradient.height=16
	gradient.fill_to=Vector2(1,0)
	_button("short",Rect2(111,616,273,73))
	_button("long",Rect2(111,500,576,93))
	_button("resume",Rect2(597,398,406,74))
	_button("retry",Rect2(597,488,406,74))
	_button("menu",Rect2(597,578,406,74))
	_button("sound",Rect2(1252,51,165,50))
	_button("exit",Rect2(1436,51,99,50))
	for i in GLYPHS.size():
		_button(GLYPHS[i],Rect2(Vector2(111+i%2*292,315+i/2*62),CARD))
	_button("drill",Rect2(414,616,273,73))
	_button("setup",Rect2())
	Options.load_once()
	Options.apply(get_viewport())
	if Options.values.full:
		Options.apply_window()
	add_child(tiers)
	tiers.chosen.connect(queue_redraw)
	add_child(setup)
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
	# The second click of a double click must not hit the next page.
	b.pressed.connect(func():
		if Time.get_ticks_msec()-shown_at > 300:
			if action=="setup":
				setup.open()
			else:
				select.emit(action))
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	add_child(b)
	buttons.append(b)

func set_view(pause_mode: bool) -> void:
	pausing=pause_mode
	shown_at=Time.get_ticks_msec()
	show()
	for i in buttons.size():
		buttons[i].visible = i in [5,6,SETUP] or (i in [2,3,4])==pausing
	buttons[SETUP].position = Vector2(597,668) if pausing else Vector2(1092,51)
	buttons[SETUP].size = Vector2(406,74) if pausing else Vector2(148,50)
	tiers.visible = not pausing
	setup.hide()
	queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_pressed() and not event.is_echo() and event.keycode==KEY_O:
		setup.open()
		get_viewport().set_input_as_handled()

func label(s: String,x:float,y:float,px:int,color:Color,heavy:=false) -> void:
	draw_string(bold if heavy else get_theme_default_font(),Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func panel(i: int, primary:=false) -> Color:
	var box := buttons[i].get_rect()
	var a := box.position
	var b := box.end
	var col := CYAN if primary else Color("121d1eeb")
	if buttons[i].is_hovered():
		col = Color("ffdfa1") if primary else Color("2d3938")
	var coords := PackedVector2Array([a,Vector2(b.x,a.y),b-Vector2(0,18),b-Vector2(18,0),Vector2(a.x,b.y)])
	draw_colored_polygon(coords,col)
	coords.append(a)
	draw_polyline(coords,CYAN if primary or buttons[i].is_hovered() else Color("756648"),1.5,true)
	return INK if primary else TEXT

func _draw() -> void:
	var bounds := Rect2(0,0,1600,900)
	if pausing:
		draw_rect(bounds,Color("070e10df"))
		label("战斗暂停",672,315,62,TEXT,true)
		for i in 4:
			var c := panel([2,3,4,SETUP][i],i==0)
			label(["继续战斗","重新开始","返回主菜单","设置"][i],639,445+i*90,25,c,true)
			label(["ESC","R","H","O"][i],919,444+i*90,20,c)
	else:
		draw_texture_rect(gradient,bounds,false)
		# Construct the seal and typeset the title independently from the mech.
		draw_line(Vector2(113,84),Vector2(175,84),GOLD,2)
		label("H A N Z I      M E C H A",197,91,20,GOLD,true)
		draw_string(song, Vector2(103,226),"汉字机甲",HORIZONTAL_ALIGNMENT_LEFT,-1,121,TEXT)
		draw_rect(Rect2(618,127,45,97), Color("a73a25"))
		draw_rect(Rect2(621,130,39,91), Color("ffdfae"),  false, 1.5)
		for i in 2:
			draw_string(song, Vector2(625,168+41*i),["出","阵"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,31,Color("fff4d2"))
		label("选择机甲，一局用到底",113,295,22,GOLD,true)
		draw_line(Vector2(362,287),Vector2(530,287),Color("796a4a"),1)
		label("Q  /  E    切换",555,295,20,DIM)
		for i in GLYPHS.size():
			var tint := panel(i+7,selected==i)
			var at := buttons[i+7].position
			var center := at+Vector2(34,27)
			draw_circle(center,21.5,tint,false,1.5,true)
			draw_string(song,center+Vector2(-15,10.5),GLYPHS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,30,tint)
			label(SPECS[i],at.x+67,at.y+35,22,tint,true)
			draw_string(get_theme_default_font(),at+Vector2(160,34),Options.record(GLYPHS[i]),HORIZONTAL_ALIGNMENT_RIGHT,108,16,tint if selected==i else DIM)
		label(HINTS[selected],113,468,22,TEXT)
		var pen := panel(1,true)
		draw_rect(buttons[1].get_rect().grow(-6),Color("644f3455"),false,1.)
		label("守核挑战",141,559,36,pen,true)
		label("10 回合",330,557,24,pen)
		label("2   /   ENTER",504,555,21,pen,true)
		for i in 2:
			var x := 111+303*i
			var c := panel(0 if i==0 else DRILL)
			label(["快速出击","彩蛋演练"][i],x+19,662,25,c,true)
			label(["60 秒","30 秒"][i],x+138,661,21,DIM)
			draw_rect(Rect2(x+218,635,34,34),GOLD,false,1)
			label(str(1+i*2),x+228,660,21,GOLD,true)
		draw_line(Vector2(112,759),Vector2(686,759),Color("635942"),1.3)
		label("WASD  移动      F  切换视角      Tab  工坊或道具",113,807,21,DIM)
		label("空格  大招      ESC  暂停      60 秒模式另有  Z X C V B  切换五行",113,852,21,DIM)
		label("v"+str(ProjectSettings.get_setting("application/config/version")),1485,859,18,GOLD)
	if not pausing:
		draw_rect(Rect2(1080,40,160,67), Color("081212ce"))
		draw_line(Vector2(1240,61),Vector2(1240,87),Color("9a805c"))
		label("O    设置",1114,82,21,CYAN if buttons[SETUP].is_hovered() else TEXT)
	draw_rect(Rect2(1240,40,312,67), Color("081212ce"))
	draw_line(Vector2(1420,61),Vector2(1420,87),Color("9a805c"))
	label("M    静音" if not muted else "M    开启声音",1261,82,21,CYAN if buttons[5].is_hovered() else TEXT)
	label("退出",1463,82,21,CYAN if buttons[6].is_hovered() else TEXT)
