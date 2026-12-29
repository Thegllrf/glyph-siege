extends "res://trial/rules.gd"
## 边走边写: enemies carry parts of characters. A broken one leaves its part on the board, the mech takes it up, and where
## it comes to stand beside a second part decides what is written. The character fights for a while. Getting stronger
## comes from writing only.

const Book := preload("res://trial/write/book.gd")
const Word := preload("res://trial/write/word.gd")
const Ink := preload("res://trial/write/ink.gd")
const Grip := preload("res://trial/write/grip.gd")
const Slot := preload("res://last/slot.gd")
const Board := preload("res://wave/board.gd")
const LIFE := 10.0 # Seconds that a part lies there.
const TAKE := 1.7 # Metres in which the mech takes it up.
const STEP := 2.6 # From a part to the middle of the square beside it.
const HALF := 1.3 # Of such a square.
const ASIDE := 3.0 # Metres from the mech to the character it writes,
const BEHIND := 3.9 # and when it stands farther up on the screen, where the mech would hide it.
const ROOM := 2.6 # Metres that a character keeps free around it when it comes down. A large one more.
const GROW := 2.9 # Metres in which a third part joins a character.
const MOST := 4 # Characters at once.
const CROWD := 5 # Parts at once, on the board and on enemies.
const EVERY := 1.9 # Seconds between two carriers,
const HURRY := 0.8 # and while hardly anything is there.
const PATIENCE := 0.3 # Seconds with a part in hand and no partner until one falls from the sky.
const VIEW := 11.0 # Metres: what the player surely sees.
const YARD := 11.5 # Metres around the core in which parts come to lie: what is written there protects it.
const CORE := 50 # Health of the core on top of what it has.
const BLOW := 4.8 # How far a character throws everybody back when it comes down.
const JADE := Color("7dffd2")
const GOLD := Color("ffd873")
const STAGES := [
	{"seconds": 45.0, "crowd": 40, "beat": 1.5, "group": 9, "core": 0.5, "raiders": 9, "lanes": 1, "forms": ["file", "arc"],
		"crests": [{"arc": 14}, {"ring": 16}], "knives": 0.0, "kin": 0.0, "elites": 0.0, "speed": 1.9, "health": [2, 2, 3, 5]},
	{"seconds": 50.0, "crowd": 56, "beat": 1.5, "group": 11, "core": 0.4, "raiders": 7, "lanes": 2, "forms": ["arc", "file", "pincer"],
		"crests": [{"pincer": 22}, {"ring": 24}], "knives": 0.4, "kin": 0.0, "elites": 0.0, "speed": 2.0, "health": [4, 4, 5, 8]},
	{"seconds": 60.0, "crowd": 70, "beat": 1.5, "group": 12, "core": 0.3, "raiders": 5, "lanes": 2, "forms": ["file", "pincer", "arc"],
		"crests": [{"ring": 26}, {"front": 12, "arc": 14}], "knives": 0.6, "kin": 0.0, "elites": 0.0, "speed": 2.0, "health": [5, 5, 6, 12]},
]
const LORD_AT := 24.0 # Seconds before the end of the last stage.
const LORD_HEALTH := 120

## Every character ever written on this computer: character -> how often.
static var album := Slot.new("write.json", 1, func(state: Dictionary) -> bool: return state.has("words"))

