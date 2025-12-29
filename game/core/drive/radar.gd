extends Control
## North stays up in both views. Sample threats only while play is active.
const CENTER := Vector2(1465,740)
var hint := true # The key for the other view. A phone has none.
const RADIUS := 91.0
const Say := preload("res://tongue/say.gd")
const RIM := Color("c7a669")
const PAPER := Color("f0e5ca")
const HOT := Color("ff664a")
const HALO := Color("81e6de")
const SIEGE := Color("ff9ad5") # Heads for the core.
const INK := Color("0c1718")
## Enemies that show their character, the rest are dots. Another one only needs a constant SIGN.
const SIGNS := {
	preload("res://foes/crossbow.gd"): "弩", preload("res://foes/ram.gd"): "冲", preload("res://gunner/gunner.gd"): "砲",
	preload("res://giant/giant.gd"): "死", preload("res://boss/general.gd"): "將",
}
const DOT := Vector2(10,10) # With its soft edge.
const ELITES := {"火": "炎", "木": "森"}
var pilot: Node3D
var keep: Node3D
var _cooldown := 0.0
var _song := preload("res://phases/elements.gd").song()
var _layers: Array[Control] = [] # The face, the crowd and the needle: only the crowd is drawn again.
var _badges := {}
static var _dot := _make_dot()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for draw_it: Callable in [_draw_face, _draw_crowd, _draw_needle]:
		var layer := Control.new()
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.draw.connect(draw_it.bind(layer))
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # Without a size it is not drawn on a phone.
		_layers.append(layer)

func _process(delta:float) -> void:
	for layer in _layers:
		layer.visible = is_instance_valid(pilot)
	_cooldown -= delta
	if _cooldown<=0:
		_cooldown=.05
		_layers[1].queue_redraw()

func _draw_face(on: Control) -> void:
	var face := Shape.new()
	face.disc(CENTER,RADIUS+6,Color("0c1718d8"))
	for ring:float in [30.,61.,91.,96.]:
		face.ring(CENTER,ring,Color(RIM,.34 if ring<90 else .83),1.35)
	for i in 32:
		var axis := Vector2.RIGHT.rotated(TAU*i/32)
		face.line(CENTER+axis*(79. if i%8==0 else 86.),CENTER+axis*90.,RIM,1.9)
	face.put(on)

func _draw_needle(on: Control) -> void:
	on.draw_circle(CENTER,5.,HALO,true,-1,true)
	on.draw_polyline(PackedVector2Array([CENTER+Vector2(-6,-8),CENTER+Vector2(0,-14),CENTER+Vector2(6,-8)]),HALO,2.,true)
	if not hint:
		return
	var font := get_theme_default_font()
	var words := Say.of("F    切换视角")
	var px := 20 if Say.code == "zh" else Say.fit(font,words,20,216,14)
	var wide := 162.0 if Say.code == "zh" else maxf(162.,font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+24.)
	on.draw_rect(Rect2(CENTER.x-wide*.5,846,wide,36),Color("0c1718dc"))
	on.draw_string(font,Vector2(1345,871),words,HORIZONTAL_ALIGNMENT_CENTER,240,px,PAPER)

