extends Node
## One trigger pull. Collects what the weapon reports and passes it to the shared stage, which draws
## and times everything. Cosmetic only: it never applies damage. Leaves after one unpaused frame.

enum Type { BURST, LASER, CANNON, STAMP }
const Stage := preload("res://fx/stage.gd")
const Elements := preload("res://phases/elements.gd")
const TINT := [Color("ffb648"), Color("3df5d8"), Color("ff7a2a"), Color("7df09a")]
const FLIGHT := Vector2(0.075, 0.145) # Seconds of a sword wave for no distance and for the whole range.
const REACH := 16.0
const FADE := 0.13 # As in flare.gdshader.
const WIDTH := Vector2(0.55, 1.1) # Half width of the wave: what the shot hits, plain and empowered.
const SHOULDER := 0.95 # The blade is this far beside the middle of the mech.
const CUT := Vector2(0.83, -0.56) # Outwards and up: how a cut to the front goes, as in glyph/factory.gd.
const DART_SPEED := 95.0 # Metres a second, as in flare.gdshader.
const CLEAR := 1.6 # Metres in front of the middle of the mech.
const BEATS := [0.0, 0.04, 0.115, 0.155] # Two and two, like hooves.
const FUSE := 0.12 # The shell of 炮 lands now, as in flare.gdshader. The weapon reports the explosion first.

var dye := 0 # 0 the colours of the weapon, 1 to 5 those of an element.
var _type: Type
var _boost: bool
var _hits: Array[Vector3] = []
var _splash: Array[Vector3] = []
var _marks: Array[Callable] = []
var _center := Vector3.INF


func _init(glyph: String, powered: bool, piercing: bool) -> void:
	_type = {"車": Type.LASER, "炮": Type.CANNON, "象": Type.STAMP}.get(glyph, Type.BURST)
	_boost = powered if _type in [Type.LASER, Type.CANNON] else piercing


func hit(point: Vector3, secondary := false) -> void:
	(_splash if secondary else _hits).append(point)


## Optional: a hit with double damage, and one with the countering element in its colour.
## Call them before `fire`, like `hit`.
func critical(point: Vector3) -> void:
	_marks.append(func(stage: Stage, delay: float, from: Vector3) -> void:
		var room := stage.room(&"mark")
		var size := room * clampf(point.distance_to(from) / 4.0, 0.55, 1.0) # Smaller beside the mech.
		stage.flare(Stage.CRITICAL, point, 1.35 * size, 0.30 * room, Vector3.ZERO, 1.0 - room, delay)
		if room > 0.6:
			stage.spray(Stage.GOLD, point, 9.0, 0.34, 11, Vector3.UP, delay))


func counter(point: Vector3, tint: Color) -> void:
	_marks.append(func(stage: Stage, delay: float, from: Vector3) -> void:
		var room := stage.room(&"mark")
		var size := room * clampf(point.distance_to(from) / 4.0, 0.55, 1.0) # Smaller beside the mech.
		var light := tint.srgb_to_linear()
		stage.flare(Stage.COUNTER, point, 1.30 * size, 0.36 * room, Vector3(light.r, light.g, light.b), 1.0 - room, delay))


func detonate(center: Vector3, radius: float) -> void:
	_center = center
	var stage := _stage()
	var big := radius > 2.6
	stage.decal(Stage.SCORCH, center, radius * 0.85, 1.4, float(big), FUSE)
	stage.decal(Stage.RING, center, radius * 1.111, 0.36, float(big), FUSE)
	stage.flare(Stage.FIREBALL, center + Vector3.UP * 0.75, radius * 0.60, 0.42, Vector3.ZERO, float(big), FUSE)
	for i in 2 if big else 1:
		stage.spray(Stage.EMBER, center + Vector3.UP * 0.4, 9.0 + radius * 3.0, 0.55, 12, Vector3.UP * 0.7, FUSE)
	stage.pulse(center + Vector3.UP * 1.1, _tint(Type.CANNON), 4.5 if big else 3.0, radius * 1.9, 0.22, FUSE)
	stage.dye = 0


## The foot of 象 comes down. Every enemy inside the ring is hit at once.
func stamp(center: Vector3, radius: float) -> void:
	var stage := _stage()
	stage.decal(Stage.QUAKE, center, radius * 1.111, 0.50, float(_boost))
	for i in 3 if _boost else 2:
		stage.spray(Stage.GOLD if i == 1 else Stage.JADE, center + Vector3.UP * 0.2, 6.0 + radius * 2.0, 0.40, 12, Vector3.UP * 0.5)
	stage.pulse(center + Vector3.UP * 0.8, _tint(_type), 4.0 if _boost else 2.8, radius * 1.6, 0.20)
	_hits.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(center) < b.distance_squared_to(center))
	for point: Vector3 in _hits.slice(0, 18): # In a crowd the ring says enough.
		var away := (point - center) * Vector3(1, 0, 1)
		var delay := 0.10 * away.length() / radius
		stage.flare(Stage.STAR, point, 0.95 if _boost else 0.75, 0.20, away, 0.0, delay)
		stage.spray(Stage.JADE, point, 7.0, 0.28, 4, away.normalized() + Vector3.UP * 0.8, delay)
	stage.dye = 0 # The marks keep their own colours.
	for mark in _marks:
		mark.call(stage, 0.05, center + Vector3.UP * 1.25)


