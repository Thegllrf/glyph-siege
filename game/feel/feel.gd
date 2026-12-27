extends Node
## Small answers to what the player does: it hangs in core/main.tscn, waits for a game to begin and joins
## its parts to it, so the other scripts do not have to call it.

const Coat := preload("res://feel/coat.gd")
const Change := preload("res://feel/change.gd")
const Numbers := preload("res://feel/numbers.gd")
const Rise := preload("res://feel/rise.gd")
const Edge := preload("res://feel/edge.gd")
const Next := preload("res://feel/next.gd")
const Trail := preload("res://feel/trail.gd")
const Options := preload("res://setup/options.gd")
const UNDER_HUD := 5 # The HUD is on layer 10.

var _app: Node
var _joined := false
var _numbers: Node3D
var _edge: Control
var _coat := Coat.new()
var _hp := 0


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_app = get_parent()


func _process(delta: float) -> void:
	if not _joined and is_instance_valid(_app.run):
		_joined = true
		_join()
	if _joined:
		if _app.run.hp > _hp and _hp > 0:
			_coat.mend()
		_hp = _app.run.hp
		_watch(delta)


## Low strength shows only while the fight is on.
func _watch(delta: float) -> void:
	var on: bool = _app.mode == _app.Mode.RUNNING and _hp > 0
	var core := 1.0
	if on and _app.siege:
		core = float(_app.siege.keep.hp) / _app.siege.keep.max_hp
	_edge.follow(float(_hp) / _app.run.max_hp if on else 1.0, core, delta)
	if not get_tree().paused:
		_coat.follow(_app.chassis, float(_hp) / _app.run.max_hp, delta)


func _join() -> void:
	var layer := CanvasLayer.new()
	layer.layer = UNDER_HUD
	add_child(layer)
	_edge = Edge.new()
	layer.add_child(_edge)
	_numbers = Numbers.new()
	_app.arena.add_child(_numbers)
	_app.arena.add_child(Trail.new(_app))
	_numbers.hero = _app.pilot
	_tuned()
	_app.menu.setup.changed.connect(_tuned.unbind(1))
	_app.run.hurt_feedback.connect(func(blocked: bool) -> void:
		_coat.hit(blocked)
		Numbers.tell(_app.pilot, _hp - _app.run.hp, Numbers.MECH))
	if _app.siege:
		_app.siege.keep.struck.connect(func(amount: int, _left: int) -> void:
			Numbers.tell(_app.siege.keep, amount, Numbers.CORE))
		layer.add_child(Next.new(_app))
		var rise := Rise.new()
		_app.pilot.add_child(rise)
		_app.siege.track.levelled.connect(rise.play.unbind(1))
		_app.siege.prep.preview = Change.card.bind(_app.siege)
		_app.siege.bazaar.preview = Change.goods.bind(_app.siege)


## The settings page changed something.
func _tuned() -> void:
	_numbers.enabled = Options.values.numbers == 1
