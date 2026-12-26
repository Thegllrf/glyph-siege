extends Node3D
## A short 克 above an enemy that was hit with the countering element.

const Elements := preload("res://phases/elements.gd")
const COUNT := 10
const TIME := 0.55
const RISE := 0.9
const ROOM := Vector2(2.1, 2.3) # Metres from the middle of the mech, on the screen, that stay free.
const MIDDLE := 1.7 # Height of that middle.

var hero: Node3D # The player's mech. Its character stays readable, whatever is hit around it.
var _marks: Array[Label3D] = []
var _ages: Array[float] = []
var _next := 0


func _ready() -> void:
	var font := Elements.song()
	for i in COUNT:
		var mark := Label3D.new()
		mark.text = "克"
		mark.font = font
		mark.font_size = 96
		mark.outline_size = 22
		mark.pixel_size = 0.0095
		mark.modulate = Color("ffe9a6")
		mark.outline_modulate = Color("2a0905")
		mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mark.no_depth_test = true
		mark.hide()
		add_child(mark)
		_marks.append(mark)
		_ages.append(TIME)


func show_at(point: Vector3) -> void:
	var mark := _marks[_next]
	mark.global_position = _aside(point + Vector3.UP * 1.3)
	mark.show()
	_ages[_next] = 0.0
	_next = (_next + 1) % COUNT


## Beside the mech when it would lie over the character. The cameras never turn sideways.
func _aside(at: Vector3) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if not is_instance_valid(hero) or not camera or camera.is_position_behind(at):
		return at
	var middle := hero.global_position + Vector3.UP * MIDDLE
	var centre := camera.unproject_position(middle)
	var metre := camera.unproject_position(middle + Vector3.RIGHT).x - centre.x
	var here := camera.unproject_position(at)
	var off := (here - centre) / metre
	# It rises about a metre while it is seen.
	if absf(off.x) >= ROOM.x or off.y < -ROOM.y or off.y > ROOM.y + RISE * TIME:
		return at
	var side := ROOM.x if off.x >= 0.0 else -ROOM.x
	var step := camera.unproject_position(at + Vector3.RIGHT).x - here.x
	return at + Vector3.RIGHT * (side - off.x) * metre / step


func _process(delta: float) -> void:
	for i in COUNT:
		if _ages[i] >= TIME:
			continue
		_ages[i] += delta
		var mark := _marks[i]
		mark.position.y += RISE * delta
		mark.scale = Vector3.ONE * lerpf(1.35, 0.9, smoothstep(0.0, 0.25, _ages[i] / TIME))
		var fade := 1.0 - smoothstep(0.55, 1.0, _ages[i] / TIME)
		mark.modulate.a = fade
		mark.outline_modulate.a = fade
		if _ages[i] >= TIME:
			mark.hide()
