extends SceneTree

const Factory := preload("res://glyph/factory.gd")
const Body := preload("res://swap/body.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const Pilot := preload("res://pilot/pilot.gd")
const Strokes := preload("res://swap/strokes.gd")
var failures := 0
const STROKES := {"金": 8, "木": 4, "水": 4, "火": 4, "土": 3, "炎": 8, "森": 12}
var lacquers := {}

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _run() -> void:
	for text in ["車", "馬", "炮", "象", "尸", "死", "弓", "引", "口", "刀", "光", "火", "甲", "奶奶", "熙", "区", "雨", "鸡", "金", "木", "水", "土", "炎", "森"]:
		var unit := Factory.make(text)
		var duplicate_unit := Factory.make(text)
		root.add_child(unit)
		root.add_child(duplicate_unit)
		var armor := unit.get_node("Chassis/Armor") as MeshInstance3D
		var copy := duplicate_unit.get_node("Chassis/Armor") as MeshInstance3D
		var size := armor.mesh.get_aabb().size
		print(text," | surfaces ", armor.mesh.get_surface_count(), " | height ", size.y * armor.scale.y)
		_check(armor.mesh.get_surface_count() <= 8, "Batching failed")
		_check(armor.mesh == copy.mesh, "Instances should reuse geometry")
		var jade := armor.has_node("Stroke_1")
		var ranked := Factory.Ranks.has(text)
		_check(armor.mesh.get_surface_count() == 1 if ranked else jade or armor.mesh.get_surface_count() >= 3, "Missing parts")
		if jade:
			var grounded := armor.has_node("Cart") # Leans about its hinge, not about its centre.
			_check(grounded or armor.position.length() < 0.1, "Uncentered visual")
			_check(absf(Factory.WRITTEN[text] * armor.scale.y - Factory.HEIGHT[text]) < 0.001, "Incorrect height of the character " + text)
			if grounded:
				_check(absf(_lowest(unit)) < 0.02, "Feet of %s are at %.3f" % [text, _lowest(unit)])
			else:
				_check(absf(armor.get_parent().altitude + Factory._sole(armor) * armor.scale.y - Factory.GAP[text]) < 0.001, "Feet of %s are not on the ground" % text)
		elif ranked:
			_check(armor.transform == Transform3D.IDENTITY, "Uncentered visual")
			_check(absf(armor.mesh.get_meta(&"character").y - Factory.HEIGHT[text]) < 0.001, "Incorrect height of the character " + text)
		else:
			_check((armor.transform * armor.mesh.get_aabb().get_center()).is_zero_approx(), "Uncentered visual")
			_check(absf(size.y * armor.scale.y - Factory.HEIGHT[text]) < 0.001, "Incorrect silhouette height")
		if ranked and armor.mesh.get_meta(&"ground") == 0.0:
			_check_bone(text, armor)
		else:
			_check(armor.global_position.y > 0.6 or Factory.LACQUER.has(text), "Incorrect ground offset of " + text) # Those stand on their origin.
		_check(unit.has_node("Skirt") == (text not in ["車", "馬", "炮", "象", "弓", "引", "光"]), "Wrong unit class for " + text)
		_check(unit.name == "Glyph_" + text, "Unexpected fallback for " + text)
		if text in ["車", "馬", "炮", "象"]:
			if text == "象":
				_check_elephant(unit, armor, copy)
			elif jade:
				_check_rig(text, unit, armor, copy)
			else:
				_check_drive(text, unit, armor, copy)
		if text in ["熙", "雨"]:
			_check(unit.has_method("set_lamps"), "Missing lamp controls")
			_check(armor.get_child_count() == 4, "Expected four indicators")
			for count in [4, 3, 2, 1, 0, 4]:
				unit.call("set_lamps", count)
				for i in 4:
					_check(armor.get_child(i).visible == (i < count), "Incorrect lamp count")
					_check(copy.get_child(i).visible, "Light changes leaked to another unit")
		if text == "奶奶":
			_check(size.x > 1.75 * size.y, "Expected twin silhouette")
		if text == "鸡":
			_check(size.x < 1.6 * size.y, "Expected one chicken glyph")
			var left := armor.get_node("WingL") as MeshInstance3D
			var right := armor.get_node("WingR") as MeshInstance3D
			_check(left.mesh == right.mesh, "Both wings should share a mesh")
			for wing in [left, right]:
				var start: Vector3 = wing.transform.basis.x
				wing.call("_process", 0.125)
				_check(absf(wing.transform.basis.x.x) > absf(start.x), "Wing did not open")
				wing.call("_process", 0.375)
				_check(not wing.is_processing(), "Wing should settle")
			_check(left.transform.basis.x.x < 0 and right.transform.basis.x.x > 0, "Wings should fan outward")
		if Factory.ELEMENT_COLORS.has(text):
			_check_element(text, armor.mesh.get_meta(&"character"), armor)
		if text == "光":
			_check(armor.mesh.get_surface_count() == 6, "Missing emitter or casing for " + text)
			_check(armor.global_position.y > 1.0, "New glyph too close to floor")
		unit.free()
		duplicate_unit.free()
	# The five are told apart by their lacquer, and nobody takes them for ours.
	var ours: Color = Factory.Paint.LOOKS["jade"]["face"]
	for a: String in Wuxing.ELEMENTS:
		_check(_apart(lacquers[a], ours) > 0.4, "%s looks like one of ours" % a)
		for b: String in Wuxing.ELEMENTS:
			_check(a == b or _apart(lacquers[a], lacquers[b]) > 0.2, "%s and %s have nearly the same lacquer" % [a, b])
	_check(lacquers["炎"] == lacquers["火"] and lacquers["森"] == lacquers["木"], "The big ones wear the lacquer of their element")
	for text in ["車", "馬", "炮"]:
		_check_cart(text)
	print("Glyph factory test failures: ", failures)
	quit(1 if failures else 0)


## The crowd in lacquer, docs/BONE.md: every stroke is there, at most 30 % of the volume is anything else,
## and it stands on the board.
func _check_bone(text: String, armor: MeshInstance3D) -> void:
	const STROKES := {"尸": 3, "刀": 2, "口": 3, "甲": 5, "死": 6}
	var arrays := armor.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var marks: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var strokes := {}
	var volume := [0.0, 0.0]
	for i in range(0, corners.size(), 3):
		var mark := marks[corners[i]].y
		if mark < 9.5:
			strokes[floori(mark + 0.1)] = true
		volume[int(mark >= 9.5)] += points[corners[i]].dot(points[corners[i + 1]].cross(points[corners[i + 2]]))
	var rest: float = absf(volume[1]) / (absf(volume[0]) + absf(volume[1]))
	print(text, " | strokes ", strokes.size(), " | not a stroke %.0f %%" % (rest * 100.0), " | triangles ", corners.size() / 3)
	if STROKES.has(text):
		_check(strokes.size() == STROKES[text], "%s has %d strokes" % [text, strokes.size()])
	_check(rest <= 0.30, "Too much of %s is not a stroke: %.2f" % [text, rest])
	_check(corners.size() / 3 <= (3200 if text in Factory.LARGE else 2200), "Too many triangles in " + text)
	_check(absf(armor.global_position.y + armor.mesh.get_aabb().position.y) < 0.06, "%s does not stand on the board" % text)


func _check_element(text: String, size: Vector2, armor: MeshInstance3D) -> void:
	var large := text in ["炎", "森"]
	_check(size.y > Factory.HEIGHT["死"] if large else size.y < Factory.HEIGHT["死"], "Wrong size class for " + text)
	_check(size.x < (2.2 if large else 1.6), "Too wide for the spacing between enemies: " + text)
	# docs/BONE.md: the strokes are the machine, and it stands on the board.
	var arrays := armor.mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var marks: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var triangles := corners.size() / 3
	_check(triangles > 300 and triangles <= (3200 if large else 2200), "Unexpected triangle count %d for %s" % [triangles, text])
	var strokes := {}
	var volume := [0.0, 0.0]
	for i in triangles:
		var a := corners[i * 3]
		var part := int(marks[a].y > 9.5)
		if part == 0:
			strokes[int(marks[a].y + 0.1)] = true
		volume[part] += at[a].dot(at[corners[i * 3 + 1]].cross(at[corners[i * 3 + 2]]))
	_check(strokes.size() == mini(10, STROKES[text]), "%s has %d strokes" % [text, strokes.size()]) # They are counted to ten, then from the start.
	var share: float = absf(volume[0]) / (absf(volume[0]) + absf(volume[1]))
	_check(share > 0.7, "Only %d%% of %s are strokes" % [share * 100.0, text])
	_check(absf(armor.mesh.get_aabb().position.y) < 0.06, "%s does not stand on the board" % text)
	lacquers[text] = (armor.mesh.surface_get_material(0) as ShaderMaterial).get_shader_parameter(&"face")


func _apart(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


## The blades take turns, point into the aim in the frame of the shot and never jump in fast fire.
func _check_blades(unit: Node3D, drive: Factory.Rig) -> void:
	for beat: float in [0.39, 0.25, 0.08]:
		var before := -1
		for shot in 8:
			var aim := Vector3.BACK.rotated(Vector3.UP, 0.4 * sin(shot))
			unit.recoil(aim)
			_check(unit.swinging != before, "The same arm twice")
			before = unit.swinging
			var hand: Vector3 = drive.rails[before].global_position
			var blade: Vector3 = (unit.muzzle() - hand).normalized()
			_check(blade.dot(aim) > 0.8, "Blade is off the aim at %.2f s: %.2f" % [beat, blade.dot(aim)])
			var other: Vector3 = unit.muzzle(1 - before)
			for i in roundi(beat * 120.0):
				drive._process(1.0 / 120.0)
				if beat < 0.1 and shot > 5:
					_check(unit.muzzle(1 - before).distance_to(other) < 0.9, "The blade twitches")
				other = unit.muzzle(1 - before)
	drive._process(3.0)


## The first shot after a pause leaves the tip of the lance, on every side.
func _check_lance(unit: Node3D, drive: Factory.Rig) -> void:
	for pause: float in [1.5, 0.6, 0.2]:
		for turn in 8:
			unit.recoil(Vector3.LEFT)
			drive._process(pause)
			var aim := Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 8.0)
			unit.recoil(aim)
			var lance: Vector3 = unit.muzzle() - drive.rails[0].global_position
			lance.y = 0.0
			_check(lance.normalized().dot(aim) > 0.98, "Lance is off the aim, side %d after %.1f s" % [turn, pause])
	drive._process(3.0)


## The corners of parts as a camera of the game sees them: across, up, away from the camera.
func _seen(parts: Array, camera: Transform3D) -> PackedVector3Array:
	var found := PackedVector3Array()
	for part: MeshInstance3D in parts:
		var to_view := camera.affine_inverse() * part.global_transform
		var corners := {}
		for point: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			corners[point] = true
		for point: Vector3 in corners:
			var at := to_view * point
			found.append(Vector3(at.x / -at.z, at.y / -at.z, -at.z))
	return found


## The gun of 炮 looks to every side and never stands before its character, in both cameras.
func _check_clear(unit: Node3D, drive: Factory.Rig) -> void:
	const CELL := 0.01
	var mount := unit.get_node("Chassis") as Node3D
	var tilt := mount.rotation.x
	for view: Array in [[-9.0, -11.0, Pilot.NEAR], [-32.0, -44.0, Pilot.OVERHEAD]]:
		mount.rotation.x = deg_to_rad(view[0])
		var camera := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(view[1])), view[2])
		drive._process(3.0)
		var tops := {} # Of the strokes in every column of the picture.
		for point in _seen(unit.find_children("Stroke_*", "MeshInstance3D", true, false), camera):
			var column := floori(point.x / CELL)
			if not tops.has(column) or point.y > tops[column].y:
				tops[column] = point
		for turn in 8:
			var aim := Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0)
			unit.recoil(aim)
			for pause: float in [0.0, 0.3]: # Pushed back by the shot, and at rest again.
				drive._process(pause)
				var crossed := 0
				for point in _seen([drive.rails[1]], camera):
					var top: Vector3 = tops.get(floori(point.x / CELL), Vector3(0, -INF, 0))
					crossed += int(point.y < top.y and point.z < top.z)
				_check(crossed == 0, "The gun crosses the character with %d corners, side %d, camera %d" % [crossed, turn, view[1]])
	mount.rotation.x = tilt
	drive._process(3.0)
	drive._process(3.0)


