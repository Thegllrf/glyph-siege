extends Node3D
## Draws every shot, hit, explosion and broken character from five fixed MultiMeshes and two lights.
## One effect is one instance: its transform holds twelve numbers (birth, life, look, direction) and the
## shader does all the motion. So an effect costs one call, no node and no draw call of its own.
## Full pools reuse the oldest instance. The clock stands still in a pause.

const Paint := preload("res://bone/paint.gd")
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
	_strokes = _pool(_plate(), preload("res://fx/stroke.gdshader"), 480, 0)
	for key: String in ["face", "candy", "cut", "light"]:
		_strokes.skin.set_shader_parameter(key, PackedColorArray(Paint.LOOKS.values().map(func(look: Dictionary) -> Color: return look[key])))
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


## A plate of a broken character. `spot` is its middle in the character and its angle: that way lies the broken end. `size` is its
## length and width, `look` a name of Paint.LOOKS, `away` the direction of the blow.
func stroke(at: Vector3, spot: Vector3, size: Vector2, look: String, life: float, away := Vector3.FORWARD) -> void:
	var packed := Paint.LOOKS.keys().find(look) + fposmod(atan2(away.x, away.z) / TAU, 1.0) * 0.99
	_strokes.put(Vector3(packed, now, life), spot, Vector3(size.x, size.y, dice.randf()), at)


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


## A folded plate of lacquer: a slanted point on the left, on the right it is broken. VERTEX.x is the end it belongs to, UV.x how far
## it stands off from there in widths, so that every length has the same ends. UV.y: 0 lacquer, 1 edge, 2 behind, 3 the break.
## The break is odd in y. Two halves of a stroke, one of them turned around, fit into each other.
static func _plate() -> Mesh:
	const FOLD := 0.20
	const TIP: Array[Vector2] = [Vector2(0.20, -0.5), Vector2(-0.62, 0.06), Vector2(-0.05, 0.5)]
	const BREAK: Array[Vector2] = [Vector2(0.14, 0.5), Vector2(-0.20, 0.24), Vector2(0.0, 0.0), Vector2(0.20, -0.24), Vector2(-0.14, -0.5)]
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = [[], [], []] # The face, the edge and the back, from the lower corner of the point around.
	for i in 8:
		var end := -0.5 if i < 3 else 0.5
		var at: Vector2 = TIP[i] if i < 3 else BREAK[i - 3]
		var inset := Vector2(0.10 if i < 3 else 0.0, 0.84)
		for k in 3:
			var flat: Vector2 = at if k == 1 else Vector2(at.x + inset.x, at.y * inset.y)
			var fold := FOLD * (1.0 - absf(flat.y) / 0.5)
			rings[k].append(Vector3(end * 100.0 + flat.x, flat.y, [0.10 + fold, 0.02, -0.12][k])) # 100: see _facet.
	var root_ := Vector3(-49.75, 0.0, 0.10 + FOLD) # Where the fold begins.
	var face := rings[0]
	var middle := face[5]
	for corners: Array in [[root_, face[1], face[2]], [root_, face[2], face[3]], [root_, face[3], face[4]], [root_, face[4], middle],
			[root_, middle, face[6]], [root_, face[6], face[7]], [root_, face[7], face[0]], [root_, face[0], face[1]]]:
		_facet(made, corners, 0)
	for i in 8:
		var j := (i + 1) % 8
		var broken := i in [3, 4, 5, 6]
		for k in 2:
			var paint := 3 if broken else 1 + k
			_facet(made, [rings[k][i], rings[k][j], rings[k + 1][j]], paint)
			_facet(made, [rings[k][i], rings[k + 1][j], rings[k + 1][i]], paint)
	for i in range(1, 7):
		_facet(made, [rings[2][0], rings[2][i], rings[2][i + 1]], 2)
	return made.commit()


## Corners carry their end times 100 in x, which is taken apart here. The normal is that of a plate three widths long.
static func _facet(made: SurfaceTool, corners: Array, paint: int) -> void:
	var ends := corners.map(func(corner: Vector3) -> float: return signf(corner.x) * 0.5)
	var solid := range(3).map(func(i: int) -> Vector3: return corners[i] - Vector3(ends[i] * 97.0, 0.0, 0.0))
	var normal: Vector3 = (solid[1] - solid[0]).cross(solid[2] - solid[0]).normalized()
	var order := [0, 2, 1] # Front faces run clockwise.
	if normal.dot(solid[0] + solid[1] + solid[2]) < 0.0:
		normal = -normal
		order = [0, 1, 2]
	for i: int in order:
		made.set_normal(normal)
		made.set_uv(Vector2(corners[i].x - ends[i] * 100.0, paint))
		made.add_vertex(Vector3(ends[i], corners[i].y, corners[i].z))


static func _mesh(points: PackedVector3Array, order: PackedInt32Array) -> Mesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
