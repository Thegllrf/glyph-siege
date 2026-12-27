extends RefCounted
## Takes a siege apart in a break and builds the same one again in a new arena, so that it goes on as if nothing
## had happened: the same enemies, goods and hits (last/play_on.gd plays both and compares them).
## It takes every plain variable of the scripts in `owners`, so a new variable there is saved by itself. What needs
## a line here: a new object with a state of its own, and something that lies on the board between two rounds.
## Whoever gives an old variable another meaning raises VERSION in last.gd.

const Bag := preload("res://items/bag.gd")
const Catalog := preload("res://items/catalog.gd")
const Track := preload("res://level/track.gd")
const Rack := preload("res://swap/rack.gd")
const Tiers := preload("res://round/tiers.gd")
const Receipt := preload("res://loot/receipt.gd")
const Options := preload("res://setup/options.gd")
const Book := preload("res://strokes/book.gd")
const Elements := preload("res://phases/elements.gd")
const Stage := preload("res://fx/stage.gd")
## Only for the picture, or worth nothing without the enemies that were there.
const LEFT_OUT := {"stage": ["_warm"], "arms": ["now"], "waves": ["_plan"], "weapon": ["_thrown"], "arm moon": ["_cuts"]}
const MAIN: Array[String] = ["_tough", "_refused"]
const TOKEN: Array[String] = ["age", "phase", "base", "start", "travel", "duration"]
const TICKET: Array[String] = ["_age", "_flight"]


static func owners(app: Node) -> Dictionary:
	var siege: Node = app.siege
	var all := {"run": app.run, "bag": siege.bag, "wheel": app.forge.wheel, "track": siege.track, "stall": siege.stall,
		"forge": app.forge, "touch": app.forge.touch, "siege": siege, "keep": siege.keep, "edict": siege.edict,
		"escort": siege.escort, "barrage": siege.barrage, "waves": app.waves, "schedule": app.waves.schedule,
		# The effects throw the same dice as the hits, more of them or fewer by how fast they came of late.
		"stage": Stage.of(app.arena),
		"weapon": app.weapon, "pilot": app.pilot, "arms": app.arms, "peck": app.peck, "tally": app.tally}
	for i: int in siege.wings.size():
		all["wing %d" % i] = siege.wings[i]
	for arm: Node3D in app.arms.held:
		all["arm " + arm.id] = arm
	return all


## Everything in plain values. Only in a break: then no enemy and no shot is there.
static func pack(app: Node) -> Dictionary:
	var state := {"held": app.run.held, "tier": app.siege.tier, "mech": app.rack.glyph, "began": app.selected, "rest": app.rack.cooldown,
		"beaten": app.arrival.beaten.duplicate(), "main": _some(app, MAIN), "values": {}, "tokens": [], "ticket": {},
		"record": [Options._glyph, Options._before, Options._reached]}
	var siege: Node = app.siege
	var all := owners(app)
	for name: String in all:
		state.values[name] = _values(all[name], LEFT_OUT.get(name, []))
	var drops: Node3D = app.forge._drops
	for token: Node3D in drops._active:
		state.tokens.append([token.element, token.amount, token.global_position, _some(token, TOKEN)])
	state.serial = drops._serial
	# Who was there first moves first: a drone from this break comes after the great enemy that is ready already.
	state.before = siege.wings.filter(func(wing: Node) -> bool: return not siege._guest or wing.get_index() < siege._guest.get_index()).size()
	if is_instance_valid(app.receipt) and not app.receipt.is_queued_for_deletion():
		state.ticket = _some(app.receipt, TICKET)
		state.ticket.at = app.receipt.global_position
	# The dice that all share cannot be read, so they are thrown once more and begin again from there.
	state.luck = randi()
	seed(state.luck)
	return state


## Whether this version of the game knows everything in it.
static func fits(state: Variant) -> bool:
	if not state is Dictionary or not state.has_all(["held", "tier", "mech", "began", "rest", "beaten", "main", "values", "tokens", "ticket", "record", "serial", "before", "luck"]):
		return false
	if not state.mech in Rack.GLYPHS or not state.began in Rack.GLYPHS or not state.tier in range(Tiers.LEVELS.size()) or state.held < 1:
		return false
	var values: Dictionary = state.values
	if not values.has_all(["run", "bag", "track", "stall", "siege", "wheel"]):
		return false
	var goods: Array = values.bag.get("_counts", {}).keys() + values.stall.get("offers", []).map(func(offer: Dictionary) -> String: return offer.id)
	var cards: Array = values.track.get("_ranks", {}).keys() + values.siege.get("_hand", []).map(func(card: Dictionary) -> String: return card.id)
	return Catalog.ITEMS.has_all(goods) and Track.CARDS.has_all(cards) and values.siege.get("step") in [1, 2]