## What the strokes of a machine cover in the picture of a camera: the depth of the nearest one in each cell.
func _cover(unit: Node3D, camera: Transform3D, cell: float) -> Dictionary:
	var found := {}
	for part: MeshInstance3D in unit.find_children("Stroke_*", "MeshInstance3D", true, false):
		var to_view := camera.affine_inverse() * part.global_transform
		var arrays := part.mesh.surface_get_arrays(0)
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, corners.size(), 3):
			var flat: Array[Vector2] = []
			var depth := 0.0
			for k in 3:
				var at: Vector3 = to_view * (arrays[Mesh.ARRAY_VERTEX][corners[i + k]] as Vector3)
				flat.append(Vector2(at.x, at.y) / -at.z / cell)
				depth -= at.z / 3.0
			var box := Rect2(flat[0], Vector2.ZERO).expand(flat[1]).expand(flat[2])
			for x in range(floori(box.position.x), ceili(box.end.x) + 1):
				for y in range(floori(box.position.y), ceili(box.end.y) + 1):
					if Geometry2D.point_is_inside_triangle(Vector2(x, y), flat[0], flat[1], flat[2]):
						found[Vector2i(x, y)] = minf(depth, found.get(Vector2i(x, y), INF))
	return found


## The swords of 車 cut to every side and hardly ever pass before its character: beside it, or over it.
func _check_swords(unit: Node3D, drive: Factory.Rig) -> void:
	const CELL := 0.004
	var mount := unit.get_node("Chassis") as Node3D
	var tilt := mount.rotation.x
	for view: Array in [[-9.0, -11.0, Pilot.NEAR], [-32.0, -44.0, Pilot.OVERHEAD]]:
		mount.rotation.x = deg_to_rad(view[0])
		var camera := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(view[1])), view[2])
		for i in 3:
			drive._process(3.0)
		var strokes := _cover(unit, camera, CELL)
		for fast: bool in [false, true]:
			for turn in 8:
				var crossed := 0
				var all := 0
				for shot in 12:
					unit.recoil(Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0))
					for tick in 5 if fast else 24:
						drive._process(1.0 / 60.0)
						for i in 2 if shot > 3 else 0: # Until then the pace is not reached.
							for k in 10:
								var at: Vector3 = camera.affine_inverse() * (drive.rails[i].global_transform * (drive.tips[i][0] * (k + 1) / 10.0))
								var place := Vector2i((Vector2(at.x, at.y) / -at.z / CELL).round())
								crossed += int(-at.z < strokes.get(place, 0.0))
								all += 1
				_check(crossed < 0.15 * all, "%d of %d points of the swords before the character, side %d, camera %d, fast %s" % [crossed, all, turn, view[1], fast])
			drive._process(3.0)
	mount.rotation.x = tilt
	drive._process(3.0)
	drive._process(3.0)


