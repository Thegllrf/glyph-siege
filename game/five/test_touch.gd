extends SceneTree
## godot --headless --fixed-fps 60 --path game -s res://five/test_touch.gd
## What the 命格 does to enemies, first with dummies and then in the real siege.

const Wheel := preload("res://five/wheel.gd")
const Touch := preload("res://five/touch.gd")
var failures := 0
var touch: Node3D
var weapon := Gun.new()
var pilot := Node3D.new()
var mended := 0


class Gun extends Node3D:
	signal landed(target: Node3D, dealt: int)
	var damage := 4.0


class Dummy extends Node3D:
	var hp := 100

	func _init(at: Vector3) -> void:
		position = at
		add_to_group("mobs")

	func take_hit(amount: int) -> void:
		hp -= amount
		if hp <= 0:
			remove_from_group("mobs")
			queue_free()


class Titan extends Dummy:
	const GIRTH := 2.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _line(places: Array) -> Array:
	for old in get_nodes_in_group("mobs"):
		old.free()
	var made := []
	for x: float in places:
		made.append(Dummy.new(Vector3(x, 0, 0)))
		root.add_child(made.back())
	touch.clear()
	mended = 0
	return made


func _with(counts: Array) -> void:
	touch.fate = Wheel.read(counts)


func _run() -> void:
	touch = Touch.new()
	for node: Node in [weapon, pilot, touch]:
		root.add_child(node)
	touch.setup(weapon, pilot)
	touch.mended.connect(func(amount: int) -> void: mended += amount)
	await _single()
	await _pairs()
	await _whole()
	await _odds()
	for node: Node in [weapon, pilot, touch]:
		node.queue_free()
	await process_frame
	await _siege()
	print("Touch checks: %d failures" % failures)
	quit(1 if failures else 0)


func _single() -> void:
	_with([10, 0, 0, 0, 0])
	var foes := _line([3.0, 5.0, 6.0, 12.0])
	touch.touch(foes[0], 6)
	_check(foes.map(func(foe: Dummy) -> int: return foe.hp) == [100, 97, 100, 100], "金 jumps to the nearest other one")
	touch.touch(foes[3], 6)
	_check(foes[2].hp == 100, "but not far")
	_with([0, 10, 0, 0, 0])
	for i in Touch.HITS_FOR_REPAIR * 2:
		touch.touch(foes[0], 1)
	_check(mended == 2, "木 repairs the core")
	_with([0, 0, 10, 0, 0])
	touch.touch(foes[0], 1)
	foes[0].position.x = 1.0
	foes[1].position.x = 4.0
	await _wait(2)
	_check(foes[0].position.x == 3.0 and foes[1].position.x == 4.0, "水 holds only the enemy that was hit")
	await _wait(int(Touch.COLD * 60) + 2)
	foes[0].position.x = 1.0
	await _wait(2)
	_check(foes[0].position.x == 1.0, "and lets it go")
	foes = _line([3.0, 4.0, 9.0])
	_with([0, 0, 0, 10, 0])
	touch.touch(foes[0], 1)
	_check(foes[0].hp == 100, "火 burns a moment later")
	await _wait(int(Touch.FLAME_DELAY * 60) + 3)
	_check(foes[0].hp == 98 and foes[1].hp == 98 and foes[2].hp == 100, "everyone around")
	_with([0, 0, 0, 0, 10])
	touch.touch(foes[0], 1)
	await _wait(20)
	_check(absf(foes[0].position.x - 3.0 - Touch.SHOVE) < 0.35 and foes[1].position.x == 4.0, "土 throws back: %s" % foes[0].position.x)
	var titan := Titan.new(Vector3(4, 0, 0))
	root.add_child(titan)
	touch.touch(titan, 1)
	_with([0, 0, 10, 0, 0])
	touch.touch(titan, 1)
	await _wait(20)
	_check(titan.position.x == 4.0 and touch._frozen.is_empty(), "A giant is neither moved nor frozen")


