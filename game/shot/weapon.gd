extends Node3D
## Immediate XZ hit resolution. The volley is cosmetic and never applies damage.

signal impact(point: Vector3, piercing: bool)
signal discharged(piercing: bool)
signal exploded(radius: float)
signal countered(point: Vector3)
signal landed(target: Node3D, dealt: int) # After the hit, so the target may be down.

const RANGE := 16.0
const HALF_WIDTH := 0.55
const WIDE_BEAM := 1.1 # As wide as the sword wave looks.
const BURST_RADIUS := 2.0
## Closer hits do not explode, so the cannon cannot clear a ring of enemies
## around a player who stands still.
const MIN_BLAST := 2.75
## 象 stamps: everything around it is hit, however many.
const STAMP := 3.2
const HARD_STAMP := 4.2
const THROW := 1.5 # Metres that every third empowered stamp throws the survivors back.
const PUSH := 0.6 # The other stamps.
const THROW_TIME := 0.16
const LEAN := 0.6 # Aimed by hand, 象 stamps so far in front of itself, in metres.
## Aimed by hand, a shot that would hit nobody turns to the enemy beside its way, up to this angle, and the
## shell of 炮 reaches for the one who stands at most so many metres outside its ring. No hand is as quick as
## the automatic.
const MAGNET := deg_to_rad(12.0)
const PULL := 1.5
const BITE := 0.3 # So far inside the ring that one is then.
const Aim := preload("res://aim/aim.gd")
const Board := preload("res://wave/board.gd")
const Volley := preload("res://shot/volley.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const Elements := preload("res://phases/elements.gd")
const Numbers := preload("res://feel/numbers.gd")
const MUZZLE := Vector3.UP * 1.25
const HIT_HEIGHT := Vector3.UP * 0.8

## A share of a point is the chance of a whole one: 2.35 is 2, and 3 in 35% of the hits.
@export var damage := 1.0
var span := RANGE # How far 車, 馬 and 炮 reach. The short modes of trial/ make them fight closer.
var crit := 0.0 # Chance of double damage.
var pierce := 0 # More targets for each shot.
var crowd := false # The ten rounds: every volley of 馬 goes through one more enemy.
var blast := 0.0 # Added share of the explosion's radius.
var counter := 0.0 # Added share of damage with the countering element.
var element := "" # The tuned one of the 五行.
var edge := 2.0 # Factor on the damage to an enemy of the countered element.
var dyes: Array = [] # Elements in whose colours the shots are drawn, one after the other. Only for the picture.
var _glyph := "馬"
var _upgraded := false
var _shots := 0
var _thrown: Array[Array] = [] # Enemy, speed, seconds left.


func configure(glyph: String) -> void:
	match glyph:
		"車", "光": _glyph = "車"
		"炮", "火": _glyph = "炮"
		"象": _glyph = "象"
		_: _glyph = "馬" # Includes 弓 and the original unconfigured loadout.
	_upgraded = false
	_shots = 0


func upgrade() -> void:
	if _upgraded:
		return
	_upgraded = true
	_shots = 0


## How far away the nearest enemy may be for the next shot.
func reach() -> float:
	if _glyph != "象":
		return span
	# Its hits have no limit that `pierce` could raise, so the ring grows instead.
	return (HARD_STAMP if _upgraded else STAMP) * (1.0 + blast + 0.05 * pierce)


## Aimed by hand: where the shot really goes when the player points there.
func guide(origin: Vector3, way: Vector3) -> Vector3:
	if _glyph == "象":
		return way
	if _glyph == "炮" and Aim.far > 0.0:
		return ((_spot(origin, way) - origin) * Vector3(1, 0, 1)).normalized()
	var best := way
	var least := cos(MAGNET)
	var side := way.cross(Vector3.UP)
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion():
			continue
		var offset: Vector3 = (mob.global_position - origin) * Vector3(1, 0, 1)
		var along := offset.dot(way)
		if along <= 0.0 or along > span:
			continue
		if absf(offset.dot(side)) <= maxf(_lane(), _girth(mob)):
			return way
		if along > least * offset.length():
			least = along / offset.length()
			best = offset.normalized()
	return best


## What a shot aimed by hand hits, for aim/reach.gd: a lane of this length and half width, or a ring.
func mark(origin: Vector3, way: Vector3) -> Dictionary:
	match _glyph:
		"象": return {"length": 0.0, "wide": 0.0, "radius": reach(), "center": origin + way * LEAN}
		"炮" when Aim.far > 0.0: return {"length": origin.distance_to(_spot(origin, way)), "wide": 0.0, "radius": _burst_radius(_upgraded), "center": _spot(origin, way)}
	return {"length": span, "wide": _lane(), "radius": 0.0, "center": origin}


## Half the width of what the shots of 車 and 馬 hit.
func _lane() -> float:
	return WIDE_BEAM if _upgraded and _glyph == "車" else HALF_WIDTH


## Where the shell of 炮 aimed by hand bursts. It cannot come down closer than it can explode.
func _spot(origin: Vector3, way: Vector3) -> Vector3:
	var spot := origin + way * clampf(Aim.far, MIN_BLAST, span)
	var radius := _burst_radius(_upgraded)
	var nearest: Node3D
	var least := radius + PULL
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if mob is Node3D and not mob.is_queued_for_deletion():
			var gap := sqrt(_distance_sq(spot, mob)) - _girth(mob)
			if gap <= radius:
				return spot
			if gap < least:
				least = gap
				nearest = mob
	if not nearest:
		return spot
	spot += ((nearest.global_position - spot) * Vector3(1, 0, 1)).normalized() * (least - radius + BITE)
	var offset := (spot - origin) * Vector3(1, 0, 1)
	return origin + offset.normalized() * clampf(offset.length(), MIN_BLAST, span)


func _burst_radius(powered: bool) -> float:
	return (3.25 if powered else 2.25) * (1.0 + blast)


## muzzle: the tip of the blade or barrel, only for the picture. blade: the one that swings, -1 left, 1 right.
func shoot(origin: Vector3, direction: Vector3, muzzle := Vector3.INF, blade := 0) -> void:
	var aim := Vector3(direction.x, 0.0, direction.z).normalized()
	if aim == Vector3.ZERO:
		return
	_shots += 1
	# Evolution may occur synchronously in take_hit. Resolve this entire shot
	# with the loadout that fired it.
	var powered := _upgraded
	if _glyph == "象":
		_stamp(origin, powered and _shots % 3 == 0, aim * LEAN if Aim.manual else Vector3.ZERO)
		return
	if _glyph == "炮" and Aim.manual and Aim.far > 0.0:
		_lob(origin, aim, powered, muzzle, blade)
		return
	var laser := _glyph == "車"
	var cannon := _glyph == "炮"
	var piercing := laser or (not cannon and powered and _shots % 3 == 0)
	var volley := _volley(_glyph, powered, piercing)
	discharged.emit(piercing)
	var hits_left := 3 if piercing else 1
	if crowd and not cannon:
		hits_left += 1
	var half_width := HALF_WIDTH
	if laser:
		hits_left = 4 if powered else 2
		half_width = WIDE_BEAM if powered else HALF_WIDTH
	if not cannon:
		hits_left += pierce
	var targets: Array[Node3D] = []
	var side := aim.cross(Vector3.UP)
	origin.y = 0.0
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion() or not mob.has_method(&"take_hit"):
			continue
		var offset: Vector3 = mob.global_position - origin
		var along := offset.dot(aim)
		if along < 0.0 or along > span or absf(offset.dot(side)) > maxf(half_width, _girth(mob)):
			continue
		targets.append(mob)
	targets.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.dot(aim) < b.global_position.dot(aim)
	)

	var end := origin + aim * span
	for target in targets:
		# A prior hit can remove several enemies synchronously.
		if not is_instance_valid(target) or target.is_queued_for_deletion() or not target.is_in_group(&"mobs"):
			continue
		var point := target.global_position
		point.y = 0.0
		var direct_id := target.get_instance_id()
		_strike(target, volley)
		volley.hit(point + HIT_HEIGHT)
		impact.emit(point + HIT_HEIGHT, piercing)
		if cannon and point.distance_to(origin) >= MIN_BLAST:
			_blast(point, direct_id, powered, volley)
		hits_left -= 1
		if hits_left == 0:
			end = origin + aim * (point - origin).dot(aim) if laser else point
			break
	volley.fire(origin + MUZZLE, end + HIT_HEIGHT, muzzle, blade)