## 象 stands on four feet. With an enemy in reach it draws up a forefoot and the trunk, the feet
## come down in turn, and the other one is up before the next stamp. The feet that stand stay in place.
func _check_feet(unit: Node3D, drive: Factory.Rig) -> void:
	var mount := unit.get_node("Chassis") as Node3D
	var tilt := mount.rotation.x
	for view: float in [-9.0, -32.0]:
		mount.rotation.x = deg_to_rad(view)
		drive._process(3.0)
		var feet: Array = drive.bones.map(func(bone: Array) -> Node3D: return bone[0][2])
		var stand: Array = feet.map(func(foot: Node3D) -> Vector3: return foot.global_position)
		var tip := drive.limbs["Trunk_3"] as Node3D
		var hangs := tip.global_position.y
		_check(absf(_lowest(unit)) < 0.03, "象 stands at %.3f" % _lowest(unit))
		unit.track(Vector3.RIGHT * 9.0)
		for i in 60:
			drive._process(1.0 / 60.0)
		_check(drive.raised == [0.0, 0.0], "象 is ready for an enemy far away")
		unit.track(Vector3.RIGHT * 2.0)
		for i in 60:
			drive._process(1.0 / 60.0)
		var next := 1 - drive.active
		_check(drive.rails[next].global_position.y > stand[1 + 2 * next].y + 0.4, "No foot is ready for the enemy")
		_check(tip.global_position.y > hangs + 0.15, "The trunk does not rise")
		for beat in 6:
			var foot := 1 - drive.active
			unit.recoil(Vector3.RIGHT)
			_check(drive.active == foot, "The feet do not take turns")
			for i in 23:
				drive._process(1.0 / 60.0)
				if i > 4:
					_check(drive.rails[foot].global_position.distance_to(stand[1 + 2 * foot]) < 0.02, "Foot %d does not stay down" % foot)
				for k in [0, 2]:
					_check(feet[k].global_position.distance_to(stand[k]) < 0.02, "Hind foot %d slides by %.3f" % [k, feet[k].global_position.distance_to(stand[k])])
				for k in 4:
					_check(feet[k].global_basis.y.normalized().dot(Vector3.UP) > 0.999, "Foot %d is not level" % k)
			_check(drive.raised[1 - foot] > 0.9 and drive.raised[foot] == 0.0, "Foot %d is not ready" % (1 - foot))
		for beat: int in [23, 9]: # At rest and in fast fire it rears up on its hind legs, and both forefeet hit at the shot.
			for i in 4:
				unit.recoil(Vector3.RIGHT)
				for k in beat:
					drive._process(1.0 / 60.0)
			var head: float = drive.limbs["Stroke_5"].global_position.y
			unit.recoil(Vector3.RIGHT)
			unit.brace(true)
			for i in beat:
				drive._process(1.0 / 60.0)
				for k in [0, 2]:
					_check(feet[k].global_position.distance_to(stand[k]) < 0.02, "Hind foot %d slides by %.3f when it rears up" % [k, feet[k].global_position.distance_to(stand[k])])
			_check(minf(drive.raised[0], drive.raised[1]) > 0.9, "象 does not rear up every %d ticks" % beat)
			_check(drive.limbs["Stroke_5"].global_position.y > head + 0.2, "The head rises by only %.3f every %d ticks" % [drive.limbs["Stroke_5"].global_position.y - head, beat])
			unit.recoil(Vector3.RIGHT)
			unit.brace(false)
			for i in 5:
				drive._process(1.0 / 60.0)
			_check(minf(drive.raised[0], drive.raised[1]) == 0.0, "象 is still up after the strong stamp")
		unit.track(Vector3.ZERO)
		drive._process(3.0)
		drive._process(3.0)
		for k in 4:
			_check(feet[k].global_position.distance_to(stand[k]) < 0.02, "Foot %d does not go back" % k)
	mount.rotation.x = tilt
	drive._process(3.0)


