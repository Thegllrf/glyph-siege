extends Node3D
## Local to the pilot, with no interaction or gameplay effects.

const Elements := preload("res://phases/elements.gd")
const PULSE_TIME := 0.62
var _active := 0
var _time := 0.0
var _phase := 1.0
var _ring := ShaderMaterial.new()
var _seal := Label3D.new()
var _coin := ShaderMaterial.new()


func _ready() -> void:
	_ring.shader = preload("res://phases/cycle.gdshader")
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.6, 5.6)
	plane.material = _ring
	var halo := MeshInstance3D.new()
	halo.mesh = plane
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position.y = 0.054
	add_child(halo)
	# Offset the upright seal to clear the chassis and the low-angle skill prompt.
	_seal.font = Elements.song()
	_seal.font_size = 64
	_seal.pixel_size = 0.0067
	_seal.outline_size = 0
	_seal.render_priority = 3
	_seal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_seal.position = Vector3(-1.42, 0.28, 0.74)
	add_child(_seal)
	_coin.shader = preload("res://phases/coin.gdshader")
	_coin.render_priority = 2
	var coin := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2(0.7, 0.7)
	disc.material = _coin
	coin.mesh = disc
	coin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seal.add_child(coin)
	_apply()


func tune(index: int) -> void:
	# A successful skill cast re-tunes the current element to replay the pulse.
	_active = clampi(index, 0, 4)
	_phase = 0.0
	if is_node_ready():
		_apply()


func _apply() -> void:
	var color: Color = Elements.COLORS[_active]
	_seal.text = Elements.GLYPHS[_active]
	_seal.modulate = color
	_coin.set_shader_parameter(&"tint", color)
	_ring.set_shader_parameter(&"tint", color)
	_ring.set_shader_parameter(&"pulse", _phase)


func _process(delta: float) -> void:
	_time += delta
	_ring.set_shader_parameter(&"elapsed", _time)
	if _phase < 1.0:
		_phase = minf(1.0, _phase + delta / PULSE_TIME)
		_ring.set_shader_parameter(&"pulse", _phase)
		var lift := sin(PI * _phase) * (1.0 - _phase)
		_seal.position.y = 0.28 + lift * 0.22
		_seal.scale = Vector3.ONE * (1.0 + lift * 0.52)