## The next shot is a third one of 象, which throws the survivors back.
func braces() -> bool:
	return _glyph == "象" and _upgraded and _shots % 3 == 2


## The shell of 炮 aimed by hand flies over everybody and bursts at the place that is meant. It hits as many as
## the one that bursts at the first enemy.
func _lob(origin: Vector3, aim: Vector3, powered: bool, muzzle: Vector3, blade: int) -> void:
	var volley := _volley(_glyph, powered, false)
	discharged.emit(false)
	origin.y = 0.0
	var place := _spot(origin, aim)
	_blast(place, 0, powered, volley, 1)
	volley.fire(origin + MUZZLE, place + HIT_HEIGHT, muzzle, blade)


func _stamp(center: Vector3, throws: bool, lean: Vector3) -> void:
	center.y = 0.0
	var body := center
	center += lean
	var radius := reach()
	var volley := _volley(_glyph, _upgraded, throws)
	discharged.emit(throws)
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion() or not mob.has_method(&"take_hit"):
			continue
		# A prior hit can remove several enemies synchronously.
		if not mob.is_in_group(&"mobs") or _distance_sq(center, mob) > pow(radius + _girth(mob), 2.0):
			continue
		var point: Vector3 = mob.global_position
		_strike(mob, volley)
		volley.hit(point + HIT_HEIGHT)
		impact.emit(point + HIT_HEIGHT, throws)
		if mob.is_in_group(&"mobs") and not &"GIRTH" in mob:
			var away := (point - body) * Vector3(1, 0, 1) # Never towards the mech.
			_thrown.append([mob, (away.normalized() if away else Vector3.RIGHT) * (THROW if throws else PUSH) / THROW_TIME, THROW_TIME])
	volley.stamp(center, radius)
	exploded.emit(radius)


