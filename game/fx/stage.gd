extends Node3D
## Draws every shot, hit, explosion and broken character from five fixed MultiMeshes and two lights.
## One effect is one instance: its transform holds twelve numbers (birth, life, look, direction) and the
## shader does all the motion. So an effect costs one call, no node and no draw call of its own.
## Full pools reuse the oldest instance. The clock stands still in a pause.

const GROUP := &"fx_stage"
const DYE := 8.0 # What an element adds to the life of an effect, as in common.gdshaderinc.
const WARM := 0.25 # Seconds at the start in which everything is drawn once, empty, to build the pipelines.

enum { WAVE, SWING, SPEAR, DART, SMOKE } # Kinds of streak
enum { MUZZLE_DART, MUZZLE_SHELL, SHELL, SLASH, STAR, BLOW, FIREBALL, CRITICAL, COUNTER } # of flare
enum { RING, SCORCH, QUAKE } # of decal
enum { JADE, GOLD, EMBER } # Colours of sparks

var now := 0.0
## For all that is only seen. How many effects there are follows the picture, so none may throw the dice of the game
## (randf and so on): the same seed would play another game.
var dice := RandomNumberGenerator.new()
var dye := 0 # Colour of the effects that come now: 0 their own, 1 to 5 an element.
var mouth := Vector3.ZERO # Where the muzzle of `gunner` is now. Its flashes stay there, whatever the machine does.
var gunner: Node3D: # The mech that fired last, with muzzle().
	set(value):
		gunner = value
		_follow()
var swings := 0 # Cuts of 車 so far, for the change of sides and the crossed waves.
var _rush := {}
var _streaks: Pool
var _flares: Pool
var _decals: Pool
var _sparks: Pool
var _strokes: Pool
var _pools: Array[Pool] = []
var _lights: Array[OmniLight3D] = []
var _pulses: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] # birth, life, energy
var _next_light := 0


## The one stage of the running game. Made under `host` if there is none yet.
static func of(host: Node) -> Node3D:
	for stage in host.get_tree().get_nodes_in_group(GROUP):
		if not stage.is_queued_for_deletion():
			return stage
	var made: Node3D = load("res://fx/stage.gd").new()
	host.add_child(made)
	return made


func _init() -> void:
	dice.seed = 1
	process_priority = 1 # After the mechs have moved.
	top_level = true # The numbers in the transforms must reach the shaders unchanged.
	add_to_group(GROUP)
	_decals = _pool(_quad(2.0), preload("res://shot/blast.gdshader"), 24, -2)
	_streaks = _pool(_strip(), preload("res://shot/flare.gdshader"), 96, 2) # After the strokes that shine through.
	_flares = _pool(_quad(2.0), preload("res://shot/pulse.gdshader"), 160, 3)
	_sparks = _pool(_spray(), preload("res://fx/spark.gdshader"), 96, 4)
	_strokes = _pool(_slab(), preload("res://fx/stroke.gdshader"), 320, 0)
	for i in 2:
		var light := OmniLight3D.new()
		light.light_specular = 0.2
		light.hide()
		add_child(light)
		_lights.append(light)


func _pool(mesh: Mesh, shader: Shader, count: int, priority: int) -> Pool:
	var pool := Pool.new(mesh, shader, count, priority)
	add_child(pool)
	_pools.append(pool)
	return pool


## lane: metres beside the line where the streak begins.
func streak(kind: int, from: Vector3, to: Vector3, half: float, life: float, power := 0.0, delay := 0.0, lane := 0.0) -> void:
	_streaks.put(Vector3(half, now + delay, life + DYE * dye), Vector3(kind, power, lane), to - from, from)


## `at` of the two muzzle flashes is measured from `mouth`.
func flare(role: int, at: Vector3, half: float, life: float, aim: Vector3, power := 0.0, delay := 0.0, side := 0.0) -> void:
	_flares.put(Vector3(half, now + delay, life + DYE * dye), Vector3(role, power, dice.randf() if side == 0.0 else side), aim, at)


func decal(kind: int, at: Vector3, half: float, life: float, power := 0.0, delay := 0.0) -> void:
	_decals.put(Vector3(half, now + delay, life + DYE * dye), Vector3(kind, power, dice.randf()), Vector3.BACK, Vector3(at.x, 0.05, at.z))


func spray(tint: int, at: Vector3, speed: float, life: float, count: int, aim: Vector3, delay := 0.0) -> void:
	_sparks.put(Vector3(speed, now + delay, life + DYE * dye), Vector3(count, tint, dice.randf()), aim, at)


## `spot` is the centre of the stroke in the character and its angle, `size` its length and width.
func stroke(at: Vector3, spot: Vector3, size: Vector2, tint: Color, life: float, delay := 0.0) -> void:
	var packed := tint.r8 * 65536 + tint.g8 * 256 + tint.b8
	_strokes.put(Vector3(packed, now + delay, life), spot, Vector3(size.x, size.y, dice.randf()), at)