var hand := "" # The part that the mech carries.
var parts: Array[Dictionary] = [] # On the board: {piece, at, from, age, left}.
var carriers := {} # Enemy -> part.
var words: Array[Word] = []
var queue: Array[String] = [] # The parts that come next. The player sees three.
var known: Array = Book.FIRST.duplicate()
var written: Array[String] = []
var fresh: Array[String] = [] # Written for the first time ever.
var grip := Grip.new()
var stays := 25.0
var count := {"carried": 0.0, "stuck": 0.0, "swaps": 0, "sky": 0, "lost": 0, "thirds": 0} # For the bot.
var _ink := Ink.new()
var _bag: Array[String] = []
var _best := {} # Character -> enemies struck, of the best one of its kind.
var _waves: Array[Dictionary] = []
var _wait := 2.5 # Until the next carrier.
var _alone := 0.0 # Seconds with a part in hand and nothing to write with it.
var _lock := 0.0
var _target := {} # The only part that shows its squares and that can be written with: the one with the nearest square.
var _sent := false
var _alarm := INF # Seconds that 守住 still stands over the core. INF: nobody has come there yet.
var _taught := {} # Characters whose deed was told in this game.
var _told := {} # The last page.
var _parade := false
var _labels := {} # Character -> what it does, as it stands on the ground: [text, height].
var _hold: Array = [] # 守住, the same.


func stages() -> Array:
	return STAGES


func setup() -> void:
	add_child(grip)
	add_child(_ink)
	_ink.prepare(["▼", "▶", "◀"] + Book.PARTS.keys() + Book.WORDS.keys())
	_hold = _ink.label(Say.of("守住"), 1.7, 6.0)
	for word: String in Book.WORDS:
		_labels[word] = _ink.label(Say.of(Book.WORDS[word].does), 0.78, 3.2)
	app.keep.grow(CORE)
	app.pilot.position = Vector3(-6.5, 0, 5.0)
	# The very first walk writes a character: 木 lies ahead, and behind it 口, whose upper square is on the way.
	_lay("木", Vector2(-2.6, 5.6), 1000.0)
	_lay("口", Vector2(3.4, 9.0), 1000.0)
	queue = ["木", "口", "木"]


func begin(number: int) -> void:
	_sent = false
	_wait = 2.5 if number == 1 else 1.0
	if number == 1:
		app.tell("扛起木，去碰口", 5.0)
	elif number == STAGES.size():
		app.tell("撑住，「死」要来了", 3.0)


func finish(_number: int) -> void:
	carriers.clear()
	grip.clear()
	for part in parts:
		part.left = maxf(part.left, LIFE)


func step(delta: float) -> void:
	_lock -= delta
	_supply(delta)
	for part in parts.duplicate():
		part.age += delta
		part.left -= delta
		if part.left <= 0.0:
			parts.erase(part)
			count.lost += 1
	_warn()
	_target = _aim()
	_touch()
	_make_room(delta)
	for word in words.duplicate():
		word.step(delta)
		if word.left <= 0.0:
			_leave(word)
	if app.run.number == STAGES.size() and not _sent and app.run.left <= LORD_AT:
		_sent = true
		app.send("死", LORD_HEALTH, app.keep)
		app.tell("巨型「死」来了")


## Once, when the first enemies reach the core: that is what has to be kept.
func _warn() -> void:
	if _alarm == INF and here().length() < 10.0 and not app.strikes.near(Vector3.ZERO, 4.0).is_empty():
		_alarm = 3.5
		for i in 3:
			wave(Vector2.ZERO, 4.5, GOLD, 0.8, i * 0.6)


func here() -> Vector2:
	return _flat(app.pilot)


func _flat(node: Node3D) -> Vector2:
	return Vector2(node.global_position.x, node.global_position.z)


# ---- Parts ----

## Always something to do: whoever carries a part has a partner for it on the board, or one is on its way.
func _supply(delta: float) -> void:
	_wait -= delta
	for foe: Variant in carriers.keys():
		if not is_instance_valid(foe) or not foe.alive:
			carriers.erase(foe)
	if hand:
		var can := can_write()
		_alone = 0.0 if can else _alone + delta
		count.carried += delta
		count.stuck += 0.0 if can else delta
	else:
		_alone = 0.0
	if _alone > PATIENCE or parts.is_empty() and carriers.is_empty() and _wait < -1.5:
		_alone = 0.0
		_wait = EVERY
		count.sky += 1
		var spot := _clear_side()
		_lay(_next(), spot, LIFE, Vector3(spot.x, 16.0, spot.y - 4.0))
	elif _wait <= 0.0 and parts.size() + carriers.size() < CROWD:
		_load()


