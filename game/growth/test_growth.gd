extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://growth/test_growth.gd

const Looks := preload("res://growth/looks.gd")
const Spots := preload("res://growth/spots.gd")
const Growth := preload("res://growth/growth.gd")
const Catalog := preload("res://items/catalog.gd")
const Wheel := preload("res://five/wheel.gd")
const Paint := preload("res://bone/paint.gd")
const LIMIT := 12000 # Triangles that everything together may add to a machine, docs/BONE.md.
const FULL := {"power": 3, "rate": 3, "blast": 3, "guard": 3, "swift": 3, "wing": 3}
const TOKENS := [[12, 0, 0, 0, 0], [0, 40, 0, 0, 0], [0, 0, 11, 0, 0], [0, 0, 0, 32, 0], [0, 0, 0, 0, 10],
	[8, 0, 7, 0, 0], [0, 0, 0, 18, 17], [9, 8, 0, 0, 0], [0, 0, 20, 19, 0], [3, 3, 3, 3, 3], [8, 8, 8, 8, 8]]

var failures := 0
var checks := 0
var app: Node
var growth: Growth


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		failures += 1


func _test() -> void:
	_rules()
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	await _wait(3)
	app.start(app.SIEGE)
	app.waves.process_mode = Node.PROCESS_MODE_DISABLED
	growth = app.growth
	await _wait(60)
	check(growth._samples.is_empty(), "The samples for the graphics card are gone")
	_places()
	_fates()
	await _moment()
	await _break()
	await _change()
	await _folded()
	app.queue_free()
	await _wait(3)
	print("growth: %d checks, %d failures" % [checks, failures])
	quit(mini(failures, 1))


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _rules() -> void:
	var seen := {}
	for id: String in Catalog.ITEMS:
		seen[Looks.group(id)] = true
	for group: String in Looks.GROUPS:
		check(seen.has(group), "Items for " + group)
	for case: Array in [[0, 0], [1, 1], [2, 1], [3, 2], [4, 2], [5, 3], [30, 3]]:
		var found: Dictionary = Looks.steps([{"id": "tenon", "count": case[0]}])
		check(found[Looks.group("tenon")] == case[1], "Step for %d items" % case[0])


# Every shape and every node of the lists exists, on all mechs.
func _places() -> void:
	var plain := _materials()
	for glyph: String in growth._mechs:
		var mech: Growth.Mech = growth._mechs[glyph]
		for name: String in Spots.WEAPON[glyph]:
			check(mech.nodes.has(name), "Weapon %s of %s" % [name, glyph])
		var lists: Array = Spots.GROWN[glyph].duplicate()
		check(lists.size() == 2, "Two levels of growth on " + glyph)
		for group: String in Looks.GROUPS:
			check(Spots.ITEMS[glyph][group].size() == 3, "Three steps of %s on %s" % [group, glyph])
			lists.append_array(Spots.ITEMS[glyph][group])
		for spot: Array in lists.reduce(func(all: Array, one: Array) -> Array: return all + one, []):
			var name: String = spot[1]
			check(mech.nodes.has(name.replace("*", "R")) or mech.nodes.has(name.trim_suffix("*")), "Node %s of %s" % [name, glyph])
			check(spot[0] is int or growth._shapes.has(spot[0]), "Shape %s" % spot[0])
	growth.wear(FULL, {"kind": Wheel.WHOLE, "strong": true, "lead": -1, "second": -1})
	for mech: Growth.Mech in growth._mechs.values():
		check(mech.worn.size() > 20, "Fully equipped " + mech.glyph)
		var triangles := 0
		for part: MeshInstance3D in mech.worn.values():
			check(part.mesh != null and part.is_inside_tree(), "Part in place")
			for i in part.mesh.get_surface_count():
				check((part.get_active_material(i) as ShaderMaterial).shader == Paint.PART, "In lacquer, and no stroke shines through a new part")
				triangles += part.mesh.surface_get_array_index_len(i) / 3
		check(triangles > 1000 and triangles < LIMIT, "%d triangles on %s" % [triangles, mech.glyph])
	growth.wear(Looks.steps([]), Growth.NONE)
	_is_plain(plain)


# Selling everything gives back the mech as it was, whatever it wore.
func _fates() -> void:
	var plain := _materials()
	for counts: Array in TOKENS:
		var fate := Wheel.read(counts)
		check(fate.kind != Wheel.NONE, "A 命格 for %s" % [counts])
		growth.wear(Looks.steps([]), fate)
		for mech: Growth.Mech in growth._mechs.values():
			check(not mech.worn.is_empty(), "Something grows for %s on %s" % [counts, mech.glyph])
			for paint in mech.paints:
				check(paint.get_shader_parameter(&"light") != Paint.LOOKS.jade.light, "Light of the element")
			for part: MeshInstance3D in mech.worn.values():
				for i in part.mesh.get_surface_count():
					check(part.get_active_material(i) != growth._skins.jade, "Lacquer of the element")
		growth.wear(Looks.steps([]), Growth.NONE)
		_is_plain(plain)