func pulse(at: Vector3, tint: Color, energy: float, reach: float, life: float, delay := 0.0) -> void:
	var light := _lights[_next_light]
	light.global_position = at
	light.light_color = tint
	light.omni_range = reach
	light.light_energy = 0.0
	_pulses[_next_light] = Vector3(now + delay, life, energy)
	_next_light = (_next_light + 1) % _lights.size()


## 1 while a kind of effect is rare, down to 0.4 when it comes many times a second. Shots and marks
## count for themselves. What repeats fast has to be small, or it hides the mech and the warnings.
func room(kind: StringName) -> float:
	var before: Vector2 = _rush.get(kind, Vector2.ZERO) # Number that fades within a second, last time.
	var count := before.x * exp((before.y - now) * 2.5) + 1.0
	_rush[kind] = Vector2(count, now)
	return clampf(2.4 / count, 0.4, 1.0)


func visible_pools() -> int:
	return _pools.reduce(func(sum: int, pool: Pool) -> int: return sum + int(pool.visible), 0)


func _follow() -> void:
	if is_instance_valid(gunner) and gunner.is_inside_tree():
		mouth = gunner.muzzle()
	_flares.skin.set_shader_parameter(&"mouth", mouth)


func _process(delta: float) -> void:
	now += delta
	_follow()
	for pool in _pools:
		pool.visible = now < pool.until or now < WARM
		if pool.visible:
			pool.skin.set_shader_parameter(&"now", now)
	for i in _lights.size():
		var t := (now - _pulses[i].x) / maxf(_pulses[i].y, 0.001)
		_lights[i].visible = t >= 0.0 and t < 1.0
		if _lights[i].visible:
			_lights[i].light_energy = _pulses[i].z * (1.0 - t) * (1.0 - t)


class Pool extends MultiMeshInstance3D:
	var skin := ShaderMaterial.new()
	var until := 0.0
	var _next := 0

	func _init(mesh: Mesh, shader: Shader, count: int, priority: int) -> void:
		skin.shader = shader
		skin.render_priority = priority
		material_override = skin
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = count
		multimesh.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 14, 80))
		for i in count:
			multimesh.set_instance_transform(i, Transform3D(Vector3(0, -99, 1), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))

	## form: size, birth, life.
	func put(form: Vector3, look: Vector3, aim: Vector3, at: Vector3) -> void:
		multimesh.set_instance_transform(_next, Transform3D(form, look, aim, at))
		_next = (_next + 1) % multimesh.instance_count
		until = maxf(until, form.y + fmod(form.z, DYE))


static func _quad(size: float) -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	return quad


static func _strip() -> Mesh:
	var strip := QuadMesh.new() # Enough segments for the bow of a brush stroke.
	strip.size = Vector2.ONE
	strip.subdivide_width = 11
	return strip


## Twelve quads. z is the number of the spark.
static func _spray() -> Mesh:
	var points := PackedVector3Array()
	var order := PackedInt32Array()
	for i in 12:
		var first := points.size()
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5)]:
			points.append(Vector3(corner.x, corner.y, i))
		order.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	return _mesh(points, order)


## A brush stroke in stone: slanted head, pointed tail, bevelled front.
static func _slab() -> Mesh:
	var outline: Array[Vector2] = [Vector2(-0.5, 0.12), Vector2(-0.42, 0.5), Vector2(0.40, 0.42),
		Vector2(0.5, -0.05), Vector2(0.38, -0.46), Vector2(-0.44, -0.5)]
	var rings: Array = [[], [], []]
	for p in outline:
		rings[0].append(Vector3(p.x * 0.88, p.y * 0.42, 0.42))
		rings[1].append(Vector3(p.x, p.y, 0.08))
		rings[2].append(Vector3(p.x * 0.96, p.y * 0.85, -0.36))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in 6:
		var j := (i + 1) % 6
		for k in 2:
			_face(points, normals, [rings[k][i], rings[k][j], rings[k + 1][j]])
			_face(points, normals, [rings[k][i], rings[k + 1][j], rings[k + 1][i]])
	for i in range(1, 5):
		_face(points, normals, [rings[0][0], rings[0][i], rings[0][i + 1]])
		_face(points, normals, [rings[2][0], rings[2][i], rings[2][i + 1]])
	return _mesh(points, PackedInt32Array(), normals)


static func _face(points: PackedVector3Array, normals: PackedVector3Array, corners: Array) -> void:
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	if normal.dot(corners[0] + corners[1] + corners[2]) < 0.0:
		normal = -normal
	else:
		corners.reverse() # Front faces run clockwise.
	for corner: Vector3 in corners:
		points.append(corner)
		normals.append(normal)


static func _mesh(points: PackedVector3Array, order: PackedInt32Array, normals := PackedVector3Array()) -> Mesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	if order:
		arrays[Mesh.ARRAY_INDEX] = order
	if normals:
		arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
