extends Node3D
## 龍, the dragon of the rounds after the victory. Same surface as the general 將: `contact` is a strike that
## reaches the core, `swept` one that reaches only the pilot, and while they are emitted `strikes(point)` tells
## who stands in it. Everything runs on the physics clock. Create it in the break before the fight.
## It dives along a line, lies round the core until its glowing links are broken, and sweeps the board with fire.

signal destroyed
signal contact
signal swept
signal toppled(at: Vector3)
signal enraged(stage: int)
## Names of existing sounds.
signal cue(id: String)

const Figure := preload("res://dragon/figure.gd")
const Blow := preload("res://boss/blow.gd")
const Dive := preload("res://dragon/dive.gd")
const Breath := preload("res://dragon/breath.gd")
const Grip := preload("res://dragon/grip.gd")
const Clasp := preload("res://dragon/clasp.gd")
const GLYPH := "龍"
const HEALTH := 280
## Half width of the body for a shot line.
const GIRTH := 2.0
const QUARRY_RADIUS := 1.7
const BOUND := Vector2(12.4, 12.4)
## How far above the pilot it stays, or its head leaves the picture in the high view.
const ABOVE := 3.2
## Seconds: the flight in, the pause when it changes, and how long it lies stunned.
const ENTRY := 1.7
const SHIFT := 1.6
const STUN := 3.6
const PACE := 11.0
const REACH := 6.4
## Between two attacks it comes at least so close: it can be fought.
const NEAR := 5.0
## The coil: how often it tightens, after which time, which links hold it and their share of its health.
const GRIPS := 4
const GRIP := 2.7
const CLASPS := [4, 6, 8, 10, 12]
const SHARE := 0.03
const POST := 4.7
## Per third of its health. `rest` lies between two attacks, the others are warnings.
const STAGES := [
	{"rest": 1.4, "dive": 1.25, "dives": 2, "plan": ["dive"]},
	{"rest": 1.2, "dive": 1.15, "dives": 2, "plan": ["coil", "dive", "dive"]},
	{"rest": 0.9, "dive": 1.0, "dives": 3, "breath": 1.4, "plan": ["breath", "dive", "coil", "breath", "dive"]},
]

enum Phase { IDLE, ENTER, REST, GLIDE, WARN, STRIKE, COIL, SHIFT, STUN, FALL, GONE }

var alive := false
var max_hp := HEALTH
var hp := HEALTH
var quarry: Node3D
var pilot: Node3D
var stage := 0
var clasps: Array[Clasp] = []
var _phase := Phase.IDLE
var _figure := Figure.new()
var _dive := Dive.new()
var _breath := Breath.new()
var _grip := Grip.new()
var _blows: Array[Blow] = []
var _shock := MeshInstance3D.new()
var _clock := 0.0
var _remain := 0.0
var _span := 1.0
var _next := "dive"
var _step := 0
var _dived := 0
var _left := 0
## The side and the depth from which it attacks.
var _flank := 1.0
var _slant := 0.0
var _drift := Vector3.ZERO
var _rise := 0.0
var _curl := 0.0
var _hug := 0.0
var _side := 1.0
var _first := 0.0
var _landing: Blow
var _hurt := false
var _rang := false
var _burst := false
var _toppled := false
var _shocked := 9.0
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	_figure.hide()
	add_child(_figure)
	_blows.assign([_dive, _breath, _grip])
	for blow in _blows:
		add_child(blow)
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * 20.0
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://boss/shock.gdshader")
	skin.render_priority = -4
	_shock.mesh = ground
	_shock.material_override = skin
	_shock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shock.top_level = true
	_shock.hide()
	add_child(_shock)


func deploy(target: Node3D) -> void:
	quarry = target
	hp = max_hp
	alive = true
	_figure.show()
	_phase = Phase.ENTER
	_clock = 0.0
	_remain = ENTRY
	_side = 1.0 if global_position.x < target.global_position.x else -1.0
	_settle(global_position)
	_figure.position = _descent(0.0)
	_figure.chain.lay(_figure.to_global(Vector3(0, 4, 0)), (_descent(0.0) - _descent(0.05)).normalized())
	_pose(0.0)


func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	_figure.hit()
	_bleed(amount)


func _bleed(amount: int) -> void:
	if not alive:
		return
	hp = maxi(0, hp - amount)
	if hp == 0:
		_collapse()
	elif hp * 3 <= max_hp * (2 - stage):
		_rage(2 if hp * 3 <= max_hp else 1)