## Into a siege that main.gd has just set up with the mech of `state.mech`. Opens the page of the break.
static func unpack(app: Node, state: Dictionary) -> void:
	var siege: Node = app.siege
	var values: Dictionary = state.values
	app.get_tree().paused = true
	# What the items and tokens bring along comes first: wings, second weapons, the parts on the mech.
	_give(siege.bag, values.bag)
	_give(app.forge.wheel, values.wheel)
	app.forge.wheel.changed.emit()
	if values.run.upgraded:
		app._empower()
	var all := owners(app)
	for name: String in all:
		_give(all[name], values.get(name, {}))
	_give(app, state.main)
	app.selected = state.began
	app.rack.cooldown = state.rest
	app.arrival.beaten = state.beaten.duplicate()
	Options._glyph = state.record[0]
	Options._before = state.record[1]
	Options._reached = state.record[2]
	if app.tally.id == Book.game: # The round before this break is paid a moment after the first page of it was saved.
		app.tally._paid = maxi(app.tally._paid, Book.given)
	_lay(app, state)
	if (app.run.held + 1) % siege.GIANT_ROUND == 0:
		siege._raise_guest()
		if state.before < siege.wings.size():
			siege.move_child(siege._guest, siege.wings[state.before].get_index())
	app.pilot._place_camera()
	app.forge.apply()
	app.forge._refresh()
	siege.keep.tint(Elements.COLORS[app.forge.active])
	siege.reopen()
	seed(state.luck)


## What lies on the board: tokens, and the ticket of 奶奶.
static func _lay(app: Node, state: Dictionary) -> void:
	var drops: Node3D = app.forge._drops
	for token: Array in state.tokens:
		drops.drop(token[3].base, token[0], token[1])
		_give(drops._active[-1], token[3])
		drops._active[-1].global_position = token[2]
		drops._active[-1].shadow.visible = token[3].travel < 0.0
	drops._serial = state.serial
	if state.ticket:
		app.lay_ticket(state.ticket.at)
		_give(app.receipt, state.ticket)


static func _some(owner: Object, names: Array[String]) -> Dictionary:
	var result := {}
	for name in names:
		result[name] = owner.get(name)
	return result


static func _values(owner: Object, left_out: Array) -> Dictionary:
	var result := {}
	if owner is Node3D:
		result.position = owner.position
	for info: Dictionary in owner.get_property_list():
		if info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or info.name in left_out:
			continue
		var value: Variant = owner.get(info.name)
		if typeof(value) == TYPE_OBJECT and not is_instance_valid(value):
			continue
		if value is RandomNumberGenerator:
			result[info.name] = [value.seed, value.state]
		elif info.name == "_quiver": # Arrows in the air: their enemies are gone.
			result[info.name] = value.map(func(arrow: Dictionary) -> Dictionary: return arrow.merged({"target": null}, true))
		elif plain(value):
			result[info.name] = value.duplicate(true) if value is Array or value is Dictionary else value
	return result


static func plain(value: Variant) -> bool:
	match typeof(value):
		TYPE_OBJECT, TYPE_CALLABLE, TYPE_SIGNAL, TYPE_RID, TYPE_NIL:
			return false
		TYPE_ARRAY:
			return value.get_typed_builtin() != TYPE_OBJECT and value.all(plain)
		TYPE_DICTIONARY:
			return value.keys().all(plain) and value.values().all(plain)
	return true


## Lists keep their identity, because some are shared.
static func _give(owner: Object, values: Dictionary) -> void:
	for name: String in values:
		var old: Variant = owner.get(name)
		var new: Variant = values[name]
		if old is RandomNumberGenerator:
			old.seed = new[0]
			old.state = new[1]
		elif typeof(old) != typeof(new):
			continue # Of another version. The value of a new game is the better one.
		elif (old is Array or old is Dictionary) and not old.is_read_only():
			old.assign(new.duplicate(true))
		else:
			owner.set(name, new)