## 象 in lacquer: twelve strokes that carry the machine, joints and eyes between them, four legs that walk and pound.
func _check_elephant(unit: Node3D, armor: MeshInstance3D, copy: MeshInstance3D) -> void:
	var drive := unit.drive as Factory.Rig
	var idle := copy.get_node("Drive") as Factory.Rig
	var triangles := 0
	var volume := [0.0, 0.0] # Of the strokes with the folded body behind them, and of the rest: joints, bones, the core.
	for part: MeshInstance3D in armor.find_children("*", "MeshInstance3D", true, false) + [armor]:
		_check(part.mesh.get_surface_count() == 1, "One surface for %s of 象" % part.name)
		var arrays := part.mesh.surface_get_arrays(0)
		var corners: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var phases: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var own := [0.0, 0.0]
		for i in range(0, order.size(), 3):
			own[int(phases[order[i]].y >= 9.5)] += corners[order[i]].dot(corners[order[i + 1]].cross(corners[order[i + 2]]))
		volume = [volume[0] + absf(own[0]), volume[1] + absf(own[1])]
		triangles += order.size() / 3
	_check(triangles <= 45000, "%d triangles in 象" % triangles)
	_check(volume[1] < 0.3 * (volume[0] + volume[1]), "%.0f%% of 象 are neither strokes nor folded body" % (100.0 * volume[1] / (volume[0] + volume[1])))
	_check(Strokes.own(armor).size() == 12, "象 has %d strokes" % Strokes.own(armor).size())
	_check(drive.paints.size() == 2 and drive.paints[0] != idle.paints[0], "The lacquer is shared")
	_check(drive.iris.mesh == idle.iris.mesh, "Iris geometry isn't shared")
	var tilt := (unit.get_node("Chassis") as Node3D).rotation.x
	drive._process(3.0)
	var start := armor.transform
	unit.recoil(Vector3.RIGHT)
	_check(armor.position.y < start.origin.y - 0.02, "No weight in the stamp")
	_check(drive.paints[0].get_shader_parameter(&"strike") > 0.9 and idle.paints[0].get_shader_parameter(&"strike") == 0.0, "No light in the stamp, or in both")
	drive._process(3.0)
	_check_feet(unit, drive)
	drive._process(3.0)
	# It walks to every side: each foot leaves the ground, none sinks into it, and the strokes stay upright.
	var feet: Array = drive.bones.map(func(bone: Array) -> Node3D: return bone[0][2])
	var stand: Array = feet.map(func(foot: Node3D) -> float: return foot.global_position.y)
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var highest := [0.0, 0.0, 0.0, 0.0]
		for i in 120:
			unit.position += way * 0.9 * Factory.Rig.TOP_SPEED / 60.0
			drive._process(1.0 / 60.0)
			_check(armor.global_basis.y.normalized().dot(Vector3.UP) > 0.99, "象 leans too far")
			for k in 4:
				var lift: float = feet[k].global_position.y - stand[k]
				highest[k] = maxf(highest[k], lift)
				_check(lift > -0.02, "Foot %d is %.3f in the ground" % [k, -lift])
		_check(highest.min() > 0.12, "象 drags its feet: %s" % [highest])
		for i in 180:
			drive._process(1.0 / 60.0)
	unit.position = Vector3.ZERO
	drive._process(3.0)
	# Grown, the skull and the tusks open for good. The legs stay where they carry.
	var tusk: Vector3 = drive.limbs["Stroke_9"].position
	unit.empower()
	for i in 90:
		drive._process(1.0 / 60.0)
	_check(drive.limbs["Stroke_9"].position.distance_to(tusk) > 0.08, "Nothing opens in 象")
	_check(idle.deployment == 0.0, "Motion leaked between units")
	_check(absf(_lowest(unit)) < 0.03, "象 stands at %.3f when it has grown" % _lowest(unit))
	_check((unit.get_node("Chassis") as Node3D).rotation.x == tilt, "Drive changed camera tilt")


