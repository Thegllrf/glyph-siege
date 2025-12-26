extends Node3D
## A marked area on the board. It strikes once, when its warning is over.

const LIFE := 0.45

var live := false
var struck := false
var warning := 1.0
var age := 0.0


func _init() -> void:
	top_level = true
	hide()


func _start(seconds: float) -> void:
	warning = seconds
	age = 0.0
	live = true
	struck = false
	_draw(-seconds)
	show()


func stop() -> void:
	live = false
	hide()


## True in the tick in which it strikes.
func advance(delta: float, _target: Vector3) -> bool:
	age += delta
	var now := not struck and age >= warning
	struck = struck or now
	if age >= warning + LIFE:
		stop()
	_draw(age - warning)
	return now


## Whether a point is still going to be hit. `margin` widens the area for a careful pilot.
func threatens(point: Vector3, margin := 0.0) -> bool:
	return live and not struck and covers(point, margin)


func covers(_point: Vector3, _margin := 0.0) -> bool:
	return false


## Seconds since the strike, negative during the warning.
func _draw(_since: float) -> void:
	pass


func _layer(mesh: Mesh, skin: Material) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = skin
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return view


func _paint(shader: Shader) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = shader
	skin.render_priority = -4 # Under the lit parts of the units.
	return skin