func _pairs() -> void:
	_with([5, 0, 5, 0, 0]) # 寒锋
	var foes := _line([3.0, 4.0, 5.0])
	touch.touch(foes[0], 6)
	_check(foes[1].hp == 97 and foes[2].hp == 100 and touch._frozen.keys() == [foes[0], foes[1]], "寒锋 jumps and freezes both")
	_with([0, 5, 0, 5, 0]) # 薪火
	foes = _line([3.0, 3.5, 4.0, 4.5])
	for i in 2:
		touch.touch(foes[0], 1)
	await _wait(30)
	_check(foes[1].hp == 96 and mended == 8 / Touch.HITS_FOR_REPAIR, "薪火 burns, and the fire repairs: %d" % mended)
	_with([0, 5, 5, 0, 0]) # 春汛
	foes = _line([3.0, 4.0, 9.0])
	touch.touch(foes[0], 1)
	_check(touch._frozen.size() == 2, "春汛 freezes a group")
	_with([0, 0, 0, 5, 5]) # 熔岩
	foes = _line([3.0, 5.0])
	touch.touch(foes[0], 1)
	await _wait(45)
	_check(foes[1].hp == 98 and foes[1].position.x > 6.0, "熔岩 burns far and throws back")
	_with([5, 0, 0, 0, 5]) # 开山
	foes = _line([3.0, 4.0, 5.0, 6.0, 7.0])
	touch.touch(foes[0], 6)
	_check(foes[3].hp == 97 and foes[4].hp == 100 and touch._shoved.has(foes[0]), "开山 throws back and jumps to three")
	_with([0, 0, 6, 5, 0]) # 水克火
	foes = _line([3.0, 4.0])
	touch.touch(foes[0], 6)
	_check(touch._frozen.size() == 1 and touch._flames.is_empty(), "In 相冲 only the leading element")


func _whole() -> void:
	_with([4, 4, 4, 4, 4])
	var foes := _line([3.0, 4.0])
	for i in 5:
		touch.touch(foes[0], 6)
	_check(foes[1].hp == 97 and touch._sap % Touch.HITS_FOR_REPAIR != 0 and touch._frozen.size() == 1
		and touch._flames.size() == 1 and touch._shoved.size() == 1, "混元 takes all five in turn")
	foes = _line([3.0, 4.0, 20.0])
	touch.wave(Vector3.ZERO, 9.0)
	_check(foes[0].hp == 96 and foes[2].hp == 100 and touch._frozen.size() == 2 and touch._shoved.size() == 2
		and touch._flames.size() == 1, "The great strike brings all five")
	foes = _line([3.0])
	_with([0, 0, 0, 0, 0])
	touch.wave(Vector3.ZERO, 9.0)
	_check(foes[0].hp == 100 and touch._frozen.is_empty(), "Without a 命格 it brings none")
	# The enemy may be gone before its effect ends.
	_with([0, 0, 5, 0, 5])
	foes = _line([3.0])
	touch._freeze(foes[0])
	touch._push(foes[0])
	foes[0].free()
	await _wait(3)
	_check(touch._frozen.is_empty() and touch._shoved.is_empty(), "Forgets the ones that are gone")


func _odds() -> void:
	seed(3)
	_with([0, 0, 0, 10, 0])
	var foes := _line([3.0])
	for more: float in [0.0, 0.5]:
		touch.more = more
		touch.clear()
		for i in 2000:
			weapon.landed.emit(foes[0], 1)
		var share: float = touch._flames.size() / 2000.0
		_check(absf(share - 0.3 * (1.0 + more)) < 0.04, "Share of the hits: %s" % share)
	touch.more = 0.0
	touch.clear()
	_with([0, 0, 0, 9, 0])
	weapon.landed.emit(foes[0], 1)
	_check(touch._flames.is_empty(), "Nothing before the 命格 is formed")
	foes[0].free()
	await process_frame


