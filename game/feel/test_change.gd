extends SceneTree
## What a card promises has to come true: "after" is the "before" of the next look.
## godot --headless --fixed-fps 60 --path game -s res://feel/test_change.gd

const Change := preload("res://feel/change.gd")
const Catalog := preload("res://items/catalog.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _test() -> void:
	seed(5)
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(app.SIEGE)
	await process_frame
	await process_frame
	var siege: Node = app.siege
	var panel: Control = siege.bazaar
	app.run.held = 1
	app.run.elapsed = 65.0
	app._intermission(1)
	_check(siege.prep.preview.is_valid() and panel.preview.is_valid(), "the game joined its parts")
	app.forge.wheel.held.assign([3, 5, 2, 12, 4])
	app.forge.wheel.changed.emit()
	app.run.hp = 3
	siege.keep.hp = 20
	for id: String in Catalog.ITEMS:
		if Catalog.is_arm(id): # Its own lines compare, and the panel asks for no others.
			continue
		for again in 2:
			if siege.bag.full(id):
				break
			var before := Change.goods(id, siege)
			_check(before.size() == Catalog.lines(id).size(), id + ": one text for each line")
			siege.bag.add(id)
			var after := Change.goods(id, siege)
			for i in before.size():
				var key: String = Catalog.ITEMS[id].stats.keys()[i]
				if before[i] == "" or not " → " in after[i]:
					var had: float = siege.bag.stat(key) - Catalog.ITEMS[id].stats[key]
					_check(absf(had) < 0.005 or after[i] == "" or before[i] != "" and key in ["heal", "core_heal"], "%s says nothing about %s" % [id, key])
					continue
				_same(before[i].get_slice(" → ", 1), after[i].get_slice(" → ", 0), id + " " + key)
				var up := _number(before[i].get_slice(" → ", 1)) - _number(before[i].get_slice(" → ", 0))
				_check(signf(up) == signf(Catalog.ITEMS[id].stats[key]) or up == 0.0, "%s %s goes the right way: %s" % [id, key, before[i]])
	var seen := {}
	for id: String in siege.track.CARDS:
		app.run.hp = 3
		siege.keep.hp = 20
		siege.track.pending = 1
		siege._next()
		siege._hand = [siege.track._face(id)]
		var before := Change.card(siege._hand[0], siege)
		siege._learn(0)
		var after := Change.card(siege.track._face(id), siege)
		_check(" → " in before, id + " compares: " + before)
		_same(before.get_slice(" → ", 1), after.split(" ", false, 1)[1].get_slice(" → ", 0) if " → " in after else "", "card " + id)
		seen[before.get_slice(" ", 0)] = true
	_check(seen.size() == 8, "a name for every kind of card: %s" % [seen.keys()])
	# Longer words and four lines still fit, or the changes stay away.
	for id: String in Catalog.ITEMS:
		var text: Dictionary = panel._compose(Catalog.lines(id), Change.goods(id, siege))
		_check(text.height <= panel.TEXT.size.y, "%s fits its card: %d" % [id, text.height])
	app.queue_free()
	await process_frame
	print("Change: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


## Rounded in another place of the text, so one step of the last digit may differ.
func _same(a: String, b: String, what: String) -> void:
	_check(b != "" and absf(_number(a) - _number(b)) <= 0.051, "%s: promised %s, got %s" % [what, a, b])


func _number(text: String) -> float:
	return text.replace("−", "-").to_float()