## origin: the middle of the mech. muzzle: where the weapon really is, the tip of the swinging blade, the
## barrels or the cannon. side: which blade swings, -1 left and 1 right. Without them 車 changes sides by
## itself and the others begin in front of the mech.
func fire(origin: Vector3, endpoint: Vector3, muzzle := Vector3.INF, side := 0) -> void:
	var stage := _stage()
	var axis := origin.direction_to(endpoint)
	var span := origin.distance_to(endpoint)
	# Begins outside the chassis. Keep a readable short flash at contact range.
	var start := origin + axis * minf(1.05 if _type == Type.CANNON else 0.86, span * 0.35)
	var flash := (start if muzzle == Vector3.INF else muzzle) - stage.mouth
	if muzzle != Vector3.INF and _type != Type.LASER:
		start = muzzle + axis * maxf(0.0, 0.7 - (muzzle - origin).dot(axis)) # Never through the mech itself.
	match _type:
		Type.LASER: _slash(stage, origin, endpoint, axis, muzzle, side)
		Type.CANNON: _shell(stage, start, endpoint, axis, flash, muzzle != Vector3.INF)
		_: _gallop(stage, start, endpoint, axis, flash, origin)
	for point in _splash:
		var away := point - _center if _center != Vector3.INF else axis
		stage.flare(Stage.BLOW, point, 0.80, 0.20, away, 0.0, FUSE)
		stage.spray(Stage.EMBER, point, 6.0, 0.30, 4, away.normalized() * 1.4, FUSE)
	stage.dye = 0 # The marks keep their own colours.
	for mark in _marks:
		mark.call(stage, _delay(span * 0.6), origin)


## When the visible shot has gone this far.
func _delay(distance: float) -> float:
	match _type:
		Type.LASER: return distance / REACH * FLIGHT.y
		Type.CANNON: return FUSE
	return distance / DART_SPEED


## 剑气: a cut beside the mech and the wave that it throws.
func _slash(stage: Stage, origin: Vector3, end: Vector3, axis: Vector3, tip: Vector3, blade: int) -> void:
	stage.swings += 1
	var right := axis.cross(Vector3.UP).normalized()
	var side := float(blade) if blade else (1.0 if stage.swings % 2 else -1.0)
	var lane := SHOULDER * side
	var start := origin + axis * minf(0.55, origin.distance_to(end) * 0.3)
	var arc := origin
	var radius := 1.65 if _boost else 1.4
	if tip != Vector3.INF:
		# From the tip, wherever it is, and within a few metres onto the line that is really hit.
		var reach := tip - origin
		lane = reach.dot(right)
		start = origin + axis * clampf(reach.dot(axis), 0.3, maxf(0.3, origin.distance_to(end) * 0.5))
		start.y = tip.y
		arc.y = lerpf(origin.y, tip.y, 0.6)
		radius = clampf(Vector2(reach.x, reach.z).length(), radius, 2.6)
	# The light follows the blade: its hand, its length and the plane of its cut.
	var look := axis
	var roll := (right * side * CUT.x + Vector3.UP * CUT.y).normalized()
	if tip != Vector3.INF and is_instance_valid(stage.gunner) and stage.gunner.has_method(&"swing"):
		var swing: Array[Vector3] = stage.gunner.swing()
		if swing:
			arc = swing[0]
			look = swing[1]
			roll = swing[2]
			radius = arc.distance_to(tip)
	var flight := lerpf(FLIGHT.x, FLIGHT.y, minf(1.0, start.distance_to(end) / REACH))
	var half := WIDTH.y if _boost else WIDTH.x
	var crossed := _boost and stage.swings % 3 == 0
	stage.streak(Stage.SWING, arc, arc + look, radius, 0.22, _leaning(look, roll))
	stage.streak(Stage.WAVE, start, end, half, flight + FADE, _leaning(axis, roll), 0.0, lane)
	if crossed: # The same from the other side.
		var other := origin + (arc - origin).bounce(right)
		stage.streak(Stage.SWING, other, other + look.bounce(right), radius, 0.22, _leaning(look.bounce(right), roll.bounce(right)))
		stage.streak(Stage.WAVE, start, end, half, flight + FADE, _leaning(axis, roll.bounce(right)), 0.0, -lane)
	for point in _hits:
		var delay := flight * clampf((point - start).dot(axis) / maxf(start.distance_to(end), 0.1), 0.0, 1.0)
		stage.flare(Stage.SLASH, point, 1.25 if _boost else 1.0, 0.28, axis, float(_boost) + float(crossed), delay, side)
		stage.spray(Stage.JADE, point, 10.0, 0.30, 8 if _boost else 5, axis + right * side * 1.2, delay)
	if crossed and _hits:
		stage.pulse(_hits[0], _tint(_type), 2.0, 3.0, 0.16, flight * 0.5)