## Whether the part in hand can be used now.
func can_write() -> bool:
	return parts.any(func(part: Dictionary) -> bool: return Book.fits(hand, part.piece)) \
		or words.any(func(word: Word) -> bool: return Book.grown(word.glyph, hand) != "")


## The nearest enemy gets the next part.
func _load() -> void:
	var best: Node3D
	var least := VIEW
	for mob: Node in get_tree().get_nodes_in_group(&"mobs"):
		if not mob.has_method(&"attune") or carriers.has(mob):
			continue
		var far := _flat(mob).distance_to(here())
		if far < least:
			least = far
			best = mob
	if not best:
		return
	var piece := _next()
	carriers[best] = piece
	_wait = EVERY if parts.size() + carriers.size() > 1 else HURRY
	best.destroyed.connect(func() -> void:
		if carriers.get(best) == piece:
			carriers.erase(best)
			_lay(piece, _flat(best), LIFE, best.global_position + Vector3.UP * 2.2), CONNECT_ONE_SHOT)


func _next() -> String:
	_arrange()
	var piece: String = queue.pop_front()
	_arrange()
	return piece


## Fills the queue and moves a part to its head that goes with what is there.
func _arrange() -> void:
	while queue.size() < 4:
		queue.append(_deal())
	var wants := _lonely()
	if not wants or wants.any(func(one: String) -> bool: return Book.fits(one, queue[0])):
		return
	for i in range(1, queue.size()):
		if wants.any(func(one: String) -> bool: return Book.fits(one, queue[i])):
			queue.push_front(queue.pop_at(i))
			return
	var good := known.filter(func(piece: String) -> bool: return wants.any(func(one: String) -> bool: return Book.fits(one, piece)))
	if good:
		queue.push_front(good.pick_random())
		queue.pop_back()


## The parts that the next one should go with: that in hand, then those without a partner, then any.
func _lonely() -> Array:
	if hand and not can_write():
		return [hand]
	var all: Array = parts.map(func(part: Dictionary) -> String: return part.piece) + carriers.values()
	var alone := range(all.size()).filter(func(i: int) -> bool:
		return not range(all.size()).any(func(k: int) -> bool: return k != i and Book.fits(all[i], all[k])))
	return alone.map(func(i: int) -> String: return all[i]) if alone else all


func _deal() -> String:
	if _bag.is_empty():
		for piece: String in known:
			for i: int in Book.BAG[piece]:
				_bag.append(piece)
		_bag.shuffle()
	return _bag.pop_back()


## A part comes to lie on the board near `at`, where all four sides can be reached.
func _lay(piece: String, at: Vector2, stay := LIFE, from := Vector3.INF) -> void:
	var limit := Vector2.ONE * (Board.edge - STEP - 1.4)
	for turn in 8:
		at = at.limit_length(YARD).clamp(-limit, limit)
		at = _apart(at, Vector2.ZERO, 5.0)
		for part in parts:
			at = _apart(at, part.at, 5.2)
		for word in words:
			if not word.follows():
				at = _apart(at, word.at, 4.4)
	at = at.clamp(-limit, limit)
	parts.append({"piece": piece, "at": at, "from": from if from.is_finite() else Vector3(at.x, 0.2, at.y), "age": 0.0, "left": stay})


func _apart(at: Vector2, other: Vector2, room: float) -> Vector2:
	var off := at - other
	if off.length() >= room:
		return at
	return other + (off.normalized() if off.length() > 0.05 else Vector2.RIGHT.rotated(randf() * TAU)) * room


