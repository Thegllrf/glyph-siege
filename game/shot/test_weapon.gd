extends Node3D

const WEAPON_SCENE_PATH: String = "res://shot/weapon.tscn"


class StubMob extends Node3D:
	var damage_taken: int = 0
	var hit_count: int = 0
	var hit_history: Array[int] = []
	var die_on_hit: bool = false

	func take_hit(amount: int) -> void:
		damage_taken += amount
		hit_count += 1
		hit_history.append(amount)
		if die_on_hit:
			remove_from_group("mobs")
			queue_free()

	func reset_stats() -> void:
		damage_taken = 0
		hit_count = 0
		hit_history.clear()


var _failures: Array[String] = []
var _passed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await _test_t03_collinear_single_hit()
	await _test_t03_bounds_and_xz_projection()
	await _test_t03_diagonal_aim()
	await _test_t03_empty_zero_and_invalid_mobs()
	await _test_t09_upgrade_reset_idempotency_and_pierce()
	await _test_t09_pierce_fewer_than_three_targets()
	await _test_t09_damage_override()
	await _test_t09_freed_and_dying_targets()
	await _test_nonzero_origin_and_moving_weapon()
	await _test_tracer_lifecycle_and_cleanup()

	if _failures.is_empty():
		print("A3 WEAPON TESTS PASSED (%d assertions)" % _passed)
		get_tree().quit(0)
	else:
		for msg in _failures:
			push_error("FAIL: " + msg)
			print("FAIL: " + msg)
		print("A3 WEAPON TESTS FAILED (%d passed, %d failed)" % [_passed, _failures.size()])
		get_tree().quit(1)


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failures.append(message)


func _assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failures.append("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func _make_weapon() -> Node3D:
	var scene := load(WEAPON_SCENE_PATH) as PackedScene
	_assert(scene != null, "weapon.tscn loads as PackedScene")
	var inst := scene.instantiate() as Node3D
	_assert(inst != null, "weapon.tscn root is Node3D")
	add_child(inst)
	return inst


func _make_mob(pos: Vector3, die_on_hit: bool = false) -> StubMob:
	var mob := StubMob.new()
	mob.die_on_hit = die_on_hit
	add_child(mob)
	mob.global_position = pos
	mob.add_to_group("mobs")
	return mob


func _cleanup_children() -> void:
	for child in get_children():
		if child.is_in_group("mobs"):
			child.remove_from_group("mobs")
		child.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _test_t03_collinear_single_hit() -> void:
	var weapon := _make_weapon()
	_assert_eq(weapon.damage, 1, "T03 default damage is 1")

	# Add out of distance order to verify forward distance sorting.
	var far := _make_mob(Vector3(0.0, 0.0, -9.0))
	var near := _make_mob(Vector3(0.0, 0.0, -3.0))
	var mid := _make_mob(Vector3(0.0, 0.0, -6.0))

	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))

	_assert_eq(near.damage_taken, 1, "T03 nearest collinear target takes 1 damage")
	_assert_eq(near.hit_count, 1, "T03 nearest collinear target hit once")
	_assert_eq(mid.damage_taken, 0, "T03 middle collinear target takes 0 damage")
	_assert_eq(far.damage_taken, 0, "T03 farthest collinear target takes 0 damage")

	await _cleanup_children()


func _test_t03_bounds_and_xz_projection() -> void:
	var weapon := _make_weapon()

	var behind := _make_mob(Vector3(0.0, 0.0, 0.5))
	var beyond := _make_mob(Vector3(0.0, 0.0, -16.05))
	var off_right := _make_mob(Vector3(0.56, 0.0, -4.0))
	var off_left := _make_mob(Vector3(-0.60, 0.0, -2.0))
	var edge_valid := _make_mob(Vector3(0.55, 2.4, -16.0))

	# Elevated origin and pitched non-unit direction should project onto XZ.
	weapon.shoot(Vector3(0.0, 1.3, 0.0), Vector3(0.0, 4.0, -3.5))

	_assert_eq(behind.damage_taken, 0, "T03 target behind origin takes 0 damage")
	_assert_eq(beyond.damage_taken, 0, "T03 target beyond 16.0 takes 0 damage")
	_assert_eq(off_right.damage_taken, 0, "T03 target outside +0.55 lateral takes 0 damage")
	_assert_eq(off_left.damage_taken, 0, "T03 target outside -0.55 lateral takes 0 damage")
	_assert_eq(edge_valid.damage_taken, 1, "T03 target at exact (lateral=0.55, forward=16.0, y=2.4) takes 1 damage")

	# Target right at origin (forward == 0.0) is included.
	edge_valid.reset_stats()
	var at_origin := _make_mob(Vector3(0.0, 1.25, 0.0))
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(at_origin.damage_taken, 1, "T03 target at forward=0.0 takes 1 damage")
	_assert_eq(edge_valid.damage_taken, 0, "T03 farther target shielded by forward=0.0 target")

	await _cleanup_children()


