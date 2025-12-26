extends MultiMeshInstance3D
## How much a hit took. Whoever deals damage calls tell(), a static function, just before the hit.
## One MultiMesh, one draw call: the shader moves, places and fades the numbers.

enum { PLAIN, CRIT, COUNTER, MECH, CORE } # The last two are losses of the player.
const MERGE := 0.2 # Hits on one enemy within this time are one number.
const MERGE_LOSS := 0.6 # And blows against the player.
const CROWD := 14 # Plain numbers at once. More hits than that stay silent.
const SPECIAL := 18 # Room for the others, the oldest gives way.
const TALL: Array[float] = [0.45, 0.74, 0.6, 0.8, 0.74]
const LIFE: Array[float] = [0.6, 0.8, 0.75, 1.0, 1.0]
const TINT := [Color("e9e2d0"), Color("ffc24a"), Color("fff0b8"), Color("ff6a4d"), Color("ff9ad5")]
const HEAD := 2.0 # Where the number begins, above the ground.

static var _current: Node3D

var enabled := true
var hero: Node3D
var _skin := ShaderMaterial.new()
var _now := 0.0
var _until := 0.0
var _open := {} # Instance id of the target: [slot, born, amount, mark, place].
var _taken: Array[int] = [] # Per slot, the id of the target that has it.
var _busy: Array[float] = [] # When the plain numbers of the crowd end.
var _next := 0
var _dice := RandomNumberGenerator.new() # Its own: the same seed plays the same game with and without numbers.
var _next_special := 0


static func tell(target: Node3D, dealt: int, mark := PLAIN) -> void:
	if is_instance_valid(_current) and _current.enabled and dealt > 0 and target.is_inside_tree():
		_current._add(target, dealt, mark)


func _init() -> void:
	_skin.shader = preload("res://feel/numbers.gdshader")
	_skin.set_shader_parameter(&"digits", preload("res://feel/digits.png"))
	_skin.render_priority = -6 # Under every warning on the ground, which are all transparent.
	material_override = _skin
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	top_level = true
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh.mesh = quad
	multimesh.instance_count = CROWD + SPECIAL
	multimesh.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 14, 80))
	_taken.resize(CROWD + SPECIAL)
	for i in CROWD + SPECIAL:
		multimesh.set_instance_transform(i, Transform3D(Vector3(0, -99, 1), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO))


func _enter_tree() -> void:
	_current = self


func _exit_tree() -> void:
	if _current == self:
		_current = null


func _process(delta: float) -> void:
	_now += delta
	visible = _now < _until or _now < 0.25 # At the start once, empty, to build the pipeline.
	if visible:
		_skin.set_shader_parameter(&"now", _now)
		if is_instance_valid(hero):
			_skin.set_shader_parameter(&"hero", hero.global_position + Vector3.UP * 1.7)


func _add(target: Node3D, dealt: int, mark: int) -> void:
	var id := target.get_instance_id()
	var open: Array = _open.get(id, [])
	if open and _now - open[1] < (MERGE_LOSS if mark >= MECH else MERGE) and _taken[open[0]] == id:
		open[2] += dealt
		open[3] = maxi(open[3], mark)
		_put(open)
		return
	var slot := _slot(mark, &"GIRTH" in target)
	if slot < 0:
		return
	if _open.size() > 2 * (CROWD + SPECIAL):
		for old: int in _open.keys():
			if _now - _open[old][1] >= MERGE_LOSS:
				_open.erase(old)
	_taken[slot] = id
	_open[id] = [slot, _now, dealt, mark, _place(target, mark)]
	_put(_open[id])


func _slot(mark: int, large: bool) -> int:
	if mark != PLAIN or large:
		_next_special = (_next_special + 1) % SPECIAL
		return CROWD + _next_special
	while _busy and _busy[0] <= _now:
		_busy.pop_front()
	if _busy.size() >= CROWD:
		return -1
	_busy.append(_now + LIFE[PLAIN])
	_next = (_next + 1) % CROWD
	return _next


func _place(target: Node3D, mark: int) -> Vector3:
	var at := target.global_position
	match mark:
		MECH: return at + Vector3(2.2, 2.0, 0.0)
		CORE: return at + Vector3(0.0, 0.6, 1.9)
	at += Vector3(_dice.randf_range(-0.25, 0.25), HEAD, 0.0)
	if &"GIRTH" in target: # Hits all over the front of a giant.
		at += Vector3(_dice.randf_range(-1.6, 1.6), _dice.randf_range(-0.4, 1.4), 1.0)
	elif mark == COUNTER: # Beside the 克 of core/drive/pops.gd.
		at.x += 0.85
	return at


func _put(number: Array) -> void:
	var mark: int = number[3]
	var tint: Color = TINT[mark].srgb_to_linear()
	multimesh.set_instance_transform(number[0], Transform3D(Vector3(TALL[mark], number[1], LIFE[mark]),
		Vector3(mini(number[2], 9999), float(mark > PLAIN) + float(mark >= MECH), _dice.randf()), Vector3(tint.r, tint.g, tint.b), number[4]))
	_until = maxf(_until, number[1] + LIFE[mark])
