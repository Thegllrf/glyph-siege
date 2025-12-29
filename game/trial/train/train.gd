extends "res://trial/rules.gd"
## 一字长蛇. Some enemies carry a character of the 五行. Broken, it lies on the board for a few seconds; whoever drives
## over it couples it to the tail. Three equal ones at the end of the tail become a great character: everything around
## the mech is swept away, and from then on the great one drives along and strikes by itself. With two equal ones at the
## end the player waits for the third, and everything else that gets coupled now covers them up.
## The train is the health: a hit scatters the last three, then breaks great ones, and with nothing left it is over.

const Letters := preload("res://trial/train/letters.gd")
const Convoy := preload("res://trial/train/convoy.gd")
const Hand := preload("res://trial/train/hand.gd")
const Drone := preload("res://wave/drone.gd")
const Words := preload("res://zaozi/words.gd")
const WILD := Letters.WILD
const LIFE := 6.0 # Seconds that a character lies there.
const SPILL := 5.0 # And one that was knocked off the tail.
const TOUCH := 1.35 # Metres from the mech at which it couples.
const MOST := 8
const TOP := 3 # Levels of a great one.
const BLAST := 5.5 # Metres around the mech that a new great one sweeps.
const PATIENCE := 2.5
const SHOVE := 4.0 # Metres around the mech that a hit clears.
const DEPTH := 0.7 # The view from above shortens the way up and down by this.
const HEAD := 2.7 # Metres from the mech to the first one, from one row of great ones to the next, from one single to the next.
const ROW := 3.6
const GAP := 2.05
const ASIDE := 1.85
const BEND := deg_to_rad(50.0)
const MERGE := 80 # What each new great one takes from 將.
const OVERTIME := 7 # So often one brings a character when only 將 is left to beat.
const CROWD := 90 # More do not come at once then.
const MORE := "再收一个「%s」"
const APART := "要三个挨着才并"
const LIFELINE := "队伍就是命"
const LAST := "再挨一下就输"
const FLY := 0.22 # Seconds that one flies from the board to its square in the strip.
const BACK := "快收回来！"
const GOLD := Color("ffcf3a")
const JADE := Color("66f2cd")
const BOSS_AT := 24.0 # Seconds before the end of the last stage at which 將 comes.


## One character: on the tail, on the board or, with a level, a great one.
class Car:
	var kind := ""
	var level := 0
	var spot := Vector3.ZERO
	var from := Vector3.INF # Where it was knocked off, while it flies.
	var age := 0.0
	var left := 0.0
	var wait := 0.0
	var kick := 0.0 # 1 when it has just struck.
	var roll := 0.0
	var yaw := 0.0
	var spilt := false # Knocked off the tail.
	var fly := 1.0 # 0 when it has just been coupled, 1 when it has reached its square in the strip.
	var jolt := 0.0 # 1 when it has just been covered up.
	var tile := Rect2() # Its square in the strip.
	var taken := Vector3.ZERO # Where it lay when it was coupled.

	func _init(what: String, where: Vector3) -> void:
		kind = what
		spot = where


var tail: Array[Car] = []
var greats: Array[Car] = []
var lying: Array[Car] = []
var carriers := {} # Enemy -> the character that it leaves behind.
var kinds: Array[String] = [] # That come in this stage.
var most := MOST
var loss := 3
var double := "" # Of this kind two are enough.
var wilds := 0.0 # Seconds from one 活 to the next, 0: none.
var wide := 1.0 # Factor on the area of the great ones.
var boss := 600 # Health of 將.
var made := 0
var longest := 0
var missing := "" # What the player has waited for since the last great one.
var told := {"first": -1.0, "hits": 0, "broken": 0, "picked": 0, "lost": 0, "back": 0, "pushed": 0} # For the bots.
var convoy := Convoy.new()
var merged: Array[Car] = [] # Three that have just become one: the strip still shows them.
var merged_for := 0.0
var lost: Array[Car] = [] # Just knocked off the tail.
var lost_for := 0.0
var broke := "" # The great one that has just lost a level.
var _said := {} # Hints that come once.
var _more := "" # The first hint, as it is shown.
var _ghosts: Array[Car] = [] # Three that are becoming one.
var _links: Array[Vector2] = [] # Where the rows of the train are.
var _turn := 0
var _wild := 0.0
var _gift := 2.2
var _dry := 0.0 # Seconds without the one that the player waits for.
var _call := 0.0
var _late := 0.0 # Seconds since the time was up.
var _done := false
var _taken := {} # Cards that cannot come again.


