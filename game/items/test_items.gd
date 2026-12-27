extends SceneTree
## godot --headless --path game -s res://items/test_items.gd

const Catalog := preload("res://items/catalog.gd")
const Bag := preload("res://items/bag.gd")
const Stall := preload("res://items/stall.gd")
const KEYS := ["damage", "rate", "crit", "pierce", "blast", "fate", "token", "lure", "sale", "burst", "speed", "dodge", "max_hp", "heal",
	"mend", "shield", "life", "magnet", "income", "luck", "core_max", "core_heal", "core_mend", "core_guard", "charge",
	"edict", "edict_round", "wing", "wing_damage", "mechs", "arm"]
const OFFER := ["id", "glyph", "title", "tier", "lines", "price", "locked", "sold", "owned", "max", "arm"]
## Seen elsewhere in the fight or on the level cards.
const TAKEN := "車馬炮卒滅口刀死尸弩衝將金木水火土炎森锋弦疾修聚固养续砖拾步"
var failures := 0
var _changes := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _run() -> void:
	_catalogue()
	_texts()
	_builds()
	_bag()
	_limits()
	_stall()
	_find()
	_arms()
	_locks()
	_poor()
	for i in 60:
		if failures == 0:
			_long_run(i)
	print("Item checks: %d failures, %d items" % [failures, Catalog.ITEMS.size()])
	quit(1 if failures else 0)


func _chance(number: int) -> RandomNumberGenerator:
	var chance := RandomNumberGenerator.new()
	chance.seed = number
	return chance


func _stall_for(bag: Bag, number: int, round_number := 1) -> Stall:
	var stall := Stall.new()
	stall.setup(bag, _chance(number))
	stall.open(round_number)
	return stall


func _catalogue() -> void:
	var glyphs := {}
	var titles := {}
	var used := {}
	var tiers := [0, 0, 0, 0]
	var costs := 0
	for id: String in Catalog.ITEMS:
		var item: Dictionary = Catalog.ITEMS[id]
		glyphs[item.glyph] = true
		titles[item.title] = true
		tiers[item.tier] += int(not Catalog.is_arm(id)) # The tier of a second weapon rises with its level.
		costs += int(item.stats.values().any(func(value: float) -> bool: return value < 0))
		_check(item.glyph.length() == 1 and not item.glyph in TAKEN, "Glyph of " + id)
		_check(item.title.length() in [2, 3] and item.get("flavor", "").length() <= 14, "Texts of " + id)
		_check(item.price > 0 and item.get("max", 1) > 0 and not item.stats.is_empty(), "Numbers of " + id)
		_check(item.stats.values().any(func(value: float) -> bool: return value > 0), "%s has a gain" % id)
		for key: String in item.stats:
			used[key] = true
			_check(key in KEYS and item.stats[key] != 0, "%s: %s" % [id, key])
			_check(Catalog.KEYS[key][1] == "%" or item.stats[key] == int(item.stats[key]), "%s: %s must be whole" % [id, key])
	_check(glyphs.size() == Catalog.ITEMS.size() and titles.size() == Catalog.ITEMS.size(), "Items look different")
	_check(Catalog.ITEMS.size() >= 40 and tiers[0] > tiers[1] and tiers[1] > tiers[2] and tiers[2] > tiers[3], "Tiers: %s" % [tiers])
	_check(costs * 3 >= Catalog.ITEMS.size(), "A third of the items has a cost, not %d" % costs)
	# The free exchange is the only one that no item gives: it comes from 永字八法.
	_check(Catalog.KEYS.keys().filter(func(key: String) -> bool: return key != "reroll") == KEYS, "Every stat has a name")
	_check(used.size() == KEYS.size() and Catalog.KEYS.has("reroll"), "Every stat has an item")
	# These can always fill the shop, whatever was bought before.
	var endless := Catalog.ITEMS.values().filter(func(item: Dictionary) -> bool:
		return not item.has("max") and item.stats.keys().all(func(key: String) -> bool:
			return item.stats[key] > 0 and Bag.LIMITS.get(key, [0, INF])[1] == INF))
	_check(endless.size() >= Stall.SLOTS, "Enough items without any end: %d" % endless.size())


