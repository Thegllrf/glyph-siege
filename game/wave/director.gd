extends Node3D

signal enemy_down
signal player_hit(amount: int)
signal spawned(body: Node3D, glyph: String)

const Drone := preload("res://wave/drone.gd")
const EDGE := 14.0
const BEATS := [0.92, 0.88, 0.80]
const GOLDEN_ANGLE := 2.39996323

@export_range(1, 100) var max_alive := 60

var _pilot: Node3D
var _duration := 0.0
var _elapsed := 0.0
var _next_beat := 0.0
var _beat := 0
var _angle := 0.0
var _swarm: Array[Drone] = []
var _separation_timer := 0.0

func start(player: Node3D, duration: int) -> void:
	for child in get_children():
		if child is Drone:
			child.retire()
			child.queue_free()
	_swarm.clear()
	_pilot = player
	_duration = duration
	_elapsed = 0.0
	_beat = 0
	_next_beat = 1.15
	_separation_timer = 0.0
	_angle = randf_range(0.0, TAU)
	for i in mini(max_alive, 8):
		_spawn(_angle + TAU * i / 8.0, 6.5 + (i % 3) * 1.65, false)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_pilot) or _elapsed >= _duration:
		return
	_elapsed += delta
	if _elapsed >= _duration:
		return
	if _elapsed >= _next_beat:
		_emit_wave()
	_separation_timer -= delta
	if _separation_timer <= 0:
		_separate()
		_separation_timer = 0.08
	# A signal receiver can kill, pause or remove a unit during this step.
	for drone in _swarm.duplicate():
		if is_instance_valid(drone) and drone.alive and not get_tree().paused:
			drone.advance(delta, _pilot.global_position)

func _emit_wave() -> void:
	var stage := mini(2, int(_elapsed / 60.0))
	var local_time := fmod(_elapsed, 60.0)
	# Brief volleys from the same direction reward lining up piercing shots.
	var count := 2 + int(_beat % 3 == 0) + int(local_time > 40.0 or stage > 1)
	if _beat % 9 == 8:
		count += 3
	_angle += GOLDEN_ANGLE
	for i in count:
		if _swarm.size() >= max_alive:
			break
		var flank := PI if i >= 2 else 0.0
		var knife := stage > 0 and i == 0 and _beat % (5 - stage) == 0
		var elite := stage > 0 and i == 1 and _beat % 14 == 0
		_spawn(_angle + flank + randf_range(-0.28, 0.28), 8.0 + (i % 2) * 2.1, knife, elite)
	_next_beat = _elapsed + BEATS[stage]
	_beat += 1

func _spawn(angle: float, distance: float, knife: bool, elite := false) -> void:
	var origin := _pilot.global_position
	origin.y = 0.0
	var point := origin + Vector3(cos(angle), 0, sin(angle)) * distance
	# At an edge, reflect the spawn direction instead of spawning on the player.
	if absf(point.x) > EDGE:
		point.x = origin.x - (point.x - origin.x)
	if absf(point.z) > EDGE:
		point.z = origin.z - (point.z - origin.z)
	var drone := Drone.new()
	add_child(drone)
	drone.global_position = point
	drone.destroyed.connect(_on_destroyed.bind(drone))
	drone.contact.connect(_on_contact)
	var speed := randf_range(1.45, 2.15) + _elapsed * 0.006
	drone.deploy(knife, speed, elite)
	_swarm.append(drone)
	spawned.emit(drone, "甲" if elite else ("刀" if knife else "口"))

func _on_destroyed(drone: Drone) -> void:
	if _swarm.has(drone):
		_swarm.erase(drone)
		enemy_down.emit()

func _on_contact() -> void:
	player_hit.emit(1)

func _separate() -> void:
	for drone in _swarm:
		drone.steering = Vector3.ZERO
	for i in _swarm.size():
		var a := _swarm[i]
		for j in range(i):
			var b := _swarm[j]
			var diff := a.position - b.position
			# Oblique projection compresses depth. Leave more space between rows.
			diff.z *= 0.79
			var dist_sq := diff.length_squared()
			if dist_sq > 1.60 * 1.60:
				continue
			var push := Vector3.RIGHT if dist_sq < 0.00001 else diff.normalized()
			push *= (1.60 - sqrt(dist_sq)) * 2.8
			a.steering += push
			b.steering -= push
