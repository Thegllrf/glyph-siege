extends Node3D
## The body of the dragon. Its links follow each other like a rope, so it flies where the front has flown.
## At rest it winds behind the front; `hug` lays it round the core.

const Plating := preload("res://giant/plating.gd")
const Shard := preload("res://boss/shard.gd")
const COUNT := 14
const PITCH := 1.24
const HOVER := 3.2
## The ring round the core.
const RADIUS := 3.4
const LOW := 0.85
## The link that carries the hind legs.
const HIPS := 8

## The ends of the links, from the neck to the tail.
var spots := PackedVector3Array()
## Per link: fire, flash and whether it is a target.
var heat := PackedFloat32Array()
var flash := PackedFloat32Array()
var marked := PackedFloat32Array()
var center := Vector3.ZERO
var skin := ShaderMaterial.new()
var _ups: Array[Vector3] = []
var _links: MultiMesh
var _scales: MultiMesh
var _haunch := MeshInstance3D.new()
var _tail := MeshInstance3D.new()
var _clock := 0.0
var _scale_at: Vector3
var _bare := {} # Links that have lost their armour.


func _init() -> void:
	top_level = true
	for list: PackedFloat32Array in [heat, flash, marked]:
		list.resize(COUNT)
	heat.resize(COUNT)
	heat.fill(1.0)
	flash.resize(COUNT)
	marked.resize(COUNT)
	spots.resize(COUNT + 1)
	_ups.resize(COUNT + 1)
	_ups.fill(Vector3.UP)
	skin.shader = preload("res://dragon/link.gdshader")
	_links = _row("link")
	_scales = _row("scale")
	_scale_at = Plating.parts("scale")[0].at


func _row(part: String) -> MultiMesh:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.use_custom_data = true
	row.mesh = Plating.parts(part)[0].mesh
	row.instance_count = COUNT
	row.custom_aabb = AABB(Vector3(-40, -2, -60), Vector3(80, 40, 100))
	var view := MultiMeshInstance3D.new()
	view.multimesh = row
	view.material_override = skin
	view.layers = 2
	add_child(view)
	return row


## Haunches and tail have the paint of the front.
func dress(paint: ShaderMaterial) -> void:
	_haunch.mesh = Plating.parts("haunch")[0].mesh
	_tail.mesh = Plating.parts("tail")[0].mesh
	for piece: MeshInstance3D in [_haunch, _tail]:
		piece.material_override = paint
		piece.layers = 2
		add_child(piece)


static func bulk(i: int) -> float:
	return 1.10 - 0.56 * pow(maxf(0.0, (i - 3.0) / (COUNT - 3.0)), 1.3) - 0.20 * maxf(0.0, (3.0 - i) / 3.0)


func lay(neck: Vector3, way: Vector3) -> void:
	spots[0] = neck
	for i in COUNT:
		spots[i + 1] = spots[i] + way * PITCH * bulk(i)


## calm: how fast it winds back into its pose, per second. hug: 1 when it lies round the core, from the angle `first`.
func advance(delta: float, neck: Vector3, calm: float, side: float, hug := 0.0, first := 0.0) -> void:
	_clock += delta
	spots[0] = neck
	var keep := exp(-calm * delta)
	var around := first
	for i in COUNT:
		var way := (spots[i + 1] - spots[i]).normalized()
		var yaw := side * (0.55 + 1.05 * sin(i * 0.55 - _clock * 0.9))
		var pitch := 0.50 * cos(i * 0.75 - _clock * 1.3) + clampf((HOVER - spots[i].y) * 0.5, -0.6, 0.6)
		var rest := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		if way.dot(rest) > -0.98:
			way = rest.slerp(way, keep)
		var size := bulk(i)
		var there := spots[i] + way * PITCH * size
		if hug > 0.0:
			around += side * PITCH * size / RADIUS
			var bed := center + Vector3(cos(around) * RADIUS, LOW + 0.12 * sin(i * 1.1 - _clock * 2.0), sin(around) * RADIUS)
			there = there.lerp(bed, hug)
		there.y = maxf(there.y, 0.72 * size)
		spots[i + 1] = there
	_draw()


func at(i: int) -> Vector3:
	return (spots[i] + spots[i + 1]) * 0.5


func pose_of(i: int) -> Transform3D:
	var forward := (spots[i] - spots[i + 1]).normalized()
	var up := _ups[i].lerp(Vector3.UP, 0.15)
	up = (up - forward * up.dot(forward)).normalized()
	_ups[i] = up
	return Transform3D(Basis(up.cross(forward), up, forward).scaled(Vector3.ONE * bulk(i)), at(i))


func _draw() -> void:
	skin.set_shader_parameter("clock", _clock)
	for i in COUNT:
		var pose := pose_of(i)
		var own := Color(heat[i], flash[i], i * 0.8, marked[i])
		_links.set_instance_transform(i, pose * Transform3D(Plating.UPRIGHT, Vector3.ZERO))
		_links.set_instance_custom_data(i, own)
		_scales.set_instance_transform(i, pose * Transform3D(Plating.UPRIGHT if not _bare.has(i) else Basis.from_scale(Vector3.ONE * 0.0001), _scale_at))
		_scales.set_instance_custom_data(i, own)
		if i == HIPS:
			_haunch.global_transform = pose * Transform3D(Basis(Vector3.RIGHT, 0.22 * sin(_clock * 2.4)) * Plating.UPRIGHT, Vector3.ZERO)
	var end := pose_of(COUNT - 1)
	_tail.global_transform = end * Transform3D(Basis(Vector3.UP, 0.35 * sin(_clock * 2.0)) * Plating.UPRIGHT, Vector3(0, 0, -PITCH * 0.75))
