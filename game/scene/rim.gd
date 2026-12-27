extends RefCounted
## Everything around the playing field: coping, balustrade, corner towers, banners, chains and
## broken slabs. Two meshes. The south side stays low, because both cameras look over it.

const Mason := preload("res://scene/mason.gd")
const INK := 0
const IRON := 1
const STEEL := 2
const BRONZE := 4
const GOLD := 5
const JADE := 6
const LAMP := 7
const DEEP := 8
const PALE := 9
const SPAN := 2.4

static var _stone: ArrayMesh # Made once. The title is built again after every game.
static var _cloth: ArrayMesh
var work := Mason.new()
var _dice := RandomNumberGenerator.new()


func build(court: Node3D, evening: Node) -> void:
	if _stone == null:
		_assemble()
	hang(court, evening)
	_put(court, "Rim", _stone, evening.dress(skin("res://scene/stone.gdshader")))


func _put(court: Node3D, title: String, mesh: ArrayMesh, coat: Material) -> void:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = mesh
	piece.material_override = coat
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	court.add_child(piece)


func _assemble() -> void:
	_dice.seed = 32
	_base()
	for side in 4:
		_side(side)
	for side in 4:
		work.frame = Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO)
		work.frame.origin = work.frame.basis * Vector3(15.7, 0, 15.7)
		if side in [1, 2]:
			_tower()
		else:
			_lantern()
	for end: Array in [
			[Vector3(-15.6, -.5, -8.5), Vector3(-45, -13, -21)], [Vector3(-15.6, -.5, 5.5), Vector3(-43, -13, 10)],
			[Vector3(15.6, -.5, -8.5), Vector3(45, -13, -21)], [Vector3(15.6, -.5, 5.5), Vector3(43, -13, 10)],
			[Vector3(-7, -.5, -15.6), Vector3(-17, -13, -42)], [Vector3(7, -.5, -15.6), Vector3(17, -13, -42)]]:
		_chain(end[0], end[1])
	for place: Array in [
			[Vector3(-19.6, -1.3, -11), 1.9], [Vector3(-22.4, -2.9, -5.6), 1.3], [Vector3(-19.2, -2.4, .8), 1.0],
			[Vector3(-20.6, -1.7, 9.4), 1.7], [Vector3(-25, -4.0, 3.4), 2.0], [Vector3(-23.6, -3.8, -15), 1.5],
			[Vector3(19.4, -1.9, -7.4), 1.6], [Vector3(22.6, -1.5, -13), 2.1], [Vector3(20.2, -2.8, -.6), 1.2],
			[Vector3(24.4, -3.7, 4.8), 2.0], [Vector3(19.7, -1.4, 10.6), 1.3], [Vector3(-9.5, -3.2, -21), 1.5],
			[Vector3(10.6, -2.4, -20.4), 1.8], [Vector3(2.4, -4.2, -23.5), 1.2]]:
		_slab(place[0], place[1])
	_cloth = _banners().cast() # First, it adds the poles.
	_stone = work.cast()


