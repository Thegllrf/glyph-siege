extends Control
## Track the current rare even when the player moves to the opposite edge.
const COLORS := {"奶奶":"FFD36A","熙":"FF8FBC","区":"B4ED85","雨":"65D8FF","鸡":"FFDD80"}
const LABELS := {"奶奶":"金币怪","熙":"精英外甲","区":"逃逸机体","雨":"精英外甲","鸡":"跳跃机体"}
const INK := Color("0e1a1bf2")
const TEXT := Color("f6ecd5")

var unit: Node3D
var number := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clear()


func track(target: Node3D, step: int) -> void:
	unit = target
	number = step
	show()
	set_process(true)


func clear() -> void:
	unit = null
	hide()
	set_process(false)


func _process(_delta: float) -> void:
	if not is_instance_valid(unit) or not unit.alive:
		clear()
	else:
		queue_redraw()


func _draw() -> void:
	if not is_instance_valid(unit) or not unit.alive or get_tree().paused:
		return
	var glyph: String = unit.glyph
	var accent := Color.from_string(COLORS[glyph],TEXT)
	var font := get_theme_default_font()
	var box := PackedVector2Array([Vector2(1183,540), Vector2(1562,540),
		Vector2(1562,605), Vector2(1548,619), Vector2(1183,619)])
	draw_colored_polygon(box,INK)
	draw_rect(Rect2(1193,559,4,41),accent)
	draw_string(font,Vector2(1210,587),glyph,HORIZONTAL_ALIGNMENT_CENTER,72,30,accent)
	var status: String = "短暂保护" if unit.guarded else LABELS[glyph]
	draw_string(font,Vector2(1297,575),status,HORIZONTAL_ALIGNMENT_LEFT,-1,22,TEXT)
	draw_string(font,Vector2(1434,575),"%02d / 03" % number,HORIZONTAL_ALIGNMENT_RIGHT,100,18,accent)
	var width: float = 238.0 / unit.max_hp
	for i in unit.max_hp:
		draw_rect(Rect2(1298+i*width,590,width-4,9),accent if i<unit.current_hp else Color("315368"))
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	# On a phone this page is not as wide as the picture.
	var screen := get_global_transform().affine_inverse() * camera.unproject_position(unit.global_position+Vector3.UP)
	var center := Vector2(800,450)
	var direction := screen - center
	if camera.to_local(unit.global_position+Vector3.UP).z > 0.0:
		direction = -direction # The projection of a point behind the camera is mirrored.
	var overflow := maxf(absf(direction.x)/743.0,absf(direction.y)/290.0)
	if overflow > 1.0:
		var tip := center + direction / overflow
		var axis := direction.normalized()
		var left := axis.orthogonal() * 10.0
		draw_colored_polygon(PackedVector2Array([tip,tip-axis*25.0+left,tip-axis*20.0,tip-axis*25.0-left]),accent)
