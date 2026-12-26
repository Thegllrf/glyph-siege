extends Control
## North stays up in both views. Sample threats only while play is active.
const CENTER := Vector2(1465,740)
const RADIUS := 91.0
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
const ELITES := {"火": "炎", "木": "森"}
var pilot: Node3D
var keep: Node3D
var _cooldown := 0.0
var _song := preload("res://phases/elements.gd").song()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta:float) -> void:
	_cooldown -= delta
	if _cooldown<=0:
		_cooldown=.05
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(pilot) or get_tree().paused:
		return
	draw_circle(CENTER,RADIUS+6,Color("0c1718d8"),true,-1,true)
	for ring:float in [30.,61.,91.,96.]:
		draw_circle(CENTER,ring,Color(RIM,.34 if ring<90 else .83),false,1.35,true)
	for i in 32:
		var axis := Vector2.RIGHT.rotated(TAU*i/32)
		draw_line(CENTER+axis*(79. if i%8==0 else 86.),CENTER+axis*90.,RIM,1.9,true)
	var pos := pilot.global_position
	if is_instance_valid(keep):
		var home := Vector2(keep.global_position.x-pos.x,keep.global_position.z-pos.z)
		draw_circle(CENTER+(home*6.0).limit_length(80.),9.,HALO,false,2.4,true)
	var signs := []
	var danger := INF
	var warn := Vector2.ZERO
	for foe:Node3D in get_tree().get_nodes_in_group("mobs"):
		var offset := foe.global_position-pos
		var ray := Vector2(offset.x,offset.z)
		var d := ray.length()
		var rare := foe.has_signal("changed")
		var raider: bool = is_instance_valid(keep) and foe.get("quarry") == keep
		var c := Color("ffcc45") if rare else (SIEGE if raider else HOT)
		var at := CENTER+(ray*6.0).limit_length(85.)
		var glyph := sign_of(foe)
		if glyph:
			signs.append([at,glyph,c,15. if "GIRTH" in foe else 10.5])
		else:
			draw_circle(at,3.7,c,true,-1,true)
		if d<danger and ray.y>0. and not pilot.wide:
			danger=d
			warn=ray.normalized()
	for mark:Array in signs: # Above the crowd.
		var r:float = mark[3]
		var px := roundi(r*1.5)
		draw_circle(mark[0],r,INK,true,-1,true)
		draw_circle(mark[0],r,mark[2],false,1.6 if r<12. else 2.4,true)
		var wide := _song.get_string_size(mark[1],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		draw_string(_song,mark[0]+Vector2(-wide*.5,px*.36),mark[1],HORIZONTAL_ALIGNMENT_LEFT,-1,px,mark[2])
	draw_circle(CENTER,5.,HALO,true,-1,true)
	draw_polyline(PackedVector2Array([CENTER+Vector2(-6,-8),CENTER+Vector2(0,-14),CENTER+Vector2(6,-8)]),HALO,2.,true)
	if danger<5.:
		var a := warn.angle()
		draw_arc(CENTER,100,a-.36,a+.36,18,HOT,4.,true)
	draw_rect(Rect2(1384,846,162,36),Color("0c1718dc"))
	draw_string(get_theme_default_font(),Vector2(1345,871),"F    切换视角",HORIZONTAL_ALIGNMENT_CENTER,240,20,PAPER)

## One character, or "" for the crowd.
static func sign_of(foe:Node3D) -> String:
	if "SIGN" in foe:
		return foe.SIGN
	if foe.has_signal("changed"): # The rare ones change their shape.
		return foe.glyph.left(1)
	return ELITES.get(foe.element,"") if foe.get("_elite") else SIGNS.get(foe.get_script(),"")