static func skin(path: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load(path)
	return made


## The banners alone. Their poles belong to the stone.
func hang(court: Node3D, evening: Node) -> void:
	if _cloth == null:
		_cloth = _banners().cast()
	_put(court, "Banners", _cloth, evening.dress(skin("res://scene/cloth.gdshader")))


func _base() -> void:
	work.plate(INK, Vector3(0, -.95, 0), Vector3(30.2, 1.8, 30.2), .42, .04)
	work.plate(GOLD, Vector3(0, -.60, 0), Vector3(31.1, .07, 31.1), .5, .02)
	work.plate(IRON, Vector3(0, -.98, 0), Vector3(31.4, .60, 31.4), .7, .12)
	work.plate(BRONZE, Vector3(0, -1.42, 0), Vector3(31.5, .08, 31.5), .8, .02)
	work.plate(INK, Vector3(0, -2.4, 0), Vector3(30.6, 1.9, 30.6), 1.6, .1)


func _side(side: int) -> void:
	work.frame = Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3.ZERO)
	work.plate(GOLD, Vector3(0, -.03, 14.46), Vector3(28.9, .10, .07), .02, .012)
	for i in 12:
		var c := Vector3((i - 5.5) * SPAN, 0, 15.03)
		work.plate(IRON, c + Vector3.DOWN * .22, Vector3(2.37, .46, 1.02), .10, .05)
		work.plate(INK, c + Vector3.UP * .02, Vector3(2.29, .07, .84), .16, .03)
		work.plate(BRONZE, c + Vector3(0, .056, -.33), Vector3(2.02, .012, .028))
		work.plate(JADE, c + Vector3(0, .058, -.02), Vector3(.62, .010, .024))
		work.plate(BRONZE, c + Vector3(0, .056, -.02), Vector3(1.74, .008, .13), .05)
		work.plate(BRONZE, c + Vector3(0, -.24, .50), Vector3(2.30, .10, .10), .03, .02)
	for i in 13:
		_post(Vector3((i - 6) * SPAN, 0, 15.36), side, i)


func _post(at: Vector3, side: int, i: int) -> void:
	if side == 0:
		work.plate(IRON, at + Vector3.UP * .07, Vector3(.34, .20, .34), .08, .03)
		work.plate(GOLD, at + Vector3.UP * .18, Vector3(.20, .05, .20), .05, .02)
		return
	work.plate(IRON, at + Vector3.UP * .09, Vector3(.40, .22, .36), .08, .03)
	work.plate(INK, at + Vector3.UP * .42, Vector3(.24, .60, .24), .05, .01)
	work.plate(GOLD, at + Vector3.UP * .58, Vector3(.28, .035, .28), .06)
	work.plate(BRONZE, at + Vector3.UP * .75, Vector3(.34, .07, .34), .08, .025)
	if i % 2 == 0:
		work.plate(LAMP, at + Vector3.UP * .87, Vector3(.17, .18, .17), .04)
		work.plate(INK, at + Vector3.UP * 1.0, Vector3(.34, .09, .34), .09, .08)
		work.plate(GOLD, at + Vector3.UP * 1.08, Vector3(.06, .09, .06), .015, .02)
	else:
		work.plate(GOLD, at + Vector3.UP * .83, Vector3(.13, .10, .13), .03, .04)
	if i < 12:
		var c := at + Vector3.RIGHT * SPAN * .5
		work.plate(BRONZE, c + Vector3.UP * .60, Vector3(SPAN - .2, .055, .10), .0, .015)
		work.plate(INK, c + Vector3.UP * .34, Vector3(SPAN - .3, .05, .07))
		for k in 3:
			work.plate(IRON, c + Vector3((k - 1) * .68, .30, 0), Vector3(.50, .46, .055), .06)
			work.plate(BRONZE, c + Vector3((k - 1) * .68, .46, 0), Vector3(.20, .12, .075), .04)


## A gate tower on its own bastion, two roofs, lit windows.
func _tower() -> void:
	var home := work.frame
	work.frame = home * Transform3D(Basis(Vector3.UP, 0), Vector3(1.0, 0, 1.0))
	work.arc(IRON, .001, 2.15, .06, 2.4, PI / 8, TAU, 8)
	work.arc(GOLD, 2.04, 2.19, .02, .08, PI / 8, TAU, 8)
	work.arc(INK, .001, 1.86, .16, .1, PI / 8, TAU, 8)
	work.arc(JADE, 1.70, 1.74, .17, .02, PI / 8, TAU, 8)
	for level in 2:
		var y := .15 + level * 1.75
		var w := 1.72 - level * .46
		work.plate(IRON, Vector3(0, y + .12, 0), Vector3(w + .34, .24, w + .34), .1, .04)
		work.plate(INK, Vector3(0, y + .66, 0), Vector3(w, 1.0, w), .08)
		for face in 4:
			var turn := work.frame
			work.frame = turn * Transform3D(Basis(Vector3.UP, face * PI / 2), Vector3.ZERO)
			for k in 3:
				work.plate(LAMP, Vector3((k - 1) * w * .28, y + .70, w * .5), Vector3(w * .19, .52, .04), .03)
				work.plate(BRONZE, Vector3((k - 1) * w * .28, y + .70, w * .5 + .02), Vector3(.022, .52, .03))
			for k in [-1, 1]:
				work.plate(DEEP, Vector3(k * w * .47, y + .68, w * .5), Vector3(.13, 1.02, .13), .03)
			work.frame = turn
		_roof(Vector3(0, y + 1.16, 0), w * .5 + .62, w * .30, .62)
	_spire(Vector3(0, 4.0, 0))
	work.frame = home