func _test_t03_diagonal_aim() -> void:
	var weapon := _make_weapon()
	var dir := Vector3(1.0, 0.0, -1.0).normalized()
	var perp := Vector3(1.0, 0.0, 1.0).normalized()

	var hit_target := _make_mob(dir * 7.0 + perp * 0.50)
	var miss_target := _make_mob(dir * 5.0 + perp * 0.60)
	var behind_diag := _make_mob(-dir * 2.0)

	weapon.shoot(Vector3.ZERO, Vector3(3.0, -2.0, -3.0))

	_assert_eq(hit_target.damage_taken, 1, "T03 diagonal target within 0.55 lateral is hit")
	_assert_eq(miss_target.damage_taken, 0, "T03 diagonal target outside 0.55 lateral is missed")
	_assert_eq(behind_diag.damage_taken, 0, "T03 diagonal target behind origin is missed")

	await _cleanup_children()


func _test_t03_empty_zero_and_invalid_mobs() -> void:
	var weapon := _make_weapon()

	# Empty mobs group should not crash.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert(true, "T03 empty mobs shot completes safely")

	var valid := _make_mob(Vector3(0.0, 0.0, -5.0))
	var pre_count: int = weapon.get_shot_count()

	# Zero and purely vertical directions must safely return without firing.
	weapon.shoot(Vector3.ZERO, Vector3.ZERO)
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 5.0, 0.0))
	_assert_eq(valid.damage_taken, 0, "T03 zero/vertical direction deals 0 damage")
	_assert_eq(weapon.get_shot_count(), pre_count, "T03 zero/vertical direction does not increment shot count")

	# Add non-Node3D, Node3D lacking take_hit, and queued_for_deletion mob in front of valid mob.
	var non_3d := Node.new()
	add_child(non_3d)
	non_3d.add_to_group("mobs")

	var no_method := Node3D.new()
	add_child(no_method)
	no_method.global_position = Vector3(0.0, 0.0, -1.0)
	no_method.add_to_group("mobs")

	var queued := _make_mob(Vector3(0.0, 0.0, -2.0))
	queued.queue_free()

	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(queued.damage_taken, 0, "T03 queued_for_deletion mob is skipped")
	_assert_eq(valid.damage_taken, 1, "T03 valid mob behind invalid mobs is hit")

	await _cleanup_children()


