extends RefCounted
## One fight of 造字, without any picture. Two boards, a round and a seed always give the same fight, on every
## machine: only whole numbers, and dice of its own. It is over when a core has no health left.
## `fight()` returns everything that happened, and the picture plays that back.

const Words := preload("res://zaozi/words.gd")
const Board := preload("res://zaozi/board.gd")
const TICKS := 10 # Per second.
const STORM := 30 * TICKS # From here on both cores lose health, every second more.
const STORM_STEP := 2 # Per cent of the health.
const LIMIT := 60 * TICKS
const COUNTER := 30 # Per cent more against the main element of the other side.
const NURTURE := 12 # Per cent faster for each neighbour whose element feeds this one.
const NURTURES := 3
const REST := 20 # After a hold a character cannot be held again for so many ticks.
const DODGES := 2
const WARD := 30 # Per cent of the health.
const REGEN := 3 * TICKS

var sides: Array[Dictionary] = []
var events: Array[Dictionary] = []
var tick := 0
var _dice := 0


## Health of a core in a round. Both sides have the same.
static func health(number: int) -> int:
	var n := maxi(0, number - 1)
	return 30 + 17 * n + n * n / 2


## {winner: 0 left or 1 right, ticks, events, sides: [{units, health, hp, main ...}]}
static func fight(left: Board, right: Board, number: int, dice: int) -> Dictionary:
	return new()._run([left, right], number, dice)


func _run(boards: Array, number: int, dice: int) -> Dictionary:
	_dice = dice & 0x7fffffff
	for board: Board in boards:
		sides.append(_side(board, health(number)))
	for s in 2:
		_open(s)
	while tick < LIMIT and sides[0].hp > 0 and sides[1].hp > 0:
		tick += 1
		# Neither side always moves first.
		for turn in 2:
			_step((tick + turn) % 2)
		if tick >= STORM and tick % TICKS == 0:
			_storm()
	# Whose core fell deeper has lost. If both are equal, the left side wins.
	var winner := 0 if sides[0].hp >= sides[1].hp else 1
	return {"winner": winner, "ticks": tick, "events": events, "sides": sides}


func _side(board: Board, hp: int) -> Dictionary:
	var units := board.units()
	var side := {"units": units, "main": Board.main_element(units), "hp": hp, "health": hp,
		"shield": 0, "dodge": 0, "power": 0, "regen": 0, "words": 0, "wood": 0, "kinds": 0}
	var kinds := {}
	for unit in units:
		# clock counts hundredths of a tick. fire is what this unit has set on the other core and is still to burn.
		unit.merge({"clock": 0, "speed": 100, "cd": 0, "acts": 0, "held": 0, "rest": 0, "fire": 0, "saved": false,
			"damage": 0, "heal": 0, "guard": 0, "hold": 0, "always": "", "much": 0})
		if unit.word == "":
			continue
		var fed := 0
		for next: int in unit.near:
			fed += int(Words.Wuxing.is_generating(units[next].element, unit.element))
		unit.speed += NURTURE * mini(fed, NURTURES)
		var data: Dictionary = Words.WORDS[unit.word]
		if data.has("always"):
			unit.always = data.always[0]
			unit.much = data.always[1]
		unit.cd = data.cd * 100
		if data.get("ready", false):
			unit.clock = unit.cd - 500
		side.words += 1
		side.wood += int(unit.element == "木")
		kinds[unit.element] = true
	side.kinds = kinds.size()
	return side


## What works before the first blow.
func _open(s: int) -> void:
	var side := sides[s]
	for u: int in side.units.size():
		var unit: Dictionary = side.units[u]
		if unit.word:
			if unit.always == "guard":
				_shield(s, u, unit.much)
			continue
		var element: String = unit.element
		var much: int = Words.ALONE[element]
		match element:
			"木":
				side.hp += much
				side.health += much
			"火":
				_ignite(s, u, much)
			"土":
				_shield(s, u, much)
			"金":
				side.power += much
			"水":
				side.regen += much