## Leaves at once and without `destroyed`, also while the tree is paused.
func retire() -> void:
	if _phase == Phase.GONE:
		return
	_stand_down()
	_phase = Phase.GONE
	_shock.hide()
	set_physics_process(false)
	var leave := create_tween().set_parallel().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	leave.tween_property(self, "scale", Vector3.ONE * 0.015, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	leave.tween_method(_figure.chain.wither, 1.0, 0.01, 0.25)
	for shard in _figure.shards:
		leave.tween_property(shard.node, "position:y", -2.0, 0.25)
	leave.chain().tween_callback(queue_free)


## True only while `contact` or `swept` is emitted, for a point in the blow, and only once per attack for the pilot.
func strikes(point: Vector3) -> bool:
	return _landing != null and not _hurt and _landing.covers(point)


## Whether a marked blow is still going to hit this point. Marks younger than `reaction` seconds do not count.
func threatens(point: Vector3, margin := 0.0, reaction := 0.0) -> bool:
	for blow in _blows:
		if blow.age >= reaction and blow.threatens(point, margin):
			return true
	return false


func _stand_down() -> void:
	alive = false
	_landing = null
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")
	_cancel()


func _cancel() -> void:
	_let_go()
	for blow in _blows:
		blow.stop()


func _let_go() -> void:
	for clasp in clasps:
		clasp.leave()
		clasp.queue_free()
	clasps.clear()
	_figure.chain.aim_at([])


func _physics_process(delta: float) -> void:
	_clock += delta
	_remain -= delta
	_figure.advance(delta)
	_shocked += delta
	_shock.visible = _shocked < 0.7
	_shock.material_override.set_shader_parameter("progress", minf(1.0, _shocked / 0.7))
	if _phase == Phase.FALL:
		_topple(delta)
		return
	if not alive:
		return
	if is_instance_valid(quarry):
		_figure.hub = quarry.global_position
		_act(delta)
	elif _phase != Phase.IDLE:
		_phase = Phase.IDLE
		_cancel()
	for blow in _blows:
		if blow.live and blow.advance(delta, Vector3.INF):
			_land(blow)
	if alive:
		_pose(delta)


func _act(delta: float) -> void:
	match _phase:
		Phase.IDLE:
			_rest()
		Phase.ENTER:
			_figure.position = _descent(clampf(1.0 - _remain / ENTRY, 0.0, 1.0))
			if _remain <= 0.0:
				# A target from now on: weapons aim at the place where it lands.
				add_to_group(&"mobs")
				_figure.position = Vector3.ZERO
				_thud("giant_strike")
				_rest()
		Phase.REST:
			_linger(delta)
			if _remain <= 0.0:
				_choose()
		Phase.GLIDE:
			if _fly(_start(), delta) or _remain <= 0.0:
				_attack()
		Phase.WARN:
			_brake(delta)
			if _next == "dive":
				_settle(global_position.lerp(_dive.from, 1.0 - exp(-5.0 * delta)))
			if _remain <= 0.0:
				_phase = Phase.STRIKE
				cue.emit("giant_strike" if _next == "dive" else "mortar")
		Phase.STRIKE:
			if _next == "breath":
				_brake(delta)
				if not _breath.burning():
					_rest()
			else:
				_drift = _dive.way * Dive.SPEED
				_settle(_dive.spot())
				if not _dive.flying():
					_after_dive()
		Phase.COIL:
			_squeeze(delta)
		Phase.SHIFT, Phase.STUN:
			_brake(delta)
			if _remain <= 0.0:
				_rest()


func _rest() -> void:
	_phase = Phase.REST
	_remain = STAGES[stage].rest
	_left = 0


## The next attack, and the place from which it begins.
func _choose() -> void:
	var plan: Array = STAGES[stage].plan
	_next = plan[_step % plan.size()]
	_step += 1
	_hurt = false
	_rang = false
	if _next == "dive":
		_left = STAGES[stage].dives - 1
		_dived += 1
	var aim := _prey()
	_flank = 1.0 if global_position.x >= aim.x else -1.0
	if absf(aim.x + _flank * REACH) > BOUND.x:
		_flank = -_flank
	_slant = _dice.randf_range(-2.8, -0.8)
	_phase = Phase.GLIDE
	_remain = 2.4


## The core for the coil and for every third dive, otherwise the pilot.
func _prey() -> Vector3:
	var core := _flat(quarry.global_position)
	if _next == "coil" or _next == "dive" and _dived % 3 == 0 and _left == STAGES[stage].dives - 1:
		return core
	return _flat(_aim(core))


## Where the next attack begins. It keeps up with the pilot.
func _start() -> Vector3:
	var prey := _prey()
	var offset := Vector3(_flank * REACH, 0, _slant)
	if _next == "coil":
		offset = Vector3(_flank * POST, 0, 1.4)
	elif _next == "breath":
		offset = Vector3(_flank * 5.0, 0, -ABOVE) if prey.z - ABOVE > -BOUND.y else Vector3(_flank * REACH, 0, -0.5)
	return _on_board(prey + offset)


func _attack() -> void:
	_phase = Phase.WARN
	cue.emit("edict_charge")
	match _next:
		"dive":
			_mark_dive(STAGES[stage].dive)
		"breath":
			_span = STAGES[stage].breath
			_breath.begin(global_position, _aim(quarry.global_position), signf(_dice.randf() - 0.5), _span)
		"coil":
			_phase = Phase.COIL
			_span = 1.0
			_left = GRIPS
			_side = _flank
			_figure.chain.center = _flat(quarry.global_position)
			var offset := _flat(global_position - quarry.global_position)
			_first = atan2(offset.z, offset.x)
	_remain = _span


## From here through its aim and some way on. Near the edge it follows the edge, so that no corner is safe.
func _mark_dive(warning: float) -> void:
	var here := _flat(global_position)
	var way := _prey() - here
	var far := way.length() + 5.0
	way = way.normalized() if way.length() > 0.5 else Vector3(-signf(here.x + 0.01), 0, 0)
	_span = warning
	_dive.begin(here, _on_board(here + way * far), warning)


func _after_dive() -> void:
	if _left <= 0 or not is_instance_valid(pilot):
		_rest()
		return
	_left -= 1
	_hurt = false
	_rang = false
	if _flat(pilot.global_position - global_position).length() < 4.0:
		_rest()
		return
	_attack()


## It lies round the core and tightens, until its links are broken or it has had enough.
func _squeeze(delta: float) -> void:
	_fly(_start(), delta)
	_hug = move_toward(_hug, 1.0, delta * 1.3)
	if _hug < 1.0:
		return
	if clasps.is_empty():
		_figure.chain.aim_at(CLASPS)
		for link: int in CLASPS:
			var clasp := Clasp.new()
			clasp.link = link
			clasp.hp = maxi(1, ceili(max_hp * SHARE))
			clasp.quarry = quarry
			clasp.bled.connect(func(amount: int) -> void:
				_figure.chain.flash[link] = 1.0
				_bleed(amount))
			clasp.broken.connect(_loosen.bind(clasp))
			clasp.top_level = true
			clasps.append(clasp)
			add_child(clasp)
			clasp.global_position = _flat(_figure.chain.at(link))
			clasp.add_to_group(&"mobs")
	for clasp in clasps:
		clasp.global_position = _flat(_figure.chain.at(clasp.link))
	if _grip.live:
		return
	if _left == 0:
		_let_go()
		_rest()
		return
	_left -= 1
	_hurt = false
	_rang = false
	_span = GRIP
	_remain = GRIP
	cue.emit("edict_charge")
	_grip.begin(quarry.global_position, GRIP)


func _loosen(clasp: Clasp) -> void:
	_figure.chain.snap(clasp.link)
	cue.emit("mortar")
	if clasps.any(func(other: Clasp) -> bool: return other.alive) or _phase != Phase.COIL:
		return
	_cancel()
	_phase = Phase.STUN
	_remain = STUN
	_span = STUN
	_thud("giant_fall")


func _land(blow: Blow) -> void:
	var hit := not _hurt and is_instance_valid(pilot) and blow.covers(pilot.global_position)
	var core := not _rang and blow.covers(quarry.global_position, _reach() if blow != _breath else 0.0)
	_landing = blow
	if core:
		_rang = true
		contact.emit()
	elif hit:
		swept.emit()
	_landing = null
	_hurt = _hurt or hit
	if blow == _grip:
		_thud("giant_strike")


func _rage(next: int) -> void:
	_cancel()
	while stage < next:
		stage += 1
		_figure.shed()
	_step = 0
	enraged.emit(stage)
	if _phase == Phase.ENTER:
		return
	_phase = Phase.SHIFT
	_span = SHIFT
	_remain = SHIFT
	_thud("core_low")


func _collapse() -> void:
	_stand_down()
	_phase = Phase.FALL
	_clock = 0.0
	_figure.position = Vector3.ZERO
	cue.emit("edict_charge")
	destroyed.emit()


## The links blow up one after the other from the tail to the neck, then the character breaks.
func _topple(delta: float) -> void:
	if _clock < Figure.WRITHE:
		_figure.writhe(delta, _clock / Figure.WRITHE)
		_trail(delta, 1.0)
		return
	if not _burst:
		_burst = true
		_figure.burst()
		_thud("edict_strike")
	_figure.cool(delta, _clock - Figure.WRITHE)
	if not _toppled and _figure.fallen():
		_toppled = true
		_thud("giant_fall")
		toppled.emit(global_position)
	if _figure.shards.is_empty():
		_phase = Phase.GONE
		queue_free()


func _thud(sound: String) -> void:
	_shocked = 0.0
	_shock.global_position = Vector3(global_position.x, 0.065, global_position.z)
	_shock.show()
	cue.emit(sound)


## From far behind the mountains in a wide bow, relative to where it lands.
func _descent(t: float) -> Vector3:
	var u := 1.0 - t
	var out := -_side * Vector3.RIGHT
	return (out * 4.0 + Vector3(0, 9, -64)) * u * u * u + 3.0 * u * u * t * (-out * 16.0 + Vector3(0, 10, -34)) + 3.0 * u * t * t * (out * 3.0 + Vector3(0, 6, -9))


func _fly(to: Vector3, delta: float) -> bool:
	var way := _flat(to - global_position)
	_drift = _drift.lerp(way.limit_length(1.0) * minf(PACE, way.length() * 3.2), 1.0 - exp(-6.0 * delta))
	_settle(global_position + _drift * delta)
	return way.length() < 0.7


## Between two attacks it stays close to its prey and in the picture.
func _linger(delta: float) -> void:
	var here := _flat(global_position)
	var prey := _flat(_aim(here))
	var spot := prey + (here - prey).limit_length(NEAR)
	spot.z = maxf(spot.z, prey.z - ABOVE)
	if spot.distance_to(here) > 0.5:
		_fly(_on_board(spot), delta)
	else:
		_brake(delta)


func _brake(delta: float) -> void:
	_drift *= exp(-7.0 * delta)
	_settle(global_position + _drift * delta)


func _pose(delta: float) -> void:
	var t := clampf(1.0 - _remain / _span, 0.0, 1.0)
	var fast := _drift.length()
	var rise := 0.0
	var jaw := 0.0
	var heat := 0.0
	var curl := 1.0
	var look := _aim(global_position + Vector3.BACK * 5.0)
	match _phase:
		Phase.ENTER:
			curl = 0.0
			jaw = 0.6
			look = global_position + Vector3.BACK * 9.0
		Phase.GLIDE:
			rise = 0.9
			curl = 0.0
		Phase.WARN:
			jaw = smoothstep(0.0, 0.7, t)
			heat = t
			rise = 0.7 * smoothstep(0.0, 0.8, t) if _next == "dive" else 0.3 * t
		Phase.STRIKE:
			jaw = 1.0
			heat = 1.0
			curl = 1.0 if _next == "breath" else 0.0
		Phase.COIL:
			curl = 0.0
			heat = t if _grip.live and not _grip.struck else 0.0
			look = quarry.global_position + Vector3.BACK * 4.0
		Phase.SHIFT:
			jaw = sin(PI * t)
			rise = 1.4 * sin(PI * t)
			heat = 1.0 - t
		Phase.STUN:
			curl = 0.35
			rise = -0.1
			heat = -0.7 * (1.0 - smoothstep(0.75, 1.0, t))
	if _next == "breath" and _phase in [Phase.WARN, Phase.STRIKE]:
		look = _breath.aim()
	_rise = lerpf(_rise, rise, 1.0 - exp(-7.0 * delta))
	_figure.pose(delta, _drift, _rise, jaw, heat, look)
	_trail(delta, curl)
	_breath.mouth = _figure.mouth()


## The body follows. It winds up away from where the front came from.
func _trail(delta: float, curl: float) -> void:
	if _phase != Phase.COIL:
		_hug = move_toward(_hug, 0.0, delta * 2.5)
	if _curl < 0.05 and _hug < 0.05 and absf(_drift.x) > 2.0:
		_side = -signf(_drift.x)
	_curl = move_toward(_curl, curl, delta * (3.5 if curl < _curl else 1.5))
	_figure.chain.advance(delta, _figure.place(), _side, smoothstep(0.0, 1.0, _curl), smoothstep(0.0, 1.0, _hug), _first)


func _settle(at: Vector3) -> void:
	global_position = _on_board(at)


func _on_board(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, -BOUND.x, BOUND.x), 0, clampf(at.z, -BOUND.y, BOUND.y))


func _aim(otherwise: Vector3) -> Vector3:
	return pilot.global_position if is_instance_valid(pilot) else otherwise


func _reach() -> float:
	var own: Variant = quarry.get(&"RADIUS")
	return own if own != null else QUARRY_RADIUS


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