func has_core() -> bool:
	return false


## carry: every so many enemies one brings a character. kinds: how many different ones.
func stages() -> Array:
	return [
		{"seconds": 45.0, "crowd": 24, "beat": 1.7, "group": 6, "core": 0.0, "raiders": 0, "lanes": 1, "forms": ["arc", "file"], "crests": [{"arc": 12}, {"ring": 16}],
			"knives": 0.0, "kin": 0.0, "elites": 0.0, "speed": 1.9, "health": [1, 1, 2, 6], "carry": 8, "kinds": 3},
		{"seconds": 45.0, "crowd": 50, "beat": 1.7, "group": 8, "core": 0.0, "raiders": 0, "lanes": 1, "forms": ["arc", "pincer", "file"], "crests": [{"ring": 20}, {"pincer": 24}],
			"knives": 0.4, "kin": 0.0, "elites": 0.0, "speed": 3.0, "health": [4, 4, 5, 9], "carry": 9, "kinds": 4},
		{"seconds": 48.0, "crowd": 66, "beat": 1.7, "group": 10, "core": 0.0, "raiders": 0, "lanes": 1, "forms": ["arc", "pincer", "file"], "crests": [{"ring": 24}, {"pincer": 28}],
			"knives": 0.8, "kin": 0.0, "elites": 0.0, "speed": 3.7, "health": [8, 8, 9, 15], "carry": 10, "kinds": 5},
	]


func setup() -> void:
	app.run.max_hp = 0
	app.run.hp = 0
	app.waves.cast = _cast
	app.waves.spawned.connect(_watch)
	add_child(convoy)
	_deal(1)
	for i in 2:
		tail.append(Car.new(kinds[0], app.pilot.global_position + Vector3(-2.0 - 1.6 * i, 0, 0.6)))


func begin(number: int) -> void:
	if number > 1:
		_deal(number)
	_turn = plan().carry / 2
	_wild = 1.0
	if number == 1:
		_more = Say.put(MORE, named(kinds[0]))
		app.tell(_more, 30.0)


func plan() -> Dictionary:
	return app._plans[app.run.number - 1 if app.run.number else 0]


func _deal(number: int) -> void:
	kinds.assign(Letters.GREAT.keys())
	kinds.shuffle()
	var kept := wanted()
	if kept: # What the player waits for goes on coming.
		kinds.erase(kept)
		kinds.push_front(kept)
	kinds.resize(app._plans[number - 1].kinds)


## The one that completes a great character. "" if two more are needed.
func wanted() -> String:
	var n := tail.size()
	if n >= 1 and tail[-1].kind == double or n >= 2 and tail[-1].kind == tail[-2].kind:
		return tail[-1].kind
	return ""


func _need(kind: String) -> int:
	return 2 if kind == double else 3


func step(delta: float) -> void:
	var here: Vector3 = app.pilot.global_position * Vector3(1, 0, 1)
	_thirst(delta)
	if app.run.number == 1 and _gift > 0.0:
		_gift -= delta
		if _gift <= 0.0: # The very first one lies between the mech and those who come: there it sweeps them away.
			var foe: Node3D = app.strikes.closest(here, 30.0)
			var way: Vector3 = (foe.global_position - here) * Vector3(1, 0, 1) if foe else Vector3.BACK
			_drop(kinds[0], here + way.limit_length(4.5), 10.0)
	_gather(here, delta)
	_follow(here, delta)
	_strike(delta)
	_general(delta)
	_fade(delta)
	longest = maxi(longest, tail.size() + greats.size())
	if wanted(): # Remembered when it is lost, for the report.
		missing = wanted()
	elif app.notice == _more: # Covered up: it is no longer true.
		app.notice = ""
	if greats.is_empty() and tail.is_empty():
		if app.notice == LAST or app.notice_time <= 0.0:
			app.tell(LAST, 0.4)
	elif app.notice == LAST:
		app.notice = ""
	_show(here)


