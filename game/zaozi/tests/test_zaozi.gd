extends SceneTree
## The rules of 造字 without the picture: every recipe in every place, hints, texts, fights, money, rivals.
## godot --headless --path game -s res://zaozi/tests/test_zaozi.gd

const Words := preload("res://zaozi/words.gd")
const Board := preload("res://zaozi/board.gd")
const Fight := preload("res://zaozi/fight.gd")
const Run := preload("res://zaozi/run.gd")
const Rivals := preload("res://zaozi/rivals.gd")
const Bot := preload("res://zaozi/tests/bot.gd")
## How the characters are really built, written down apart from words.gd and compared with the table of
## https://github.com/cjkvi/cjkvi-ids. 上 on top, 左 on the left, 外 around.
const TRUTH := {
	"杏": "上木口", "呆": "上口木", "困": "外囗木", "林": "左木木", "森": "上木林", "休": "左人木",
	"炎": "上火火", "焱": "上火火火", "焚": "上林火", "炮": "左火包", "灶": "左火土", "明": "左日月", "闯": "外门马",
	"岩": "上山石", "砲": "左石包", "圭": "上土土", "磊": "上石石石", "从": "左人人", "众": "上人从", "和": "左禾口", "仙": "左人山",
	"囚": "外囗人", "轟": "上車車車", "闪": "外门人", "秋": "左禾火", "鑫": "上金金金",
	"雷": "上雨田", "淼": "上水水水", "沐": "左水木", "霖": "上雨林", "回": "外囗口",
}
var checks := 0
var failures := 0
var dice := RandomNumberGenerator.new()


func _initialize() -> void:
	dice.seed = 20
	_recipes()
	_neighbours()
	_hints()
	_texts()
	_fights()
	_effects()
	_shop()
	_rivals()
	_runs()
	print("Zaozi checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures else 0)


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)


func _board(text: String) -> Board:
	return Board.from_text("字1:" + text)


## The characters on a board, in reading order.
func _read(board: Board) -> String:
	var found := ""
	for unit in board.units():
		found += unit.word
	return found


func _recipes() -> void:
	check(Words.WORDS.size() == TRUTH.size() and Words.PIECES.size() == 19, "All characters are listed here")
	var used := {}
	for word: String in Words.WORDS:
		var data: Dictionary = Words.WORDS[word]
		var how: String = TRUTH[word][0]
		var parts: String = TRUTH[word].substr(1)
		match how:
			"外":
				check(data.get("frame", "") == parts, word + " is a frame around a piece")
			"左":
				check(data.rows == [parts], word + " stands left and right")
			"上":
				# A character inside another one lies in one row, and so do the lower two of three.
				var rows: Array = [parts[0], parts.substr(1)]
				for i in 2:
					if TRUTH.has(rows[i]):
						check(TRUTH[rows[i]][0] == "左", rows[i] + " lies in a row")
						rows[i] = TRUTH[rows[i]].substr(1)
				check(data.rows == rows, word + " stands top and bottom")
		check(data.element in Words.ELEMENTS and data.short.length() <= 5, word + " has an element and a short text")
		check(not "{" in Words.line(word), "No number is missing: " + Words.line(word))
		for piece in Words.parts(word):
			check(Words.PIECES.has(piece), piece + " is sold")
			used[piece] = true
		# Every orientation in every place, alone on the board.
		var places := 0
		if data.has("frame"):
			for cell in Board.CELLS:
				var board := Board.new()
				board.cells[cell] = data.frame
				places += int(_read(board) == word and board.units().size() == 1)
			check(places == Board.CELLS, word + " in every cell")
			continue
		var shapes := Words.shapes(word)
		var widest: int = maxi(data.rows[0].length(), data.rows[-1].length())
		check(shapes.size() == (2 if Words.parts(word).length() == 3 else 1), word + ": the single piece of three stands on either side")
		for y in Board.HEIGHT - data.rows.size() + 1:
			for x in Board.WIDTH - widest + 1:
				for shift in shapes.size():
					var board := Board.new()
					for r: int in data.rows.size():
						var row: String = data.rows[r]
						for k in row.length():
							board.cells[(y + r) * Board.WIDTH + x + k + (shift if row.length() < widest else 0)] = row[k]
					var units := board.units()
					check(units.size() == 1 and units[0].word == word and units[0].cells.size() == Words.parts(word).length(), "%s at %d %d, form %d" % [word, x, y, shift])
	check(used.size() == Words.PIECES.size(), "Every piece belongs to a character")