# The colours of each machine and of its parts.
func _materials() -> Dictionary:
	var result := {}
	for mech: Growth.Mech in growth._mechs.values():
		for paint: ShaderMaterial in mech.paints + [growth._skins.jade]:
			result[paint] = ["face", "cut", "light", "heart"].map(func(key: String) -> Color: return paint.get_shader_parameter(key))
	return result


func _is_plain(plain: Dictionary) -> void:
	for mech: Growth.Mech in growth._mechs.values():
		check(mech.worn.is_empty(), "No parts left on " + mech.glyph)
		for name: String in Spots.WEAPON[mech.glyph]:
			check(mech.nodes[name].scale.is_equal_approx(Vector3.ONE), "Weapon as before")
	check(plain.size() == 9 and plain == _materials(), "Colours as before")


func _homes() -> void:
	check(growth._loose.is_empty() and growth._bare.is_empty(), "The moment is over")
	for mech: Growth.Mech in growth._mechs.values():
		check(mech.worn.size() == growth._mechs["車"].worn.size() or not mech.worn.is_empty(), "All mechs wear it")
		for part: MeshInstance3D in mech.worn.values():
			check(part.visible and part.transform.origin.length() < 8.0, "Part in its place")


# In a fight: parts are on their way at first, locked after a second, and the shape is the one that wear() gives.
func _moment() -> void:
	growth._rest = 0.0
	var before := _signature()
	for i in 3:
		app.siege.bag.add("tenon")
	app.forge.wheel.gain(3, 12)
	await _wait(3)
	check(not growth._loose.is_empty(), "Parts on their way")
	check(growth._loose.any(func(one: Growth.Loose) -> bool: return not one.part.visible), "They come one by one")
	await _wait(90)
	_homes()
	check(growth.fate.lead == 3 and growth.steps[Looks.group("tenon")] == 2, "What the player has")
	var shown := _signature()
	growth.wear(growth.steps, growth.fate)
	check(shown == _signature() and shown != before, "The same as at once")
	check(growth._rest > 0.0, "A pause before the next one")
	app.forge.wheel.gain(0, 40)
	await _wait(5)
	check(growth.fate.lead == 3, "Not yet")
	await _wait(330)
	check(growth.fate.lead == 0, "After the pause")
	_homes()


func _signature() -> Array:
	var result := []
	for mech: Growth.Mech in growth._mechs.values():
		for key: String in mech.worn:
			result.append([mech.glyph, key, mech.worn[key].transform])
	result.sort()
	return result


# In the shop the game stands still: the change waits for the fight.
func _break() -> void:
	growth._rest = 0.0
	paused = true
	app.forge.wheel.sell(0, true)
	app.forge.wheel.sell(3, true)
	await _wait(20)
	check(growth.fate.lead == 0, "Nothing moves in the shop")
	paused = false
	await _wait(3)
	check(growth.fate.kind == Wheel.NONE, "Sold tokens take it back")
	await _wait(90)
	_homes()


# Another machine wears the same, also in the middle of the moment.
func _change() -> void:
	growth._rest = 0.0
	app.siege.bag.add("cartwheel")
	app.forge.wheel.gain(1, 30)
	await _wait(12)
	check(not growth._loose.is_empty(), "In the middle")
	app.rack.cooldown = 0.0
	check(app.rack.swap("象"), "Swap in the middle of it")
	_homes()
	await _wait(120)
	_homes()
	var mech: Growth.Mech = growth._mechs["象"]
	check(mech.unit.visible and mech.worn.size() > 0, "The other mech wears it")
	check(mech.paints[0].get_shader_parameter(&"light").is_equal_approx(Paint.LOOKS.wood.light), "All of it")
	check(growth._skins.wood.get_shader_parameter(&"heat") == mech.paints[0].get_shader_parameter(&"heat"), "It breathes with the machine")


# Folded up, the parts are too small to look out of the ground. At the end all have their size.
func _folded() -> void:
	growth.wear(FULL, {"kind": Wheel.SINGLE, "strong": true, "lead": 1, "second": -1})
	for glyph: String in ["車", "馬", "炮", "象"]:
		app.rack.cooldown = 0.0
		check(app.rack.swap(glyph), "Swap to " + glyph)
		var largest := 0.0
		await process_frame # This one comes before the machines move.
		for i in 60:
			await process_frame
			for mech: Growth.Mech in growth._mechs.values():
				if mech.body.moving and mech.body.amount < 0.5:
					for part: MeshInstance3D in mech.worn.values():
						largest = maxf(largest, part.transform.basis.get_scale().length())
		check(largest > 0.0 and largest < 0.02, "Parts of size %.2f before %s" % [largest, glyph])
		await _wait(30)
		for mech: Growth.Mech in growth._mechs.values():
			for part: MeshInstance3D in mech.homes:
				check(part.transform.is_equal_approx(mech.homes[part]), "Size and place of a part of " + mech.glyph)
			check(mech.homes.size() == mech.worn.size(), "No part is kept")