## A place five metres from the mech with the fewest enemies.
func _clear_side() -> Vector2:
	var best := here()
	var least := INF
	for i in 8:
		var spot := here() + Vector2.RIGHT.rotated(TAU * (i + 0.5) / 8.0) * 5.0
		var bad: float = app.strikes.near(Vector3(spot.x, 0, spot.y), 3.5).size() + (100.0 if maxf(absf(spot.x), absf(spot.y)) > Board.edge - 4.0 else 0.0) + randf()
		if spot.length() < 5.0:
			bad += 3.0
		if bad < least:
			least = bad
			best = spot
	return best


# ---- Writing ----

## One question at a time: with squares around every part nobody could read them.
func _aim() -> Dictionary:
	var best := {}
	var least := VIEW + STEP
	if hand:
		for part in parts:
			for side: Vector2 in Book.sides(hand, part.piece):
				var far := here().distance_to(part.at + side * STEP)
				if far < least:
					least = far
					best = part
	return best


func _touch() -> void:
	if _lock > 0.0:
		return
	var me := here()
	if hand:
		for word in words:
			var next := Book.grown(word.glyph, hand)
			if next and word.age > 0.0 and me.distance_to(word.at) < GROW:
				words.erase(word)
				_write(next, word.at, [[word.glyph, word.place()], [hand, _shoulder()]])
				return
	for part in parts:
		if part.age < 0.35:
			continue
		var off: Vector2 = me - part.at
		if not hand:
			if off.length() < TAKE:
				hand = part.piece
				parts.erase(part)
				_lock = 0.3
				_arrange()
				app.sfx.cue("token")
				return
			continue
		var found := Book.sides(hand, part.piece)
		for side: Vector2 in found if is_same(part, _target) else {}:
			var along := off.dot(side)
			if along > 1.0 and along < STEP + 0.4 and absf(off.dot(side.orthogonal())) < HALF:
				parts.erase(part)
				var away := (BEHIND if side == Vector2.DOWN else ASIDE) - along
				_write(found[side], part.at - side * maxf(0.0, away), [[part.piece, Vector3(part.at.x, 0.2, part.at.y)], [hand, _shoulder()]])
				return
		if found.is_empty() and off.length() < TAKE - 0.2: # It goes with nothing: the hands change.
			var old := hand
			hand = part.piece
			parts.erase(part)
			_lock = 0.6
			count.swaps += 1
			_lay(old, me + (off.normalized() if off else Vector2.DOWN) * 3.4, LIFE, _shoulder())
			_arrange()
			app.sfx.cue("start")
			return


func _shoulder() -> Vector3:
	return app.pilot.global_position + Vector3(0, 3.6, 0)


## The mech gives way to a character that comes down: standing in front of it, it would hide the great moment.
func _make_room(delta: float) -> void:
	for word in words:
		var off := here() - word.at
		var room := ROOM + (0.6 if word.big else 0.0)
		if off.length() < room and not word.follows() and word.age > -0.3 and word.age < 0.8: # Later it may pass.
			var to := word.at + (off.normalized() if off.length() > 0.05 else Vector2.DOWN) * room
			to = here().move_toward(to, 16.0 * delta)
			app.pilot.global_position = Vector3(to.x, 0, to.y)


func _write(glyph: String, at: Vector2, from: Array) -> void:
	if not Book.WORDS[glyph].has("of"): # A little aside, or one covers the other.
		for other in words:
			if not other.follows():
				at = _apart(at, other.at, 4.4 if other.big else 3.6)
		at = _apart(at, Vector2.ZERO, 3.4).clamp(-Vector2.ONE * (Board.edge - 2.0), Vector2.ONE * (Board.edge - 2.0))
	var word := Word.new(self, glyph, at, stays)
	word.from = from
	hand = ""
	_lock = 0.3
	if words.size() >= MOST: # The large ones stay longer than the small ones.
		var small := words.filter(func(one: Word) -> bool: return not one.big)
		_leave(small[0] if small else words[0])
	words.append(word)
	if written.is_empty():
		app.notice_time = 0.0 # What it said is done.
	app.strikes.land(word.place(), BLOW * (1.6 if word.big else 1.0), Book.color(glyph), Word.MERGE)
	written.append(glyph)
	if not album.look().get("words", {}).has(glyph) and not fresh.has(glyph):
		fresh.append(glyph)
	app.weapon.damage += 0.1 if word.big else 0.05
	app.strikes.power += 0.08 if word.big else 0.04
	_arrange()
	app.sfx.cue("bow_draw")


