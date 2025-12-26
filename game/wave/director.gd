extends Node3D

signal enemy_down
signal player_hit(amount: int)
signal spawned(body: Node3D, glyph: String)
signal rare_arrived(body: Node3D, glyph: String, number: int)
signal rare_left(glyph: String, killed: bool, location: Vector3)
signal drill_ended(cleared: bool)
signal keep_hit(amount: int)

const Drone := preload("res://wave/drone.gd")
const Encounters := preload("res://wave/encounters.gd")
const Rare := preload("res://specials/rare.gd")
const EDGE := 14.0
const BEATS := [0.92, 0.88, 0.80]
const GOLDEN_ANGLE := 2.39996323
# With a core, by round. The beats are slower than above because every leak costs core health.
const SIEGE_BEATS := [1.1, 1.4, 1.25]
const SIEGE_SHARE := [0.4, 0.65, 0.7]  # The part of the 口 that walks to the core.
const MARCH_PACE := 1.4
const LANE_SPREAD := 0.16
const LANE_BEATS := 6
# A quiet start, so that the first form is seen before the evolution at eight kills.
const SIEGE_SQUAD := 2
const SIEGE_WARMUP := 6
const PLAYER_GAP := 7.0
# From round 2 part of the 口 belongs to one of the 五行. The element changes with the lane,
# so that tuning once answers a whole group.
const Wuxing := preload("res://wuxing/wuxing.gd")
const SIEGE_KIN := [0.0, 0.4, 0.55]
const KIN_HEALTH := [1, 2, 3]
const KIN_ELITES := {"炎": 6, "森": 6}

@export_range(1, 100) var max_alive := 60

var _pilot: Node3D
var _duration := 0.0
var _elapsed := 0.0
var _next_beat := 0.0
var _beat := 0
var _angle := 0.0
var _swarm: Array[Drone] = []
var _separation_timer := 0.0
var _lane := 0.0
var _owed := 0.0
var _marched := 0
var _kin := 0
var _kin_owed := 0.0
var schedule := Encounters.new()
var rare: Node3D
var keep: Node3D  # The core, set before start. Without one everything hunts the player.

func start(player: Node3D, duration: int) -> void:
	clear_rare()
	schedule.begin(duration)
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
	_owed = 0.0
	_marched = 0
	_kin_owed = 0.0
	if is_instance_valid(keep):
		_kin = randi() % Wuxing.ELEMENTS.size()
	if schedule.drill:
		return
	for i in mini(max_alive, SIEGE_SQUAD if is_instance_valid(keep) else 8):
		_spawn(_angle + TAU * i / 8.0, 6.5 + (i % 3) * 1.65, false)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_pilot) or _elapsed >= _duration:
		return
	_elapsed += delta
	if _elapsed >= _duration:
		return
	if not schedule.ended:
		var next := schedule.poll(_elapsed, _swarm.size() < max_alive)
		if not next.is_empty():
			_spawn_rare(next)
		elif schedule.drill and schedule.ended:
			drill_ended.emit(schedule.defeated == Encounters.ROSTER.size())
	if schedule.drill:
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
			drone.advance(delta, _heading(drone), _pilot.global_position)

# End of a round. The rare one leaves as if it had escaped, so its panel closes too.
func halt() -> void:
	for drone in _swarm:
		drone.withdraw()
	_swarm.clear()
	if is_instance_valid(rare):
		var unit := rare
		unit.retire()
		_depart(unit, false)
		unit.queue_free()
	_next_beat = _elapsed + 1.5

func _heading(drone: Drone) -> Vector3:
	var prey := _pilot.global_position
	if not is_instance_valid(keep):
		return prey
	var core := keep.global_position
	if drone.quarry == keep:
		return core + drone.berth
	# Hunters walk around the core. A 刀 needs its true line for the dash.
	var path := prey - drone.global_position
	var along := (core - drone.global_position).dot(path) / maxf(path.length_squared(), 0.01)
	var side := drone.global_position + path * along - core
	var room: float = keep.RADIUS + 0.9
	if drone.is_knife() or along <= 0 or along >= 1 or side.length() > room:
		return prey
	return core + (side if side.length() > 0.01 else path.cross(Vector3.UP)).normalized() * room

func _emit_wave() -> void:
	var stage := mini(2, int(_elapsed / 60.0))
	var local_time := fmod(_elapsed, 60.0)
	# Brief volleys from the same direction reward lining up piercing shots.
	var count := 2 + int(_beat % 3 == 0) + int(local_time > 40.0 or stage > 1)
	if _beat % 9 == 8:
		count += 3
	if is_instance_valid(keep) and _beat < SIEGE_WARMUP:
		count = 1
	_angle += GOLDEN_ANGLE
	if _beat % LANE_BEATS == 0:
		_lane = _angle
		_kin += 1
	for i in count:
		if _swarm.size() + int(is_instance_valid(rare)) >= max_alive:
			break
		var flank := PI if i >= 2 else 0.0
		var knife := stage > 0 and i == 0 and _beat % (5 - stage) == 0
		var elite := stage > 0 and i == 1 and _beat % 14 == 0
		if is_instance_valid(keep) and not knife and _marches(stage, elite):
			_spawn_marcher(stage, elite)
			continue
		_spawn(_angle + flank + randf_range(-0.28, 0.28), 8.0 + (i % 2) * 2.1, knife, elite)
	_next_beat = _elapsed + (SIEGE_BEATS if is_instance_valid(keep) else BEATS)[stage]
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
	_deploy(point, knife, elite)