func _siege() -> void:
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	app.start(480)
	var purse: Node = app.forge
	var siege: Node = app.siege
	var health: int = app.run.max_hp
	var core: int = siege.keep.max_hp
	purse.wheel.gain(1, 10)
	purse.wheel.gain(4, 2)
	_check(app.run.max_hp == health + 2 and siege.keep.max_hp == core + 6, "Held tokens are attributes")
	purse.wheel.sell(1, true)
	_check(app.run.max_hp == health and siege.keep.max_hp == core + 6, "and sold ones are not")
	# Selling and collecting again makes room, it does not heal a second time.
	app.run.hp = 3
	siege.keep.hp = 20
	purse.wheel.gain(1, 10)
	purse.wheel.sell(4, true)
	purse.wheel.gain(4, 2)
	_check(app.run.max_hp == health + 2 and app.run.hp == 3, "Health that was given before is not given again")
	_check(siege.keep.max_hp == core + 6 and siege.keep.hp == 20, "nor that of the core")
	purse.wheel.gain(1, 5)
	_check(app.run.max_hp == health + 3 and app.run.hp == 4, "More than ever before heals")
	purse.wheel.sell(1, true)
	purse.wheel.gain(0, 10)
	_check(app.weapon.damage > 1.2 and app.weapon.element == "金", "The weapon takes the leading element")
	# Coins and tokens.
	var money: int = purse.wallet
	purse._collect(purse.COIN, 1)
	_check(purse.wallet == money + purse.COIN_WORTH[0] and purse.stock[0] == 10, "A coin is money")
	purse._collect(3, 1)
	_check(purse.stock[3] == 1, "A token is held once, whatever leads")
	# The breath.
	var fallen := Dummy.new(Vector3.ZERO)
	var ready: int = siege.edict.charges
	purse.breath = purse.need() - 1
	purse.on_kill(fallen)
	_check(siege.edict.charges == ready + 1 and purse.breath < 1.0, "Kills bring a great strike")
	siege.edict.charges = siege.MOST_STRIKES
	purse.breath = purse.need() - 1
	purse.on_kill(fallen)
	_check(siege.edict.charges == siege.MOST_STRIKES, "but only so many")
	fallen.free()
	# The services, in the break.
	app.run.held = 1
	siege.intermission()
	siege.track.pending = 0
	siege._next()
	purse.wallet = 200
	siege._turn(3)
	_check(purse.stock[3] == 0 and purse.stock[4] == 3 and purse.wallet == 190, "火 turns into 土: %s %d" % [purse.stock, purse.wallet])
	siege._turn(0)
	_check(purse.stock[0] == 7 and purse.stock[2] == 3 and purse.wallet == 175, "The next one costs more")
	siege._turn(1)
	_check(purse.wallet == 175, "Nothing to turn, nothing to pay")
	var price: int = purse.wheel.call_price()
	siege._call(2)
	siege._call(3)
	_check(purse.wheel.called == 2 and purse.wallet == 175 - price, "One call in a break")
	purse.wallet = 0
	siege._turn(0)
	_check(purse.stock[0] == 7, "No turn without money")
	siege.begin()
	seed(2)
	var kinds := {}
	for i in 400:
		app.waves._emit_group()
	for order: Dictionary in app.waves._orders:
		kinds[order.kind] = kinds.get(order.kind, 0) + 1
	var others := 0
	for glyph: String in ["金", "木", "火", "土"]:
		others += kinds.get(glyph, 0)
	_check(kinds.get("水", 0) > 1.3 * others and others > 0, "More enemies of the called element: %s" % kinds)
	purse.restock(2)
	siege.begin()
	_check(app.waves._pull == 0.0, "Only for one round")
	for id: String in ["compass", "compass"]:
		siege.bag.add(id)
	siege.begin()
	_check(app.waves._guests == "金" and is_equal_approx(app.waves._pull, 0.4), "The compass calls the leading element")
	paused = false
	app.queue_free()
	await process_frame
