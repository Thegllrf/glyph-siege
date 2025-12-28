extends Node3D
## The picture of the great blows, without any rule. Every blow writes its character on the board, and what it is made of
## stands along the strokes: 火 burns, thorns grow as 木, swords come down as 金, rocks rise as 土, and 淼 runs behind the wave.
## Everything is an instance in a few MultiMeshes, as in fx/stage.gd: a blow makes no node, and the shaders do all the motion.

const Stage := preload("res://fx/stage.gd")
const Shapes := preload("res://trial/strikes/shapes.gd")
const Writing := preload("res://trial/strikes/writing.gd")
const Stopper := preload("res://trial/strikes/stopper.gd")
const Elements := preload("res://phases/elements.gd")
const SOLID := preload("res://trial/strikes/solid.gdshader")
const VEIL := preload("res://trial/strikes/veil.gdshader")
const FLOOR := preload("res://trial/strikes/floor.gdshader")
const GRAIN := preload("res://scene/grain.png")
const DYE := Stage.DYE

enum { SWORD, THORN, ROCK, CHIP, FLIGHT, CARRIED, SLAB } # Kinds in solid.gdshader
enum { WALL, WAVE, FLAME, BEAM, PUFF, COLUMN, TORCH, RIBBON } # in veil.gdshader
enum { FIRE, WATER, WOOD, METAL, EARTH, SHADOW, SHOCK, WORD } # in floor.gdshader
enum { DUST, FOAM, SMOKE } # Kinds of puffs

## Seconds from the call to the hit, or until its front begins to move. The rules ask `delay`, so that nobody falls before
## the picture has reached him.
const LATE := {"火": 0.07, "水": 0.06, "木": 0.07, "金": 0.14, "土": 0.36}
const FALL := 0.15 # Of a sword, as in solid.gdshader.
const ROLL := 0.80 # Seconds of the wall of fire,
const ROLLED := 0.80 # and the share of them in which it still moves.
const SPEED := 23.0 # Of the wave, in metres a second.
const CREEP := 0.034 # Of the thorns, seconds for a metre.
const RAIN := 0.26 # From the first sword to the last one.
const CLEAR := 1.35 # So close to the mech nothing solid stands up.
const TINT := {"火": Color("ffb03a"), "水": Color("4fb4ff"), "木": Color("7dff5a"), "金": Color("ffd873"), "土": Color("ffb45e")}

var app: Node3D
var stage: Stage
var stopper := Stopper.new()
var now := 0.0
var swords: Stage.Pool
var thorns: Stage.Pool
var spikes: Stage.Pool # Thorns without thorns.
var rocks: Stage.Pool
var slabs: Stage.Pool # Of the board itself.
var _sheets: Stage.Pool
var _veils: Stage.Pool
var _ripples: Stage.Pool
var boards: Stage.Pool
var _pools: Array[Stage.Pool] = []
var _dice := RandomNumberGenerator.new() # Only for what is seen.


func _init() -> void:
	top_level = true
	process_priority = 1
	_dice.seed = 5
	boards = pool(_quad(), FLOOR, 40, -2)
	boards.skin.set_shader_parameter(&"glyphs", preload("res://trial/strikes/glyphs.png"))
	swords = pool(Shapes.sword(), SOLID, 150, 0)
	thorns = pool(Shapes.thorn(), SOLID, 190, 0)
	spikes = pool(Shapes.thorn(true), SOLID, 120, 0)
	rocks = pool(Shapes.rock(), SOLID, 150, 0)
	slabs = pool(Shapes.slab(), SOLID, 90, 0)
	_sheets = pool(Shapes.sheet(56, 14), VEIL, 10, 2)
	_ripples = pool(Shapes.sheet(14, 10), VEIL, 40, 2)
	_veils = pool(Shapes.sheet(2, 7), VEIL, 220, 2)
	add_child(stopper)


func setup(scene: Node3D) -> void:
	app = scene
	stage = Stage.of(app.arena)
	# Things that no lamp has reached yet need another shader for the first one. A light too weak to see gets that done now.
	stage.pulse.call_deferred(Vector3.UP * 2.0, Color.WHITE, 0.001, 24.0, Stage.WARM)