func _step(s: int) -> void:
	var side := sides[s]
	for u: int in side.units.size():
		var unit: Dictionary = side.units[u]
		if unit.word == "":
			if unit.element == "水" and tick % REGEN == 0:
				_heal(s, u, Words.ALONE["水"])
			continue
		if unit.held > 0:
			unit.held -= 1
			if unit.held == 0:
				unit.rest = REST
				_tell("free", s, u)
			continue
		unit.rest = maxi(0, unit.rest - 1)
		unit.clock += unit.speed
		if unit.clock >= unit.cd:
			unit.clock -= unit.cd
			_act(s, u)
	if tick % TICKS == 0:
		_scorch(s)


func _act(s: int, u: int) -> void:
	var side := sides[s]
	var unit: Dictionary = side.units[u]
	_tell("act", s, u)
	for part: Array in Words.WORDS[unit.word].act:
		var n: int = part[1]
		match part[0]:
			"hit":
				_hit(s, u, n)
			"ram":
				_hit(s, u, n, "ram")
			"smash":
				_hit(s, u, n, "smash")
			"salvo":
				for i: int in part[2]:
					_hit(s, u, n)
			"grove":
				_hit(s, u, n + side.wood)
			"crowd":
				_hit(s, u, n + part[2] * side.words)
			"harvest":
				_hit(s, u, n + tick / TICKS / part[2])
			"grow":
				_hit(s, u, n + part[2] * unit.acts)
			"bolt":
				_hit(s, u, n + _roll(part[2] - n + 1))
			"hurl":
				if side.shield > 0:
					_hit(s, u, maxi(1, side.shield * n / 100))
			"burn":
				_ignite(s, u, n)
			"kindle":
				for other: Dictionary in side.units:
					other.fire += other.fire * n / 100
			"heal":
				_heal(s, u, n)
			"harmony":
				_heal(s, u, n * side.kinds)
			"shield":
				_shield(s, u, n)
			"dodge":
				side.dodge = mini(DODGES, side.dodge + n)
				_tell("dodge", s, u, side.dodge)
			"wash":
				_wash(s, u, n)
			"stun", "root", "jail":
				_hold(s, u, part[0], n)
			"rouse":
				for next: int in unit.near:
					_rush(s, next, n)
			"light":
				for next: int in side.units.size():
					if next != u:
						side.units[next].held = 0
						_rush(s, next, n)
			"water":
				for next: int in side.units.size():
					if next != u and side.units[next].element == "木":
						_rush(s, next, n)
			"soak":
				for other: Dictionary in sides[1 - s].units:
					other.clock = maxi(0, other.clock - n * 100)
				_tell("soak", s, u)
	unit.acts += 1
	# Neighbours that answer. They do not answer each other.
	for next: int in unit.near:
		var other: Dictionary = side.units[next]
		if other.held > 0:
			continue
		match other.always:
			"follow":
				_hit(s, next, other.much)
			"stove":
				_ignite(s, next, other.much)


## Damage of a unit with everything that makes it stronger.
func _strength(s: int, u: int, amount: int) -> int:
	var percent: int = 100 + sides[s].power
	if Words.Wuxing.is_countering(sides[s].units[u].element, sides[1 - s].main):
		percent = percent * (100 + COUNTER) / 100
	return maxi(1, (amount * percent + 50) / 100)


func _hit(s: int, u: int, amount: int, how := "") -> void:
	var foe := sides[1 - s]
	if foe.dodge > 0:
		foe.dodge -= 1
		_tell("miss", s, u)
		return
	var much := _strength(s, u, amount)
	var through := much
	if how != "ram" and foe.shield > 0:
		var force := much * 2 if how == "smash" else much
		var stopped: int = mini(foe.shield, force)
		foe.shield -= stopped
		through -= (stopped + 1) / 2 if how == "smash" else stopped
	foe.hp -= through
	sides[s].units[u].damage += much
	_tell("hit", s, u, much)
	_rescue(1 - s)
	for v: int in foe.units.size():
		var other: Dictionary = foe.units[v]
		if other.always == "thorns":
			var back := maxi(1, much * other.much / 100)
			sides[s].hp -= back
			other.damage += back
			_tell("thorns", 1 - s, v, back)
			_rescue(s)