func _neighbours() -> void:
	for example: Array in [
		["木4/口4/5/5", "杏"], ["口4/木4/5/5", "呆"], ["囗[木]4/5/5/5", "困"], ["木口3/5/5/5", ""], ["口木3/5/5/5", ""],
		["人木3/5/5/5", "休"], ["木人3/5/5/5", ""], ["月日3/5/5/5", ""], ["田4/雨4/5/5", ""], ["火火3/5/5/5", ""],
		["石包3/5/5/5", "砲"], ["火包3/5/5/5", "炮"], ["包火3/5/5/5", ""], ["土4/土4/5/5", "圭"], ["土土3/5/5/5", ""],
		# A row does not go on in the next line.
		["4木/木4/5/5", ""], ["4人/木4/5/5", ""],
		# More of the same: three come before two, then from the top left.
		["木木木2/5/5/5", "林"], ["木木木木1/5/5/5", "林林"], ["木木3/木木3/5/5", "森"], ["2木2/1木木2/1火3/5", "森"], ["口4/木4/口4/5", "呆"],
		["木木3/口4/5/5", "林"], ["火4/火火3/5/5", "焱"], ["1火3/火火3/5/5", "焱"], ["火4/火4/火4/5", "炎"], ["人4/人人3/5/5", "众"],
		["雨4/木木3/5/5", "霖"], ["木木3/1火3/5/5", "焚"], ["車4/車車3/5/5", "轟"], ["車車3/車4/5/5", ""],
	]:
		check(_read(_board(example[0])) == example[1], "%s gives %s, not %s" % [example[0], example[1], _read(_board(example[0]))])
	var units := _board("火4/火4/木4/5").units()
	check(units.size() == 2 and units[0].word == "炎" and units[0].near == [1] and units[1].near == [0], "Neighbours know each other")
	var fight := Fight.fight(_board("火4/火4/木4/5"), _board("火4/火4/5/5"), 1, 3)
	check(fight.sides[0].units[0].speed == 112 and fight.sides[1].units[0].speed == 100, "木 feeds 火")
	check(Board.main_element(_board("火火日2/木木3/5/5").units()) == "木" and Board.main_element(Board.new().units()) == "", "Main element")


func _random_board(pieces: int) -> Board:
	var board := Board.new()
	for i in pieces:
		var cell := dice.randi_range(0, Board.CELLS - 1)
		var after := Board.joined(board.cells[cell], Words.PIECES.keys()[dice.randi_range(0, 18)])
		if after:
			board.cells[cell] = after
	return board


func _hints() -> void:
	var lit := 0
	for i in 190:
		var board := _random_board(12)
		var before := board.to_text()
		var held: String = Words.PIECES.keys()[i % 19]
		var hints := board.hints(held)
		check(board.to_text() == before, "Hints change nothing")
		for cell in Board.CELLS:
			var after := Board.joined(board.cells[cell], held)
			if after == "":
				check(not hints.has(cell), "No hint where nothing fits")
				continue
			var trial: Board = board.copy()
			trial.cells[cell] = after
			var word: String = Board.at(trial.units(), cell).word
			var hint: Dictionary = hints.get(cell, {"word": "", "missing": 1})
			lit += int(word != "")
			check((hint.word if hint.missing == 0 else "") == word, "The hint for %s in cell %d of %s" % [held, cell, before])
	check(lit > 100, "Enough hints to compare: %d" % lit)
	var pair := _board("5/車4/5/5").hints("車")
	check(pair.size() == 5 and pair.values().all(func(hint: Dictionary) -> bool: return hint.word == "轟" and hint.missing == 1), "Two of three show what is missing: %s" % pair)