## Limbs by name, one surface per part, armour that opens, limbs that follow the movement.
func _power(drive: Factory.Rig) -> float:
	return drive.paints[0].get_shader_parameter(&"heat") if drive.paints else drive.emitters[0].emission_energy_multiplier


func _check_rig(text: String, unit: Node3D, armor: MeshInstance3D, copy: MeshInstance3D) -> void:
	var drive := unit.drive as Factory.Rig
	var idle := copy.get_node("Drive") as Factory.Rig
	var triangles := 0
	var skins := {}
	for part: MeshInstance3D in armor.find_children("*", "MeshInstance3D", true, false) + [armor]:
		_check(part.mesh.get_surface_count() == 1, "One surface for %s of %s" % [part.name, text])
		skins[part.get_active_material(0)] = true
		triangles += part.mesh.surface_get_array_index_len(0) / 3
	_check(skins.size() <= 6, "Too many materials in " + text)
	_check(triangles <= 60000, "%d triangles in %s" % [triangles, text])
	var lacquer := Factory.LACQUER.has(text)
	if lacquer:
		_check_machine(text, armor)
	var lights: Array = drive.paints if lacquer else drive.emitters
	_check(lights.size() > 0 and lights[0] != (idle.paints if lacquer else idle.emitters)[0], "Reactor power leaked")
	_check(drive.iris.mesh == idle.iris.mesh, "Iris geometry isn't shared")
	_check(drive.plates.size() > 0 or lacquer and Factory.LACQUER[text].size() > 0, "Nothing opens in " + text)
	for plate in drive.plates:
		_check(plate.get_blend_shape_value(0) == 0.0, "%s starts open" % plate.name)
	var start := armor.transform
	var base_power := _power(drive)
	var tilt := (unit.get_node("Chassis") as Node3D).rotation.x
	unit.call("recoil", Vector3.RIGHT)
	if text == "車":
		_check(armor.position.x > start.origin.x, "No step into the cut")
	elif text == "象":
		_check(armor.position.y < start.origin.y, "No weight in the stamp")
	else:
		_check(armor.position.x < start.origin.x, "Recoil didn't oppose aim")
	_check(_power(drive) > base_power, "Missing flash")
	drive._process(2.0)
	_check(armor.transform.is_equal_approx(start), "Recoil didn't settle")
	if text == "車":
		_check_blades(unit, drive)
	if text == "馬":
		_check_lance(unit, drive)
	if text == "象":
		_check_feet(unit, drive)
	elif text == "炮":
		_check_clear(unit, drive)
	if text == "車":
		_check_swords(unit, drive)
	# To the right: the machine leans into the movement and the legs stay behind.
	for i in 40:
		unit.position.x += Factory.Rig.TOP_SPEED / 60.0
		drive._process(1.0 / 60.0)
	var up := armor.global_basis.y.normalized()
	if lacquer: # It stands on the board, not on the plane of the view, and 馬 rocks in its leaps.
		_check(up.x > 0.01, "No lean into the movement")
		_check(absf(up.z) < 0.05, "Leans to the wrong side")
	else:
		_check(armor.rotation.z < -0.08, "No lean into the movement")
		_check(is_zero_approx(armor.rotation.x), "Leans to the wrong side")
	_check(not drive.limbs.has("Head") or drive.cart or drive.limbs["Head"].rotation.z > 0.0, "The head does not stay upright")
	for i in 120:
		drive._process(1.0 / 60.0)
	_check(armor.transform.is_equal_approx(start), "Does not come to rest")
	unit.call("empower")
	drive._process(0.31)
	drive._process(0.70)
	for plate in drive.plates:
		_check(plate.get_blend_shape_value(0) == 1.0, "%s stays closed" % plate.name)
	_check(_power(drive) > base_power, "No sustained boost")
	if lacquer: # Its strokes come apart at the joints.
		for i in Factory.LACQUER[text].size():
			var apart: Vector3 = Factory.LACQUER[text][i]
			var name_ := "Stroke_%d" % (i + 1)
			_check(apart == Vector3.ZERO or armor.get_node(name_).position.distance_to(copy.get_node(name_).position) > 0.5 * apart.length(), "%s of %s stays shut" % [name_, text])
	_check(not idle.charged and (idle.plates.is_empty() or idle.plates[0].get_blend_shape_value(0) == 0.0), "Motion leaked between units")
	unit.call("empower")
	_check(drive.deployment == 1.0, "Upgrade replayed on repeat")
	_check((unit.get_node("Chassis") as Node3D).rotation.x == tilt, "Drive changed camera tilt")


