extends SceneTree
## Stages every effect with a real window and saves frames from both cameras.
## godot --path game --fixed-fps 60 -s res://fx/tests/preview_fx.gd -- <empty folder> [scene ...]
## Scenes: 車 馬 炮, the same with + for the empowered weapon, marks, deaths, crowd (all three weapons
## at 10 shots a second), rush and hail (車 and 馬 alone, a shot every 0.08 s; hail with many critical
## and countering hits). Then strips.sh <folder> puts the frames of a scene into one picture.

const STEPS := [2, 3, 4, 5, 6, 7, 9, 11, 14, 17, 18, 19, 21, 24, 32, 46]
const SCENES := ["車", "車+", "馬", "馬+", "炮", "炮+", "marks", "deaths", "crowd", "rush", "hail"]
const CAST := ["尸", "刀", "死", "金", "木", "水", "火", "土", "炎"]

class Dummy extends Node3D:
	var element := ""

	func take_hit(_amount: int) -> void:
		pass

var folder: String
var arena: Node3D
var camera := Camera3D.new()
var factory: Script
var foes: Array[Node3D] = []
var hero: Node3D
var shatter: Node3D


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()


func _run() -> void:
	arena = preload("res://core/arena.gd").new()
	root.add_child(arena)
	arena.deploy()
	var horizon: Node = load("res://core/drive/horizon.gd").new()
	arena.add_child(horizon)
	horizon.open(arena.environment)
	arena.add_child(camera)
	camera.far = 175.0
	camera.make_current()
	factory = load("res://glyph/factory.gd")
	if ResourceLoader.exists("res://fx/shatter.gd"):
		shatter = load("res://fx/shatter.gd").new()
		arena.add_child(shatter)
	var wanted: Array = OS.get_cmdline_user_args().slice(1)
	for scene in SCENES:
		if wanted.is_empty() or scene in wanted:
			for high in [false, true]:
				await _stage(scene, high)
	quit()