func _texts() -> void:
	check(_board("木口3/5/2囗[木]1门/5").to_text() == "字1:木口3/5/2囗[木]1门/5", "A text of its own")
	check(Board.new().to_text() == "字1:5/5/5/5", "An empty board")
	for i in 200:
		var board := _random_board(i % 26)
		var text := board.to_text()
		var again := Board.from_text(text)
		check(again != null and again.cells == board.cells and text.length() <= 90, "There and back: " + text)
	for bad: String in ["", "字1:", "木口3/5/5/5", "字2:5/5/5/5", "字1:5/5/5", "字1:5/5/5/5/5", "字1:6/5/5/5", "字1:4/5/5/5", "字1:木5/5/5/5",
		"字1:龍4/5/5/5", "字1:囗[火]4/5/5/5", "字1:木[木]4/5/5/5", "字1:囗[木4/5/5/5", "字1:囗[4/5/5/5", "字1:囗[/5/5/5", "字1:[木]4/5/5/5", "字1:55/5/5/5",
		"字1:木木木木木木/5/5/5", "字1:" + "木".repeat(200), "字1:囗[木]囗[木]囗[木]囗[木]囗[木]囗/5/5/5", "字1:-5/5/5/5", "字1:5/5/5/4]"]:
		check(Board.from_text(bad) == null, "Not a board: " + bad)


func _fights() -> void:
	var winners := [0, 0]
	for i in 40:
		var left := _random_board(20)
		var right := _random_board(20)
		var texts := [left.to_text(), right.to_text()]
		var one := Fight.fight(left, right, 1 + i % 14, 1000 + i)
		var two := Fight.fight(Board.from_text(texts[0]), Board.from_text(texts[1]), 1 + i % 14, 1000 + i)
		check(var_to_str(one) == var_to_str(two), "The same fight twice, number %d" % i)
		check(left.to_text() == texts[0] and right.to_text() == texts[1], "The boards stay as they are")
		check(one.ticks <= Fight.LIMIT and (one.sides[0].hp <= 0 or one.sides[1].hp <= 0), "It ends")
		check(one.sides[one.winner].hp >= one.sides[1 - one.winner].hp, "The winner stands better")
		var last := 0
		for event: Dictionary in one.events:
			check(event.t >= last and event.side in [0, 1] and event.unit < one.sides[event.side].units.size(), "Events in order")
			last = event.t
		winners[one.winner] += 1
	check(winners[0] > 8 and winners[1] > 8, "Neither side is favoured: %s" % [winners])
	var luck := {}
	for i in 12:
		luck[Fight.fight(_board("雨4/田4/5/5"), _board("人山3/5/5/5"), 6, i).ticks] = true
	check(luck.size() > 2, "Another seed, other luck")
	var idle := Fight.fight(Board.new(), Board.new(), 5, 1)
	check(idle.ticks > Fight.STORM and idle.ticks < 45 * Fight.TICKS, "Even two empty boards end: %d" % idle.ticks)
	var wall := Fight.fight(_board("山山山山山/石石石石石/山山山山山/石石石石石"), _board("山山山山山/石石石石石/山山山山山/石石石石石"), 14, 1)
	check(wall.ticks < 50 * Fight.TICKS, "So do two walls: %d" % wall.ticks)


