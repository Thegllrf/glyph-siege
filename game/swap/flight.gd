extends MultiMeshInstance3D
## The strokes of one character fly off and lock into the next one, in its writing order. On the way
## each one turns into the new stroke. If the numbers differ, strokes split or join.
## Draws the trails too: one ribbon behind each stroke and one along it, all from one MultiMesh.

const Strokes := preload("res://swap/strokes.gd")
const Body := preload("res://swap/body.gd")
const Stage := preload("res://fx/stage.gd")
const COUNT := 12 # Strokes of 象.
const LOOSE := 0.05 # Seconds until a stroke has come off.
const TIME := 0.15 # Seconds of a flight.
const FIRST := 0.115 # When the first and the last one lock.
const LAST := 0.235
const JOLT := 0.09
const GLOW := 0.16
const CHANGE := 0.55 # The part of the way after which it is the new stroke.

var clock := 9.0
var _pieces: Array[Piece] = []
var _next: Body


class Piece:
	var old: MeshInstance3D # The stroke that it was. Null for the second part of a split one.
	var body: Body
	var start: Transform3D # Of the old stroke, seen from the pilot.
	var at: Vector3 # Its middle.
	var half: Vector3 # From there to its end.
	var goal := 0
	var whole := true # It becomes the new stroke. The others only join it.
	var leave := 0.0
	var land := 0.0
	var bow: Vector3
	var spin := 0.0 # A half turn on the way. Both ends of a stroke look alike.
	var landed := false


func _init() -> void:
	top_level = true # The numbers in the transforms must reach the shader unchanged.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var strip := QuadMesh.new()
	strip.size = Vector2.ONE
	strip.subdivide_width = 13
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://swap/trail.gdshader")
	skin.render_priority = 3
	material_override = skin
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = strip
	multimesh.instance_count = 2 * COUNT
	multimesh.custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 20, 80))
	_clear()


func _clear() -> void:
	for i in 2 * COUNT:
		multimesh.set_instance_transform(i, Transform3D(Vector3.UP, Vector3.UP, Vector3.UP, Vector3.ZERO))


## The strokes that are visible on `bodies` become those of `next`.
func begin(bodies: Array[Body], next: Body) -> void:
	clock = 0.0
	_next = next
	_pieces.clear()
	_clear()
	for body in bodies:
		for i in body.strokes.size():
			var stroke := body.strokes[i]
			if not stroke.visible:
				continue
			var piece := Piece.new()
			piece.old = stroke
			piece.body = body
			piece.goal = i if body == next else -1
			piece.start = body.plate * stroke.transform
			piece.at = piece.start * stroke.mesh.get_aabb().get_center()
			piece.half = piece.start.basis * Strokes.axis(stroke.mesh)
			_pieces.append(piece)
	_match()
	for body in bodies:
		for stroke in body.strokes:
			stroke.hide()
	for stroke in next.strokes:
		stroke.hide()
	var middle := Vector3.ZERO
	for home in next.homes:
		middle += home.origin / next.homes.size()
	for piece in _pieces:
		piece.land = lerpf(FIRST, LAST, piece.goal / float(next.strokes.size() - 1)) - (0.0 if piece.whole else 0.015)
		piece.leave = maxf(0.0, piece.land - TIME)
		var home := next.homes[piece.goal]
		var way := (piece.at + home * next.strokes[piece.goal].mesh.get_aabb().get_center()) * 0.5 - middle
		var out := home.basis.z.normalized()
		way = way.slide(out)
		way = way.normalized() if way.length() > 0.1 else Vector3.UP
		piece.bow = out * 0.5 + way * 1.1 + out.cross(way) * 0.9
		piece.spin = PI if piece.goal % 2 else -PI


# Each new stroke takes the closest old one. What is left over splits or joins.
func _match() -> void:
	var pairs: Array[Vector3] = [] # Cost, piece, goal.
	var goals: Array[Vector3] = []
	var halves: Array[Vector3] = []
	for j in _next.strokes.size():
		var mesh := _next.strokes[j].mesh
		goals.append(_next.homes[j] * mesh.get_aabb().get_center())
		halves.append(_next.homes[j].basis * Strokes.axis(mesh))
	var taken := {}
	for piece in _pieces:
		if piece.goal >= 0: # It turns back.
			taken[piece.goal] = true
	var count := _pieces.size()
	for i in count:
		var from := _pieces[i]
		for j in goals.size():
			var angle := from.half.angle_to(halves[j])
			var cost := from.at.distance_to(goals[j]) + 0.5 * minf(angle, PI - angle) \
				+ 0.5 * absf(log(from.half.length() / halves[j].length()))
			pairs.append(Vector3(cost, i, j))
	pairs.sort()
	for pair in pairs:
		var piece := _pieces[int(pair.y)]
		if piece.goal < 0 and not taken.has(int(pair.z)):
			piece.goal = int(pair.z)
			taken[piece.goal] = true
	var split := {}
	for pair in pairs:
		var from := _pieces[int(pair.y)]
		var goal := int(pair.z)
		if from.goal < 0:
			from.goal = goal
			from.whole = false
		elif not taken.has(goal) and not split.has(from) and taken.size() < _next.strokes.size():
			taken[goal] = true
			split[from] = true
			var part := Piece.new()
			part.body = from.body
			part.start = from.start
			part.half = from.half * 0.5
			part.at = from.at + part.half
			part.goal = goal
			_pieces.append(part)
	for from: Piece in split:
		from.half *= 0.5
		from.at -= from.half