func _texts() -> void:
	_check(Catalog.amount("rate", 0.12) == "+12%" and Catalog.amount("max_hp", -1) == "−1" and Catalog.amount("income", 24) == "+24 文", "Amounts")
	_check(Catalog.lines("pawnshop") == [{"text": "每回合收入 +24 文", "good": true}, {"text": "机体耐久上限 −1", "good": false}], "Lines of an item")
	var latin := RegEx.create_from_string("[A-Za-z]")
	for id: String in Catalog.ITEMS:
		if Catalog.is_arm(id): # See arms/test_arms.gd.
			continue
		var item: Dictionary = Catalog.ITEMS[id]
		var texts := [item.glyph, item.title, item.get("flavor", "")]
		var index := 0
		for line in Catalog.lines(id):
			var key: String = item.stats.keys()[index]
			var number := RegEx.create_from_string("[0-9]+").search(line.text).get_string().to_float()
			var share := 0.01 if "%" in line.text else 1.0
			_check(Catalog.KEYS[key][1] == null or is_equal_approx(number * share * (-1 if "−" in line.text else 1), item.stats[key]), "Text and effect differ: " + line.text)
			_check(line.good == (item.stats[key] > 0) and line.text.length() <= 14, "Line: " + line.text)
			texts.append(line.text)
			index += 1
		_check(index == item.stats.size() and latin.search("".join(texts)) == null, "Texts of " + id)


## Each way to play finds its items in at least three tiers.
func _builds() -> void:
	for keys: Array in [["rate"], ["crit"], ["fate", "token", "lure"], ["blast"], ["wing", "wing_damage"], ["core_guard", "core_max"],
			["dodge"], ["income", "luck"], ["burst"], ["damage"]]:
		var tiers := {}
		for item: Dictionary in Catalog.ITEMS.values():
			if keys.any(func(key: String) -> bool: return item.stats.get(key, 0) > 0):
				tiers[item.tier] = true
		_check(tiers.size() >= 3, "Tiers for %s: %s" % [keys, tiers.keys()])


func _bag() -> void:
	var bag := Bag.new()
	_changes = 0
	bag.changed.connect(func() -> void: _changes += 1)
	_check(bag.owned().is_empty() and bag.stat("damage") == 0 and bag.stat("nothing") == 0 and bag.count("drum") == 0, "Empty bag")
	bag.add("nothing")
	_check(bag.full("nothing") and _changes == 0 and bag.owned().is_empty(), "An unknown item does nothing")
	for id: String in ["drum", "hammer", "drum"]:
		bag.add(id)
	var drum: Dictionary = Catalog.ITEMS.drum.stats
	var hammer: Dictionary = Catalog.ITEMS.hammer.stats
	_check(is_equal_approx(bag.stat("rate"), 2 * drum.rate + hammer.rate) and is_equal_approx(bag.stat("damage"), hammer.damage), "Sums")
	_check(is_equal_approx(bag.stat("speed"), 2 * drum.speed) and bag.stat("speed") < 0, "Sum of costs")
	_check(_changes == 3 and bag.count("drum") == 2, "Counts")
	_check(bag.owned() == [{"id": "drum", "glyph": "鼓", "title": "战鼓", "tier": 0, "count": 2},
		{"id": "hammer", "glyph": "锤", "title": "铁锤", "tier": 0, "count": 1}], "In order of purchase")
	for i in 9:
		bag.add("coin")
	_check(bag.count("coin") == Catalog.ITEMS.coin.max and bag.full("coin") and _changes == 3 + Catalog.ITEMS.coin.max, "No more than the maximum")


func _limits() -> void:
	# Wingmen stop at four, whatever brings them.
	var bag := Bag.new()
	bag.add("recruit")
	bag.add("marshal")
	_check(bag.stat("wing") == 3 and not bag.full("recruit"), "Room for one wingman")
	bag.add("recruit")
	_check(bag.stat("wing") == 4 and bag.full("recruit"), "Four wingmen")
	bag = Bag.new()
	bag.add("recruit")
	bag.add("recruit")
	_check(not bag.full("marshal"), "Two more wingmen fit")
	for i in 40:
		for id: String in ["puppet", "vanish", "double", "swallow", "rampart", "masonry", "tripod"]:
			bag.add(id)
	_check(bag.stat("dodge") <= 0.6 and bag.stat("dodge") > 0.55 and bag.stat("core_guard") <= 0.6, "Shares are capped")
	# Everything that costs health: the mech keeps 2 of 5, the core 30 of 60.
	bag = Bag.new()
	for i in 5:
		for id: String in Catalog.ITEMS:
			if Catalog.ITEMS[id].stats.get("max_hp", 0) < 0 or Catalog.ITEMS[id].stats.get("core_max", 0) < 0:
				bag.add(id)
	_check(bag.stat("max_hp") == -3 and bag.stat("core_max") >= -30 and bag.stat("core_max") < 0, "Costs stop in time")
	_check(bag.full("chain"), "What cannot be paid is not for sale")
	bag.add("tenon")
	_check(bag.stat("max_hp") == -2, "Health can be bought back")