## It has come down.
func landed(word: Word) -> void:
	var reach := BLOW * (1.6 if word.big else 1.0)
	var mobs: Array = app.strikes.near(word.place(), reach)
	grip.push(mobs, word.place(), 4.0 if word.big else 2.8)
	word.hits += mobs.size()
	app.strikes.harm(mobs, roundi(3 * app.strikes.power))
	wave(word.at, reach, Book.color(word.glyph), 0.6)
	app.sfx.cue("cannon")
	if word.big:
		count.thirds += 1
		word.burst()
		app.shake.kick(1.0)
		app.sfx.cue("giant_fall")
		app.tell(_deed(word.glyph, "机甲变身" if not app.evolved else Book.WORDS[word.glyph].does, "！"), 3.0)
		app.evolve()
	elif not _taught.has(word.glyph):
		app.tell(_deed(word.glyph, Book.WORDS[word.glyph].does, "："))
	_taught[word.glyph] = true


## 呆：定住
func _deed(glyph: String, does: String, sign_: String) -> String:
	return named(glyph) + (sign_ if Say.code in EAST else ": ") + Say.of(does)


func _leave(word: Word) -> void:
	words.erase(word)
	_best[word.glyph] = maxi(_best.get(word.glyph, 0), word.hits)
	wave(word.at, 2.4, Book.color(word.glyph).darkened(0.4), 0.5)


## Whether a 灶 stands beside it.
func fanned(word: Word) -> bool:
	return words.any(func(other: Word) -> bool: return other.glyph == "灶" and other != word and other.age >= 0.0 and other.at.distance_to(word.at) < other.reach())


# ---- Between the stages ----

func question(_number: int) -> String:
	return "带上一样"


func offer(number: int) -> Array:
	var made: Array = []
	for piece: String in Book.PARTS:
		if not known.has(piece):
			made.append({"kind": "weapon", "glyph": piece, "name": Say.put("字盘加「%s」", named(piece)), "text": {"火": "两火上下成炎", "土": "两土上下成圭"}[piece],
				"color": Book.color(piece), "take": _learn.bind(piece)})
	made.append_array(app.strikes.cards(2 - made.size()))
	var boosts := [
		{"glyph": "久", "name": "字立得更久", "text": "多立 12 秒", "take": func() -> void: stays += 12.0},
		{"glyph": "力", "name": "字更有力", "text": "字的伤害 +50%", "take": func() -> void: app.strikes.power += 0.5},
		{"glyph": "甲", "name": "机甲整修", "text": "修满机甲再 +2", "take": func() -> void:
			app.run.max_hp += 2
			app.run.heal(99)},
	]
	var one: Dictionary = boosts.pick_random()
	one.kind = "boost"
	return made + [one]


## A new part in the deck. Two of them lie ready, so that the next stage begins with what is new.
func _learn(piece: String) -> void:
	known.append(piece)
	_bag.clear()
	hand = ""
	parts.clear()
	var way := Vector2(-signf(here().x), -signf(here().y)) # To the middle, there is room.
	_lay(piece, here() + Vector2(way.x * 3.0, way.y * 0.6), 30.0)
	_lay(piece, here() + Vector2(way.x * 7.0, way.y * 3.0), 30.0)
	queue = [piece, "木", piece]


# ---- The last page ----

func report(won: bool) -> Dictionary:
	if _told.is_empty():
		_told = _sum_up(won)
	return _told