## Every character does what its line says, measured in a fight against a plain board.
func _effects() -> void:
	var plain := "木木火2/火火1雨1/3田1/5"
	for word: String in Words.WORDS:
		var data: Dictionary = Words.WORDS[word]
		var rows := PackedStringArray(["5", "5", "5", "5"])
		if data.has("frame"):
			rows[0] = "%s[%s]4" % [data.frame[0], data.frame[1]]
		else:
			for i: int in data.rows.size():
				rows[i] = data.rows[i] + str(Board.WIDTH - data.rows[i].length())
		var result := Fight.fight(_board("/".join(rows)), _board(plain), 8, 7)
		var unit: Dictionary = result.sides[0].units[0]
		var kinds := {}
		for event: Dictionary in result.events:
			if event.side == 0 and event.unit == 0:
				kinds[event.kind] = true
		check(unit.word == word and unit.acts > 1, word + " acts")
		for part: Array in data.act + ([data.always] if data.has("always") else []):
			var kind: String = {"ram": "hit", "smash": "hit", "salvo": "hit", "grove": "hit", "crowd": "hit", "harvest": "hit", "grow": "hit", "bolt": "hit",
				"hurl": "hit", "harmony": "heal", "guard": "shield"}.get(part[0], part[0])
			if not kind in ["rouse", "light", "water", "stove", "follow", "kindle"]: # They need others.
				check(kinds.has(kind), "%s: %s, there was only %s" % [word, part[0], kinds.keys()])
	# Those that need others.
	check(_deeds("火土木木1/5/5/5", "灶", "burn") > _deeds("火土1木木/5/5/5", "灶", "burn"), "灶 answers its neighbour")
	check(_deeds("人人3/木木3/5/5", "从", "hit") > _deeds("人人3/5/3木木/5", "从", "hit"), "从 follows its neighbour")
	check(_acts("人木木木1/5/5/5", "林") > _acts("人木1木木/5/5/5", "林"), "休 hurries its neighbour")
	check(_acts("日月3/5/3木木/5", "林") > _acts("5/5/3木木/5", "林"), "明 hurries everybody")
	check(_acts("雨4/木木3/5/3木木", "林") > _acts("5/5/5/3木木", "林"), "霖 hurries 木")
	var fire := Fight.fight(_board("木木3/火4/5/5"), _board("石4/5/5/5"), 6, 1)
	check(fire.sides[0].units[0].damage > 12 * 3, "焚 makes a fire bigger")
	# 生克 as in the rest of the game.
	var strong: Array = Fight.fight(_board("車4/車車3/5/5"), _board("木木3/5/5/5"), 8, 1).events.filter(func(e: Dictionary) -> bool: return e.kind == "hit" and e.side == 0)
	var weak: Array = Fight.fight(_board("車4/車車3/5/5"), _board("人人3/5/5/5"), 8, 1).events.filter(func(e: Dictionary) -> bool: return e.kind == "hit" and e.side == 0)
	check(strong[0].amount == 16 and weak[0].amount == 12, "金 hits 木 harder: %d, %d" % [strong[0].amount, weak[0].amount])
	var saved := Fight.fight(_board("人山3/5/5/5"), _board("車4/車車3/5/5"), 1, 1)
	check(saved.events.filter(func(e: Dictionary) -> bool: return e.kind == "ward").size() == 1, "仙 saves once")


func _deeds(text: String, word: String, kind: String) -> int:
	var result := Fight.fight(_board(text), _board("土4/5/5/5"), 14, 1)
	return result.events.filter(func(e: Dictionary) -> bool:
		return e.t < 100 and e.side == 0 and e.kind == kind and result.sides[0].units[e.unit].word == word).size()


func _acts(text: String, word: String) -> int:
	var result := Fight.fight(_board(text), _board("土4/5/5/5"), 14, 1)
	return result.events.filter(func(e: Dictionary) -> bool:
		return e.t < 280 and e.side == 0 and e.kind == "act" and result.sides[0].units[e.unit].word == word).size()


