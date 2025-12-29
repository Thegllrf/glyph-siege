extends Control

signal select(action: String)
const Options := preload("res://setup/options.gd")
const Names := preload("res://core/names.gd")
const Web := preload("res://web/bridge.gd")
const Packs := preload("res://packs/packs.gd")
const Last := preload("res://last/last.gd") # The siege that waits.
const Ask := preload("res://last/ask.gd")
const Picker := preload("res://tongue/picker.gd") # All languages.
const Say := preload("res://tongue/say.gd")
const Flow := preload("res://setup/flow.gd")
const Spelling := preload("res://zaozi/run.gd")
const Trials := preload("res://trial/tally.gd")
const WORD := preload("res://core/title.png") # Twice the size it has here.
const CYAN := Color("E0B977")
const GOLD := Color("D7B982")
const TEXT := Color("F2EEE0")
const DIM := Color("B0B9B0")
const INK := Color("101818")
var pausing := false
var note := "" # Below the buttons of the pause: what becomes of the siege on the way to the title.
var buttons: Array[Button] = []
var song: Font = preload("res://fonts/serif.tres")
var bold: Font
var spaced := FontVariation.new()
var shown_at := 0
var gradient := GradientTexture2D.new()
var muted := false
var selected := 0
var setup := preload("res://setup/panel.gd").new()
var tiers := preload("res://setup/tiers.gd").new()
var strokes := preload("res://strokes/plate.gd").new() # 永字八法
const GLYPHS := ["車","馬","炮","象"]
const SPECS := ["双剑剑气","四发连射","重炮轰城","踏地震波"]
const HINTS := ["擅长打纵队：一道剑气斩穿两台，升级后斩穿四台。","擅长打巨敌：射速最快，单个目标受伤最多。","擅长清敌群：远处一炮引爆一片，被围住时炸不开。","擅长贴身战：多 4 点耐久，震开身边所有敌人，走得慢。"]
## Two rows of two cards.
const CARD := Vector2(284,54)
const DRILL := 11
const SETUP := 12
const ZAOZI := 13
const LAST := 14
const WRITE := 15 # The two short games, see trial/.
const TRAIN := 16
const HALL := 17 # Only in the browser: out of the game, to the page with all games.
const TONGUE := 18
const EDGE := 1552.0 # Where the bar at the top right ends.
var _cells := {} # Button of that bar -> its plate.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bold=get_theme_font("bold","Menu")
	spaced.spacing_glyph=9
	var g := Gradient.new()
	g.offsets=PackedFloat32Array([0,.35,.589,1])
	g.colors=PackedColorArray([Color("070f10ff"),Color("0a1315f7"),Color("09131329"),Color("0306070c")])
	gradient.gradient=g
	gradient.width=1024
	gradient.height=16
	gradient.fill_to=Vector2(1,0)
	_button("short",Rect2(111,701,182,46))
	_button("long",Rect2(111,500,576,93))
	_button("resume",Rect2(597,398,406,74))
	_button("retry",Rect2(597,488,406,74))
	_button("menu",Rect2(597,578,406,74))
	_button("sound",Rect2(1252,51,165,50))
	_button("exit",Rect2(1436,51,99,50))
	for i in GLYPHS.size():
		_button(GLYPHS[i],Rect2(Vector2(111+i%2*292,315+i/2*62),CARD))
	_button("drill",Rect2(308,701,182,46))
	_button("setup",Rect2())
	_button("zaozi",Rect2(505,701,182,46))
	_button("last",Rect2(111,500,372,93))
	_button("write",Rect2(111,616,281,73))
	_button("train",Rect2(406,616,281,73))
	_button("hall",Rect2())
	_button("tongue",Rect2())
	Options.load_once()
	Options.apply(get_viewport())
	if Options.values.full and not Web.on: # The browser allows it only after a click. Its page asks.
		Options.apply_window()
	add_child(tiers)
	tiers.chosen.connect(queue_redraw)
	add_child(strokes)
	add_child(setup)
	add_child(strokes.page)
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
			elif action=="tongue":
				Picker.open(self)
			else:
				select.emit(action))
	b.mouse_entered.connect(queue_redraw)
	b.mouse_exited.connect(queue_redraw)
	add_child(b)
	buttons.append(b)