func _marches(stage: int, elite: bool) -> bool:
	if elite:
		return true
	_owed += SIEGE_SHARE[stage]
	if _owed < 1.0:
		return false
	_owed -= 1.0
	return true

# Core-bound units enter at the edge of the board. The lane holds for a few beats so that
# the player can read it and step in; the last round opens a second one.
func _spawn_marcher(stage: int, elite: bool) -> void:
	_marched += 1
	var angle := _lane + randf_range(-LANE_SPREAD, LANE_SPREAD)
	if stage > 1 and _marched % 2 == 0:
		angle += PI * 0.6
	var point := _edge_point(angle)
	if point.distance_to(_pilot.global_position) < PLAYER_GAP:
		angle += PI
		point = _edge_point(angle)
	# Fan out over the near side of the ring instead of queueing on one spot.
	var fan := (fmod(_marched * 0.618, 1.0) - 0.5) * 2.4
	_deploy(point, false, elite, angle + fan)

func _edge_point(angle: float) -> Vector3:
	var axis := Vector3(cos(angle), 0, sin(angle))
	return axis * EDGE / maxf(absf(axis.x), absf(axis.z))

func _deploy(point: Vector3, knife: bool, elite: bool, berth := INF) -> void:
	var drone := Drone.new()
	add_child(drone)
	drone.global_position = point
	drone.destroyed.connect(_on_destroyed.bind(drone))
	drone.contact.connect(_on_contact)
	drone.quarry = _pilot
	var speed := randf_range(1.45, 2.15) + _elapsed * 0.006
	if is_finite(berth):
		drone.besiege(keep, keep.RADIUS, berth)
		drone.strike.connect(keep_hit.emit)
		speed *= MARCH_PACE
	drone.deploy(knife, speed, elite)
	var glyph := "甲" if elite else ("刀" if knife else "口")
	if is_instance_valid(keep) and not knife:
		glyph = _attune(drone, glyph)
	_swarm.append(drone)
	spawned.emit(drone, glyph)

func _attune(drone: Drone, glyph: String) -> String:
	var stage := mini(2, int(_elapsed / 60.0))
	if stage == 0:
		return glyph
	if glyph == "甲":
		var name: String = KIN_ELITES.keys()[_beat % 2]
		drone.attune(Wuxing.element_of(name), KIN_ELITES[name])
		return name
	_kin_owed += SIEGE_KIN[stage]
	if _kin_owed < 1.0:
		return glyph
	_kin_owed -= 1.0
	var kind: String = Wuxing.ELEMENTS[_kin % Wuxing.ELEMENTS.size()]
	drone.attune(kind, KIN_HEALTH[stage])
	return kind

func _on_destroyed(drone: Drone) -> void:
	if _swarm.has(drone):
		_swarm.erase(drone)
		enemy_down.emit()

func _on_contact() -> void:
	player_hit.emit(1)

func _spawn_rare(glyph: String) -> void:
	# Spawn toward the interior and away from the top HUD, even at corners.
	var here := _pilot.global_position
	var side := -1.0 if here.x > 0 else 1.0
	var depth := 1.0 if here.z < -4.5 else -1.0
	var delta := Vector3(side * 5.2, 0, depth * 2.9)
	if schedule.drill:
		delta *= 0.83
	rare = Rare.new()
	add_child(rare)
	rare.global_position = here + delta
	rare.destroyed.connect(_depart.bind(rare,true))
	rare.escaped.connect(_depart.bind(rare,false))
	rare.contact.connect(_on_contact)
	rare_arrived.emit(rare,glyph,schedule.index)
	rare.deploy(glyph,_pilot)


func _depart(unit: Node3D, killed: bool) -> void:
	if unit != rare or schedule.active.is_empty():
		return
	var original := schedule.active
	rare = null
	schedule.depart(_elapsed,killed)
	if killed:
		enemy_down.emit()
	rare_left.emit(original,killed,unit.global_position)
	# A final kill counts even when the debrief delay would extend past 30 s.
	if schedule.drill and schedule.index == Encounters.ROSTER.size() and schedule.next_at > _duration - 0.1:
		schedule.ended = true
		drill_ended.emit(schedule.defeated == Encounters.ROSTER.size())


func clear_rare() -> void:
	if is_instance_valid(rare):
		var unit := rare
		rare = null
		unit.retire()
		unit.queue_free()
	schedule.ended = true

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

func begin_round(number: int, _seconds: float) -> void:
	_elapsed = [0.0, 60.0, 120.0][mini(2, number / 4)]
	_next_beat = _elapsed
	max_alive = 120

func add_foe(foe: Node3D) -> void:
	add_child(foe)