## Four curved faces with lifted corners.
func _roof(at: Vector3, wide: float, small: float, rise: float) -> void:
	var turn := work.frame
	for face in 4:
		work.frame = turn * Transform3D(Basis(Vector3.UP, face * PI / 2), at)
		for k in 8:
			var u := k / 4.0 - 1.0
			var v := (k + 1) / 4.0 - 1.0
			var a := Vector3(wide * u, .34 * pow(absf(u), 3.0), wide)
			var b := Vector3(wide * v, .34 * pow(absf(v), 3.0), wide)
			var ma := Vector3(lerpf(wide, small, .55) * u, rise * .34 + .10 * pow(absf(u), 3.0), lerpf(wide, small, .55))
			var mb := Vector3(lerpf(wide, small, .55) * v, rise * .34 + .10 * pow(absf(v), 3.0), lerpf(wide, small, .55))
			var c := Vector3(small * v, rise, small)
			var d := Vector3(small * u, rise, small)
			work.facet(STEEL if k % 2 else IRON, b, a, ma, mb)
			work.facet(STEEL if k % 2 else IRON, mb, ma, d, c)
			var drop := Vector3.DOWN * .09
			work.facet(GOLD, b + drop, a + drop, a, b)
			work.facet(BRONZE, b + drop, Vector3(small * v, .0, small), Vector3(small * u, .0, small), a + drop)
		work.facet(INK, Vector3(small, rise, small), Vector3(-small, rise, small), Vector3(0, rise + .01, 0), Vector3(small, rise, small))
	work.frame = turn


func _spire(at: Vector3) -> void:
	work.plate(INK, at + Vector3.UP * .06, Vector3(.8, .2, .8), .12, .08)
	work.plate(GOLD, at + Vector3.UP * .24, Vector3(.24, .22, .24), .07, .06)
	work.plate(GOLD, at + Vector3.UP * .62, Vector3(.07, .7, .07), .02, .03)


## The near corners only carry a stone lantern.
func _lantern() -> void:
	work.arc(IRON, .001, 1.05, .07, 1.6, PI / 8, TAU, 8)
	work.arc(GOLD, .94, 1.08, .03, .08, PI / 8, TAU, 8)
	work.arc(INK, .001, .80, .13, .1, PI / 8, TAU, 8)
	work.arc(JADE, .62, .65, .14, .02, PI / 8, TAU, 8)
	work.plate(IRON, Vector3(0, .26, 0), Vector3(.46, .24, .46), .1, .05)
	work.plate(LAMP, Vector3(0, .50, 0), Vector3(.30, .26, .30), .07)
	work.plate(INK, Vector3(0, .69, 0), Vector3(.66, .13, .66), .16, .11)
	work.plate(GOLD, Vector3(0, .80, 0), Vector3(.10, .12, .10), .03, .04)


