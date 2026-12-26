extends Node3D
## The body of the dragon. In flight its links follow each other like a rope, so it goes where the front has gone.
## At rest it winds round the character like the dragon on a medallion, and `hug` lays it round the core.

const Plating := preload("res://giant/plating.gd")
const COUNT := 14
const PITCH := 1.24
const NECK := Vector3(0, 5.75, -1.1)
const HOVER := 3.2
## Its wreath, in the plane of the front.
const WREATH := Vector2(3.1, 2.6)
const MIDDLE := Vector3(0, 2.95, -0.85)
## The ring round the core.
const RADIUS := 2.8
const LOW := 1.6 # Over the heads of the crowd.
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
var _shades: MultiMesh
var _haunch := MeshInstance3D.new()
var _tail := MeshInstance3D.new()
var _clock := 0.0
var _facing := Vector3.BACK
var _scale_at: Vector3
var _bare := {} # Links that have lost their armour.
var _left := COUNT
var _thin := 1.0
var _wound := 0.0


func _init() -> void:
	top_level = true
	heat.resize(COUNT)
	heat.fill(1.0)
	flash.resize(COUNT)
	marked.resize(COUNT)
	spots.resize(COUNT + 1)
	_ups.resize(COUNT + 1)
	_ups.fill(Vector3.UP)
	skin.shader = preload("res://dragon/link.gdshader")
	_links = _row(Plating.parts("link")[0].mesh)
	_scales = _row(Plating.parts("scale")[0].mesh)
	# Plain barrels throw the shadow: thousands of small faces would cost twice as much there as in the picture.
	var barrel := CylinderMesh.new()
	barrel.height = PITCH
	barrel.top_radius = 0.62
	barrel.bottom_radius = 0.62
	barrel.radial_segments = 8
	barrel.rings = 0
	_shades = _row(barrel, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_scale_at = Plating.parts("scale")[0].at


func _row(mesh: Mesh, shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) -> MultiMesh:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.use_custom_data = true
	row.use_colors = true # Without them the compatibility renderer multiplies the paint by zero.
	row.mesh = mesh
	row.instance_count = COUNT
	for i in COUNT:
		row.set_instance_color(i, Color.WHITE)
	row.custom_aabb = AABB(Vector3(-40, -2, -60), Vector3(80, 40, 100))
	var view := MultiMeshInstance3D.new()
	view.multimesh = row
	view.material_override = skin
	view.layers = 2
	view.cast_shadow = shadow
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
	return 1.24 - 0.72 * pow(maxf(0.0, (i - 3.0) / (COUNT - 3.0)), 1.15) - 0.26 * maxf(0.0, (3.0 - i) / 3.0)


func lay(neck: Vector3, way: Vector3) -> void:
	spots[0] = neck
	for i in COUNT:
		spots[i + 1] = spots[i] + way * PITCH * bulk(i)


## `front` is the place of the breastplate. wound: 1 when it lies round the character, 0 when it flies.
## hug: 1 when it lies round the core, from the angle `first`. side: 1 clockwise, -1 the other way.
func advance(delta: float, front: Transform3D, side: float, wound: float, hug := 0.0, first := 0.0) -> void:
	_clock += delta
	spots[0] = front * NECK
	_facing = front.basis.z.normalized()
	var turn := -0.18
	var around := first
	for i in COUNT:
		var size := bulk(i)
		var far := PITCH * size
		var way := (spots[i + 1] - spots[i]).normalized()
		way.y += (clampf((HOVER - spots[i].y) * 0.4, -0.5, 0.5) + 0.25 * cos(i * 0.8 - _clock * 3.0)) * delta * 2.0
		var there := spots[i] + way.normalized() * far
		if wound > 0.0:
			var wide := 1.0 + 0.030 * sin(i * 0.9 - _clock * 2.2) + 0.45 * pow(maxf(0.0, i - 9.5) / 4.0, 2.0)
			turn += far / (WREATH.x * 0.94 * front.basis.y.length())
			var bed := MIDDLE + Vector3(side * sin(turn) * WREATH.x * wide, cos(turn) * WREATH.y * wide, 0.16 * sin(i * 0.7 - _clock * 1.7))
			there = there.lerp(front * bed, wound)
		if hug > 0.0:
			around += side * far / RADIUS
			var bed := center + Vector3(cos(around) * RADIUS, LOW + 0.12 * sin(i * 1.1 - _clock * 2.0), sin(around) * RADIUS)
			there = there.lerp(bed, hug * minf(1.0, (i + 1) * 0.25)) # The neck comes down to it from the front.
		there.y = maxf(there.y, 0.55 * size)
		# While it winds up the links slide over each other a little, but they do not shrink into one.
		# The neck has slack: it comes down to the core from the front.
		there = spots[i] + (there - spots[i]).limit_length(far * (1.25 if i >= 4 else 1.25 + hug))
		if there.distance_to(spots[i]) < far * 0.75:
			there = spots[i] + (there - spots[i]).normalized() * far * 0.75
		there.y = maxf(there.y, 0.55 * size)
		spots[i + 1] = there
	_draw(wound)


func at(i: int) -> Vector3:
	return (spots[i] + spots[i + 1]) * 0.5


## Its back with the fire looks up, and to the camera when it is wound.
func pose_of(i: int, wound := 0.0) -> Transform3D:
	var forward := (spots[i] - spots[i + 1]).normalized()
	var outward := (at(i) - spots[0] + Vector3.UP * 2.7).normalized()
	var up := _ups[i].lerp((Vector3.UP + _facing * 0.5).lerp(_facing + outward * 0.45, wound), 0.2)
	up = (up - forward * up.dot(forward)).normalized()
	_ups[i] = up
	return Transform3D(Basis(up.cross(forward), up, forward).scaled(Vector3.ONE * bulk(i) * _thin), at(i))


## Takes the armour off a link and hands it over.
func strip(i: int) -> MeshInstance3D:
	_bare[i] = true
	return _loose(Plating.parts("scale")[0].mesh, pose_of(i, _wound) * Transform3D(Plating.UPRIGHT, _scale_at))


## A link that can be broken glows and beats. Broken it goes out until the coil is over.
func aim_at(links: Array) -> void:
	marked.fill(0.0)
	heat.fill(1.0)
	for i: int in links:
		marked[i] = 1.0


func snap(i: int) -> void:
	marked[i] = 0.0
	heat[i] = 0.05
	flash[i] = 1.0


## Takes the last links off, `gone` in all, and hands them over.
func cut(gone: int) -> Array[MeshInstance3D]:
	var pieces: Array[MeshInstance3D] = []
	while _left > COUNT - gone:
		_left -= 1
		pieces.append(_loose(_links.mesh, pose_of(_left, _wound) * Transform3D(Plating.UPRIGHT, Vector3.ZERO)))
	_links.visible_instance_count = _left
	_scales.visible_instance_count = _left
	_shades.visible_instance_count = _left
	_tail.hide()
	_haunch.visible = _left > HIPS
	return pieces


func _loose(mesh: Mesh, there: Transform3D) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = _tail.material_override
	piece.layers = 2
	add_child(piece)
	piece.top_level = true
	piece.global_transform = there
	return piece


## Shrinks where it is, also in a pause.
func wither(thin: float) -> void:
	_thin = thin
	_draw(_wound)


func _draw(wound: float) -> void:
	_wound = wound
	skin.set_shader_parameter("clock", _clock)
	for i in COUNT:
		var pose := pose_of(i, wound)
		var own := Color(heat[i], flash[i], i * 0.8, marked[i])
		_links.set_instance_transform(i, pose * Transform3D(Plating.UPRIGHT, Vector3.ZERO))
		_links.set_instance_custom_data(i, own)
		_shades.set_instance_transform(i, pose * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
		_scales.set_instance_transform(i, pose * Transform3D(Plating.UPRIGHT if not _bare.has(i) else Basis.from_scale(Vector3.ONE * 0.0001), _scale_at))
		_scales.set_instance_custom_data(i, own)
		if i == HIPS:
			_haunch.global_transform = pose * Transform3D(Basis(Vector3.RIGHT, 0.22 * sin(_clock * 2.4)) * Plating.UPRIGHT, Vector3.ZERO)
	var end := pose_of(COUNT - 1, wound)
	_tail.global_transform = end * Transform3D(Basis(Vector3.UP, 0.35 * sin(_clock * 2.0)) * Plating.UPRIGHT, Vector3(0, 0, -PITCH * 0.75))