## The buttons of the pause from top to bottom, and where the first one begins.
func _rows() -> Array[int]:
	var rows: Array[int] = [2,3,4,SETUP]
	if Web.on:
		rows.append(HALL)
	return rows

func _top() -> int:
	return 353 if Web.on else 398

func set_view(pause_mode: bool) -> void:
	pausing=pause_mode
	shown_at=Time.get_ticks_msec()
	show()
	for i in buttons.size():
		buttons[i].visible = i in [5,6,SETUP] or (i in [2,3,4,HALL])==pausing
	buttons[HALL].visible = pausing and Web.on
	if not pausing: # With a siege that waits, the large button is for that one.
		var waits := not Last.look().is_empty()
		buttons[LAST].visible = waits
		buttons[1].position.x = 495 if waits else 111
		buttons[1].size.x = 192 if waits else 576
	else:
		buttons[LAST].hide()
	_place()
	tiers.visible = not pausing
	strokes.visible = not pausing
	setup.hide()
	queue_redraw()

## The language has changed: the bar at the top is as wide as its words.
func _retell() -> void:
	_place()
	queue_redraw()

func _place() -> void:
	_cells = {6:Rect2(1420,40,132,67), 5:Rect2(1240,40,180,67), SETUP:Rect2(1080,40,160,67)}
	_put(6,Rect2(1436,51,99,50))
	_put(5,Rect2(1252,51,165,50))
	_put(SETUP,Rect2(1092,51,148,50))
	var font := get_theme_default_font()
	if not Flow.han():
		var right := EDGE
		for i: int in [6,5,SETUP]:
			var wide := 0.0
			for words: String in {6:[_leave()], 5:["M    静音","M    开启声音"], SETUP:["O    设置"]}[i]:
				wide = maxf(wide,Say.fit(font,Say.of(words),21,190,15)/21.*font.get_string_size(Say.of(words),HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)
			wide = clampf(wide+48,100,238)
			_cells[i] = Rect2(right-wide,40,wide,67)
			_put(i,_cells[i].grow_individual(-8,-10,-8,-7))
			right -= wide
	var room := 94+font.get_string_size(_tongue(),HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	_cells[TONGUE] = Rect2(_cells[SETUP].position.x-room,40,room,67)
	_put(TONGUE,_cells[TONGUE].grow_individual(-8,-10,-8,-7))
	if pausing:
		var rows := _rows()
		for i in rows.size():
			_put(rows[i],Rect2(597,_top()+i*90,406,74))

func _put(i: int, box: Rect2) -> void:
	buttons[i].position = box.position
	buttons[i].size = box.size

func _leave() -> String:
	return "全屏" if Web.on else "退出"

## The language of now by its own name. Whoever reads no Chinese sees what the button is for.
func _tongue() -> String:
	return Say.LIST[Say.number(Say.code)][1]+(" · Language" if Flow.han() else "")

func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_pressed() and not event.is_echo() and event.keycode==KEY_O:
		setup.open()
		get_viewport().set_input_as_handled()
	elif is_visible_in_tree() and not pausing and event.is_pressed() and not event.is_echo() and event.keycode==KEY_L:
		Picker.open(self)
		get_viewport().set_input_as_handled()

## With a `room` a translation is made to fit, see setup/flow.gd. In Chinese the text stands as it is.
func label(s: String,x:float,y:float,px:int,color:Color,heavy:=false,room:=0.,most:=1,align:=0.) -> float:
	var font: Font = bold if heavy else get_theme_default_font()
	s = Say.of(s)
	if room > 0 and not Flow.han():
		return Flow.write(self,font,s,Vector2(x,y),px,room,color,align,most)
	draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
	return 0.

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
	if has_meta(&"away"): # On a phone, see touch/touch.gd.
		return
	var bounds := Rect2(0,0,1600,900)
	var han := Flow.han()
	if pausing:
		draw_rect(bounds,Color("070e10df"))
		var top := _top()
		var rows := _rows()
		label("战斗暂停",672 if han else 800,top-83,62,TEXT,true,1000,1,.5)
		for i in rows.size():
			var c := panel(rows[i],i==0)
			label(["继续战斗","重新开始","返回主菜单","设置","返回仁熙宇宙"][i],639 if han else 625,top+47+i*90,25,c,true,282,2)
			label(["ESC","R","H","O","←"][i],919,top+46+i*90,20,c)
		if han:
			draw_string(get_theme_default_font(),Vector2(0,top+28+rows.size()*90),Say.of(note),HORIZONTAL_ALIGNMENT_CENTER,1600,21,DIM)
		else:
			label(note,800,top+30+rows.size()*90,21,DIM,false,1100,2,.5)
	else:
		draw_texture_rect(gradient,bounds,false)
		# Construct the seal and typeset the title independently from the mech.
		draw_texture_rect(WORD,Rect2(Vector2(105,50),WORD.get_size()*0.5),false)
		draw_rect(Rect2(113,219,82,38), Color("a73a25"))
		draw_string(song, Vector2(125,248),Say.of(Names.SUBTITLE) if han else Names.SUBTITLE,HORIZONTAL_ALIGNMENT_LEFT,-1,29,Color("fff4d2"))
		spaced.base_font=bold
		if han:
			draw_string(spaced, Vector2(217,247),Names.ENGLISH,HORIZONTAL_ALIGNMENT_LEFT,-1,24,GOLD)
			label("选择机甲，一局用到底",113,295,22,GOLD,true)
			draw_line(Vector2(362,287),Vector2(530,287),Color("796a4a"),1)
			label("Q  /  E    切换",555,295,20,DIM)
		else:
			var full := Say.of(Names.FULL)
			draw_string(spaced, Vector2(217,247),full,HORIZONTAL_ALIGNMENT_LEFT,-1,Say.fit(spaced,full,26,470,16),GOLD)
			var from := 687-label("Q  /  E    切换",687,295,20,DIM,false,200,1,1)-24
			var to := 113+label("选择机甲，一局用到底",113,295,22,GOLD,true,from-113)+24
			if from-to > 20:
				draw_line(Vector2(to,287),Vector2(from,287),Color("796a4a"),1)
		for i in GLYPHS.size():
			var tint := panel(i+7,selected==i)
			var coming := Packs.words(GLYPHS[i])
			if coming:
				tint = DIM
			var at := buttons[i+7].position
			var center := at+Vector2(34,27)
			draw_circle(center,21.5,tint,false,1.5,true)
			draw_string(song,center+Vector2(-15,10.5),GLYPHS[i],HORIZONTAL_ALIGNMENT_LEFT,-1,30,tint)
			var record := coming if coming else Options.record(GLYPHS[i])
			if han:
				label(SPECS[i],at.x+67,at.y+35,22,tint,true)
				draw_string(get_theme_default_font(),at+Vector2(160,34),record,HORIZONTAL_ALIGNMENT_RIGHT,108,16,tint if selected==i else DIM)
			else: # Who it is, and below what it does.
				var taken := label(Say.word(GLYPHS[i]),at.x+66,at.y+24,19,tint,true,120)
				label(record,at.x+270,at.y+23,14,tint if selected==i else DIM,false,194-taken,1,1)
				label(SPECS[i],at.x+66,at.y+44,16,tint,false,198)
		label(HINTS[selected],113,468 if han else 471,22 if han else 19,TEXT,false,574,2)
		var first := LAST if buttons[LAST].visible else 1
		var pen := panel(first,true)
		draw_rect(buttons[first].get_rect().grow(-6),Color("644f3455"),false,1.)
		if first == LAST:
			label("继续上局",133,545,32,pen,true,330)
			if han:
				var parts := Ask.told().split(" · ",true,1)
				label("· "+parts[0],271,544,25,pen)
				label(parts[1],134,577,20,pen)
			else:
				label(Ask.told(),134,577,20,pen,false,250)
			label("ENTER",398,577,19,pen,true)
			var c := panel(1)
			label("新的一局",514,544,25,c,true,160,2)
			label("10 回合",515,577 if han else 580,20 if han else 18,DIM,false,114)
			draw_rect(Rect2(638,553,34,34),GOLD,false,1)
			label("2",648,578,21,GOLD,true)
		else:
			label("守核挑战",141,559 if han else 547,36,pen,true,340)
			label("10 回合",330 if han else 142,557 if han else 577,24 if han else 20,pen,false,340)
			label("2   /   ENTER",504,555,21,pen,true)
		for i in 2:
			var x := 111+295*i
			var c := panel([WRITE,TRAIN][i])
			label(["边走边写","一字长蛇"][i],x+17,648 if han else 645,26 if han else 24,c,true,206)
			if han:
				draw_rect(Rect2(x+131,627,74,26),Color("a73a25"))
				label("Beta版",x+138,647,18,Color("fff4d2"),true)
			else: # The name needs the whole line, so the tag sits on the edge.
				var tag := Flow.wide(bold,[Say.of("Beta版")],13)+12
				draw_rect(Rect2(x+222-tag,607,tag,18),Color("a73a25"))
				label("Beta版",x+228-tag,621,13,Color("fff4d2"),true)
			var played := Trials.told(["write","train"][i])
			label(played if played else ["碰偏旁，写成字替你打","收字成队，三个并大字"][i],x+18,676,19 if han else 18,GOLD if played else DIM,false,250,2)
			draw_rect(Rect2(x+232,625,34,34),GOLD,false,1)
			label(str(6+i),x+242,650,21,GOLD,true)
		for i in 3:
			var x := 111+197*i
			label(["快速出击","彩蛋演练","接着造字" if Spelling.slot.look() else "造字"][i],x+17,732,22,panel([0,DRILL,ZAOZI][i]),false,130,2)
			label(["1","3","4"][i],x+154,732,21,GOLD,true)
		draw_line(Vector2(112,759),Vector2(686,759),Color("635942"),1.3)
		_keys("WASD  移动      F  切换视角      T  手动瞄准      Tab  工坊或道具",807)
		_keys("空格  大招      ESC  暂停      60 秒模式另有  Z X C V B  切换五行",852)
		label("v"+str(ProjectSettings.get_setting("application/config/version")),1485,859,18,GOLD)
	if not pausing:
		_cell(SETUP,"O    设置",1114)
		draw_line(Vector2(_cells[SETUP].end.x,61),Vector2(_cells[SETUP].end.x,87),Color("9a805c"))
		_language()
	_cell(5,"M    静音" if not muted else "M    开启声音",1261)
	draw_line(Vector2(_cells[6].position.x,61),Vector2(_cells[6].position.x,87),Color("9a805c"))
	_cell(6,_leave(),1463)

func _cell(i: int, words: String, x: float) -> void:
	draw_rect(_cells[i],Color("081212ce"))
	label(words,x if Flow.han() else _cells[i].get_center().x,82,21,CYAN if buttons[i].is_hovered() else TEXT,false,_cells[i].size.x-36,1,.5)

## Its key, a globe and the name of the language.
func _language() -> void:
	var box: Rect2 = _cells[TONGUE]
	var tint := CYAN if buttons[TONGUE].is_hovered() else TEXT
	draw_rect(box,Color("081212ce"))
	draw_line(Vector2(box.end.x,61),Vector2(box.end.x,87),Color("9a805c"))
	draw_string(get_theme_default_font(),Vector2(box.position.x+20,82),"L",HORIZONTAL_ALIGNMENT_LEFT,-1,21,tint)
	var middle := Vector2(box.position.x+54,74)
	draw_arc(middle,10.5,0,TAU,33,tint,1.5,true)
	draw_line(middle-Vector2(10.5,0),middle+Vector2(10.5,0),tint,1.3)
	draw_line(middle-Vector2(0,10.5),middle+Vector2(0,10.5),tint,1.3)
	draw_polyline(Array(range(25)).map(func(k: int) -> Vector2: return middle+Vector2(5,10.5)*Vector2.from_angle(k*TAU/24)),tint,1.3,true)
	draw_string(get_theme_default_font(),Vector2(box.position.x+74,82),_tongue(),HORIZONTAL_ALIGNMENT_LEFT,-1,21,tint)

## The keys below. A line may end between two of them, not between a key and what it does.
func _keys(words: String, y: float) -> void:
	if Flow.han():
		label(words,113,y,21,DIM)
		return
	var pairs := Say.of(words).split("      ",false)
	for i in pairs.size():
		pairs[i] = pairs[i].strip_edges().replace(" ","\u00a0")
	label("    ".join(pairs),113,y,19,DIM,false,620,2)
