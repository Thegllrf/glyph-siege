extends SceneTree

const Director := preload("res://wave/director.gd")
const Drone := preload("res://wave/drone.gd")

var down := 0
var hits := 0
var knives := 0
var elites := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _run() -> void:
	seed(182)
	var host := preload("res://wave/director.tscn").instantiate() as Director
	var player := Node3D.new()
	root.add_child(host)
	root.add_child(player)
	host.enemy_down.connect(func(): down += 1)
	host.player_hit.connect(func(_amount): hits += 1)
	host.spawned.connect(func(body, glyph):
		_check(body.is_in_group("mobs"), "Spawn must follow group registration")
		if glyph == "甲":
			elites += 1
		if glyph == "刀":
			knives += 1)
	host.start(player, 60)
	var first := get_first_node_in_group("mobs") as Drone
	_check(get_node_count_in_group("mobs") == 8, "Opening squad")
	var initial := first.position.length()
	host._physics_process(0.1)
	_check(hits == 0 and first.position.length() < initial, "Pursuit with no distant damage")
	first.position = Vector3(0.1, 0, 0)
	host._physics_process(0.01)
	host._physics_process(0.01)
	_check(hits == 1, "One contact and recoil")
	first.take_hit(1)
	first.take_hit(1)
	_check(down == 1 and not first.is_in_group("mobs"), "Exactly one kill")
	host.max_alive = 12
	for i in 601:
		host._physics_process(0.1)
	_check(knives == 0 and elites == 0 and get_node_count_in_group("mobs") == 12, "D1 only chasers, cap enforced")
	host.max_alive = 60
	player.position = Vector3(14,0,14)
	host.start(player, 180)
	for mob in get_nodes_in_group("mobs"):
		_check(absf(mob.position.x) <= 14 and absf(mob.position.z) <= 14 and mob.position.distance_to(player.position) >= 6, "Safe spawn at edge")
	host._physics_process(60.1)
	for i in 90:
		host._physics_process(0.1)
	_check(knives > 0, "Second wave includes dashers")
	_check(elites > 0, "Second wave includes an elite")
	var tank := Drone.new()
	root.add_child(tank)
	tank.deploy(false,2.0,true)
	tank.advance(0.1,Vector3(4,0,0))
	_check(tank.position.x > 0 and tank.position.x < 0.2, "Elite advances more slowly")
	tank.take_hit(3)
	_check(tank.alive, "Elite survives three normal hits")
	tank.take_hit(1)
	_check(not tank.alive, "Fourth hit destroys the elite")
	tank.queue_free()
	var blade := Drone.new()
	root.add_child(blade)
	blade.deploy(true, 2.0)
	var target := Vector3(5,0,0)
	blade.advance(0.01, target)
	blade.advance(0.59, target)
	_check(blade.position == Vector3.ZERO and blade._warning.visible, "Telegraph lasts 0.6s")
	target.z = 3.0
	blade.advance(0.02, target)
	for i in 21:
		blade.advance(0.02, target)
	_check(blade.position.x > 7 and blade.position.z == 0, "Dash direction locks and can be dodged")
	blade.take_hit(1)
	_check(blade.alive, "Knife armor")
	blade.take_hit(1)
	_check(not blade.alive, "Knife kill")
	host.queue_free()
	player.queue_free()
	blade.queue_free()
	await process_frame
	print("Wave director test failures: ", failures)
	quit(1 if failures else 0)
