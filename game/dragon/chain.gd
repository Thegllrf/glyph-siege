extends Node3D
## The tail of the dragon, it grows out of the foot of the last long stroke. In flight its links follow each other
## like a rope, so it goes where the front has gone. At rest it swings out beside the character and rises there, so
## that nothing stands behind the gaps. `hug` lays it round the core.

const Plating := preload("res://giant/plating.gd")
const COUNT := 14
const PITCH := 1.24
const ROOT := Vector3(2.75, 0.66, -0.05)
const HOVER := 3.2
## The way it lies at rest, seen from the front: to the right, and to the left behind the feet. See trail() in dragon.py.
const RIGHT := [ROOT, Vector3(3.75, 0.62, -1.05), Vector3(5.1, 0.85, -1.95), Vector3(6.5, 2.0, -2.1), Vector3(6.8, 3.8, -1.9), Vector3(5.8, 5.3, -1.8), Vector3(6.1, 6.9, -2.2), Vector3(7.8, 7.6, -3.0), Vector3(12, 8, -5)]
const LEFT := [ROOT, Vector3(2.3, 0.55, -1.6), Vector3(-0.4, 0.45, -2.2), Vector3(-3.2, 0.50, -2.4), Vector3(-5.4, 1.3, -2.3), Vector3(-6.2, 3.1, -2.0), Vector3(-5.5, 4.8, -1.8), Vector3(-6.4, 6.4, -2.4), Vector3(-11, 8, -5)]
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
var skin: ShaderMaterial = preload("res://bone/paint.gd").skin("cinnabar")
var _ups: Array[Vector3] = []
## Links and scales with the usual glow in one draw each, and those that glow or flash by themselves.
var _rows: Array[MultiMesh] = []
var _links: Array[MeshInstance3D] = []
var _scales: Array[MeshInstance3D] = []
var _shades: MultiMesh
var _haunch: MeshInstance3D
var _tail: MeshInstance3D
var _beds := {1.0: _bed(RIGHT), -1.0: _bed(LEFT)}
var _clock := 0.0
var _facing := Vector3.BACK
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
	for kind: String in ["link", "scale"]:
		_rows.append(_row(Plating.parts(kind)[0].mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF))
	# bone/part.gdshader takes a glow of its own from the instance, which a MultiMesh does not have.
	for i in COUNT:
		_links.append(_piece("link"))
		_scales.append(_piece("scale"))
	_haunch = _piece("haunch")
	_tail = _piece("tail")
	# Plain barrels throw the shadow: thousands of small faces would cost twice as much there as in the picture.
	var barrel := CylinderMesh.new()
	barrel.height = PITCH
	barrel.top_radius = 0.42
	barrel.bottom_radius = 0.42
	barrel.radial_segments = 8
	barrel.rings = 0
	_shades = _row(barrel, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func _row(mesh: Mesh, shadow: GeometryInstance3D.ShadowCastingSetting) -> MultiMesh:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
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


func _piece(kind: String) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = Plating.parts(kind)[0].mesh
	piece.material_override = skin
	piece.layers = 2
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


static func _bed(spots_: Array) -> Curve3D:
	var bed := Curve3D.new()
	for i in spots_.size():
		var way: Vector3 = (spots_[mini(i + 1, spots_.size() - 1)] - spots_[maxi(i - 1, 0)]) / 6.0
		bed.add_point(spots_[i], -way, way)
	return bed


## As thick as the last long stroke for the first third, then it tapers.
static func bulk(i: int) -> float:
	return 1.24 - 0.76 * pow(maxf(0.0, (i - 4.0) / (COUNT - 4.0)), 1.05)


func lay(neck: Vector3, way: Vector3) -> void:
	spots[0] = neck
	for i in COUNT:
		spots[i + 1] = spots[i] + way * PITCH * bulk(i)


## `front` is the place of the character. wound: 1 when it lies beside the character, 0 when it flies.
## hug: 1 when it lies round the core, from the angle `first`. side: 1 to the right and clockwise, -1 the other way.
func advance(delta: float, front: Transform3D, side: float, wound: float, hug := 0.0, first := 0.0) -> void:
	_clock += delta
	spots[0] = front * ROOT
	_facing = front.basis.z.normalized()
	var gone := 0.0
	var around := first
	for i in COUNT:
		var size := bulk(i)
		var far := PITCH * size
		var way := (spots[i + 1] - spots[i]).normalized()
		way.y += (clampf((HOVER - spots[i].y) * 0.4, -0.5, 0.5) + 0.25 * cos(i * 0.8 - _clock * 3.0)) * delta * 2.0
		var there := spots[i] + way.normalized() * far
		if wound > 0.0:
			gone += far / front.basis.y.length()
			var free := smoothstep(1.0, 9.0, i)
			var bed: Vector3 = _beds[side].sample_baked(gone) + free * Vector3(0.40 * sin(i * 0.6 - _clock * 1.9), 0.12 * cos(i * 0.7 - _clock * 1.9), 0.30 * sin(i * 0.5 - _clock * 1.5))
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


## Its back looks up. When it is wound the fins stand along the outside.
func pose_of(i: int, wound := 0.0) -> Transform3D:
	var forward := (spots[i] - spots[i + 1]).normalized()
	var outward := (at(i) - spots[0] + Vector3.UP * 2.7).normalized()
	var up := _ups[i].lerp((Vector3.UP + _facing * 0.5).lerp(_facing * 0.5 + outward, wound), 0.2)
	up = (up - forward * up.dot(forward)).normalized()
	_ups[i] = up
	return Transform3D(Basis(up.cross(forward), up, forward).scaled(Vector3.ONE * bulk(i) * _thin), at(i))


## Takes the armour off a link and hands it over.
func strip(i: int) -> MeshInstance3D:
	_bare[i] = true
	return _loose(Plating.parts("scale")[0].mesh, pose_of(i, _wound) * Transform3D(Plating.UPRIGHT, Vector3.ZERO))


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
		pieces.append(_loose(_links[_left].mesh, pose_of(_left, _wound) * Transform3D(Plating.UPRIGHT, Vector3.ZERO)))
	_shades.visible_instance_count = _left
	_tail.hide()
	_haunch.visible = _left > HIPS
	return pieces


func _loose(mesh: Mesh, there: Transform3D) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = skin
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
	var beat := 0.5 + 0.5 * sin(_clock * 9.0)
	for i in COUNT:
		var pose := pose_of(i, wound)
		var own := Vector4(heat[i] - 1.0 + marked[i] * (0.6 + 1.4 * beat), 0, flash[i] * 0.6 + marked[i] * (0.08 + 0.37 * beat), 0)
		var there := pose * Transform3D(Plating.UPRIGHT, Vector3.ZERO)
		for k in 2:
			var piece: MeshInstance3D = _links[i] if k == 0 else _scales[i]
			var left := i < _left and not (k == 1 and _bare.has(i))
			piece.visible = left and own != Vector4.ZERO
			if piece.visible:
				piece.global_transform = there
				piece.set_instance_shader_parameter(&"own_act", own)
			_rows[k].set_instance_transform(i, there if left and not piece.visible else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), there.origin))
		_shades.set_instance_transform(i, pose * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
		if i == HIPS:
			_haunch.global_transform = pose * Transform3D(Basis(Vector3.RIGHT, 0.22 * sin(_clock * 2.4)) * Plating.UPRIGHT, Vector3.ZERO)
	var end := pose_of(COUNT - 1, wound)
	_tail.global_transform = end * Transform3D(Basis(Vector3.UP, 0.35 * sin(_clock * 2.0)) * Plating.UPRIGHT, Vector3(0, 0, -PITCH * 0.75))
