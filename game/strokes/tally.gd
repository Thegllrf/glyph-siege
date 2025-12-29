extends Node
## Counts what a game brings in ink and gives it to the player: after every round, so that nothing is lost
## when somebody leaves, and at the end, with a slip beside the battle report. A child of the arena.

const Book := preload("res://strokes/book.gd")
const Options := preload("res://setup/options.gd")
const Tiers := preload("res://round/tiers.gd")
const Slip := preload("res://strokes/slip.gd")
const Say := preload("res://tongue/say.gd")

const ROUND := 4 # For each round held, also of the endless ones.
const WIN := 30
const LORD := 5 # 死, 將, 龍.
const RARE := 3
const RECORD := 10 # Further than ever with this mech on this difficulty, or its first victory there.
const SHARE := [0.0, 0.25, 0.5] # More of everything on the higher difficulties.
const LEAST := 1 # No game is for nothing.
const PACE := 12 # Seconds of the quick game for one.
const QUICK := 60
const NOTHING := {"held": 0, "won": 0, "lords": 0, "rares": 0, "record": 0}

signal told(rows: Array, level: int) # The game is over: what it brought, and the levels of the strokes in it.

var id := 0 # Of the game, for the book: none is paid twice when it goes on later, see last/.
var rares := 0
var level := 0
var _app: Node
var _before := [0, 0] # The record when the game began.
var _paid := 0
## What the last report said already. The endless rounds come after it.
var _said := NOTHING
var _sum := 0


func setup(app: Node) -> void:
	_app = app
	if app.siege:
		id = 1 + int(Time.get_unix_time_from_system()) % (1 << 30)
		level = Book.active()
		_before = Options._of(app.selected).duplicate()
		app.waves.rare_left.connect(func(_glyph: String, killed: bool, _at: Vector3) -> void: rares += int(killed))
		app.run.round_over.connect(func(_number: int) -> void: _pay(sum(_news(_facts(false)))))
	if app.duration in [QUICK, app.SIEGE]:
		app.run.ended.connect(_end)


## Name and amount of everything that the ten rounds brought.
static func rows(facts: Dictionary, tier := 0) -> Array:
	var result := [
		[Say.put("守住 %d 回合", facts.held), facts.held * ROUND],
		[Say.of("守核胜利"), facts.won * WIN],
		[Say.of("击倒敌将"), facts.lords * LORD],
		[Say.of("稀有敌人"), facts.rares * RARE],
		[Say.of("新纪录"), facts.record * RECORD],
	].filter(func(row: Array) -> bool: return row[1] > 0)
	var more := floori(sum(result) * SHARE[tier])
	if more:
		result.append([Say.put("%s难度", Tiers.LEVELS[tier].name), more])
	return result


## The quick game: only the time counts.
static func quick(seconds: float) -> Array:
	return [[Say.put("坚持 %d 秒", floori(seconds + 0.01)), floori((seconds + 0.01) / PACE)]]


## 造字: every fight that was won, and more for the tenth.
static func spelling(wins: int, all: bool) -> Array:
	return [[Say.put("赢 %d 场", wins), wins * 3], [Say.of("十胜"), int(all) * 10]].filter(func(row: Array) -> bool: return row[1] > 0)


static func sum(list: Array) -> int:
	return list.reduce(func(total: int, row: Array) -> int: return total + row[1], 0)


## Between two rounds nobody knows yet whether it will be a record.
func _facts(over: bool) -> Dictionary:
	var best: Array = Options._of(_app.selected)
	return {
		"held": _app.run.held,
		"won": int(_app.run.won or _app.run.endless),
		"lords": _app.arrival.beaten.values().reduce(func(total: int, count: int) -> int: return total + count, 0),
		"rares": rares,
		"record": int(over and (best[0] > _before[0] or best[1] > 0 and _before[1] == 0)),
	}


func _news(facts: Dictionary) -> Array:
	var fresh := {}
	for key: String in facts:
		fresh[key] = maxi(0, facts[key] - _said[key])
	return rows(fresh, Options.tier)


## `amount` is what came since the last report, some of it is paid already.
func _pay(amount: int) -> void:
	var due := maxi(0, _sum + amount - _paid)
	_paid += due
	Book.earn(due, id, _paid)


func _end(_won: bool) -> void:
	var list := quick(_app.run.elapsed)
	if _app.siege:
		var facts := _facts(true)
		list = _news(facts)
		_said = facts
	if sum(list) == 0:
		list = [[Say.of("出战"), LEAST]]
	_pay(sum(list))
	_sum += sum(list)
	told.emit(list, level)
	Slip.new(list, level, _app).lay()