## docs/BONE.md: every stroke of the character is a part of the machine, and all the rest is at most 30 % of it.
func _check_machine(text: String, armor: MeshInstance3D) -> void:
	const STROKES := {"車": 7, "馬": 10, "炮": 9, "象": 12}
	_check(armor.find_children("Stroke_*", "MeshInstance3D", true, false).size() == STROKES[text], "Strokes of " + text)
	var volume := [0.0, 0.0]
	for part: MeshInstance3D in armor.find_children("*", "MeshInstance3D", true, false) + [armor]:
		var arrays := part.mesh.surface_get_arrays(0)
		var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var own := [0.0, 0.0]
		for i in range(0, corners.size(), 3):
			own[int(arrays[Mesh.ARRAY_TEX_UV2][corners[i]].y >= 9.5)] += points[corners[i]].dot(points[corners[i + 1]].cross(points[corners[i + 2]]))
		for i in 2:
			volume[i] += absf(own[i])
	var share: float = volume[0] / (volume[0] + volume[1])
	print("%s: %.0f %% are strokes" % [text, 100.0 * share])
	_check(share > 0.69, "Too much of %s is not a stroke" % text)


func _check_drive(text: String, unit: Node3D, armor: MeshInstance3D, copy: MeshInstance3D) -> void:
	var drive := armor.get_node("Drive") as Factory.Drive
	var idle := copy.get_node("Drive") as Factory.Drive
	var start := armor.transform
	var rail := drive.rails[1].position
	var base_power := drive.emitters[0].emission_energy_multiplier
	var tilt := (unit.get_node("Chassis") as Node3D).rotation.x
	_check(drive.iris.mesh == idle.iris.mesh, "Iris geometry isn't shared")
	_check(drive.emitters[0] != idle.emitters[0], "Reactor power leaked")
	unit.call("recoil", Vector3.RIGHT)
	_check(armor.position.x < start.origin.x, "Recoil didn't oppose aim")
	_check(drive.rails[1].position.y < rail.y, "Rail didn't kick back")
	_check(drive.emitters[0].emission_energy_multiplier > base_power, "Missing flash")
	if text == "馬":
		_check(drive.rails[0].position == drive.sockets[0], "Both barrels fired at once")
		unit.call("recoil", Vector3.FORWARD)
		_check(drive.rails[0].position != drive.sockets[0], "Barrels didn't alternate")
	drive._process(0.50)
	_check(armor.transform.is_equal_approx(start), "Recoil didn't settle")
	unit.call("empower")
	drive._process(0.31)
	_check(drive.rails[1].position.x > rail.x, "Slides stayed retracted")
	drive._process(0.70)
	_check(drive.fins[1].rotation.z > 0.83, "Fins failed to deploy")
	_check(drive.emitters[0].emission_energy_multiplier > base_power, "No sustained boost")
	_check(not idle.charged and idle.rails[1].position == rail, "Motion leaked between units")
	unit.call("empower")
	_check(drive.deployment == 1.0, "Upgrade replayed on repeat")
	_check((unit.get_node("Chassis") as Node3D).rotation.x == tilt, "Drive changed camera tilt")