func _ignite(s: int, u: int, amount: int) -> void:
	var much := _strength(s, u, amount)
	sides[s].units[u].fire += much
	_tell("burn", s, u, much)


## A quarter of what is left burns every second. No shield helps.
func _scorch(s: int) -> void:
	var sum := 0
	for unit: Dictionary in sides[s].units:
		if unit.fire > 0:
			var much: int = (unit.fire + 3) / 4
			unit.fire -= much
			unit.damage += much
			sum += much
	if sum > 0:
		sides[1 - s].hp -= sum
		_tell("scorch", s, -1, sum)
		_rescue(1 - s)


func _wash(s: int, u: int, amount: int) -> void:
	for unit: Dictionary in sides[1 - s].units:
		var off: int = mini(amount, unit.fire)
		unit.fire -= off
		amount -= off
	_tell("wash", s, u)


func _heal(s: int, u: int, amount: int) -> void:
	var side := sides[s]
	var much: int = clampi(side.health - side.hp, 0, amount)
	side.hp += much
	side.units[u].heal += much
	if much > 0:
		_tell("heal", s, u, much)


func _shield(s: int, u: int, amount: int) -> void:
	sides[s].shield += amount
	sides[s].units[u].guard += amount
	_tell("shield", s, u, amount)


## stun takes any character, root the fastest, jail the dearest.
func _hold(s: int, u: int, how: String, time: int) -> void:
	var units: Array = sides[1 - s].units
	var free := range(units.size()).filter(func(v: int) -> bool:
		return units[v].word != "" and units[v].held == 0 and units[v].rest == 0)
	if free.is_empty():
		return
	var chosen: int = free[0]
	if how == "stun":
		chosen = free[_roll(free.size())]
	for v: int in free:
		if how == "jail" and units[v].price > units[chosen].price:
			chosen = v
		elif how == "root" and units[v].cd * units[chosen].speed < units[chosen].cd * units[v].speed:
			chosen = v
	units[chosen].held = time
	sides[s].units[u].hold += time
	events.append({"t": tick, "kind": how, "side": s, "unit": u, "amount": time, "target": chosen})


func _rush(s: int, u: int, time: int) -> void:
	var unit: Dictionary = sides[s].units[u]
	if unit.word and unit.held == 0:
		unit.clock += time * 100
		_tell("rush", s, u)


## 仙 brings the core back once, even from the very blow that would have ended the fight.
func _rescue(s: int) -> void:
	var side := sides[s]
	for u: int in side.units.size():
		if side.hp * 100 >= side.health * WARD:
			return
		var unit: Dictionary = side.units[u]
		if unit.always == "ward" and not unit.saved:
			unit.saved = true
			_heal(s, u, side.health * unit.much / 100)
			_tell("ward", s, u)


## The end of every fight that takes too long.
func _storm() -> void:
	var step := (tick - STORM) / TICKS + 1
	for s in 2:
		sides[s].hp -= maxi(step, sides[s].health * step * STORM_STEP / 100)
	_tell("storm", 0, -1, step)
	for s in 2:
		_rescue(s)


func _tell(kind: String, s: int, u: int, amount := 0) -> void:
	events.append({"t": tick, "kind": kind, "side": s, "unit": u, "amount": amount,
		"hp": [maxi(0, sides[0].hp), maxi(0, sides[1].hp)], "shield": [sides[0].shield, sides[1].shield]})


func _roll(count: int) -> int:
	_dice = (_dice * 1103515245 + 12345) & 0x7fffffff
	return (_dice >> 12) % count