func _shop() -> void:
	var run := Run.new(3)
	check(run.coins == Run.INCOME[0] and Run.INCOME.size() == Run.ROUNDS and Run.purse(3) == Run.INCOME[0] + Run.INCOME[1] + Run.INCOME[2], "Money at the start")
	check(run.offers.size() == 5 and run.offers.all(func(offer: Dictionary) -> bool: return Words.PIECES[offer.piece].price == 2), "Five cheap offers")
	var again := Run.new(3)
	check(var_to_str(run.offers) == var_to_str(again.offers) and run.rival == again.rival, "The same seed, the same shop")
	var piece: String = run.offers[0].piece
	check(run.move(Vector2i(Run.SHOP, 0), Vector2i(Run.GRID, 7)) and run.coins == 10 and run.board.cells[7] == piece and run.offers[0].piece == "", "Buy")
	check(not run.move(Vector2i(Run.SHOP, 0), Vector2i(Run.GRID, 8)), "Sold is sold")
	check(run.move(Vector2i(Run.GRID, 7), Vector2i(Run.BENCH, 2)) and run.bench[2] == piece and run.board.cells[7] == "" and run.coins == 10, "To the bench for nothing")
	run.lock(1)
	var kept: String = run.offers[1].piece
	for price in [1, 1, 1, 2, 2]:
		var before := run.coins
		check(run.roll_price() == price and run.reroll() and run.coins == before - price, "New goods for %d" % price)
		check(run.offers[1].piece == kept and run.offers[1].locked and run.offers[0].piece != "", "The locked offer stays, the sold one is filled")
	check(run.sell(Vector2i(Run.BENCH, 2)) and run.coins == 4 and run.bench[2] == "", "Half of the price back")
	check(not run.sell(Vector2i(Run.SHOP, 1)) and not run.sell(Vector2i(Run.BENCH, 2)), "Only what one owns")
	run.next()
	check(run.number == 2 and run.coins == 4 + Run.INCOME[1] and run.roll_price() == 1 and run.offers[1].piece == kept, "The next round: what is left, new money, the locked offer")
	run.coins = 1
	check(not run.move(Vector2i(Run.SHOP, 1), Vector2i(Run.BENCH, 0)) and run.coins == 1, "No credit")
	run.coins = 0
	check(not run.reroll(), "No goods for nothing")
	# Frames and exchanges.
	run.bench[0] = "囗"
	run.bench[1] = "木"
	run.bench[3] = "人"
	check(run.move(Vector2i(Run.BENCH, 0), Vector2i(Run.GRID, 0)) and run.move(Vector2i(Run.BENCH, 1), Vector2i(Run.GRID, 0)) and run.board.cells[0] == "囗木", "Into the frame")
	check(run.grip(Vector2i(Run.GRID, 0), true) == "木" and run.grip(Vector2i(Run.GRID, 0)) == "囗木", "Take the inner one or all")
	check(run.move(Vector2i(Run.GRID, 0), Vector2i(Run.GRID, 1), true) and run.board.cells[0] == "囗" and run.board.cells[1] == "木", "Out of the frame")
	check(run.move(Vector2i(Run.GRID, 0), Vector2i(Run.GRID, 1)) and run.board.cells[1] == "囗木" and run.board.cells[0] == "", "The frame over the piece")
	check(run.move(Vector2i(Run.BENCH, 3), Vector2i(Run.GRID, 1)) and run.board.cells[1] == "人" and run.bench[3] == "囗木", "Exchange")
	check(Run.refund("囗木") == 3 and run.sell(Vector2i(Run.BENCH, 3), true) and run.bench[3] == "囗" and run.coins == 1, "Sell only the inner one")
	for i in Run.SEATS:
		run.bench[i] = "日"
	run.board.cells[2] = "囗口"
	check(not run.move(Vector2i(Run.GRID, 2), Vector2i(Run.GRID, 1), true) and run.board.cells[2] == "囗口" and run.board.cells[1] == "人", "No room for the exchange: nothing happens")
	run.coins = 9
	check(not run.move(Vector2i(Run.SHOP, 1), Vector2i(Run.GRID, 1)) and run.coins == 9, "Neither when buying")
	# Whatever somebody clicks, no money and no piece comes from nowhere.
	for start in 12:
		var other := Run.new(100 + start)
		for step in 400:
			var from := Vector2i(dice.randi_range(0, 2), 0)
			var to := Vector2i(dice.randi_range(0, 2), 0)
			from.y = dice.randi_range(0, [Run.OFFERS, Run.SEATS, Board.CELLS][from.x] - 1)
			to.y = dice.randi_range(0, [Run.OFFERS, Run.SEATS, Board.CELLS][to.x] - 1)
			match dice.randi_range(0, 9):
				0:
					other.reroll()
				1:
					other.lock(dice.randi_range(0, 4))
				2:
					other.sell(from, dice.randf() < 0.5)
				3:
					if dice.randf() < 0.3 and other.number < Run.ROUNDS:
						other.next()
				_:
					var before := other.owned().length()
					var bought := other.move(from, to, dice.randf() < 0.5)
					check(other.owned().length() == before + int(bought and from.x == Run.SHOP), "Pieces stay the same number")
			check(other.coins >= 0 and other.coins + Words.price(other.owned()) <= Run.purse(other.number), "Not richer than the purse")
			check(Board.from_text(other.board.to_text()) != null, "Always a board: " + other.board.to_text())
	# A new player can form a character at once.
	for start in 200:
		var first := Run.new(start)
		var pair: String = first.offers[0].piece + first.offers[1].piece
		check(Words.WORDS.keys().any(func(word: String) -> bool: return Words.parts(word) in [pair, pair.reverse()]), "The first two go together: " + pair)
	# What the shop has in each round.
	for number in range(1, Run.ROUNDS + 1):
		var prices := {}
		var fitting := Run.new(number)
		fitting.number = number
		fitting.bench[0] = "日"
		for i in 40:
			fitting.coins = 99
			fitting.reroll()
			check(fitting.offers[0].piece == "月", "The first offer goes with 日: " + fitting.offers[0].piece)
			for offer in fitting.offers:
				prices[Words.PIECES[offer.piece].price] = true
		for price: int in Words.FROM:
			check(prices.has(price) == (number >= Words.FROM[price]), "Price %d in round %d" % [price, number])