## What only the strip shows.
func _fade(delta: float) -> void:
	merged_for = maxf(0.0, merged_for - delta)
	lost_for = maxf(0.0, lost_for - delta)
	if merged_for == 0.0:
		merged.clear()
	if lost_for == 0.0:
		lost.clear()
		broke = ""
	for car: Car in tail + merged:
		car.fly = minf(1.0, car.fly + delta / FLY)
		car.jolt = move_toward(car.jolt, 0.0, delta / 0.4)


# ---- What lies on the board ----

## Who really comes for an enemy of the plan.
func _cast(kind: String) -> String:
	if kind != "口":
		return kind
	_turn += 1
	if _turn < (plan().carry if app.run.left > 0.0 else OVERTIME):
		return kind
	_turn = 0
	return _next()


## Who waits long enough gets it: after PATIENCE seconds without one the next one is what the player waits for.
## Of the others a few more go with the end of the tail, so that a player who keeps it clean gets on.
func _next() -> String:
	if _dry > PATIENCE or told.first < 0.0 and _dry > 0.0:
		return wanted()
	if tail and randf() < 0.15:
		return tail[-1].kind
	return kinds.pick_random()


func _thirst(delta: float) -> void:
	var want := wanted()
	if want == "" or lying.any(func(car: Car) -> bool: return car.kind == want) or carriers.values().has(want):
		_dry = 0.0
	else:
		_dry += delta


func _watch(body: Node3D, glyph: String) -> void:
	if not Letters.GREAT.has(glyph):
		return
	carriers[body] = glyph
	body.destroyed.connect(func() -> void: _drop(glyph, body.global_position, LIFE), CONNECT_ONE_SHOT)
	body.tree_exiting.connect(func() -> void: carriers.erase(body), CONNECT_ONE_SHOT)


func _drop(kind: String, at: Vector3, seconds: float, from := Vector3.INF) -> void:
	var room: float = app.EDGE - 0.8
	var car := Car.new(kind, Vector3(clampf(at.x, -room, room), 0, clampf(at.z, -room, room)))
	car.left = seconds
	car.yaw = randf_range(0.25, 0.5) * (1 if randf() < 0.5 else -1) # Thrown down, not parked.
	car.from = from
	car.age = -0.45 if from.is_finite() else 0.0 # It cannot be taken while it flies.
	lying.append(car)


func _gather(here: Vector3, delta: float) -> void:
	if wilds > 0.0:
		_wild -= delta
		if _wild <= 0.0:
			_wild = wilds
			_drop(WILD, here + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 6.0, 8.0)
	for car: Car in lying.duplicate():
		car.age += delta
		car.left -= delta
		if car.age >= 0.0 and car.spot.distance_to(here) < TOUCH:
			lying.erase(car)
			_couple(car, here)
		elif car.left <= 0.0:
			lying.erase(car)


func _couple(car: Car, here: Vector3) -> void:
	if car.kind == WILD:
		car.kind = wanted() if wanted() else tail[-1].kind if tail else kinds.pick_random()
	told.picked += 1
	if app.notice == BACK: # Understood.
		app.notice = ""
	var fits := tail.size() > 0 and tail[-1].kind == car.kind
	merged.clear()
	if not fits:
		_explain(car.kind)
	car.fly = 0.0
	car.taken = car.spot
	car.tile = Rect2()
	car.kick = 1.0
	car.age = 1.0
	tail.append(car)
	app.sfx.cue("token", 1.3 if fits else 0.9)
	if tail.size() > most:
		tail.pop_front()
		told.pushed += 1
	_join(here)


## A pair is covered up, or there are two of a kind that do not stand side by side: said once, shown always.
func _explain(kind: String) -> void:
	var pair := wanted() != ""
	if pair:
		for i in _need(tail[-1].kind) - 1:
			tail[-1 - i].jolt = 1.0
	if (pair or tail.any(func(car: Car) -> bool: return car.kind == kind)) and not _said.has(APART):
		_said[APART] = true
		app.tell(APART, 3.0)