## One more kind of body. `drawn` is false for what the caller moves itself, such as the parts on the mech.
func pool(mesh: Mesh, shader: Shader, count: int, priority: int, host: Node = self) -> Stage.Pool:
	var made := Stage.Pool.new(mesh, shader, count, priority)
	made.skin.set_shader_parameter(&"grain", GRAIN)
	host.add_child(made)
	if host == self:
		_pools.append(made)
	return made


func _process(delta: float) -> void:
	now += delta
	for part in _pools:
		part.visible = now < part.until or now < Stage.WARM
		if part.visible:
			part.skin.set_shader_parameter(&"now", now)


## When the blow reaches somebody `far` metres from its middle, or from its start. `turn` from 0 to 1 is the place in the
## rain of swords.
static func delay(element: String, far: float, reach: float, turn: float) -> float:
	var late: float = LATE[element]
	match element:
		"火": return late + ROLL * ROLLED * (1.0 - sqrt(1.0 - clampf((far - 0.5) / maxf(reach - 0.5, 0.1), 0.0, 1.0)))
		"水": return late + maxf(far, 0.0) / SPEED
		"木": return late + far * CREEP
		"金": return late + RAIN * turn
	return late + far * 0.012


## targets: where the enemies stand that are hit, with the time of the hit. way: direction of the lane.
func blow(element: String, at: Vector3, way: Vector3, reach: float, far: float, targets: Array) -> void:
	at = Vector3(at.x, 0.0, at.z)
	match element:
		"火": _fire(at, reach)
		"水": _water(at, way, reach, far)
		"木": _wood(at, reach, targets)
		"金": _metal(at, reach, targets)
		"土": _earth(at, reach)
	app.arena.pulse(TINT[element])


## 火海: the character catches fire, flames stand on its strokes, and a wall of fire rolls outwards.
func _fire(at: Vector3, reach: float) -> void:
	_mark(FIRE, at, reach * 1.04, 1.5)
	_word("火", at, reach * 0.92, 0.95, 0.16)
	sheet(WALL, at, reach, ROLL, 3.3 * sqrt(reach / 5.5), Vector3.ZERO, LATE["火"])
	for spot: Vector2 in _spots("火", reach * 0.90):
		var there := at + Vector3(spot.x, 0, spot.y)
		var late := 0.02 + spot.length() * 0.022
		flame(there, _dice.randf_range(0.62, 0.85), _dice.randf_range(2.3, 3.3), _dice.randf_range(0.34, 0.48), late, _out(spot) * 0.9)
	for i in 9: # What the wall leaves behind at its edge.
		var angle := TAU * (i + _dice.randf()) / 9.0
		var out := Vector3(cos(angle), 0, sin(angle))
		flame(at + out * reach * _dice.randf_range(0.72, 0.95), 0.45, _dice.randf_range(1.0, 1.7), 0.45, 0.45 + _dice.randf() * 0.15, out)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.5
		stage.spray(Stage.GOLD, at + Vector3(cos(angle), 0.4, sin(angle)) * 1.4, 13.0, 0.6, 12, Vector3.UP * 0.9 + Vector3(cos(angle), 0, sin(angle)), LATE["火"])
	light(at, "火", 7.0, reach * 2.1, 0.55, 0.05)
	_beat(0.5, 0.05)
	_say([["boom", 0.72], ["cannon", 0.6]])