func _sum_up(won: bool) -> Dictionary:
	for word in words:
		_best[word.glyph] = maxi(_best.get(word.glyph, 0), word.hits)
	var all: Dictionary = album.look().get("words", {}).duplicate()
	for glyph in written:
		all[glyph] = int(all.get(glyph, 0)) + 1
	album.keep({"words": all})
	var best := ""
	for glyph: String in _best:
		if best == "" or _best[glyph] > _best[best]:
			best = glyph
	return {"title": "写赢了" if won else "倒下了", "line": "".join(written.slice(-18)),
		"rows": [["写成", Say.put("%d 个字", written.size())], ["最厉害", Say.put("%s　打中 %d 次", [named(best), _best[best]]) if best else "还没有"],
			["第一次写成", " ".join(fresh.slice(0, 8)) if fresh else "这局没有新字"], ["见过的字", "%d / %d" % [all.size(), Book.WORDS.size()]]],
		"next": _lesson(all)}


## What would have been next: what still stood there, then what was never written, then the last one that did not grow.
func _lesson(all: Dictionary) -> String:
	var standing: Array = words.map(func(word: Word) -> String: return word.glyph)
	standing.reverse()
	for word: String in standing:
		if Book.third(word):
			return _grows(word)
	for word: String in Book.WORDS:
		if not all.has(word) and Book.within(word, known):
			return Book.recipe(word)
	for word: String in Book.WORDS:
		if not all.has(word):
			return Say.put("歇战时选%s：%s", [named("火" if Book.within(word, Book.FIRST + ["火"]) else "土"), StringName(Book.recipe(word))])
	for i in range(written.size() - 1, -1, -1):
		if Book.third(written[i]):
			return _grows(written[i])
	return Book.recipe("林")


func _grows(word: String) -> String:
	var part := Book.third(word)
	return Say.put("再来一个%s，%s就长成%s", [named(part), named(word), named(Book.grown(word, part))])


# ---- Picture ----

## A ring that runs out over the ground. `later`: seconds until it begins.
func wave(at: Vector2, reach: float, color: Color, life := 0.55, later := 0.0) -> void:
	if _waves.size() < 40:
		_waves.append({"at": at, "reach": reach, "color": color, "life": life, "age": -later})


func _process(delta: float) -> void:
	_ink.begin(delta)
	if _parade:
		_show_all()
	for i in range(_waves.size() - 1, -1, -1):
		var one := _waves[i]
		one.age += delta
		if one.age >= one.life:
			_waves.remove_at(i)
		elif one.age >= 0.0:
			_ink.sheet(Ink.WAVE, one.at, one.reach, one.color, one.age / one.life)
	var me := here()
	for part in parts:
		_show_part(part, me)
	for foe: Variant in carriers:
		if is_instance_valid(foe):
			var tint := Book.color(carriers[foe])
			_ink.sheet(Ink.GROUND, _flat(foe), 1.3, tint, 1.0)
			_ink.solid(carriers[foe], foe.global_position + Vector3(0, 1.9 + 0.12 * sin(_ink.now * 5.0), 0), 1.5, tint)
	for word in words:
		_show_word(word)
	if hand:
		_ink.solid(hand, _shoulder(), 1.6, Book.color(hand))
	# Even in its own colour the mech gets lost between a hundred others.
	_ink.sheet(Ink.HERE, me, 1.7, JADE)
	_ink.solid("▼", app.pilot.global_position + Vector3(0, 5.3 if hand else 3.0, 0), 0.6, JADE) # It stands still: moving, it would say "go down".
	if _alarm > 0.0 and _alarm < INF:
		_alarm -= delta
		var hop := 0.4 * absf(sin(_ink.now * 6.0))
		var lens := get_viewport().get_camera_3d()
		if lens and lens.unproject_position(Vector3(0, 5, 0)).y < 130.0: # At the upper edge there is no room above it.
			var side := -1.0 if me.x > 0.0 else 1.0
			_ink.solid("▶" if side < 0.0 else "◀", Vector3(side * (3.0 + hop), 0.6, 0), 1.3, GOLD)
			_ink.solid(_hold[0], Vector3(side * maxf(5.4, 3.7 + _ink.wide(_hold[0], _hold[1]) * 0.5), 0.6, 0), _hold[1], GOLD)
		else:
			_ink.solid(_hold[0], Vector3(0, 4.0, 0), _hold[1], GOLD)
			_ink.solid("▼", Vector3(0, 2.6 + hop, 0), 1.3, GOLD)
	_show_way(me)
	_ink.end()