func _chain(from: Vector3, to: Vector3) -> void:
	var count := int(from.distance_to(to) / .92)
	var last := from
	for i in range(1, count + 1):
		var t := float(i) / count
		var next := from.lerp(to, t) + Vector3.DOWN * 5.0 * sin(PI * t) * .55
		var axis := (next - last).normalized()
		var side := axis.cross(Vector3.UP).normalized()
		var link := Transform3D(Basis(side, axis.cross(side), axis).rotated(axis, PI * .5 * (i % 2)), (last + next) * .5)
		work.frame = link
		for s in [-1, 1]:
			work.plate(IRON, Vector3(s * .22, 0, 0), Vector3(.13, .13, 1.0), .03, .02)
			work.plate(BRONZE, Vector3(0, 0, s * .47), Vector3(.52, .13, .13), .03, .02)
		last = next


## A piece of an older board: polished on top, raw rock below.
func _slab(at: Vector3, size: float) -> void:
	var tilt := Basis.from_euler(Vector3(_dice.randf_range(-.24, .24), _dice.randf_range(0, TAU), _dice.randf_range(-.24, .24)))
	work.frame = Transform3D(tilt, at)
	work.pivot = Vector2(_dice.randf_range(.1, 1.0), 0)
	var top := PackedVector3Array()
	var count := 7
	for i in count:
		top.append(Vector3.BACK.rotated(Vector3.UP, i * TAU / count) * size * _dice.randf_range(.72, 1.12))
	var tip := Vector3(_dice.randf_range(-.3, .3), -size * _dice.randf_range(.9, 1.4), _dice.randf_range(-.3, .3))
	for i in count:
		var a := top[i]
		var b := top[(i + 1) % count]
		var low := Vector3.DOWN * size * .22
		work.facet(INK, Vector3.ZERO, a, b, Vector3.ZERO)
		work.facet(BRONZE, a, a + low * .3, b + low * .3, b)
		work.facet(IRON, a + low * .3, a * .94 + low, b * .94 + low, b + low * .3)
		var ma := a * .52 + low * _dice.randf_range(2.4, 3.2)
		var mb := b * .52 + low * _dice.randf_range(2.4, 3.2)
		work.facet(IRON, a * .94 + low, ma, mb, b * .94 + low)
		work.facet(IRON, ma, tip, mb, ma)
	# What is left of the lines.
	var reach := size * .62
	work.plate(GOLD, Vector3(0, .004, size * .16), Vector3(reach * 2.0, .02, .05))
	work.plate(GOLD, Vector3(size * .2, .004, 0), Vector3(.05, .02, reach * 1.9))
	work.plate(JADE, Vector3(size * .2, .012, size * .16), Vector3(.16, .02, .16), .05)
	work.pivot = Vector2.ZERO


func _banners() -> Mason:
	var cloth := Mason.new()
	var spots := []
	for x: float in [-12.0, -7.2, 7.2, 12.0]:
		spots.append(Vector3(x, 0, -16.1))
	for z: float in [-8.4, 0.0, 8.4]:
		spots.append(Vector3(-17.3, 0, z))
		spots.append(Vector3(17.3, 0, z))
	var poles := work
	poles.frame = Transform3D.IDENTITY
	for i in spots.size():
		var at: Vector3 = spots[i]
		var arm := at - at.sign() * Vector3(.85 * float(absf(at.x) > 16.5), 0, .3 * float(absf(at.z) > 16)) + Vector3.DOWN * .5
		poles.plate(IRON, (at + arm) * .5, Vector3(absf(at.x - arm.x) + .36, .24, absf(at.z - arm.z) + .36), .1, .04)
		poles.plate(INK, at + Vector3.UP * 1.6, Vector3(.08, 4.3, .08), .02)
		poles.plate(BRONZE, at + Vector3(.40, 3.52, .06), Vector3(1.0, .06, .06), .02)
		poles.plate(GOLD, at + Vector3.UP * 3.84, Vector3(.12, .20, .12), .04, .06)
		cloth.strip(at + Vector3(.02, 3.48, .06), .82, 2.45, .07 + .083 * i)
	return cloth