## False when every stroke is in its place and the last light has gone.
func step(delta: float) -> bool:
	clock += delta
	var pilot := (get_parent() as Node3D).global_transform
	var locks := {} # Each plate once.
	for k in _pieces.size():
		var piece := _pieces[k]
		var fresh := _next.strokes[piece.goal]
		var home := _next.homes[piece.goal]
		var axis := Strokes.axis(fresh.mesh)
		var middle := fresh.mesh.get_aabb().get_center()
		var out := home.basis.z.normalized()
		var goal := home * middle
		var half := home.basis * axis
		if half.dot(piece.half) < 0.0:
			half = -half
		var t := clampf((clock - piece.leave) / (piece.land - piece.leave), 0.0, 1.0)
		var way := t * t * (2.2 - 1.2 * t)
		var from := piece.at + out * 0.16 * smoothstep(0.0, LOOSE, clock)
		var bend := (from + goal) * 0.5 + piece.bow * clampf(from.distance_to(goal), 0.6, 1.2)
		var at := from.lerp(bend, way).lerp(bend.lerp(goal, way), way)
		var turn := Quaternion(piece.half.normalized(), half.normalized())
		var length := lerpf(piece.half.length(), half.length(), way)
		var fade := 1.0
		if t >= 1.0:
			var since := clock - piece.land
			if not piece.landed:
				piece.landed = true
				if piece.whole:
					spray(Stage.JADE, pilot * goal, 3.2, 0.26, 5, out)
			var jolt := pow(maxf(0.0, 1.0 - since / JOLT), 2.0)
			if piece.whole:
				at = goal - out * 0.04 * jolt
				var big := 1.0 + 0.14 * jolt
				_put(fresh, _next, Transform3D(home.basis * big, at - home.basis * middle * big), locks)
			fade = maxf(0.0, 1.0 - since / GLOW)
			if piece.old:
				_release(piece)
		elif piece.old and (way < CHANGE or not piece.whole):
			var axis_old := Strokes.axis(piece.old.mesh)
			var form := Basis(out, piece.spin * way) * Basis(Quaternion.IDENTITY.slerp(turn, way)) * piece.start.basis \
				* _stretch(axis_old, length / (piece.start.basis * axis_old).length())
			_put(piece.old, piece.body, Transform3D(form, at - form * piece.old.mesh.get_aabb().get_center()), locks)
		else:
			if piece.old and piece.old != fresh:
				_release(piece)
			var form := Basis(out, piece.spin * (way - 1.0)) * Basis(turn.inverse().slerp(Quaternion.IDENTITY, way)) * home.basis * _stretch(axis, length / half.length())
			_put(fresh, _next, Transform3D(form, at - form * middle), locks)
		var tail := maxf(0.0, maxf(way - 0.8, 1.0 - 3.0 * fade))
		var light := fade * smoothstep(0.0, 0.1, way)
		multimesh.set_instance_transform(k, Transform3D(pilot * from, pilot * bend, pilot * goal, Vector3(way, tail, light)))
		var along := Basis(out, piece.spin * way) * (Quaternion.IDENTITY.slerp(turn, way) * piece.half.normalized()) * length * 1.04
		var lift := out * 0.12
		light = fade * fade * (1.0 if t >= 1.0 else 0.25 * smoothstep(0.0, LOOSE, clock))
		multimesh.set_instance_transform(k + COUNT, Transform3D(pilot * (at - along + lift), pilot * (at + lift), pilot * (at + along + lift), Vector3(1.0, 0.0, -light)))
	if clock < LAST + GLOW:
		return true
	for piece in _pieces:
		piece.old = null
	return false


func uses(body: Body) -> bool:
	return _pieces.any(func(piece: Piece) -> bool: return piece.old != null and piece.body == body)


## Like that of the stage, but without a random number: the dice of the run must not notice a change.
func spray(tint: int, at: Vector3, speed: float, life: float, count: int, aim: Vector3) -> void:
	var stage := Stage.of(self)
	stage._sparks.put(Vector3(speed, stage.now, life), Vector3(count, tint, fposmod(at.x + clock, 1.0)), aim, at)


func _release(piece: Piece) -> void:
	if piece.body != _next or not piece.whole:
		piece.old.hide()
	piece.old = null


func _put(stroke: MeshInstance3D, body: Body, place: Transform3D, locks: Dictionary) -> void:
	if not locks.has(body):
		locks[body] = body.plate.affine_inverse()
	stroke.transform = locks[body] * place
	stroke.show()


static func _stretch(axis: Vector3, size: float) -> Basis:
	var a := axis.normalized()
	var more := a * (clampf(size, 0.4, 1.8) - 1.0)
	return Basis(Vector3.RIGHT + a.x * more, Vector3.UP + a.y * more, Vector3.BACK + a.z * more)