func _show_part(part: Dictionary, me: Vector2) -> void:
	var tint := Book.color(part.piece)
	var fly := clampf(part.age / 0.45, 0.0, 1.0)
	var down := Vector3(part.at.x, 0.1, part.at.y)
	var at: Vector3 = part.from.lerp(down, fly) + Vector3(0, sin(fly * PI) * 1.2, 0)
	_ink.sheet(Ink.PAPER, part.at, 1.25, tint, clampf(part.left / LIFE, 0.0, 1.0), fly)
	var ends: float = part.left
	if fly < 1.0:
		_ink.solid(part.piece, at, 1.9, tint)
	elif ends > 2.5 or fmod(ends, 0.4) > 0.13: # It blinks before it is gone.
		_ink.flat(part.piece, part.at, 1.9, tint, 0.3 + 0.06 * sin(_ink.now * 3.0 + part.at.x))
	if not hand or not is_same(part, _target):
		return
	var found := Book.sides(hand, part.piece)
	for side: Vector2 in found:
		var spot: Vector2 = part.at + side * STEP
		var color := Book.color(found[side])
		_ink.sheet(Ink.GOAL, spot, HALF, color, clampf(1.6 - me.distance_to(spot) / 3.5, 0.0, 1.0))
		_ink.flat(found[side], spot + Vector2(0, -0.42), 1.55, color.lightened(0.55))
		var does: Array = _labels[found[side]]
		_ink.flat(does[0], spot + Vector2(0, 1.0 if "\n" in does[0] else 0.78), does[1], Color.WHITE)


func _show_word(word: Word) -> void:
	var tint := Book.color(word.glyph)
	var high := (4.0 if word.follows() else 4.8) if word.big else (3.0 if word.follows() else 3.5) # Who walks along must not hide the mech.
	if word.age < 0.0: # Its parts rise and meet, then it falls.
		var way := 1.0 + word.age / Word.MERGE
		var top := word.place() + Vector3(0, 4.2, 0)
		if way < Word.RISE:
			for piece: Array in word.from:
				_ink.solid(piece[0], piece[1].lerp(top, ease(way / Word.RISE, 0.5)), 1.9, tint)
		else:
			_ink.solid(word.glyph, top.lerp(word.place(), ease((way - Word.RISE) / (1.0 - Word.RISE), 2.4)), high, tint, 1.25, 0.0, word.element)
		return
	var press := exp(-word.age * 9.0) * cos(word.age * 26.0) * 0.35 # It rings after the blow.
	var hop := sin(word.kick * PI) * 0.5
	var ends := word.left < 3.0 and fmod(word.left, 0.5) < 0.12
	_ink.sheet(Ink.CLOCK, word.at, 2.9 if word.big else 2.1, tint, word.left / word.full)
	_ink.stone(word.place(), 1.7 if word.big else 1.2, word.element)
	if word.glyph in ["休", "呆"]:
		_ink.sheet(Ink.GROUND, word.at, word.reach(), tint, 0.6 + 0.4 * word.kick)
	elif word.kick > 0.0: # Only when it does something, or the board is full of circles.
		_ink.sheet(Ink.REACH, word.at, word.reach(), tint, 0.0, word.kick)
	if not ends:
		_ink.solid(word.glyph, word.place() + Vector3(0, Ink.FOOT + hop, 0), high * (1.0 + 0.1 * hop), tint, 1.0 - press, 0.0, word.element)
	var next := Book.grown(word.glyph, hand)
	if next: # The big one that would come out, in front of it.
		_ink.sheet(Ink.GOAL, word.at + Vector2(0, STEP + 1.0), 1.6, Book.color(next), 1.0)
		_ink.flat(next, word.at + Vector2(0, STEP + 1.0), 2.5, Book.color(next).lightened(0.55))