func _stall() -> void:
	for number in 40:
		var one := _stall_for(Bag.new(), number, number % 9 + 1)
		var two := _stall_for(Bag.new(), number, number % 9 + 1)
		for step in 6:
			_check(one.offers == two.offers, "The same state gives the same offers")
			_check(one.reroll(9999) == two.reroll(9999), "The same price")
	var bag := Bag.new()
	var stall := _stall_for(bag, 3)
	var offer := stall.offers[1]
	_check(offer.keys() == OFFER and not offer.locked and not offer.sold and offer.owned == 0, "Offer format")
	_check(stall.buy(1, offer.price - 1) == -1 and bag.owned().is_empty() and not offer.sold, "One 文 short")
	_check(stall.buy(1, offer.price) == offer.price and bag.count(offer.id) == 1, "Bought")
	_check(stall.offers[1].sold and stall.offers[1].owned == 1, "Marked as sold")
	_check(stall.buy(1, 9999) == -1 and bag.count(offer.id) == 1, "Only once")
	stall.toggle_lock(1)
	_check(not stall.offers[1].locked, "Nothing to lock")
	# Rerolls get dearer within a break and refill sold places. The next break starts again.
	var first := stall.reroll_price()
	_check(stall.reroll(first - 1) == -1 and stall.reroll_price() == first and stall.offers[1].sold, "Too poor for a reroll")
	_check(stall.reroll(first) == first and stall.reroll_price() > first and not stall.offers[1].sold, "Rerolled")
	stall.open(1)
	_check(stall.reroll_price() == first, "Reset")
	stall.open(9)
	_check(stall.reroll_price() > first, "Dearer in later rounds")
	# Prices follow the round, tiers follow round and luck.
	var means := []
	for setting: Array in [[1, 0], [9, 0], [9, 3]]:
		var lucky := Bag.new()
		for i in setting[1]:
			lucky.add("dice")
		var tiers := 0
		for number in 200:
			for each in _stall_for(lucky, number, setting[0]).offers:
				tiers += 0 if each.arm else each.tier
				_check(each.price == roundi(Catalog.price(each.id, 0) * (1 + Stall.PRICE_RISE * (setting[0] - 1))), "Price")
				_check(setting[0] > 1 or each.tier < 2, "Simple items in round 1")
		means.append(tiers / 800.0)
	_check(means[0] < 0.3 and means[1] > means[0] + 0.5 and means[2] > means[1] + 0.2, "Mean tiers: %s" % [means])


## The other mechs are a find: not in the first rounds, and not in every game.
func _find() -> void:
	var bag := Bag.new()
	var stall := Stall.new()
	stall.setup(bag, _chance(8))
	var games := 0
	for game in 400:
		var found := false
		for number in range(1, 10):
			stall.open(number)
			var here := stall.offers.any(func(offer: Dictionary) -> bool: return offer.id == Stall.FIND)
			_check(not here or number >= Stall.FIND_ROUND, "Too early: round %d" % number)
			found = found or here
		games += int(found)
	_check(games > 100 and games < 200, "A third to a half of the games, not %d of 400" % games)
	bag.add(Stall.FIND)
	for number in 400:
		stall.open(9)
		_check(stall.offers.all(func(offer: Dictionary) -> bool: return offer.id != Stall.FIND), "Once in a game")


## Second weapons: one slot at most, always in the first break, two different ones, dearer with every level.
func _arms() -> void:
	var seen := {}
	for number in 200:
		var bag := Bag.new()
		var stall := _stall_for(bag, number)
		var first := stall.offers.filter(func(offer: Dictionary) -> bool: return offer.arm)
		_check(first.size() == 1 and first[0].tier == 1 and first[0].owned == 0, "One in the first break")
		seen[first[0].id] = true
		var paid := 0
		for round_number in range(1, 60):
			stall.open(round_number)
			_check(stall.offers.filter(func(offer: Dictionary) -> bool: return offer.arm).size() < 2, "Never two")
			for i in Stall.SLOTS:
				var offer: Dictionary = stall.offers[i]
				if offer.arm:
					_check(offer.tier == 1 + offer.owned and offer.lines == Catalog.lines(offer.id, offer.owned) and offer.max == 3, "The offer is the next level")
					_check(offer.price == roundi(Catalog.ITEMS[offer.id].price * (1 + Catalog.ARM_RISE * offer.owned) * (1 + Stall.PRICE_RISE * (round_number - 1))), "Its price")
					paid += int(stall.buy(i, 9999) > 0)
		_check(paid == 6 and bag.arms().size() == 2 and bag.stat("arm") == 6, "Two weapons with three levels, not %d" % paid)
		for id: String in ["bolt", "moon", "arrow"]:
			_check(bag.full(id), "No room for " + id)
	_check(seen.size() == 3, "Each of them can be the first")
	var chance := Stall.new()
	chance.setup(Bag.new(), _chance(3))
	var count := 0
	for number in 1000:
		chance.open(4)
		count += int(chance.offers.any(func(offer: Dictionary) -> bool: return offer.arm))
	_check(absf(count / 1000.0 - Stall.ARM_CHANCE) < 0.05, "Share of breaks with one: %d of 1000" % count)


