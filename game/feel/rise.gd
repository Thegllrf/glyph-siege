extends Node3D
## Half a second of light behind and under the mech when it reaches a level. A child of the pilot.

const TIME := 0.55
const HEIGHT := 6.5

var _age := TIME
var _skins: Array[ShaderMaterial] = []


func _ready() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 1.5
	tube.bottom_radius = 1.5
	tube.height = HEIGHT
	tube.radial_segments = 28
	tube.rings = 0
	tube.cap_top = false
	tube.cap_bottom = false
	_part(tube, preload("res://feel/rise.gdshader"), HEIGHT * 0.5)
	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2.ONE * 6.4
	_part(floor_plane, preload("res://feel/halo.gdshader"), 0.055)
	play() # Once at the start, unseen under the opening of the round, to build the pipelines.


func _part(mesh: Mesh, shader: Shader, height: float) -> void:
	var part := MeshInstance3D.new()
	var skin := ShaderMaterial.new()
	skin.shader = shader
	skin.render_priority = -6 # Under the warnings on the ground.
	part.mesh = mesh
	part.material_override = skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position.y = height
	add_child(part)
	_skins.append(skin)


func play() -> void:
	_age = 0.0
	show()
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	_age += delta
	for skin in _skins:
		skin.set_shader_parameter(&"age", minf(1.0, _age / TIME))
	if _age >= TIME:
		hide()
		set_process(false)