## An arrow at the feet of the mech, as long as nobody has understood it yet and when the next thing is far away.
func _show_way(me: Vector2) -> void:
	var goal := Vector2.INF
	for part in parts:
		var spots: Array = [part.at]
		if hand:
			if _target and not is_same(part, _target):
				continue
			spots = Book.sides(hand, part.piece).keys().map(func(side: Vector2) -> Vector2: return part.at + side * STEP)
		for spot: Vector2 in spots:
			if me.distance_to(spot) < me.distance_to(goal):
				goal = spot
	if not goal.is_finite():
		return
	var far := me.distance_to(goal)
	if far < 2.6 or written.size() >= 3 and far < VIEW:
		return
	var way := (goal - me).normalized()
	_ink.sheet(Ink.ARROW, me + way * minf(3.2, far * 0.6), 1.3, Color("fff2c0"), 0.0, 1.0, way.angle() + PI * 0.5)


func parade() -> void:
	_parade = true
	var word := Word.new(self, "伙", here() + Vector2(3, 0), stays)
	for tint in 3:
		word._beam(app.pilot.global_position, tint)
	word._dart(app.pilot)
	for glyph in ["林", "伙", "圭"]: # The way down, the pedestal and the first deed.
		_write(glyph, here() + Vector2(4, 4), [["木", _shoulder()]])


## For the shaders: every kind of sheet, every character, both ways to write it.
func _show_all() -> void:
	var i := 0
	for word: String in Book.WORDS.keys() + Book.PARTS.keys():
		var at := here() + Vector2(i % 7 - 3, i / 7 - 2) * 2.6
		_ink.sheet(i % 8, at, 1.2, Book.color(word), 0.5)
		_ink.solid(word, Vector3(at.x, 0.1, at.y), 1.6, Book.color(word), 1.0, 0.0, ["", "木"][i % 2])
		_ink.stone(Vector3(at.x, 0, at.y), 0.8, "木")
		_ink.flat(word, at + Vector2(0, 1.0), 0.8, Book.color(word))
		i += 1


# ---- What the player sees at the lower edge ----

## The part in hand, the three that come next and the last characters.
func paint(page: Control, box: Rect2) -> void:
	var at := box.position + Vector2(170, 0)
	at.x = _shelf(page, at, "扛着", [hand], 1, 96.0)
	at.x = _shelf(page, at, "接着来", queue.slice(0, 3), 3, 76.0)
	if written:
		page.outlined(Rect2(at + Vector2(0, 44), Vector2(220, 76)), Say.put("写成 %d", written.size()), 38, page.GOLD)


func _shelf(page: Control, at: Vector2, title: String, glyphs: Array, places: int, side: float) -> float:
	page.outlined(Rect2(at, Vector2(side * places + 22, 34)), title, 28, page.TEXT)
	for i in places:
		var box := Rect2(at + Vector2(i * side, 38), Vector2(side - 6, 92))
		var glyph: String = glyphs[i] if i < glyphs.size() else ""
		var tint := Book.color(glyph) if glyph else Color(page.EDGE)
		page.draw_rect(box, Color(page.NIGHT, 0.82))
		page.draw_rect(box, tint if glyph and places == 1 else Color(page.EDGE, 0.7), false, 4.0 if places == 1 and glyph else 1.5)
		if glyph:
			page.glyph(box.get_center(), glyph, 84.0 if places == 1 else 62.0, tint)
	return at.x + side * places + 30.0