func _locks() -> void:
	var bag := Bag.new()
	var stall := _stall_for(bag, 11)
	stall.toggle_lock(2)
	var kept := stall.offers[2].duplicate(true)
	for i in 5:
		stall.reroll(9999)
		_check(stall.offers[2] == kept, "A locked offer stays")
	stall.open(6)
	_check(stall.offers[2] == kept, "Also into the next round, at its price")
	stall.toggle_lock(2)
	_check(not stall.offers[2].locked, "Unlocked")
	stall.toggle_lock(2)
	_check(stall.buy(2, 9999) == kept.price and not stall.offers[2].locked, "Buying opens the lock")
	stall.open(7)
	for i in Stall.SLOTS:
		stall.toggle_lock(i)
	var price := stall.reroll_price()
	_check(stall.reroll(9999) == -1 and stall.reroll_price() == price, "Nothing to reroll, nothing to pay")
	# The bag can fill up while something is locked.
	for number in 20:
		bag = Bag.new()
		stall = _stall_for(bag, number)
		var id: String = stall.offers[0].id
		stall.toggle_lock(0)
		for i in Catalog.ITEMS[id].get("max", 0):
			bag.add(id)
		if bag.full(id):
			_check(stall.buy(0, 9999) == -1, "A full item is not sold")
			stall.open(2)
			_check(stall.offers[0].id != id and not stall.offers[0].locked, "A full item leaves its lock")


func _poor() -> void:
	var bag := Bag.new()
	var stall := Stall.new()
	stall.setup(bag, _chance(5))
	stall.toggle_lock(0)
	_check(stall.buy(0, 100) == -1 and stall.offers.is_empty(), "Not open yet")
	stall.open(0)
	var before := stall.offers.duplicate(true)
	for index in [-1, 0, 1, 2, 3, 4, 99]:
		for wallet in [-50, 0, 1]:
			_check(stall.buy(index, wallet) == -1, "Nothing for nothing")
	for wallet in [-50, 0, 1]:
		_check(stall.reroll(wallet) == -1, "No free reroll")
	stall.toggle_lock(-1)
	stall.toggle_lock(4)
	_check(stall.offers == before and bag.owned().is_empty(), "Nothing changed")


## A rich buyer empties the shop round after round, far beyond a real run.
func _long_run(number: int) -> void:
	var chance := _chance(number)
	var bag := Bag.new()
	var stall := Stall.new()
	stall.setup(bag, chance)
	for round_number in range(1, 40):
		stall.open(round_number)
		for step in 4:
			var ids := {}
			_check(stall.offers.size() == Stall.SLOTS, "Four offers")
			for offer in stall.offers:
				ids[offer.id] = true
				_check(offer.keys() == OFFER and not offer.sold and not bag.full(offer.id), "Never a full item: " + offer.id)
				_check(offer.owned == bag.count(offer.id) and offer.price > 0, "Offer matches the bag")
				_check(offer.max == Catalog.ITEMS[offer.id].get("max", 0) and offer.lines == Catalog.lines(offer.id, offer.owned), "Offer matches the catalogue")
			_check(ids.size() == Stall.SLOTS, "Never the same item twice")
			for i in Stall.SLOTS:
				var id: String = stall.offers[i].id
				var gone: bool = stall.offers[i].sold
				var had := bag.count(id)
				_check((stall.buy(i, 100000) > 0) != gone, "Sold or bought")
				_check(bag.count(id) == had + int(not gone), "The bag has it")
			_check(stall.offers.all(func(offer: Dictionary) -> bool: return offer.sold), "All gone")
			stall.reroll(100000)
	var sums := {}
	for item in bag.owned():
		_check(item.count == bag.count(item.id) and item.count <= Catalog.ITEMS[item.id].get("max", INF), "Count of " + item.id)
		for key: String in Catalog.ITEMS[item.id].stats:
			sums[key] = sums.get(key, 0.0) + Catalog.ITEMS[item.id].stats[key] * item.count
	for key: String in KEYS:
		var limit: Array = Bag.LIMITS.get(key, [0, INF])
		var total := bag.stat(key)
		_check(absf(total - sums.get(key, 0.0)) < 0.001, "The sum of %s is what the texts say" % key)
		_check(total >= limit[0] and total <= limit[1], "%s within its limits: %f" % [key, total])
