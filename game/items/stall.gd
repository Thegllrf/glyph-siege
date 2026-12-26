extends RefCounted
## The offers between two rounds. Rules only: the caller owns the wallet and pays what `buy` and
## `reroll` return. The same generator state, bag and calls give the same offers.

const Catalog := preload("res://items/catalog.gd")
const Bag := preload("res://items/bag.gd")
const SLOTS := 4
## Prices grow by this share of the round 1 price with every round.
const PRICE_RISE := 0.11
## Chance of tier 1, 2 and 3 for one slot: in round 1, more with every round, at most. Luck
## multiplies it. The highest tier is tried first.
const ODDS := [[0.15, 0.06, 0.45], [0.0, 0.05, 0.3], [-0.06, 0.02, 0.1]]
## This item unlocks the other mechs. From the first round with tier 3 on, every break has this
## extra chance to bring it. Without it one game in seven would see it.
const FIND := "type"
const FIND_ROUND := 5
const FIND_CHANCE := 0.06

var offers: Array[Dictionary] = []
var _bag: Bag
var _chance: RandomNumberGenerator
var _round := 1
var _rerolls := 0


func setup(bag: Bag, chance: RandomNumberGenerator) -> void:
	_bag = bag
	_chance = chance


## New offers after round `round_number`. Locked ones stay and keep their price.
func open(round_number: int) -> void:
	_round = maxi(1, round_number)
	_rerolls = 0
	_fill()
	var slot := _chance.randi_range(0, SLOTS - 1)
	if _round >= FIND_ROUND and _chance.randf() < FIND_CHANCE and not offers[slot].locked and _new(FIND):
		offers[slot] = _offer(FIND)


## Returns the price paid, or -1 if nothing was bought.
func buy(index: int, wallet: int) -> int:
	if index < 0 or index >= offers.size() or offers[index].sold or wallet < offers[index].price or _bag.full(offers[index].id):
		return -1
	_bag.add(offers[index].id)
	offers[index].sold = true
	for offer in offers:
		offer.owned = _bag.count(offer.id)
		# The purchase can also use up the room for another offer, such as the last wingman.
		offer.sold = offer.sold or _bag.full(offer.id)
		offer.locked = offer.locked and not offer.sold
	return offers[index].price


func reroll_price() -> int:
	return 5 + 2 * _round + (3 + _round) * _rerolls


## Returns the price paid, or -1 if nothing was changed. Also refills what was sold.
func reroll(wallet: int) -> int:
	var price := reroll_price()
	if wallet < price or offers.all(func(offer: Dictionary) -> bool: return offer.locked):
		return -1
	_rerolls += 1
	_fill()
	return price


func toggle_lock(index: int) -> void:
	if index >= 0 and index < offers.size() and not offers[index].sold:
		offers[index].locked = not offers[index].locked


func _fill() -> void:
	offers.resize(SLOTS)
	for i in SLOTS:
		if not offers[i].get("locked", false) or _bag.full(offers[i].id):
			offers[i] = {}
	for i in SLOTS:
		if offers[i].is_empty():
			offers[i] = _draw()


## There is room for it, and it is not on offer already.
func _new(id: String) -> bool:
	return not _bag.full(id) and offers.all(func(offer: Dictionary) -> bool: return offer.get("id") != id)


func _draw() -> Dictionary:
	var pool: Array = Catalog.ITEMS.keys().filter(_new)
	var tier := _roll()
	var choice := []
	# The catalogue has enough items without a maximum, so the pool is never empty.
	while choice.is_empty():
		choice = pool.filter(func(id: String) -> bool: return Catalog.ITEMS[id].tier == tier)
		tier = posmod(tier - 1, 4)
	return _offer(choice[_chance.randi_range(0, choice.size() - 1)])


func _offer(id: String) -> Dictionary:
	var item: Dictionary = Catalog.ITEMS[id]
	return {"id": id, "glyph": item.glyph, "title": item.title, "tier": item.tier, "lines": Catalog.lines(id),
		"price": roundi(item.price * (1.0 + PRICE_RISE * (_round - 1))), "locked": false, "sold": false,
		"owned": _bag.count(id), "max": item.get("max", 0)}


func _roll() -> int:
	for tier in [3, 2, 1]:
		var odds: Array = ODDS[tier - 1]
		if _chance.randf() < minf(odds[0] + odds[1] * (_round - 1), odds[2]) * (1.0 + _bag.stat("luck")):
			return tier
	return 0