func _rivals() -> void:
	check(Rivals.BOARDS.size() == Run.ROUNDS, "Rivals for every round that can come")
	for i in Rivals.BOARDS.size():
		var seen := {}
		check(Rivals.BOARDS[i].size() >= 3, "Three or more in round %d" % (i + 1))
		for text: String in Rivals.BOARDS[i]:
			var board := Board.from_text(text)
			check(board != null and board.to_text() == text, "A board: " + text)
			if board == null:
				continue
			seen[text] = true
			check(board.price() <= Run.purse(i + 1), "Round %d has %d coins, this costs %d: %s" % [i + 1, Run.purse(i + 1), board.price(), text])
			for piece in "".join(board.cells):
				check(Words.FROM[Words.PIECES[piece].price] <= i + 1, "%s is not sold in round %d" % [piece, i + 1])
			var rival := Rivals.meet(text)
			check(rival.face != "" and rival.main in Words.ELEMENTS and rival.name.contains(rival.face), "A name: " + text)
			check(Fight.fight(board, _board("5/5/5/5"), i + 1, 1).winner == 0, "It beats an empty board: " + text)
		check(seen.size() == Rivals.BOARDS[i].size(), "All different in round %d" % (i + 1))


## The simple bot gets through whole runs. tests/play_runs.gd counts hundreds of them.
func _runs() -> void:
	for start in 3:
		var run := Run.new(start + 1)
		while true:
			Bot.new().shop(run)
			check(run.coins >= 0 and run.board.price() > 0, "The bot buys")
			var won := run.wins
			var result := run.fight()
			check(run.wins + run.losses == run.number and (run.wins > won) == (result.winner == 0), "Every fight counts once")
			if run.is_over():
				break
			run.next()
		check(run.wins == Run.WINS or run.losses == Run.LOSSES, "Ten wins or five losses")