## 巨浪: three waves as in 淼, a large one and two that follow it, and 水 three times in what they leave.
func _water(at: Vector3, way: Vector3, reach: float, far: float) -> void:
	var late: float = LATE["水"]
	var life := far / SPEED
	var side := way.cross(Vector3.UP)
	put(boards, WATER, at + way * far * 0.5, reach * 1.12, 1.25, "水", SPEED, way * far * 0.5, late)
	for i in 3:
		var along := far * (0.20 + 0.29 * i)
		_word("水", at + way * along, reach * 0.88, 1.05, late + along / SPEED + 0.08)
	for edge: float in [-1.0, 1.0]:
		sheet(WAVE, at + side * edge * reach * 0.55, reach * 0.62, life + 0.10, SPEED, way * far * 0.92, late + 0.13)
	sheet(WAVE, at, reach * 1.12, life + 0.10, SPEED, way * far, late)
	for i in 26: # Drops that the crest throws ahead, all along the way.
		var along := far * (i + _dice.randf()) / 26.0
		var across := _dice.randf_range(-1.0, 1.0)
		chip(at + way * along + side * across * reach + Vector3.UP * 1.6, _dice.randf_range(0.10, 0.30), way * _dice.randf_range(9.0, 17.0) + side * across * 4.0 + Vector3.UP * _dice.randf_range(3.0, 8.0),
			0.6, late + along / SPEED, "水")
	for i in 10: # Where it breaks.
		var across := side * reach * _dice.randf_range(-1.0, 1.0)
		puff(FOAM, at + way * far + across + Vector3.UP * 0.3, _dice.randf_range(0.9, 1.7), 0.5, late + life - 0.05 + _dice.randf() * 0.06, way * 6.0 + across * 0.9 + Vector3.UP * 3.5)
	light(at + way * far * 0.45, "水", 4.0, far * 0.8, 0.7, late)
	_beat(0.45, late + 0.1)
	_say([["slash", 0.52], ["rain", 0.6]])


## 荆棘: roots draw the character, thorns shoot out of its strokes, and a cage of claws closes around the whole crowd.
func _wood(at: Vector3, reach: float, targets: Array) -> void:
	_mark(WOOD, at, reach * 1.04, 2.0)
	var spots := _spots("木", reach * 0.90)
	for i in range(0, spots.size(), 2):
		var there := at + Vector3(spots[i].x, 0, spots[i].y)
		if not _near_mech(there):
			thorn(there, _dice.randf_range(2.6, 3.4), _dice.randf_range(2.4, 3.4), _out(spots[i]) * 0.25 + Vector3.UP, 1.75, LATE["木"] + spots[i].length() * CREEP)
	for i in roundi(reach * 2.0): # The cage around them all.
		var angle := TAU * (i + 0.3 * _dice.randf()) / roundi(reach * 2.0)
		_claw(at, Vector3(cos(angle), 0, sin(angle)), reach * 1.02, _dice.randf_range(3.6, 4.4), _dice.randf_range(4.0, 5.0), LATE["木"] + reach * CREEP + 0.04 + _dice.randf() * 0.05)
	for target: Array in targets.slice(0, 26): # And a hand around each of them.
		var turn := _dice.randf()
		for i in 3:
			var angle := TAU * (i + turn) / 3.0
			_claw(target[0], Vector3(cos(angle), 0, sin(angle)), 1.05, 2.0, _dice.randf_range(2.0, 2.4), target[1] - 0.04)
	stage.dye = 2
	for i in 5:
		var angle := TAU * i / 5.0
		var out := Vector3(cos(angle), 0, sin(angle))
		stage.spray(Stage.JADE, at + out * reach * 0.45 + Vector3.UP * 0.5, 9.0, 0.5, 12, Vector3.UP * 1.2 + out * 0.5, LATE["木"] + reach * 0.45 * CREEP)
	stage.dye = 0
	light(at, "木", 3.6, reach * 1.8, 0.5, 0.05)
	_beat(0.35, 0.10)
	_beat(0.5, LATE["木"] + reach * CREEP + 0.08)
	_say([["jump", 0.62], ["arm_arrow", 0.6, 0.12]])