func _draw_crowd(on: Control) -> void:
	if not is_instance_valid(pilot):
		return
	var pos := pilot.global_position
	var home: Node3D = keep if is_instance_valid(keep) else null
	if home:
		var way := Vector2(home.global_position.x-pos.x,home.global_position.z-pos.z)
		on.draw_circle(CENTER+(way*6.0).limit_length(80.),9.,HALO,false,2.4,true)
	var signs := []
	var danger := INF
	var warn := Vector2.ZERO
	var near: bool = not pilot.wide
	for foe:Node3D in get_tree().get_nodes_in_group("mobs"):
		var offset := foe.global_position-pos
		var ray := Vector2(offset.x,offset.z)
		var c := HOT
		if foe.has_signal("changed"):
			c = Color("ffcc45") # A rare one.
		elif home and foe.get("quarry") == home:
			c = SIEGE
		var at := CENTER+(ray*6.0).limit_length(85.)
		var glyph := sign_of(foe)
		if glyph:
			signs.append([at,glyph,c,15. if "GIRTH" in foe else 10.5])
		else:
			on.draw_texture_rect(_dot,Rect2(at-DOT*.5,DOT),false,c)
		if near and ray.y>0.:
			var d := ray.length()
			if d<danger:
				danger=d
				warn=ray.normalized()
	for mark:Array in signs: # Above the crowd.
		var r:float = mark[3]
		var px := roundi(r*1.5)
		on.draw_set_transform(mark[0])
		_badge(r,mark[2]).put(on)
		on.draw_set_transform(Vector2.ZERO) # Text is sharp on whole pixels only.
		var wide := _song.get_string_size(mark[1],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		on.draw_string(_song,mark[0]+Vector2(-wide*.5,px*.36),mark[1],HORIZONTAL_ALIGNMENT_LEFT,-1,px,mark[2])
	if danger<5.:
		var a := warn.angle()
		on.draw_arc(CENTER,100,a-.36,a+.36,18,HOT,4.,true)

func _badge(r: float, color: Color) -> Shape:
	var key := [r,color]
	if not _badges.has(key):
		var badge := Shape.new()
		badge.disc(Vector2.ZERO,r,INK)
		badge.ring(Vector2.ZERO,r,color,1.6 if r<12. else 2.4)
		_badges[key] = badge
	return _badges[key]

## A dot with a soft edge. As a picture all of them are one draw call.
static func _make_dot() -> ImageTexture:
	var picture := Image.create(32,32,false,Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var far := Vector2(x-15.5,y-15.5).length()*DOT.x/32.
			picture.set_pixel(x,y,Color(1,1,1,clampf((3.7+Shape.SOFT-far)/Shape.SOFT,0.,1.)))
	return ImageTexture.create_from_image(picture)

## One character, or "" for the crowd.
static func sign_of(foe:Node3D) -> String:
	if "SIGN" in foe:
		return foe.SIGN
	if foe.has_signal("changed"): # The rare ones change their shape.
		return foe.glyph.left(1)
	return ELITES.get(foe.element,"") if foe.get("_elite") else SIGNS.get(foe.get_script(),"")


## Many shapes with soft edges as one draw call. Godot needs one for each. The edges are like its own.
class Shape:
	const SOFT := 1.25
	const STEPS := 64
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var parts := PackedInt32Array()

	func put(on: CanvasItem) -> void:
		RenderingServer.canvas_item_add_triangle_array(on.get_canvas_item(),parts,points,colors)

	func disc(at: Vector2, r: float, color: Color) -> void:
		_loops(at,[[0.,color],[r,color],[r+SOFT,Color(color,0)]])

	func ring(at: Vector2, r: float, color: Color, wide: float) -> void:
		var none := Color(color,0)
		_loops(at,[[r-wide*.5-SOFT,none],[r-wide*.5,color],[r+wide*.5,color],[r+wide*.5+SOFT,none]])

	func line(from: Vector2, to: Vector2, color: Color, wide: float) -> void:
		var along := (to-from).normalized()
		var across := along.orthogonal()
		var first := points.size()
		for row:Array in [[from-along*SOFT,0.],[from,1.],[to,1.],[to+along*SOFT,0.]]:
			for side:Array in [[-wide*.5-SOFT,0.],[-wide*.5,1.],[wide*.5,1.],[wide*.5+SOFT,0.]]:
				points.append(row[0]+across*side[0])
				colors.append(Color(color,color.a*row[1]*side[1]))
		for y in 3:
			for x in 3:
				_square(first+y*4+x,first+y*4+x+1,first+y*4+x+4,first+y*4+x+5)

	func _loops(at: Vector2, loops: Array) -> void:
		var first := points.size()
		for loop:Array in loops:
			for i in STEPS:
				points.append(at+Vector2.from_angle(TAU*i/STEPS)*loop[0])
				colors.append(loop[1])
		for y in loops.size()-1:
			for i in STEPS:
				var next := (i+1)%STEPS
				_square(first+y*STEPS+i,first+y*STEPS+next,first+(y+1)*STEPS+i,first+(y+1)*STEPS+next)

	func _square(a: int, b: int, c: int, d: int) -> void:
		parts.append_array([a,b,c,b,d,c])