## Three equal ones at the end are one great one.
func _join(here: Vector3) -> void:
	var kind := tail[-1].kind
	var need := _need(kind)
	if tail.size() < need or not tail.slice(-need).all(func(car: Car) -> bool: return car.kind == kind):
		return
	for i in need:
		var ghost: Car = tail.pop_back()
		ghost.age = 0.0
		_ghosts.append(ghost)
		merged.push_front(ghost)
	merged_for = 0.5
	made += 1
	missing = ""
	if told.first < 0.0:
		told.first = app.run.clock
	app.evolve()
	app.sfx.cue("edict_strike")
	app.tell(Say.put("并成「%s」！", named(Letters.GREAT[kind])), 1.6)
	_sweep(here, BLAST, Letters.LOOKS[kind][1])
	if app.lord and is_instance_valid(app.lord) and app.lord.alive: # 將 feels every new one, wherever he stands.
		app.strikes.land(app.lord.global_position * Vector3(1, 0, 1), 4.0, Letters.LOOKS[kind][1], 0.35)
		app.strikes.harm([app.lord], MERGE)
	enlist(kind)


## Everybody around falls. Only the general does not.
func _sweep(here: Vector3, reach: float, color: Color) -> void:
	app.run.invulnerable = maxf(app.run.invulnerable, 0.8)
	app.strikes.land(here, reach, color)
	for mob: Node3D in app.strikes.near(here, reach):
		if not &"GIRTH" in mob:
			app.strikes.harm([mob], 40)


## A great one joins the train, or the one of its kind grows.
func enlist(kind: String) -> void:
	for car in greats:
		if car.kind == kind:
			car.level = mini(TOP, car.level + 1)
			car.age = 0.0
			car.wait = 0.5
			return
	var car := Car.new(kind, app.pilot.global_position)
	car.level = 1
	car.wait = 0.5
	greats.append(car)


# ---- The train ----

## A chain of stiff links behind the mech: first the great ones, two abreast, then the hand. Standing still or turning on
## the spot moves nothing but its head, and no joint bends so far that the train could curl up. All of it is measured as
## it is seen from above, so that no character hides the next one, whichever way they drive.
func _follow(here: Vector3, delta: float) -> void:
	var rows := ceili(greats.size() / 2.0)
	while _links.size() < rows + tail.size():
		_links.append(_links[-1] if _links else Vector2(here.x - 1.0, here.z * DEPTH))
	_links.resize(rows + tail.size())
	var before := Vector2(here.x, here.z * DEPTH)
	var line := Vector2.ZERO # From the one before to the one before that.
	for i in _links.size():
		var long := (HEAD + 0.8 if i == 0 else ROW) if i < rows else HEAD if i == 0 else ROW * 0.85 if i == rows else GAP
		var way := (_links[i] - before).normalized()
		if way == Vector2.ZERO:
			way = Vector2.LEFT
		if line:
			var bend := (-line).angle_to(way)
			way = (-line).rotated(clampf(bend, -BEND, BEND))
		_links[i] = before + way * long
		line = -way
		before = _links[i]
		if i >= rows:
			_drive(tail[i - rows], before, delta)
			continue
		var alone := i * 2 == greats.size() - 1
		for side in 1 if alone else 2:
			_drive(greats[i * 2 + side], before + way.orthogonal() * (0.0 if alone else ASIDE * (side * 2 - 1)), delta)


func _drive(car: Car, seat: Vector2, delta: float) -> void:
	var room: float = app.EDGE + 1.0
	var goal := Vector3(clampf(seat.x, -room, room), 0, clampf(seat.y / DEPTH, -room, room))
	var moved := (goal - car.spot) * (1.0 - exp(-11.0 * delta))
	car.spot += moved
	car.roll += (moved.z + absf(moved.x)) / (0.4 if car.level else 0.25)
	car.yaw = lerpf(car.yaw, clampf(moved.x / maxf(delta, 0.001) * 0.05, -0.35, 0.35), 1.0 - exp(-8.0 * delta))
	car.kick = move_toward(car.kick, 0.0, delta * 3.2)
	car.age += delta


## The great ones strike as soon as somebody is there.
func _strike(delta: float) -> void:
	for car in greats:
		car.wait -= delta
		if car.wait > 0.0:
			continue
		var blow: Dictionary = app.strikes.LIST[car.kind]
		var size := wide * (1.0 + 0.2 * (car.level - 1))
		var foe: Node3D = app.strikes.closest(car.spot, blow.get("far", blow.reach) * size * 0.9)
		if not foe:
			car.wait = 0.2
			continue
		car.wait = blow.every
		car.kick = 1.0
		app.strikes.strike(car.kind, car.spot, foe.global_position - car.spot, 1.0 + 0.5 * (car.level - 1), size)