## 万剑: a seal snaps shut on the crowd. Swords come down on its strokes and on everybody, and last a very large one.
func _metal(at: Vector3, reach: float, targets: Array) -> void:
	_mark(METAL, at, reach * 1.18, 1.35)
	var spots := _spots("金", reach * 0.94)
	for i in spots.size():
		var there := at + Vector3(spots[i].x, 0, spots[i].y)
		if not _near_mech(there):
			sword(there, _dice.randf_range(2.5, 3.2), LATE["金"] - FALL + RAIN * fmod(i * 0.618, 1.0), 1.0)
	for target: Array in targets.slice(0, 26):
		sword(target[0], 3.4, target[1] - FALL, 0.9)
	var middle := at
	if _near_mech(at, 2.2):
		middle = at + Vector3(2.4, 0, -1.2)
	var last: float = LATE["金"] + RAIN + 0.12
	sword(middle, 9.0, last - FALL, 0.62)
	_shock(middle, reach * 1.25, "金", last, 0.4, 1.1)
	stage.dye = 1
	for i in 3:
		stage.spray(Stage.GOLD, middle + Vector3.UP * 0.3, 12.0, 0.45, 12, Vector3(_dice.randf() - 0.5, 0.8, _dice.randf() - 0.5), last)
	stage.dye = 0
	light(at, "金", 4.5, reach * 2.4, 0.3, LATE["金"])
	light(middle, "金", 7.0, reach * 2.6, 0.35, last)
	_beat(0.3, LATE["金"])
	_beat(0.75, last, true)
	_say([["pierce", 0.62], ["guard", 0.7, last], ["stamp", 0.8, last]])


## 山崩: rocks tear themselves out of the board along the strokes, hang for a moment and crash.
func _earth(at: Vector3, reach: float) -> void:
	var crash: float = LATE["土"]
	var k := reach / 4.8
	_shadow(at, reach * 0.95, crash, 0.55)
	put(boards, EARTH, at, reach * 1.22, 1.45, "土", 0.0, Vector3.FORWARD * reach * 1.22, crash - 0.01)
	_shock(at, reach * 1.35, "土", crash, 0.42, 0.9)
	var wide := 1.62 * k
	var many := ceili(reach / wide)
	for x in range(-many, many + 1):
		for z in range(-many, many + 1): # The board comes up in pieces, the outer ones higher: a bowl that is slammed shut.
			var off := Vector3(x + (0.5 if z % 2 else 0.0), 0, z) * wide
			var far := off.length()
			if far < reach and not _near_mech(at + off, 1.5):
				put(slabs, SLAB, at + off, wide * _dice.randf_range(0.90, 0.97), 1.30, "土", (0.5 + 1.9 * far / reach) * k, off.normalized() * _dice.randf_range(0.45, 0.85), 0.04 * (1.0 - far / reach))
	_word("土", at + Vector3.UP * 0.22, reach * 0.80, 0.85, crash)
	for i in 11: # Around it, it breaks for good.
		var angle := TAU * (i + 0.4 * _dice.randf()) / 11.0
		var out := Vector3(cos(angle), 0, sin(angle))
		put(rocks, THORN, at + out * reach * _dice.randf_range(1.00, 1.10), _dice.randf_range(1.0, 1.7) * k, 0.85, "土", _dice.randf_range(2.6, 4.0) * k, (Vector3.UP + out * 0.75).normalized(), crash + _dice.randf() * 0.05)
	for i in 20:
		var angle := TAU * (i + _dice.randf()) / 20.0
		var out := Vector3(cos(angle), 0, sin(angle))
		chip(at + out * reach * 0.6, _dice.randf_range(0.22, 0.5), out * _dice.randf_range(4.0, 8.0) + Vector3.UP * _dice.randf_range(5.0, 9.0), 0.95, crash)
	for i in 14:
		var angle := TAU * (i + 0.5 * _dice.randf()) / 14.0
		var out := Vector3(cos(angle), 0, sin(angle))
		puff(DUST, at + out * reach * 0.75 + Vector3.UP * 0.4, _dice.randf_range(0.8, 1.2) * k, 0.48, crash, out * 8.5 + Vector3.UP * 1.4)
	light(at, "土", 5.0, reach * 2.2, 0.35, crash)
	_beat(1.0, crash, true)
	_say([["giant_step", 0.8], ["stamp_hard", 0.72, crash], ["boom", 0.6, crash]])