func _stage(scene: String, high: bool) -> void:
	seed(5)
	var glyph := scene.left(1) if scene.left(1) in ["車", "馬", "炮"] else ("馬" if scene == "hail" else "車")
	if hero:
		hero.free()
	hero = factory.make(glyph)
	arena.add_child(hero)
	hero.position = Vector3(0, 0, 3) if scene in ["deaths", "crowd", "rush", "hail"] else Vector3(-3.6, 0, 2.6)
	for foe in foes:
		foe.free()
	foes.clear()
	camera.global_position = hero.position + (Vector3(0, 16.8, 16.6) if high else Vector3(0, 5.48, 12.2))
	if hero.position.x < 0:
		camera.position.x += 3.0
	camera.rotation.x = deg_to_rad(-44.0 if high else -11.0)
	camera.fov = 40.0 if high else 48.0
	var spots := [Vector3(1.0, 0, 0.3), Vector3(3.4, 0, -0.9), Vector3(4.6, 0, -3.4), Vector3(3.0, 0, 1.0), Vector3(0.2, 0, -2.6), Vector3(-3, 0, -2)]
	if scene == "deaths":
		spots.clear()
		for i in CAST.size():
			spots.append(Vector3((i % 5 - 2) * 2.4, 0, -2.0 - 3.0 * (i / 5)))
	elif scene in ["crowd", "rush", "hail"]:
		spots.clear()
		for i in 100:
			var angle := i * 2.39996
			spots.append(Vector3(cos(angle), 0, sin(angle)) * ((1.7 if scene == "hail" else 3.2) + 9.0 * sqrt(i / 100.0)))
	for i in spots.size():
		var foe := Dummy.new()
		arena.add_child(foe)
		foe.position = spots[i]
		var model: Node3D = factory.make(CAST[i % CAST.size()])
		foe.add_child(model)
		model.get_node("Chassis").rotation.x = deg_to_rad(-32.0 if high else -9.0)
		foe.element = "火" if i % 2 and scene == "hail" else ""
		foe.add_to_group(&"mobs")
		foes.append(foe)
	hero.get_node("Chassis").rotation.x = deg_to_rad(-32.0 if high else -9.0)
	for i in 8:
		await process_frame
	var stage := get_first_node_in_group(&"fx_stage")
	if stage:
		stage.now += 3.0 # Nothing of the last picture is left.
	var weapons: Array[Node3D] = []
	for each in (["車", "馬", "炮"] if scene == "crowd" else [glyph]):
		var weapon: Node3D = load("res://shot/weapon.tscn").instantiate()
		arena.add_child(weapon)
		weapon.configure(each)
		if scene.ends_with("+") or scene in ["crowd", "rush", "hail"]:
			weapon.upgrade()
			weapon._shots = 2
		if scene == "hail":
			weapon.crit = 0.5
			weapon.element = "水"
		weapons.append(weapon)
	var aim: Vector3 = Vector3(3.4, 0, -0.9) - hero.position
	if scene in ["馬", "炮", "炮+"]:
		foes[0].position += Vector3(0, 0, -3) # Out of the line.
	match scene:
		"marks":
			_marks(weapons[0])
		"deaths":
			for i in foes.size():
				foes[i].hide()
				if shatter:
					shatter.burst(foes[i].position, CAST[i], _color(CAST[i]), 1.6 if CAST[i] in ["死", "炎"] else 1.0)
		"crowd", "rush", "hail":
			pass
		_:
			_shoot(weapons[0], aim)
	var tag := "%d-%s-%s" % [SCENES.find(scene), scene, "high" if high else "low"]
	var picture := 0
	for frame in range(1, STEPS[-1] + 1):
		if glyph == "車" and frame == 16 and foes.size() == 6 and scene != "marks": # The other blade, 0.25 s later.
			_shoot(weapons[0], aim)
		if scene == "crowd" and frame % 2 == 0: # 10 shots a second from each of the three.
			var angle := frame * 0.61
			_shoot(weapons[(frame / 2) % 3], Vector3(cos(angle), 0, sin(angle)))
			if shatter:
				var victim: Node3D = foes[randi() % foes.size()]
				shatter.burst(victim.position, CAST[randi() % CAST.size()], Color("e0381a"), 1.0)
		if scene in ["rush", "hail"] and frame % 5 == 0:
			_shoot(weapons[0], (foes[frame % (4 if scene == "hail" else 23)].position - hero.position).normalized())
		if frame in STEPS:
			RenderingServer.force_draw() # A covered window does not draw on its own.
			var path := folder.path_join("%s-%02d.png" % [tag, picture])
			root.get_texture().get_image().save_png(path)
			picture += 1
		await process_frame
	for weapon in weapons:
		weapon.free()


func _shoot(weapon: Node3D, aim: Vector3) -> void: # As in core/main.gd.
	if not hero.has_method(&"muzzle"):
		weapon.shoot(hero.position, aim)
		return
	hero.recoil(aim)
	weapon.shoot(hero.position, aim, hero.muzzle(hero.swinging), (1 if hero.swinging == 1 else -1) if weapon._glyph == "車" else 0)


func _color(glyph: String) -> Color:
	return Color.from_string(factory.ELEMENT_COLORS[glyph][0], Color.RED) if factory.ELEMENT_COLORS.has(glyph) else Color("e0381a")


func _marks(weapon: Node3D) -> void:
	var volley: Node = weapon.Volley.new("馬", false, false)
	weapon.add_child(volley)
	if not volley.has_method(&"critical"):
		return
	volley.critical(Vector3(1.0, 0.8, 0.3))
	volley.counter(Vector3(3.4, 0.8, -0.9), Color("64d5ff"))
	volley.counter(Vector3(0.2, 0.8, -2.6), Color("ffe18c"))
	volley.fire(hero.position + Vector3.UP * 1.25, Vector3(1.0, 0.8, 0.3))