func _part(host: Node3D, part_name: String, at: Vector3, size := Vector3(0.2, 0.2, 0.2), offset := Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		arrays[Mesh.ARRAY_VERTEX][i] += offset
	var skin := StandardMaterial3D.new()
	skin.emission_enabled = true
	var view := MeshInstance3D.new()
	view.name = part_name
	view.mesh = ArrayMesh.new()
	view.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	view.mesh.surface_set_material(0, skin)
	view.position = at
	host.add_child(view)
	return view


## The lowest corner of the feet, wheels and tracks as they stand in the game.
func _lowest(unit: Node3D) -> float:
	var low := INF
	for part: MeshInstance3D in unit.find_children("*", "MeshInstance3D", true, false):
		if ["Shin", "Foot", "Whee", "Trac"].has(String(part.name).left(4)):
			for point: Vector3 in part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				low = minf(low, (part.global_transform * point).y)
	return low


## A bare machine with a cart, as the scripts in blender/xuan build them.
func _machine(text: String) -> Node3D:
	var unit := Factory.ChessRig.new()
	var mount := Node3D.new()
	mount.name = "Chassis"
	mount.position.y = 1.7
	unit.add_child(mount)
	var armor := _part(mount, "Armor", Vector3.ZERO, Vector3(4, 4, 0.2))
	armor.scale = Vector3.ONE * 0.5
	_part(armor, "Iris", Vector3(0, 0, 0.1))
	for i in 10:
		_part(armor, "Stroke_%d" % (i + 1), Vector3(-1.0 + 0.2 * i, -1.2, 0.2))
	var cart := _part(armor, "Cart", Vector3(0, -2.0, 0), Vector3(3, 1, 6), Vector3(0, 0, -3))
	for side in ["L", "R"]:
		var x := 1.0 if side == "R" else -1.0
		_part(cart, "Fin" + side, Vector3(x, 1, -5))
		_part(cart, "Wheel" + side, Vector3(2.5 * x, 0, -1), Vector3(0.3, 2.0, 2.0))
		var arm := _part(armor if text == "車" else cart, "Arm" + side, Vector3(1.6 * x, 1.0, -0.5))
		var fore := _part(arm, "Fore" + side, Vector3(0.6 * x, -0.6, 0.2))
		_part(fore, "Rail" + side, Vector3(0.1 * x, -0.4, 0.6), Vector3(0.3, 0.1, 4.0), Vector3(0, 0, 1.9))
	root.add_child(unit)
	unit.install(armor, text)
	return unit


## The cart stays level and in its place, the plate leans, the turret looks all round.
func _check_cart(text: String) -> void:
	Factory.Rig._tips.erase(text)
	var unit := _machine(text)
	var drive := unit.drive as Factory.Rig
	var mount := unit.get_node("Chassis") as Node3D
	var armor := mount.get_node("Armor") as MeshInstance3D
	var cart := armor.get_node("Cart") as MeshInstance3D
	_check(is_equal_approx(Factory._sole(armor), -3.0), "Lowest point of the wheels: %.2f" % Factory._sole(armor))
	var place := Vector3(0, 1.7 - 1.0, 0)
	for tilt: float in [-9.0, -32.0]:
		mount.rotation.x = deg_to_rad(tilt)
		drive._process(1.0)
		_check(cart.global_position.distance_to(place) < 0.001, "The cart of %s slides by %.3f" % [text, cart.global_position.distance_to(place)])
		_check(cart.global_basis.y.normalized().dot(Vector3.UP) > 0.9999, "The cart of %s is not level" % text)
		if Factory.LACQUER.has(text): # The strokes are the machine and stand on the board, whatever the view does.
			for number in 10:
				_check(armor.get_node("Stroke_%d" % (number + 1)).global_basis.y.normalized().dot(Vector3.UP) > (0.97 if text == "馬" and number == 6 else 0.997), "Stroke %d of %s leans" % [number + 1, text])
		else:
			_check(armor.global_basis.y.angle_to(Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(tilt))) < 0.001, "The plate of %s does not lean" % text)
		if text == "車":
			_check_blades(unit, drive)
			continue
		for turn in 8:
			var aim := Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0)
			unit.recoil(-aim)
			drive._process(0.1)
			unit.recoil(aim)
			var gun: Vector3 = (unit.muzzle() - drive.rails[drive.active].global_position).normalized()
			_check((gun * Vector3(1, 0, 1)).normalized().dot(aim) > 0.9999, "%s: the gun is off the aim, side %d" % [text, turn])
			var high: float = Factory.Rig.LIFT[text].y if turn == 0 else Factory.Rig.LIFT[text].x
			_check(turn not in [0, 4] or absf(asin(gun.y) - high) < 0.03, "%s: the gun is raised by %.2f, side %d" % [text, asin(gun.y), turn])
			drive._process(1.0)
			unit.track(-aim)
			for i in 30:
				drive._process(1.0 / 60.0)
			gun = (unit.muzzle() - drive.rails[drive.active].global_position) * Vector3(1, 0, 1)
			_check(gun.normalized().dot(-aim) > 0.999, "%s: the turret does not follow the target" % text)
			unit.track(Vector3.ZERO)
		drive._process(3.0)
	var dot := armor.get_node("Stroke_8") as MeshInstance3D
	var stands := dot.global_transform
	var mech := Body.new(text, unit)
	mech.start()
	mech.amount = 0.3
	mech.step(0.0)
	mech.step(0.0)
	mech.finish()
	_check(dot.global_transform.is_equal_approx(stands), "%s: the change of mechs moves a stroke" % text)
	# Towards the camera the top of the wheels goes ahead.
	var wheel := cart.get_node("WheelR") as MeshInstance3D
	drive._process(3.0)
	var before := wheel.global_basis.y.normalized()
	for i in 3:
		unit.position.z += Factory.Rig.TOP_SPEED / 60.0
		drive._process(1.0 / 60.0)
	_check(wheel.global_basis.y.normalized().z > before.z + 0.01, "The wheels of %s do not roll ahead" % text)
	for i in 60:
		unit.position.x += Factory.Rig.TOP_SPEED / 60.0
		drive._process(1.0 / 60.0)
	_check(absf(cart.global_position.y - place.y) < 0.08, "The cart of %s leaves the ground" % text)
	_check(cart.global_basis.y.normalized().dot(Vector3.UP) > 0.999, "The cart of %s leans in the curve" % text)
	unit.free()
	Factory.Rig._tips.erase(text)