func hit(_amount: int) -> bool:
	if _done:
		return true
	app.run.struck()
	app.run.invulnerable = 2.0
	told.hits += 1
	var here: Vector3 = app.pilot.global_position
	var spilt: Array[String] = []
	lost.clear()
	merged.clear()
	lost_for = 0.6
	for i in mini(loss, tail.size()):
		lost.push_front(tail.pop_back())
		spilt.append(lost[0].kind)
	if spilt.is_empty(): # No singles left: the last great one breaks.
		if greats.is_empty():
			app.run.finish(false)
			return true
		var last := greats[-1]
		told.broken += 1
		for i in 3:
			spilt.append(last.kind)
		broke = last.kind
		last.level -= 1
		if last.level == 0:
			greats.pop_back()
	_shove(here)
	if told.hits <= 2:
		app.tell(LIFELINE if told.hits == 1 else BACK, 2.0 if told.hits == 1 else SPILL)
	var turn := randf() * TAU
	for i in spilt.size():
		_drop(spilt[i], here + Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / spilt.size()) * randf_range(4.5, 7.0), SPILL, here)
		lying[-1].spilt = true
	return true


## Who stands close is thrown back, so that one blow is one blow and not five.
func _shove(here: Vector3) -> void:
	for mob: Node3D in app.strikes.near(here, SHOVE):
		if not &"GIRTH" in mob:
			var off := (mob.global_position - here) * Vector3(1, 0, 1)
			var to := here + (off.normalized() if off else Vector3.RIGHT) * (SHOVE + 0.8)
			mob.position = Vector3(clampf(to.x, -app.EDGE, app.EDGE), mob.position.y, clampf(to.z, -app.EDGE, app.EDGE))


# ---- 將 ----

func _general(delta: float) -> void:
	if app.run.number < app._plans.size() or _done:
		return
	if not app.lord:
		if app.run.left <= BOSS_AT:
			app.send("將", boss, app.pilot)
			app.lord.summon.connect(func(at: Vector3) -> void: _reinforce(at, 3))
			app.lord.destroyed.connect(_fallen)
		return
	# When the time is up nobody new comes by himself, but without enemies there are no characters either.
	_call -= delta
	if app.run.left <= 0.0:
		_late += delta
		if _call <= 0.0 and get_tree().get_nodes_in_group(&"mobs").size() < CROWD:
			_call = 2.2
			_reinforce(Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * (app.EDGE - 1.0), 7 + int(maxf(0.0, _late - 20.0) / 12.0)) # More and more: no fight lasts for ever.


func _reinforce(at: Vector3, count: int) -> void:
	var line := plan()
	for i in count:
		var foe := Drone.new()
		app.waves.add_child(foe)
		foe.global_position = at + Vector3(i % 3 - 1, 0, i / 3 - 1) * 1.6
		app.waves.add_foe(foe)
		var kind := _cast("口")
		foe.deploy(false, line.speed * randf_range(1.0, 1.3))
		foe.attune(kind if kind != "口" else "", line.health[0])
		app.waves.spawned.emit(foe, kind)


## His army falls with him.
func _fallen() -> void:
	_done = true
	app.run.left = 0.0
	for mob: Node3D in app.strikes.near(Vector3.ZERO, 60.0):
		if mob != app.lord:
			mob.take_hit(999)


# ---- Between two stages ----

func question(_number: int) -> String:
	return "给队伍添一样"


## A blow that the mech itself carries from now on, and two that change the rules of the tail.
func offer(number: int) -> Array:
	var cards: Array = app.strikes.cards(1)
	var rest := _boosts(number)
	rest.shuffle()
	return cards + rest.slice(0, 2)


