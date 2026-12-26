extends RefCounted
## One part that comes off on a fixed path: thrown up, it falls, turns flat, lies still and sinks.

const GRAVITY := 11.0
const BOUNCE := 0.26
const SINK_TIME := 0.7

var node: MeshInstance3D
var clock: float
## When it touches the board, on the same clock.
var fall: float
var _box: AABB
var _start: Vector3
var _turn: Quaternion
var _spot: Vector3
var _flat: Quaternion
var _throw: float
var _tumble: Vector3
var _sink_at: float


## Both times count from now: when the part lets go and when it starts to sink.
func _init(piece: MeshInstance3D, after: float, sink: float, spot: Vector3, settled: Basis, throw: float, tumble: Vector3) -> void:
	node = piece
	clock = -after
	_sink_at = sink - after
	_throw = throw
	_tumble = tumble
	_box = piece.get_aabb()
	_start = piece.global_position
	_turn = piece.global_basis.get_rotation_quaternion()
	_spot = spot
	_flat = settled.get_rotation_quaternion()
	var drop := maxf(0.05, _start.y - _height(settled))
	fall = (throw + sqrt(throw * throw + 2.0 * GRAVITY * drop)) / GRAVITY


## Height of the origin at which the lowest corner touches the board.
func _height(turned: Basis) -> float:
	var half := _box.size * 0.5
	return absf(turned.x.y) * half.x + absf(turned.y.y) * half.y + absf(turned.z.y) * half.z - (turned * _box.get_center()).y


func advance(delta: float) -> bool:
	clock += delta
	if clock <= 0.0:
		return true
	var t := minf(1.0, clock / (fall + BOUNCE * 0.5))
	var turned := Basis(_tumble.normalized(), _tumble.length() * sin(PI * t)) * Basis(_turn.slerp(_flat, smoothstep(0.0, 1.0, t)))
	var at := _start.lerp(_spot, t)
	at.y = maxf(_start.y + _throw * clock - 0.5 * GRAVITY * clock * clock, _height(turned))
	if clock > fall:
		at.y += 0.14 * sin(PI * minf(1.0, (clock - fall) / BOUNCE))
	var sunk := (clock - _sink_at) / SINK_TIME
	if sunk > 0.0:
		at.y -= sunk * sunk * (_box.size.y + 0.8)
	node.global_transform = Transform3D(turned, at)
	return sunk < 1.0