func _test_t09_upgrade_reset_idempotency_and_pierce() -> void:
	var weapon := _make_weapon()

	var m1 := _make_mob(Vector3(0.0, 0.0, -2.0))
	var m4 := _make_mob(Vector3(0.0, 0.0, -8.0))
	var m2 := _make_mob(Vector3(0.0, 0.0, -4.0))
	var m5 := _make_mob(Vector3(0.0, 0.0, -10.0))
	var m3 := _make_mob(Vector3(0.0, 0.0, -6.0))
	var off := _make_mob(Vector3(0.8, 0.0, -3.0))

	# Fire 2 shots before upgrade (so pre-upgrade shot count is 2).
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 2, "T09 pre-upgrade shots hit nearest target")
	_assert_eq(m2.damage_taken, 0, "T09 pre-upgrade shots do not pierce")

	for mob in [m1, m2, m3, m4, m5, off]:
		mob.reset_stats()

	# First upgrade enables pierce mode and resets shot counter to 0.
	weapon.upgrade()
	_assert_eq(weapon.get_shot_count(), 0, "T09 first upgrade() resets shot count to 0")

	# Shot 1 after upgrade -> single target only.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 1, "T09 upgraded shot 1 hits nearest target")
	_assert_eq(m2.damage_taken, 0, "T09 upgraded shot 1 does not pierce target 2")
	_assert_eq(m3.damage_taken, 0, "T09 upgraded shot 1 does not pierce target 3")

	# Second upgrade() call must be idempotent and NOT reset shot count.
	weapon.upgrade()
	_assert_eq(weapon.get_shot_count(), 1, "T09 second upgrade() does not reset shot count")

	# Shot 2 after upgrade -> single target only.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 2, "T09 upgraded shot 2 hits nearest target")
	_assert_eq(m2.damage_taken, 0, "T09 upgraded shot 2 does not pierce target 2")

	# Another redundant upgrade() call right before shot 3.
	weapon.upgrade()
	_assert_eq(weapon.get_shot_count(), 2, "T09 third upgrade() still idempotent")

	for mob in [m1, m2, m3, m4, m5, off]:
		mob.reset_stats()

	# Shot 3 after upgrade -> pierces nearest 3 distinct targets once each.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 1, "T09 shot 3 hits target 1")
	_assert_eq(m1.hit_count, 1, "T09 shot 3 hits target 1 exactly once")
	_assert_eq(m2.damage_taken, 1, "T09 shot 3 pierces target 2")
	_assert_eq(m2.hit_count, 1, "T09 shot 3 hits target 2 exactly once")
	_assert_eq(m3.damage_taken, 1, "T09 shot 3 pierces target 3")
	_assert_eq(m3.hit_count, 1, "T09 shot 3 hits target 3 exactly once")
	_assert_eq(m4.damage_taken, 0, "T09 shot 3 stops after 3 targets (target 4 untouched)")
	_assert_eq(m5.damage_taken, 0, "T09 shot 3 stops after 3 targets (target 5 untouched)")
	_assert_eq(off.damage_taken, 0, "T09 shot 3 does not hit off-ray target")

	for mob in [m1, m2, m3, m4, m5, off]:
		mob.reset_stats()

	# Shots 4 and 5 -> single target only.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 2, "T09 shots 4 and 5 hit nearest target")
	_assert_eq(m2.damage_taken, 0, "T09 shots 4 and 5 do not pierce")

	for mob in [m1, m2, m3, m4, m5, off]:
		mob.reset_stats()

	# Shot 6 -> pierces nearest 3 distinct targets again.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 1, "T09 shot 6 pierces target 1")
	_assert_eq(m2.damage_taken, 1, "T09 shot 6 pierces target 2")
	_assert_eq(m3.damage_taken, 1, "T09 shot 6 pierces target 3")
	_assert_eq(m4.damage_taken, 0, "T09 shot 6 does not hit target 4")

	await _cleanup_children()


func _test_t09_pierce_fewer_than_three_targets() -> void:
	var weapon := _make_weapon()
	weapon.upgrade()

	var m1 := _make_mob(Vector3(0.0, 0.0, -3.0))
	var m2 := _make_mob(Vector3(0.0, 0.0, -7.0))

	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	m1.reset_stats()
	m2.reset_stats()

	# Shot 3 with only 2 targets must hit each at most once.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.hit_count, 1, "T09 pierce with 2 targets hits target 1 once")
	_assert_eq(m2.hit_count, 1, "T09 pierce with 2 targets hits target 2 once")

	await _cleanup_children()


func _test_t09_damage_override() -> void:
	var weapon := _make_weapon()
	weapon.damage = 2
	weapon.upgrade()

	var m1 := _make_mob(Vector3(0.0, 0.0, -2.0))
	var m2 := _make_mob(Vector3(0.0, 0.0, -4.0))
	var m3 := _make_mob(Vector3(0.0, 0.0, -6.0))
	var m4 := _make_mob(Vector3(0.0, 0.0, -8.0))

	# Shots 1 & 2 deal 2 damage to nearest only.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 2, "T09 modified damage=2 applies 2 on single shot")
	_assert_eq(m2.damage_taken, 0, "T09 shot 1 with damage=2 does not pierce")

	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	for mob in [m1, m2, m3, m4]:
		mob.reset_stats()

	# Shot 3 deals 2 damage to nearest 3.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(m1.damage_taken, 2, "T09 shot 3 applies damage=2 to target 1")
	_assert_eq(m2.damage_taken, 2, "T09 shot 3 applies damage=2 to target 2")
	_assert_eq(m3.damage_taken, 2, "T09 shot 3 applies damage=2 to target 3")
	_assert_eq(m4.damage_taken, 0, "T09 shot 3 leaves target 4 untouched")

	await _cleanup_children()


