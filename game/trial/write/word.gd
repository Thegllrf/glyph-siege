extends RefCounted
## A written character. It comes down, stands for a while and fights by itself, each in a way that its meaning tells.

const Book := preload("res://trial/write/book.gd")
const Ink := preload("res://trial/write/ink.gd")
const Stage := preload("res://fx/stage.gd")
const MERGE := 0.34 # Seconds before it hits the ground: its parts rise, become one and fall.
const FOLLOW := 3.0 # How far behind the mech 从 and 众 walk.
const PACE := 9.0
const FANNED := 1.8 # How much faster everybody beside 灶 is.
const CHEST := Vector3.UP * 1.6

var glyph: String
var at: Vector2
var big: bool # Of three parts.
var element: String
var left: float
var full: float
var age := -MERGE
var hits := 0 # Enemies that it has struck in all.
var kick := 0.0 # 1 when it does something.
var from: Array = [] # [part, where it was], for the picture.
var _wait := 0.5
var _rules: Node3D
var _app: Node3D


func _init(rules: Node3D, word: String, place: Vector2, stays: float) -> void:
	_rules = rules
	_app = rules.app
	glyph = word
	at = place
	big = Book.WORDS[word].has("of")
	element = Book.WORDS[word].element
	left = stays
	full = stays


func reach() -> float:
	return Book.WORDS[glyph].reach


func follows() -> bool:
	return glyph in ["从", "众"]


func place() -> Vector3:
	return Vector3(at.x, 0, at.y)


func step(delta: float) -> void:
	var before := age
	age += delta
	if age < 0.0:
		return
	if before < 0.0:
		_rules.landed(self)
	left -= delta
	kick = maxf(0.0, kick - delta * 3.0)
	if follows():
		_walk(delta)
	_wait -= delta * (FANNED if glyph != "灶" and _rules.fanned(self) else 1.0)
	if _wait <= 0.0:
		_wait = Book.WORDS[glyph].every
		act()


## Behind the mech. It waits where it is for a third 人.
func _walk(delta: float) -> void:
	if Book.grown(glyph, _rules.hand):
		return
	var off: Vector2 = at - _rules.here()
	var far := FOLLOW + (1.2 if big else 0.0)
	if off.length() > far:
		at = at.move_toward(_rules.here() + off.normalized() * far, PACE * delta)


func act() -> void:
	var strikes: Node3D = _app.strikes
	var color := Book.color(glyph)
	kick = 1.0
	match glyph:
		"杏":
			_app.keep.repair(2)
			_beam(_app.keep.global_position, 3)
			_rules.wave(Vector2.ZERO, 3.2, color)
		"休":
			if _rules.here().distance_to(at) < reach() and _app.run.hp < _app.run.max_hp:
				_app.run.heal(1)
				_beam(_app.pilot.global_position, 1)
				_rules.wave(_rules.here(), 2.4, color)
			else:
				kick = 0.0
		"圭":
			if _app.run.shields < 2:
				_app.run.shields += 1
				_beam(_app.pilot.global_position, 0)
				_rules.wave(_rules.here(), 2.6, color)
		"呆":
			var met: Array = strikes.near(place(), reach())
			_rules.grip.hold(met, 1.9)
			_strike(met, 1)
			_rules.wave(at, reach(), color)
		"吕":
			var pushed: Array = strikes.near(place(), reach())
			_rules.grip.push(pushed, place(), 3.0)
			_strike(pushed, 1)
			for i in 2: # Two mouths, two shouts.
				_rules.wave(at, reach(), color, 0.5, 0.16 * i)
		"从":
			_strike(strikes.near(place(), reach()).slice(0, 4), 2)
			_rules.wave(at, 2.6, color, 0.3)
		"伙":
			var foe: Node3D = strikes.closest(place(), reach())
			if foe:
				_dart(foe)
				_strike([foe], 2)
			else:
				kick = 0.0
		"灶":
			for other in _rules.words:
				if other != self and other.age >= 0.0 and other.at.distance_to(at) < reach():
					_beam(other.place(), 3)
					other.kick = 1.0
					_strike(strikes.near(other.place(), 3.6), 2)
					_rules.wave(other.at, 3.6, color, 0.45)
			_strike(strikes.near(place(), 3.6), 2)
			_rules.wave(at, 3.6, color, 0.45)
		"林":
			_blow(1.0, 0.85)
			_rules.grip.hold(strikes.near(place(), reach()), 1.6)
		"炎": _blow(1.0, 1.0)
		"吐": _blow(1.0, 0.9)
		"森":
			_blow(2.0, 1.55)
			_rules.grip.hold(strikes.near(place(), reach()), 1.8)
		"焱": _blow(2.0, 1.75)
		"品":
			_blow(2.0, 1.4)
		"众":
			_blow(2.0, 1.3)
		"垚":
			_blow(2.0, 1.9)
			_rules.grip.push(strikes.near(place(), reach()), place(), 3.0)


## The great blow when a third part has come down: the whole neighbourhood.
func burst() -> void:
	match element:
		"水": # In all directions.
			for i in 4:
				hits += _app.strikes.strike(element, place(), Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0), 3.0, 1.5)
		"金":
			for i in 3:
				hits += _app.strikes.strike(element, place(), Vector3.FORWARD, 3.0, 1.9)
		_:
			hits += _app.strikes.strike(element, place(), Vector3.FORWARD, 3.0, 2.4)


func _blow(strength: float, size: float) -> void:
	var toward: Vector3 = _app.strikes.densest(place(), 13.0, 4.0) - place()
	hits += _app.strikes.strike(element, place(), toward if toward.length() > 0.5 else Vector3.FORWARD, strength, size)


func _strike(mobs: Array, amount: int) -> void:
	hits += mobs.size()
	_app.strikes.harm(mobs, maxi(1, roundi(amount * _app.strikes.power)))


## Something goes over from the character to another place.
func _beam(to: Vector3, tint: int) -> void:
	var stage := Stage.of(_app.arena)
	stage.streak(Stage.WAVE, place() + CHEST, to + Vector3.UP, 0.3, 0.45)
	stage.spray(clampi(tint, 0, 2), to + Vector3.UP, 4.0, 0.5, 8, Vector3.UP)


func _dart(foe: Node3D) -> void:
	var stage := Stage.of(_app.arena)
	stage.dye = 4 # Fire.
	stage.streak(Stage.DART, place() + CHEST, foe.global_position + Vector3.UP * 0.8, 0.3, 0.22)
	stage.dye = 0