## Something as heavy as a house comes down: its shadow closes in, then it strikes. `late`: seconds until then.
func land(at: Vector3, reach: float, color: Color, late := 0.0) -> void:
	at = Vector3(at.x, 0.0, at.z)
	var element := _closest_hue(color)
	if late > 0.0:
		_shadow(at, reach * 0.8, late, 0.92, element)
	else:
		_shadow(at, reach * 0.8, 0.12, 0.6)
	for i in 5: # The air behind it.
		var off := Vector3(_dice.randf_range(-0.45, 0.45), 0, _dice.randf_range(-0.25, 0.25)) * reach
		put(_veils, BEAM, at + off + Vector3.UP * 0.4, 0.30, 0.26, element, 0.8, Vector3.UP * _dice.randf_range(6.0, 10.0), maxf(0.0, late - 0.05))
	put(boards, EARTH, at, reach * 0.95, 0.9, element, 0.0, Vector3.FORWARD * reach * 0.95, late)
	_shock(at, reach * 1.45, element, late, 0.45, 1.2)
	for i in 10:
		var angle := TAU * (i + _dice.randf()) / 10.0
		var out := Vector3(cos(angle), 0, sin(angle))
		puff(DUST, at + out * reach * 0.55 + Vector3.UP * 0.35, _dice.randf_range(0.8, 1.2) * reach / 3.0, 0.6, late, out * 8.0 + Vector3.UP * 1.0)
		chip(at + out * reach * 0.5, _dice.randf_range(0.16, 0.34), out * _dice.randf_range(3.0, 7.0) + Vector3.UP * _dice.randf_range(4.0, 8.0), 0.85, late)
	light(at, element, 4.5, reach * 3.0, 0.3, late)
	_beat(0.8, late, true)
	_say([["giant_step", 0.85, late], ["stamp_hard", 0.8, late]])


# ---- Single bodies ----

func put(host: Stage.Pool, kind: int, at: Vector3, size: float, life: float, element: String, power: float, aim: Vector3, late := 0.0, mark := -1.0) -> void:
	host.put(Vector3(size, now + late, life + DYE * (Elements.GLYPHS.find(element) + 1)), Vector3(kind, power, _dice.randf() if mark < 0.0 else mark), aim, at)


## Its point is in the board after FALL seconds.
func sword(at: Vector3, size: float, late: float, life: float) -> void:
	var lean := Vector3(_dice.randf_range(-0.16, 0.05), 1.0, _dice.randf_range(-0.20, -0.02)) # Away from the camera, so that its length is seen.
	put(swords, SWORD, Vector3(at.x, 0, at.z), size, life + FALL, "金", 0.0, lean.normalized(), maxf(0.0, late))
	put(_veils, BEAM, Vector3(at.x, 0.2, at.z), 0.10 * size, 0.24, "金", 0.75, lean.normalized() * size * 3.2, maxf(0.0, late) + FALL * 0.72)


func thorn(at: Vector3, thick: float, tall: float, lean: Vector3, life: float, late: float, host := thorns) -> void:
	put(host, THORN, Vector3(at.x, 0, at.z), thick, life, "木", tall, lean.normalized(), maxf(0.0, late))


func rock(at: Vector3, size: float, high: float, way: Vector3, life: float, late: float) -> void:
	put(rocks, ROCK, at, size, life, "土", high, way, late)


func chip(at: Vector3, size: float, way: Vector3, life: float, late: float, element := "土") -> void:
	put(rocks, CHIP, Vector3(at.x, 0.2, at.z), size, life, element, 0.8, way, late)


func flame(at: Vector3, wide: float, tall: float, life: float, late: float, drift := Vector3.ZERO) -> void:
	put(_veils, FLAME, Vector3(at.x, 0, at.z), wide, life, "火", 0.0, Vector3(drift.x, tall, drift.z), late)


func puff(kind: int, at: Vector3, size: float, life: float, late: float, way: Vector3) -> void:
	put(_veils, PUFF, at, size, life, "", kind, way, late)


## A small wave, as wide as `size` to each side.
func ripple(at: Vector3, size: float, way: Vector3, late: float) -> void:
	put(_ripples, WAVE, at, size, way.length() / 24.0 + 0.08, "", 24.0, way, late)


func column(at: Vector3, element: String, size: float, tall: float, life: float) -> void:
	sheet(COLUMN, at, size, life, 1.0, Vector3.UP * tall, 0.0, element)