## As flare.gdshader reads it: how far the cut is turned about the shot, from level to the right, and 10 more with power.
func _leaning(axis: Vector3, cut: Vector3) -> float:
	var right := axis.cross(Vector3.UP).normalized()
	return atan2(cut.dot(right.cross(axis)), cut.dot(right)) + 4.0 + (10.0 if _boost else 0.0)


## Towards the camera the way down from the lance would lead across the character. The darts are first seen
## in front of the mech then, when they would be there.
func _gallop(stage: Stage, lance: Vector3, end: Vector3, axis: Vector3, flash: Vector3, origin: Vector3) -> void:
	var start := lance.lerp(origin + axis * minf(CLEAR, origin.distance_to(end) * 0.5), smoothstep(0.7, 0.95, axis.z))
	var late := lance.distance_to(start) / DART_SPEED
	var side := axis.cross(Vector3.UP).normalized()
	var room := stage.room(&"volley")
	var near := start.distance_to(_hits[0]) if _hits else 4.0
	for i in 4 if room > 0.7 else 2: # In rapid fire the volleys themselves are the rhythm.
		var lane: float = [-0.5, 0.22, -0.22, 0.5][i]
		stage.streak(Stage.DART, start, end, 0.16 if _boost else 0.145, 0.24, near, late + BEATS[i], lane)
		stage.flare(Stage.MUZZLE_DART, flash + side * lane * 0.4, (1.0 if _boost else 0.8) * room, 0.08, axis, 0.0, BEATS[i])
	if _boost:
		stage.streak(Stage.SPEAR, start, end, 0.46 * maxf(room, 0.6), 0.26, near, late)
		stage.flare(Stage.MUZZLE_DART, flash, 1.8 * room, 0.14 * room, axis)
	for point in _hits:
		var delay := late + start.distance_to(point) / DART_SPEED
		stage.flare(Stage.STAR, point, (1.25 if _boost else 1.1) * maxf(room, 0.55), 0.22 * maxf(room, 0.6), axis, 0.0, delay)
		stage.spray(Stage.GOLD, point, 13.0 if _boost else 11.0, 0.32, roundi((12 if _boost else 9) * room), axis * 1.6, delay)
		if not _boost and room > 0.7:
			stage.flare(Stage.STAR, point + side * 0.22, 0.6, 0.16, axis, 0.0, delay + BEATS[2])
	if _boost and _hits and room > 0.7:
		stage.pulse(_hits[0], _tint(_type), 2.2, 3.0, 0.14)


## The gun is raised, most of all towards the camera (LIFT in factory.gd). The shell leaves along it and falls
## on the target. Towards the camera it cannot be seen halfway, or it would cross the character.
func _shell(stage: Stage, start: Vector3, end: Vector3, axis: Vector3, flash: Vector3, raised: bool) -> void:
	var facing := smoothstep(0.0, 0.8, axis.z) if raised else 0.0
	var slope := lerpf(0.10, 1.03, facing) if raised else 0.0
	var way := (end - start).dot(axis)
	var bow := maxf(0.0, (way * slope + start.y - end.y) / 4.0) if raised else 0.0
	var out := (axis + Vector3.UP * slope).normalized()
	stage.flare(Stage.MUZZLE_SHELL, flash, 1.65 if _boost else 1.3, 0.11, out + Vector3.UP * facing)
	stage.spray(Stage.EMBER, start, 7.0, 0.22, 6, out * 1.6)
	if way > 0.5: # Otherwise the long barrel reaches beyond the target.
		stage.flare(Stage.SHELL, start, 1.05 if _boost else 0.85, FUSE + 0.01, end - start, bow, 0.0, 1.0 + facing)
		stage.streak(Stage.SMOKE, start, end, 0.50 if _boost else 0.40, 0.45, facing, 0.0, bow)
	if _center == Vector3.INF: # Too close to explode, or no target.
		for point in _hits:
			stage.flare(Stage.BLOW, point, 1.0, 0.24, axis, 0.0, FUSE)
			stage.spray(Stage.EMBER, point, 9.0, 0.3, 8, axis * 1.4, FUSE)


## The stage, ready to draw in the colour of this shot.
func _stage() -> Stage:
	var stage: Stage = Stage.of(get_parent().get_parent())
	stage.dye = dye
	return stage


func _tint(type: Type) -> Color:
	return Elements.COLORS[dye - 1] if dye else TINT[type]


func _process(_delta: float) -> void:
	queue_free()