func _test_t09_freed_and_dying_targets() -> void:
	var weapon := _make_weapon()
	weapon.upgrade()

	# Immediately freed target mid-test must not crash.
	var doomed := _make_mob(Vector3(0.0, 0.0, -1.5))
	var survivor := _make_mob(Vector3(0.0, 0.0, -4.0))
	doomed.free()
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(survivor.damage_taken, 1, "T09 shot after free() hits next valid target")

	# Shot 2
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))

	# Targets that remove themselves from mobs and queue_free inside take_hit.
	survivor.remove_from_group("mobs")
	survivor.queue_free()

	var d1 := _make_mob(Vector3(0.0, 0.0, -2.0), true)
	var d2 := _make_mob(Vector3(0.0, 0.0, -4.0), true)
	var d3 := _make_mob(Vector3(0.0, 0.0, -6.0), true)
	var d4 := _make_mob(Vector3(0.0, 0.0, -8.0), true)

	# Shot 3 pierces d1, d2, d3 even as each dies & leaves mobs group in take_hit.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(d1.damage_taken, 1, "T09 dying target 1 took hit")
	_assert_eq(d2.damage_taken, 1, "T09 dying target 2 took hit")
	_assert_eq(d3.damage_taken, 1, "T09 dying target 3 took hit")
	_assert_eq(d4.damage_taken, 0, "T09 dying target 4 remained untouched")
	_assert(d1.is_queued_for_deletion(), "T09 dying target 1 queued for deletion")
	_assert(not d4.is_queued_for_deletion(), "T09 untouched target 4 still alive")

	await _cleanup_children()


func _test_nonzero_origin_and_moving_weapon() -> void:
	var weapon := _make_weapon()
	weapon.global_position = Vector3(10.0, 0.0, 10.0)

	var origin := Vector3(4.0, 0.0, -3.0)
	var target_hit := _make_mob(Vector3(-2.0, 0.0, -3.4))
	var target_miss := _make_mob(Vector3(-2.0, 0.0, -3.6))

	weapon.shoot(origin, Vector3(-1.0, 0.0, 0.0))
	_assert_eq(target_hit.damage_taken, 1, "Non-zero origin hits target within lateral 0.55")
	_assert_eq(target_miss.damage_taken, 0, "Non-zero origin misses target beyond lateral 0.55")

	# Moving weapon node after firing must not drag top-level tracer.
	var tracer := weapon.get_child(0) as Node3D
	var initial_pos := tracer.global_position
	weapon.global_position = Vector3(-8.0, 0.0, 5.0)
	_assert(tracer.global_position.is_equal_approx(initial_pos), "Tracer stays in world space when weapon moves")

	await _cleanup_children()


func _test_tracer_lifecycle_and_cleanup() -> void:
	var weapon := _make_weapon()
	weapon.upgrade()

	# Fire normal (1, 2) and pierce (3) shots to spawn tracers.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	weapon.shoot(Vector3.ZERO, Vector3(1.0, 0.0, 0.0))
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	_assert_eq(weapon.get_child_count(), 3, "Tracer nodes spawned for 3 shots")

	# Step weapon._process beyond both normal (0.09s) and pierce (0.15s) lifetimes.
	weapon._process(0.10)
	await get_tree().process_frame
	_assert_eq(weapon.get_child_count(), 1, "Normal tracers cleaned up while pierce tracer remains")

	weapon._process(0.10)
	await get_tree().process_frame
	_assert_eq(weapon.get_child_count(), 0, "All tracers cleaned up after lifetime expires")

	# Freeing weapon while tracers are active cleans up cleanly with no dangling references.
	weapon.shoot(Vector3.ZERO, Vector3(0.0, 0.0, -1.0))
	var active_tracer := weapon.get_child(0)
	weapon.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(not is_instance_valid(active_tracer), "Active tracers freed when weapon is freed")

	await _cleanup_children()