## A body that flies `way`. It points there, or rolls. `bow`: how high its way bends.
func throw(host: Stage.Pool, element: String, at: Vector3, way: Vector3, size: float, life: float, bow := 0.0, rolls := false, late := 0.0) -> void:
	put(host, FLIGHT, at, size, life, element, bow, way, late, _dice.randf() + (2.0 if rolls else 0.0))


func shock(at: Vector3, reach: float, element: String, late := 0.0) -> void:
	_shock(at, reach, element, late, 0.36, 1.0)


func _mark(kind: int, at: Vector3, reach: float, life: float) -> void:
	put(boards, kind, at + Vector3.UP * 0.035, reach, life, "", 1.0, Vector3.FORWARD * reach)


## The character alone, in its own colour, readable for a moment.
func _word(element: String, at: Vector3, half: float, life: float, late: float) -> void:
	put(boards, WORD, at + Vector3.UP * 0.05, half, life, element, Writing.ORDER.find(element), Vector3.FORWARD * half, late)


## A thorn that stands `far` from `at` and bends over to it.
func _claw(at: Vector3, out: Vector3, far: float, thick: float, tall: float, late: float) -> void:
	put(thorns, THORN, at + out * far, thick, 1.75, "木", tall, (Vector3.UP - out * 0.28).normalized(), maxf(0.0, late), fposmod(atan2(out.z, -out.x) / TAU, 1.0))


func _shadow(at: Vector3, reach: float, life: float, dark: float, rim := "") -> void:
	put(boards, SHADOW, at + Vector3.UP * 0.045, reach, life, rim, dark, Vector3.FORWARD)


func _shock(at: Vector3, reach: float, element: String, late: float, life: float, power: float) -> void:
	put(boards, SHOCK, at + Vector3.UP * 0.05, reach, life, element, power, Vector3.FORWARD * reach, late)


func sheet(kind: int, at: Vector3, size: float, life: float, power: float, aim: Vector3, late := 0.0, element := "") -> void:
	put(_sheets, kind, at, size, life, element, power, aim, late)


# ---- What the whole picture does ----

func light(at: Vector3, element: String, energy: float, reach: float, life: float, late: float) -> void:
	stage.pulse(at + Vector3.UP * 1.8, TINT.get(element, Color.WHITE), energy, reach, life, late)


var _beats: Array[Array] = [] # Knocks and sounds that are still to come: time, strength, whether the game stops for it, sound, pitch.


func _beat(strength: float, late: float, stops := false) -> void:
	_beats.append([now + late, strength, stops, "", 1.0])


## [cue, pitch, seconds until then]
func _say(cues: Array) -> void:
	for cue: Array in cues:
		_beats.append([now + (cue[2] if cue.size() > 2 else 0.0), 0.0, false, cue[0], cue[1]])


func _physics_process(_delta: float) -> void:
	for beat: Array in _beats.duplicate():
		if beat[0] <= now:
			_beats.erase(beat)
			if beat[3]:
				app.sfx.cue(beat[3], beat[4])
			else:
				app.shake.kick(beat[1])
				if beat[2]:
					stopper.stop()


# ---- Small things ----

func _spots(glyph: String, reach: float) -> Array[Vector2]:
	var flat: Array = Writing.SPOTS[glyph]
	var spots: Array[Vector2] = []
	for i in range(0, flat.size(), 2):
		spots.append(Vector2(flat[i], flat[i + 1]) * reach)
	return spots


func _out(spot: Vector2) -> Vector3:
	return Vector3(spot.x, 0, spot.y).normalized()


func _near_mech(at: Vector3, room := CLEAR) -> bool:
	var off: Vector3 = at - app.pilot.global_position
	return Vector2(off.x, off.z).length() < room


func _closest_hue(color: Color) -> String:
	var best := "土"
	for element: String in TINT:
		if absf(angle_difference(TINT[element].h * TAU, color.h * TAU)) < absf(angle_difference(TINT[best].h * TAU, color.h * TAU)):
			best = element
	return best


static func _quad() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 2.0
	return quad