func _boosts(number: int) -> Array:
	var next: Array = ["木", "火", "土"].filter(func(one: String) -> bool: return one in kinds or app._plans[number].kinds == 5)
	var pair: String = next.pick_random() if next else "木"
	var all := {
		"double": {"glyph": {"木": "林", "火": "炎", "土": "圭"}[pair], "name": "成双就并", "text": Say.put("%s两个就能并", named(pair)), "color": Words.color(pair), "take": func() -> void:
			double = pair
			for i in 1: _drop(pair, app.pilot.global_position + Vector3(4.0, 0, 0), 9.0)},
		"wilds": {"glyph": "活", "name": "活字", "text": "12 秒来一个百搭", "take": func() -> void: wilds = 12.0},
		"chain": {"glyph": "锁", "name": "铁索连环", "text": "挨打只掉 1 个", "take": func() -> void: loss = 1},
		"wide": {"glyph": "巨", "name": "放大", "text": "大字范围 +30%", "take": func() -> void: wide += 0.3},
	}
	var left := []
	for id: String in all:
		if not _taken.has(id):
			var card: Dictionary = all[id]
			var take: Callable = card.take
			card.kind = "boost"
			card.take = func() -> void:
				_taken[id] = true
				take.call()
			left.append(card)
	return left


func _level(kind: String) -> int:
	for car in greats:
		if car.kind == kind:
			return car.level
	return 0


# ---- Picture ----

func _show(here: Vector3) -> void:
	convoy.clear()
	var want := wanted()
	var beat := 0.5 + 0.5 * sin(app.run.clock * 9.0)
	for car in tail:
		var pop := 1.0 + 0.35 * car.kick
		convoy.letter(car.kind, _stand(car, car.spot + Vector3.UP * 0.5 * sin(PI * car.kick), pop), 0.0, 0.35 * car.kick, 1.0, car.roll)
		convoy.mark(car.spot, 1.15, JADE, 1.0, 0.0, 0.75)
	for i in greats.size() + tail.size():
		var car := greats[i] if i < greats.size() else tail[i - greats.size()]
		if car.level == 0 or car.age > 0.95: # A new great one is still in the air.
			var before := i - 2 if i < greats.size() else i - 1
			convoy.rod(here if before < 0 else greats[before].spot if before < greats.size() else tail[before - greats.size()].spot, car.spot)
	if want: # The end of the tail is ready.
		for i in _need(want) - 1:
			convoy.mark(tail[-1 - i].spot, 1.5, GOLD, 1.0, 1.0, 0.0)
	for car in greats:
		_show_great(car, here)
	for ghost: Car in _ghosts:
		ghost.age += get_physics_process_delta_time()
		var t := clampf(ghost.age / 0.22, 0.0, 1.0)
		convoy.letter(ghost.kind, _stand(ghost, ghost.spot.lerp(here + Vector3.UP * 1.6, t * t), 1.0 - 0.5 * t), 1.0, t)
	_ghosts = _ghosts.filter(func(ghost: Car) -> bool: return ghost.age < 0.22)
	for car in lying:
		_show_lying(car, want, beat)
	for body: Node3D in carriers:
		if body.alive:
			var good: bool = carriers[body] == want
			var over := body.global_position + Vector3(0, 1.75 + (0.15 * beat if good else 0.0), 0)
			convoy.letter(carriers[body], Transform3D(Basis.from_scale(Vector3.ONE * (0.75 if good else 0.55)), over), beat if good else 0.0, 0.0, 1.0, Convoy.OVER)
			if good:
				convoy.mark(body.global_position, 1.4, GOLD, 1.0, 1.0, 0.0, true)
				convoy.arrow(over + Vector3(0, 1.75 + 0.3 * beat, 0), 0.9)
	convoy.me(app.pilot.global_position + Vector3(0, 3.5, -0.5))
	convoy.show_all()


func _show_great(car: Car, here: Vector3) -> void:
	# A new one rises over the mech, everybody sees what it is, and then it takes its place.
	var size := 1.0 + 0.1 * (car.level - 1)
	var away := smoothstep(0.55, 0.95, car.age)
	var grown := clampf(car.age / 0.25, 0.0, 1.0)
	var swell := lerpf(0.3, 1.0, grown) * (1.0 + 0.35 * sin(PI * minf(1.0, car.age / 0.55)))
	var up := (here + Vector3(0, 2.4, 0.4)).lerp(car.spot, away)
	up.y += 0.9 * sin(PI * car.kick)
	convoy.letter(car.kind + "!", _stand(car, up, size * swell * (1.0 + 0.12 * car.kick)), 0.15 + 0.9 * car.kick + 0.6 * (1.0 - away), maxf(0.5 * (1.0 - grown), 0.25 * car.kick), 1.0, car.roll)
	for i in car.level: # A ring for each level.
		convoy.mark(car.spot, (1.9 + 0.35 * i) * away, GOLD if i else Letters.LOOKS[car.kind][0], 1.0, car.kick if i == 0 else 0.0, 0.8 if i == 0 else 0.0)


