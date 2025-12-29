extends "res://core/drive/forge.gd"
## The economy of the siege under the rule of wheel.gd: an enemy with an element drops its token,
## the others drop coins. Tokens count as attributes while they are held.

signal charged()

const Wheel := preload("res://five/wheel.gd")
const COIN := 5
const COIN_WORTH := [10, 12, 13] # On the three difficulties.
const TOKEN_KILLS := [0.6, 2.4] # Times `drop_every`, for enemies with an element: first round and tenth.
## Kills for one great strike, and how many more in every round.
const BREATH := 110
const BREATH_STEP := 30

var wheel := Wheel.new()
var touch := preload("res://five/touch.gd").new()
var breath := 0.0
var tier := 0
var strikes := 0:
	set(value):
		strikes = value
		_refresh()
var _told := [false, false, false, false, false] # The first token of an element explains itself.
var _fallen := [0.5, 0.5, 0.5, 0.5, 0.5, 0.0] # Shares of the next drop.


func setup(pilot: Node3D, weapon: Node3D, run: CanvasLayer, overlay: CanvasLayer) -> void:
	belt.free()
	belt = preload("res://five/strip.gd").new()
	stock = wheel.held
	super(pilot, weapon, run, overlay)
	weapon.edge = Wheel.COUNTER
	weapon.element = ""
	_aura.hide()
	add_child(touch)
	touch.setup(weapon, pilot)
	wheel.changed.connect(_turned)


func on_kill(foe: Node3D) -> void:
	if _run.finished:
		return
	breath += 1.0 + _item("charge") + _bonus("charge")
	if breath >= need():
		breath -= need()
		charged.emit()
	var index := COIN
	var share := 1.0 / drop_every
	if foe.get("element"):
		index = ELEMENTS.find(foe.element)
		share *= (1.0 + _item("token")) / lerpf(TOKEN_KILLS[0], TOKEN_KILLS[1], minf(1.0, _run.held / 9.0))
	_fallen[index] += share
	if _fallen[index] >= 1.0:
		_fallen[index] -= 1.0
		_drops.drop(foe.global_position, index, 1)
	_refresh()


func need() -> int:
	return BREATH + BREATH_STEP * _run.held


func _collect(index: int, amount: int) -> void:
	if _run.finished or get_tree().paused or amount <= 0:
		return
	if index == COIN:
		credit(amount * COIN_WORTH[tier])
	else:
		if not _told[index]:
			_told[index] = true
			_run.announce(Say.put("%s令  ·  %s", [ELEMENTS[index], Wheel.gift(index)]))
		wheel.gain(index, amount)


## Nobody tunes by hand here, the most numerous element leads.
func tune(_index: int) -> void:
	pass


func cast() -> bool:
	return false


func _turned() -> void:
	var fate := wheel.fate()
	var before := touch.fate
	touch.fate = fate
	_weapon.element = ELEMENTS[fate.lead] if fate.lead >= 0 else ""
	_aura.visible = fate.lead >= 0
	_weapon.dyes = range(5) if fate.kind == Wheel.WHOLE else ([fate.lead] if fate.lead >= 0 else [])
	if fate.lead >= 0 and fate.lead != before.lead:
		active = fate.lead
		_aura.tune(active)
		tuned.emit(active)
	if not get_tree().paused and Wheel.title(fate) != Wheel.title(before):
		_run.announce(Say.of("命格  ·  ") + Wheel.title(fate))
	_refresh()


func apply() -> void:
	super()
	touch.more = _item("fate")
	wheel.bonus = int(_item("sale"))


func restock(stage: int) -> void:
	super(stage)
	wheel.restock(stage)
	touch.clear()


func prices() -> Array:
	return range(5).map(wheel.price)


func trade(index: int, all := false) -> int:
	var earned := wheel.sell(index, all)
	wallet += earned
	_refresh()
	return earned


## The two services: the price that was paid, or -1. See wheel.gd.
func turn(index: int) -> int:
	var price := wheel.turn_price()
	if wallet < price or wheel.pay_turn(index) == 0:
		return -1
	pay(price)
	return price


func call_in(index: int) -> int:
	var price := wheel.call_price()
	if wallet < price or not wheel.call_in(index):
		return -1
	pay(price)
	return price


## The element that more enemies of the next round will have, and the share of it.
func guests() -> Array:
	var lead: int = touch.fate.lead
	var lure := _item("lure")
	if wheel.called >= 0:
		return [ELEMENTS[wheel.called], minf(0.9, Wheel.CALL_SHARE + (lure if wheel.called == lead else 0.0))]
	return [ELEMENTS[lead] if lead >= 0 and lure > 0.0 else "", lure]


func _refresh() -> void:
	if not _run:
		return
	_run.balance = wallet
	belt.show_state(wheel, wallet, breath / need(), strikes)


func _hint() -> void:
	pass