func _physics_process(delta: float) -> void:
	for flight in _thrown:
		var mob: Variant = flight[0]
		if is_instance_valid(mob) and mob.is_in_group(&"mobs"):
			var to: Vector3 = mob.position + flight[1] * minf(delta, flight[2])
			mob.position = Vector3(clampf(to.x, -Board.edge, Board.edge), to.y, clampf(to.z, -Board.edge, Board.edge))
		flight[2] -= delta
	_thrown = _thrown.filter(func(flight: Array) -> bool: return flight[2] > 0.0)


func _blast(center: Vector3, direct_id: int, powered: bool, volley: Volley, more := 0) -> void:
	var radius := _burst_radius(powered)
	var remaining := (7 if powered else 4) + pierce + more
	var nearby: Array[Node3D] = []
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.get_instance_id() == direct_id or not mob.has_method(&"take_hit"):
			continue
		if _distance_sq(center, mob) <= pow(radius + _girth(mob), 2.0):
			nearby.append(mob)
	nearby.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return _distance_sq(center, a) < _distance_sq(center, b)
	)
	for victim in nearby:
		if not is_instance_valid(victim) or victim.is_queued_for_deletion() or not victim.is_in_group(&"mobs"):
			continue
		var point := victim.global_position + HIT_HEIGHT
		_strike(victim, volley)
		impact.emit(point, false)
		volley.hit(point, true)
		remaining -= 1
		if remaining == 0:
			break
	volley.detonate(center, radius)
	exploded.emit(radius)


func _volley(glyph: String, powered: bool, piercing: bool) -> Volley:
	var volley := Volley.new(glyph, powered, piercing)
	volley.dye = dyes[_shots % dyes.size()] + 1 if dyes else 0
	add_child(volley)
	return volley


func _strike(target: Node3D, volley: Volley) -> void:
	var kind: Variant = target.get(&"element")
	var amount := _whole(damage)
	var mark := Numbers.PLAIN
	if crit > 0.0 and randf() < crit:
		amount *= 2
		mark = Numbers.CRIT
		volley.critical(target.global_position + HIT_HEIGHT)
	var dealt := amount
	if kind and Wuxing.COUNTERS.get(element) == kind:
		dealt = _whole(amount * edge * (1.0 + counter))
		if mark == Numbers.PLAIN:
			mark = Numbers.COUNTER
		countered.emit(target.global_position + HIT_HEIGHT)
		volley.counter(target.global_position + HIT_HEIGHT, Elements.COLORS[Elements.GLYPHS.find(element)])
	Numbers.tell(target, dealt, mark)
	target.call(&"take_hit", dealt)
	landed.emit(target, dealt)


func _whole(amount: float) -> int:
	var least := floori(amount + 0.0001)
	return least + int(amount - least > 0.001 and randf() < amount - least)


## An explosion that costs no shot: a destroyed enemy, or the mech that strikes back when it is hit.
func burst(center: Vector3, radius := BURST_RADIUS, amount := 1) -> void:
	var volley := _volley("炮", false, false)
	for mob in get_tree().get_nodes_in_group(&"mobs"):
		if mob is Node3D and mob.has_method(&"take_hit") and _distance_sq(center, mob) <= radius * radius:
			Numbers.tell(mob, amount)
			mob.call(&"take_hit", amount)
	volley.detonate(center, radius)


## Half width of a body that is too large to be hit only at its centre.
func _girth(mob: Node3D) -> float:
	return mob.GIRTH if &"GIRTH" in mob else 0.0


func _distance_sq(center: Vector3, target: Node3D) -> float:
	var offset := target.global_position - center
	return offset.x * offset.x + offset.z * offset.z