func _show_lying(car: Car, want: String, beat: float) -> void:
	var good := car.kind == want or car.kind == WILD
	var at := car.spot
	if car.age < 0.0: # Knocked off, it flies there in a bow.
		var t := 1.0 + car.age / 0.45
		at = car.from.lerp(car.spot, t) + Vector3.UP * 2.6 * sin(PI * t)
	else:
		at.y += 0.25 + 0.12 * sin(car.age * 5.0) if good else 0.0
	var late := car.left < 1.6 and fmod(car.left, 0.3) < 0.13
	var flash := 0.5 if late else 0.22 + 0.22 * sin(car.age * 14.0) if car.spilt else 0.0
	# Flat on the board, those of the train stand upright.
	var place := _stand(car, at, 1.2 if good else 1.0)
	place.basis *= Basis(Vector3.RIGHT, -0.75 if car.age >= 0.0 else 0.0)
	place.origin += Vector3(0, 0.2, 0.55) if car.age >= 0.0 else Vector3.ZERO
	convoy.letter(car.kind, place, beat if good else 0.0, flash, 1.0 if good or car.spilt or not want else 0.6, Convoy.OVER)
	var color: Color = GOLD if good else Letters.LOOKS[car.kind][1]
	convoy.mark(car.spot, 1.9 if good else 1.45, color, minf(1.0, car.left / (SPILL if car.spilt else LIFE)), 1.0 if good else 0.0, 0.8, true)
	if good:
		convoy.arrow(at + Vector3(0, 2.5 + 0.35 * beat, 0), 1.3)


func _stand(car: Car, at: Vector3, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, car.yaw).scaled(Vector3.ONE * size), at)


func paint(page: Control, box: Rect2) -> void:
	Hand.paint(page, box, self)


## Every mesh, mark and state at once: singles, great ones of all levels, awaited ones, somebody who carries one, a hit.
func parade() -> void:
	var here: Vector3 = app.pilot.global_position * Vector3(1, 0, 1)
	var all: Array = Letters.GREAT.keys()
	greats.clear()
	tail.clear()
	for i in all.size():
		for k in i % TOP + 1:
			enlist(all[i])
		var at := here + Vector3(i * 2.4 - 4.8, 0, 5.0)
		tail.append(Car.new(all[i], at))
		_drop(all[i], at + Vector3(0, 0, 2.5), LIFE)
		_drop(all[i], at + Vector3(0, 0, -9.0), LIFE, here)
	tail.append(Car.new(all[-1], here + Vector3(0, 0, 4))) # Now one is awaited, and this one carries it.
	_drop(WILD, here + Vector3(6, 0, 2), LIFE)
	var foe := Drone.new()
	app.waves.add_child(foe)
	foe.global_position = here + Vector3(7, 0, -3)
	app.waves.add_foe(foe)
	foe.deploy(false, 0.5)
	foe.attune(all[-1], 9)
	app.waves.spawned.emit(foe, all[-1])
	for car in tail.slice(0, 3):
		var ghost := Car.new(car.kind, car.spot)
		_ghosts.append(ghost)
	app.strikes.land(here, BLAST, JADE)


func report(won: bool) -> Dictionary:
	var next := "再来一局，并齐五个大字"
	if missing:
		next = Say.put("只差一个「%s」就并成「%s」", [named(missing), named(Letters.GREAT[missing])])
	elif not won:
		next = "队尾有两个一样的，就等第三个"
	return {"title": "破阵" if won else "队伍散了", "line": "" if won else Say.put("撑到第 %d 阵", app.run.number), "next": next,
		"rows": [["并成大字", Say.put("%d 个", made)], ["最长的队伍", Say.put("%d 节", longest)], ["击破", app.run.kills]]}
