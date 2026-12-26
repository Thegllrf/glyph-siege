extends Node3D
## Drop-in lightweight combat FX manager with global runtime toggle and cap.

const IMPACT_SCENE: PackedScene = preload("res://fx/impact.tscn")
const RAIL_SCENE: PackedScene = preload("res://fx/rail_glow.tscn")

@export var enabled: bool = true: set = set_enabled
@export var max_active: int = 32

var _active: Array[Node3D] = []
var _rails: Array[Node3D] = []


func set_enabled(active: bool) -> void:
	enabled = active
	if not enabled:
		clear()
	_prune_rails()
	for rail in _rails:
		rail.call("set_enabled", enabled)


func spawn_impact(pos: Vector3, style: String = "hit", direction: Vector3 = Vector3.ZERO) -> Node3D:
	if not enabled or max_active <= 0:
		return null
	_prune_active()
	while _active.size() >= max_active:
		var oldest: Node3D = _active.pop_front()
		if is_instance_valid(oldest):
			if oldest.get_parent() == self:
				remove_child(oldest)
			oldest.queue_free()
	var fx := IMPACT_SCENE.instantiate() as Node3D
	fx.call("play", pos, style, direction)
	add_child(fx)
	_active.append(fx)
	return fx


func attach_rail(parent: Node3D, glyph: String = "弓") -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var rail := RAIL_SCENE.instantiate() as Node3D
	rail.call("set_chassis", glyph)
	rail.call("set_enabled", enabled)
	parent.add_child(rail)
	_prune_rails()
	_rails.append(rail)
	return rail


func clear() -> void:
	for fx in _active:
		if is_instance_valid(fx):
			if fx.get_parent() == self:
				remove_child(fx)
			fx.queue_free()
	_active.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_prune_rails()


func active_count() -> int:
	_prune_active()
	return _active.size()


func _exit_tree() -> void:
	_active.clear()
	_rails.clear()


func _prune_active() -> void:
	var kept: Array[Node3D] = []
	for fx in _active:
		if is_instance_valid(fx) and not fx.is_queued_for_deletion():
			kept.append(fx)
	_active = kept


func _prune_rails() -> void:
	var kept: Array[Node3D] = []
	for rail in _rails:
		if is_instance_valid(rail) and not rail.is_queued_for_deletion():
			kept.append(rail)
	_rails = kept
